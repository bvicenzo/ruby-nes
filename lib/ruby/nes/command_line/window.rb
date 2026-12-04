# frozen_string_literal: true

module Ruby
  module Nes
    class CommandLine
      # The window of `ruby-nes` without --headless (plan 18): reads and checks the config before any window opens,
      # names the actions it leaves without a key on the error output, opens the window through `open_window`
      # (CommandLine::RaylibWindow by default) and closes it however its run ends.
      #
      # - `run`, for `ruby-nes ROM`, plays one game in it (CommandLine::Game): the game's battery save (plan 34) is
      #   loaded from `saves_directory` before the window opens, so a refused save opens no window, and written when the
      #   game is closed, before the window closes.
      # - `browse`, for `ruby-nes [FOLDER]`, opens the ROM browser in it (plan 37, CommandLine::Browser) on the ROMs of
      #   the folder the command line names, else the config's `roms_directory:`, else ROMS_FOLDER under the current
      #   directory (decision 1), listed (Frontends::Browser::RomList) before the window opens.
      #
      # Both give the window's controls screen (CommandLine::Controls, plan 40) and settings screen (CommandLine::Panel,
      # plan 41) one CommandLine::SettingsFile, the config read and the file it came from, to write what they change
      # back to; as the window closes, however its run ends, the settings file writes the volume it plays at and whether
      # it is fullscreen when they changed (plan 41, decision 6; plan 43). The window opens fullscreen as the config
      # says.
      #
      # Both open the window with a Frontends::ScreenAwake that keeps the screen awake while a game plays, through the
      # way the environment offers (Frontends::IdleInhibitors), unless the config's `video: keep_awake:` is false (plan
      # 42); a way that fails is said on the error output.
      #
      # Off the hot path.
      class Window
        ROMS_FOLDER = 'roms'

        # `open_window` takes `keys:`, `gamepad_buttons:` and `gamepad_mappings:` (Frontends::Config), `viewport:`,
        # `fullscreen:`, `volume:`, `jit_name:`, `audio:` (false with --no-audio) and `screen_awake:` and returns the
        # frontend. `environment` (ENV, or a Hash in its place) names the desktop's ways to keep the screen awake.
        def initialize(
          open_window: RaylibWindow,
          default_config_path: ConfigFile::DEFAULT_PATH,
          error_output: $stderr,
          saves_directory: Saves::Directory.new,
          environment: ENV
        )
          @open_window = open_window
          @default_config_path = default_config_path
          @error_output = error_output
          @saves_directory = saves_directory
          @environment = environment
        end

        # Runs the console in the window; raises Config::InvalidConfig, Saves::InvalidSave, Error or SystemCallError
        # when it cannot.
        def run(console, options, jit_name:)
          config = read_config(options)
          settings_file = settings_file(config, options)
          game = Game.new(
            console:,
            rom_path: options.path,
            directory: @saves_directory,
            error_output: @error_output,
            screens: screens(settings_file)
          )
          game.load
          frontend = open_frontend(config, options, jit_name)
          game.play(frontend)
        ensure
          close(game, frontend, settings_file)
        end

        # Browses the ROMs of the folder in the window; raises Config::InvalidConfig, Error or SystemCallError when
        # it cannot.
        def browse(options, jit_name:)
          config = read_config(options)
          folder = roms_folder(options.path || config.roms_directory || ROMS_FOLDER)
          roms = Frontends::Browser::RomList.scan(folder, directory: @saves_directory)
          frontend = open_frontend(config, options, jit_name)
          settings_file = settings_file(config, options)
          browser(frontend, folder, roms, options, screens(settings_file)).run
        ensure
          close_frontend(frontend, settings_file)
        end

        private

        def read_config(options)
          config_text = ConfigFile.text(options.config_path, default_path: @default_config_path)
          Frontends::Config.parse(config_text).tap { warn_unbound(it.unbound_actions) }
        end

        # The folder at `path`, its `~` expanded; raises Config::InvalidConfig when it names a user with no home.
        def roms_folder(path)
          File.expand_path(path)
        rescue ArgumentError => error
          raise Frontends::Config::InvalidConfig, "#{Frontends::Config::ROMS_DIRECTORY}: #{error.message}"
        end

        def browser(frontend, folder, roms, options, screens)
          Browser.new(
            frontend:,
            folder:,
            roms:,
            directory: @saves_directory,
            audio_sample_rate: options.audio_sample_rate,
            error_output: @error_output,
            screens:
          )
        end

        def settings_file(config, options)
          SettingsFile.new(
            config:,
            config_path: options.config_path,
            default_config_path: @default_config_path,
            error_output: @error_output
          )
        end

        # The pause menu's and the list's menu's actions that open a screen, to the screen.
        def screens(settings_file) = { controls: Controls.new(settings_file:), settings: Panel.new(settings_file:) }

        def open_frontend(config, options, jit_name)
          @open_window.call(
            keys: config.keys,
            gamepad_buttons: config.gamepad_buttons,
            gamepad_mappings: config.gamepad_mappings,
            viewport: options.viewport_over(config.viewport),
            fullscreen: config.fullscreen,
            volume: config.volume,
            jit_name:,
            audio: options.audio,
            screen_awake: screen_awake(config)
          )
        end

        def screen_awake(config)
          inhibitor = Frontends::IdleInhibitors.for(
            enabled: config.keep_awake,
            environment: @environment,
            error_output: @error_output
          )
          Frontends::ScreenAwake.new(inhibitor:)
        end

        # The save is written before the window closes, and the window closes even when the save cannot be written.
        def close(game, frontend, settings_file)
          game&.close
        ensure
          close_frontend(frontend, settings_file)
        end

        # The volume the window plays at is kept (decision 6) before it closes.
        def close_frontend(frontend, settings_file)
          settings_file.close(frontend) if frontend
        ensure
          frontend&.close
        end

        def warn_unbound(actions)
          @error_output.puts("ruby-nes: no key for #{actions.join(', ')}") if actions.any?
        end
      end
    end
  end
end
