# frozen_string_literal: true

require 'raylib'
require_relative '../audio'
require_relative 'audio_pacing'
require_relative 'base'
require_relative 'button_taps'
require_relative 'controls'
require_relative 'frame_pacing'
require_relative 'frame_rate'
require_relative 'gamepad'
require_relative 'held_over'
require_relative 'idle_inhibitors'
require_relative 'hotkeys'
require_relative 'key_bindings'
require_relative 'config'
require_relative 'menu_combination'
require_relative 'notice'
require_relative 'players'
require_relative 'raylib_audio_stream'
require_relative 'raylib_display'
require_relative 'raylib_input'
require_relative 'raylib_library'
require_relative 'raylib_picture'
require_relative 'screen_awake'
require_relative 'viewport'
require_relative 'volume'

module Ruby
  module Nes
    module Frontends
      # The emulator's window on raylib (https://www.raylib.com/cheatsheet/cheatsheet.html) through the raylib-bindings
      # gem, FFI bindings that ship the library built for each platform (plan 17). An adapter: the decisions live in its
      # collaborators, each specified on its own (plan 18). The frame is drawn by Frontends::RaylibPicture, its colours
      # looked up on the GPU (plan 32), into the Frontends::Viewport; the keyboard and the gamepads (plan 36), read
      # through Frontends::RaylibInput, drive the controllers through Frontends::Players, and the keyboard and the first
      # gamepad's buttons tapped (Frontends::ButtonTaps, plan 40) drive the emulator through Frontends::Hotkeys, all of
      # them bound anew from the controls screen (`rebind`), which captures the keys pressed and the buttons tapped in a
      # frame; the menus open from the hotkeys and from L + R on the first gamepad (Frontends::MenuCombination, plan
      # 38), and the buttons held as a menu closes over a game are kept from it until let go (Frontends::HeldOver); the
      # frame rate (Frontends::FrameRate) and the JIT are drawn over the frame while the overlay is shown, and a message
      # (Frontends::Notice, plan 35) at the picture's bottom left while it lasts; after each frame the pacing waits.
      # With audio (plan 24), each frame's samples go through Frontends::AudioPacing into a raylib audio stream
      # (Frontends::RaylibAudioStream), and the audio paces the window; a frame presented with no audio of its own
      # (paused, in a menu) gets silence (plan 41, decision 9), and after a save state is loaded it drops what it
      # queued. The stream plays at the window's Frontends::Volume, which the volume hotkeys step, with a notice, and
      # the settings screen sets; the settings screen also resizes the window to another Frontends::Viewport, no larger
      # than the monitor fits (plan 41). Without audio, or when no audio device opens, the timer paces it
      # (Frontends::FramePacing). A pacing given replaces either, the audio still being fed (the benchmark's tone runs
      # unpaced). Its Frontends::ScreenAwake is told of each frame of the game that runs and of each frame presented,
      # with whether the window has the focus, so the screen is kept awake while a game plays in it, and lets go as the
      # window closes (plan 42). The window's size, its fullscreen, from the settings screen and the fullscreen hotkey
      # (plan 43), and where the picture, the overlay and the notice are drawn in it are Frontends::RaylibDisplay's; the
      # window is cleared to black around the picture. The gem's module is `::Raylib`; this class is
      # `Frontends::Raylib`.
      class Raylib < Base
        TITLE = 'ruby-nes'
        # Signed 16-bit mono samples at the core's rate, 48 kHz (plan 24, decision 1).
        SAMPLE_RATE = Audio::SAMPLE_RATE
        KEY_PREFIX = 'KEY_'
        GAMEPAD_BUTTON_PREFIX = 'GAMEPAD_BUTTON_'
        # KEY_NULL is "no key pressed", not a key; GAMEPAD_BUTTON_UNKNOWN is raylib's "for error checking", not a
        # button.
        NOT_INPUTS = %i[KEY_NULL GAMEPAD_BUTTON_UNKNOWN].freeze

        # raylib's constants of one kind of input to their codes, named as a config file writes them: lower case,
        # without the prefix (`right_shift`, `right_face_right`).
        def self.input_codes(prefix)
          (::Raylib.constants.grep(/\A#{prefix}/) - NOT_INPUTS)
            .to_h { [it.name.delete_prefix(prefix).downcase, ::Raylib.const_get(it)] }
            .freeze
        end
        private_class_method :input_codes

        # raylib's key names to its key codes, the names a config file uses (plan 18, decision 7).
        KEY_CODES = input_codes(KEY_PREFIX)
        # raylib's gamepad button names to their codes, the names the config file's `gamepad:` section uses (plan 36).
        GAMEPAD_BUTTON_CODES = input_codes(GAMEPAD_BUTTON_PREFIX)
        # The codes back to the names, for the inputs the controls screen captures (plan 40).
        KEY_NAMES = KEY_CODES.invert.freeze
        GAMEPAD_BUTTON_NAMES = GAMEPAD_BUTTON_CODES.invert.freeze
        # The pad's way into the menus: L and R held together (plan 38, decision 3).
        MENU_BUTTONS = GAMEPAD_BUTTON_CODES.values_at('left_trigger_1', 'right_trigger_1').freeze
        # The largest scale offered when raylib does not know the monitor's size (it says 0): a window of 1024 × 960,
        # which a 1080-line monitor fits (plan 41, decision 12).
        UNKNOWN_MONITOR_SCALE = 4

        # Attaches the raylib library shipped inside the gem's platform build, once per process. raylib-bindings only
        # warns when the library cannot be loaded, so a missing file is a LoadError here, before any call.
        def self.load_library
          return if @library_loaded

          path = RaylibLibrary.path(
            gem_directory: Gem::Specification.find_by_name('raylib-bindings').full_gem_path,
            host_os: RbConfig::CONFIG['host_os'],
            host_cpu: RbConfig::CONFIG['host_cpu']
          )
          raise LoadError, "the raylib library is missing: #{path}" unless File.exist?(path)

          ::Raylib.load_lib(path)
          @library_loaded = true
        end

        # `keys` maps actions to key names and `gamepad_buttons` controller buttons to gamepad button names
        # (Frontends::Config); `gamepad_mappings`, SDL GameControllerDB lines for pads raylib does not know, are
        # handed to raylib, which skips the lines it cannot read without saying so. `jit_name` is shown in the overlay.
        # The pacing is the audio's with `audio` and an audio device, the timer's otherwise, unless one is given.
        # `screen_awake` keeps the screen awake while a game plays; by default it asks nothing. With `fullscreen` the
        # window opens filling its monitor.
        # rubocop:disable-next Metrics/ParameterLists
        def initialize(
          keys: Config::DEFAULTS,
          gamepad_buttons: Config::GAMEPAD_DEFAULTS,
          gamepad_mappings: nil,
          viewport: Viewport::DEFAULT,
          volume: Volume::FULL,
          jit_name: 'none',
          audio: true,
          pacing: nil,
          screen_awake: ScreenAwake.new(inhibitor: IdleInhibitors::NoInhibitor),
          fullscreen: false,
          hidden: false
        )
          super()
          @screen_awake = screen_awake
          self.class.load_library
          read_input(keys, gamepad_buttons)
          @left = false
          @quitting = false
          @jit_name = jit_name
          @notice = Notice.new
          open_window(viewport, hidden)
          ::Raylib.SetGamepadMappings(gamepad_mappings) if gamepad_mappings
          @picture = RaylibPicture.new
          @display = RaylibDisplay.new(viewport)
          self.fullscreen = fullscreen
          open_audio if audio
          self.volume = volume
          @pacing = pacing || @audio_pacing || FramePacing.new
          # Measured from here, so the first rate shown leaves out the time the window and the audio took to open.
          @frame_rate = FrameRate.new
        end

        def running? = !closed? && !@hotkeys.quit? && !@left

        def paused? = @hotkeys.paused?

        def reset_requested? = @hotkeys.reset_requested?

        # A menu key, or L + R on the first gamepad, pressed during the last frame (plan 38).
        def menu_requested? = @hotkeys.menu_requested? || @menu_combination.pressed?

        def button_states = @held_over.filter(@players.button_states(RaylibInput))

        def state_action = @hotkeys.state_action

        # The names of the keys pressed during the last frame (plan 40).
        attr_reader :keys_pressed

        # The names of the first gamepad's buttons tapped during the last frame (plan 40, decision 5).
        def buttons_tapped = @button_taps.taps.map { GAMEPAD_BUTTON_NAMES.fetch(it) }

        # Binds the controllers and the hotkeys to `keys` and `gamepad_buttons` (Frontends::Config's), from the next
        # frame on, keeping the hotkeys' pause and overlay; raises Config::InvalidConfig as `new` does.
        def rebind(keys:, gamepad_buttons:)
          key_bindings = KeyBindings.new(keys, codes: KEY_CODES, kind: 'key')
          gamepad_bindings = KeyBindings.new(gamepad_buttons, codes: GAMEPAD_BUTTON_CODES, kind: 'gamepad button')
          @players = Players.new(
            keyboard: Controls.new(key_bindings.controller),
            gamepad: Gamepad.new(Controls.new(gamepad_bindings.controller))
          )
          @hotkeys.rebind(key_bindings.hotkeys, gamepad_buttons: gamepad_bindings.hotkeys)
        end

        # The Frontends::Volume the window plays at (plan 41).
        attr_reader :volume

        # Plays at `volume` from now on (Frontends::Volume), with no notice: the settings screen shows it.
        def volume=(volume)
          @volume = volume
          @audio_stream&.volume = volume.gain
        end

        # The Frontends::Viewport the window shows (plan 41).
        def viewport = @display.viewport

        # Resizes the window to `viewport`, centred on its monitor, or keeps it for when it leaves fullscreen
        # (Frontends::RaylibDisplay), and draws the picture into it from the next frame on.
        def viewport=(viewport)
          @display.viewport = viewport
        end

        # Whether the window fills its monitor (plan 43).
        def fullscreen? = @display.fullscreen?

        # Fills the monitor or returns to a window (Frontends::RaylibDisplay), from the next frame on.
        def fullscreen=(fullscreen)
          @display.fullscreen = fullscreen
        end

        # The largest scale at which a window of `viewport`'s pixel aspect and crop fits the current monitor (plan 41,
        # decision 12); when raylib does not know the monitor's size (it says 0), UNKNOWN_MONITOR_SCALE, or the
        # viewport's own when larger, so the scale can still be turned up and the window never shrinks by itself.
        def largest_scale(viewport)
          width, height = monitor_size
          return [viewport.scale, UNKNOWN_MONITOR_SCALE].max unless width.positive? && height.positive?

          viewport.largest_scale(width:, height:)
        end

        # The screen pixels per NES line `viewport` is drawn at in fullscreen, as its fit places it (plan 44, decision
        # 8): in the screen the window fills when it is fullscreen, the size the picture is placed in; else in the
        # current monitor, or, when raylib does not know its size, the largest scale offered for a window.
        def fullscreen_scale(viewport)
          return viewport.scale_in(width: ::Raylib.GetScreenWidth, height: ::Raylib.GetScreenHeight) if fullscreen?

          width, height = monitor_size
          return largest_scale(viewport) unless width.positive? && height.positive?

          viewport.scale_in(width:, height:)
        end

        # Shows `message` over the picture for Notice::FRAMES_SHOWN frames.
        def notify(message)
          @notice.show(message)
        end

        def discard_audio
          @audio_pacing&.clear
        end

        # Whether the player closed the window (its close button) or quit from a menu, which ends the ROM browser too
        # (plans 37 and 38).
        def closed? = @quitting || ::Raylib.WindowShouldClose

        # Starts over for the ROM browser's next screen (plan 37, decision 7): the hotkeys and the menu's buttons, not
        # paused nor quitting nor asking, the screen not left, the buttons held kept from the next screen until let go
        # (plan 38), and the audio queued dropped.
        def next_screen
          start_over
          @left = false
          discard_audio
        end

        # Ends the screen from a menu (BACK TO THE LIST, plan 38): not running until the next screen starts.
        def leave
          @left = true
        end

        # Ends the session from a menu (QUIT, plan 38), as the window's close button does.
        def quit
          @quitting = true
        end

        # A menu closed over the game (plan 38): the hotkeys and the menu's buttons start over, and the buttons held now
        # are kept from the game until let go.
        def resume = start_over

        # Draws the frame (and the overlay), reads the keys pressed, the buttons tapped, the hotkeys and the menu's
        # buttons meanwhile (raylib polls its input events as the drawing ends), counts the frame, steps the volume a
        # hotkey asked for and toggles fullscreen when its hotkey asked, gives a frame with no audio of its own a frame
        # of silence, tells the screen awake it presented a frame and whether the window has the focus, and waits for
        # the pacing.
        def present(frame_buffer)
          draw_frame(frame_buffer)
          read_presses
          @frame_rate.tick
          @notice.tick
          step_volume
          self.fullscreen = !fullscreen? if @hotkeys.fullscreen_requested?
          @audio_pacing&.close_frame
          @screen_awake.presented(focused: ::Raylib.IsWindowFocused)
          @pacing.wait
        end

        # A frame of the game ran: the screen awake is told (plan 42).
        def frame_ran = @screen_awake.frame_ran

        # Queues the frame's samples for the audio pacing to submit; ignored without audio.
        def queue_audio(samples)
          @audio_pacing&.queue(samples)
        end

        def close
          @audio_stream&.close
          @picture.close
          ::Raylib.CloseWindow
        ensure
          @screen_awake.release
        end

        private

        # The current monitor's width and height, 0 when raylib does not know them.
        def monitor_size
          monitor = ::Raylib.GetCurrentMonitor
          [::Raylib.GetMonitorWidth(monitor), ::Raylib.GetMonitorHeight(monitor)]
        end

        def start_over
          @hotkeys.restart
          @menu_combination.restart
          @button_taps.restart
          @held_over.hold(@players.button_states(RaylibInput))
        end

        def read_input(keys, gamepad_buttons)
          @hotkeys = Hotkeys.new({})
          rebind(keys:, gamepad_buttons:)
          @menu_combination = MenuCombination.new(buttons: MENU_BUTTONS)
          @button_taps = ButtonTaps.new(buttons: GAMEPAD_BUTTON_CODES.values, menu_buttons: MENU_BUTTONS)
          @held_over = HeldOver.new
          @keys_pressed = []
        end

        # The inputs of the frame just presented; the key queue is emptied every frame, so a capture never sees keys
        # pressed before it began.
        def read_presses
          @keys_pressed = RaylibInput.keys_pressed.filter_map { KEY_NAMES[it] }
          @button_taps.poll(RaylibInput)
          @hotkeys.poll(taps: @button_taps.taps) { ::Raylib.IsKeyPressed(it) }
          @menu_combination.poll(RaylibInput)
        end

        # Esc quits through the hotkeys, so raylib's own exit key ("default is ESC") is turned off.
        def open_window(viewport, hidden)
          ::Raylib.SetTraceLogLevel(::Raylib::LOG_WARNING)
          ::Raylib.SetConfigFlags(::Raylib::FLAG_WINDOW_HIDDEN) if hidden
          ::Raylib.InitWindow(viewport.width, viewport.height, TITLE)
          ::Raylib.SetExitKey(::Raylib::KEY_NULL)
        end

        # The volume after the volume hotkey pressed during the frame, if any, said in a notice (plan 41, decision 3).
        def step_volume
          action = @hotkeys.volume_action
          return unless action

          self.volume = @volume.after(action)
          notify(@volume.to_s)
        end

        # Without a usable output device the window runs silent, paced by the timer. A raylib audio stream is two
        # sub-buffers of a frame of audio each (Base::SAMPLES_PER_FRAME), refilled only once played;
        # Frontends::AudioDeviceLatency's latency is chosen to fit in one: revisit it if the frame changes.
        def open_audio
          stream = RaylibAudioStream.new(sample_rate: SAMPLE_RATE, chunk_size: SAMPLES_PER_FRAME)
          return stream.close unless stream.ready?

          @audio_stream = stream
          @audio_pacing = AudioPacing.new(stream:, chunk_size: SAMPLES_PER_FRAME)
        end

        # The window cleared to black, the picture where the display places it, through the filter it shows, and the
        # overlay and the notice over it.
        def draw_frame(frame_buffer)
          ::Raylib.BeginDrawing
          ::Raylib.ClearBackground(::Raylib::BLACK)
          @picture.draw(frame_buffer, @display.source, @display.destination, @display.filter)
          draw_overlay if @hotkeys.frame_rate_shown?
          draw_notice
          ::Raylib.EndDrawing
        end

        def draw_overlay
          text = "#{@frame_rate} | #{@jit_name}"
          ::Raylib.DrawText(text, @display.text_left, @display.overlay_top, RaylibDisplay::FONT_SIZE, ::Raylib::GREEN)
        end

        def draw_notice
          text = @notice.text
          return unless text

          ::Raylib.DrawText(text, @display.text_left, @display.notice_top, RaylibDisplay::FONT_SIZE, ::Raylib::YELLOW)
        end
      end
    end
  end
end
