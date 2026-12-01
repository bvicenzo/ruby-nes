# frozen_string_literal: true

module Ruby
  module Nes
    class CommandLine
      # The controls screen in the window (plan 40), opened from the pause menu (CommandLine::Pause) and the ROM list's
      # menu (CommandLine::Browser). Each frame the window gets a frame of silence, unless paused, and the screen's
      # picture (Frontends::Settings::Editor); then the menu's key or buttons, read as the frame was presented, cancel a
      # capture going on, or else leave the screen; otherwise the editor is told controller 1's presses
      # (Frontends::Screens::ButtonPresses) and the keys pressed and the gamepad buttons tapped. A capture begun, a
      # capture cancelled or a change made starts the window's input over (Frontends::Base#resume), so the button that
      # began it, or the key just bound, is no press; a change rebinds the window at once. Leaving the screen, however
      # it is left, the controls changed since the file was last written are written to it (CommandLine::ConfigFile,
      # decision 6) and the window says so, or why they could not be, which the error output says too, to be written the
      # next time the screen is left; the next opening starts from the controls the window uses either way. The window's
      # hotkeys stay live meanwhile: a key or button captured that is also a hotkey does what it does, which only the
      # frame rate overlay outlives (`resume` starts the rest over).
      # Off the hot path: once per menu frame.
      class Controls
        SAVED = 'Controls saved'
        BACK = Frontends::Screens::Choices::BACK
        # What the editor says after which the window's input starts over.
        STARTING_OVER = [Frontends::Settings::Editor::CAPTURING, Frontends::Settings::Editor::CHANGED].freeze

        # `key_config` is the window's Frontends::KeyConfig, read from the file at `config_path`, or from the default
        # file when it is nil; warnings go to `error_output`.
        def initialize(key_config:, config_path:, default_config_path:, error_output:)
          @key_config = key_config
          @written_text = key_config.text
          @config_path = config_path
          @default_config_path = default_config_path
          @error_output = error_output
        end

        # Runs the screen in `frontend` (Frontends::Base) until it is left or the window stops.
        def open(frontend)
          editor = Frontends::Settings::Editor.new(@key_config)
          run(editor, frontend)
          save(editor.key_config, frontend)
        end

        private

        def run(editor, frontend)
          button_presses = Frontends::Screens::ButtonPresses.new.tap { it.presses(frontend.button_states.first) }
          while frontend.running?
            frontend.queue_silence unless frontend.paused?
            frontend.present(editor.picture)
            outcome = frontend.menu_requested? ? escape(editor, frontend) : follow(editor, button_presses, frontend)
            return if outcome == BACK
          end
        end

        # The menu's key or buttons: a capture going on is cancelled, or else the screen is left.
        def escape(editor, frontend)
          return BACK unless editor.capturing?

          editor.cancel
          frontend.resume
          nil
        end

        # What the editor says of the frame, done in the window.
        def follow(editor, button_presses, frontend)
          presses = button_presses.presses(frontend.button_states.first)
          outcome = editor.tick(presses, keys_pressed: frontend.keys_pressed, buttons_tapped: frontend.buttons_tapped)
          rebind(editor.key_config, frontend) if outcome == Frontends::Settings::Editor::CHANGED
          frontend.resume if STARTING_OVER.include?(outcome)
          outcome
        end

        def rebind(key_config, frontend)
          frontend.rebind(keys: key_config.keys, gamepad_buttons: key_config.gamepad_buttons)
        end

        def save(key_config, frontend)
          @key_config = key_config
          text = key_config.text
          return if text == @written_text

          ConfigFile.write(text, @config_path, default_path: @default_config_path)
          @written_text = text
          frontend.notify(SAVED)
        rescue SystemCallError => error
          frontend.notify(error.message)
          @error_output.puts("ruby-nes: #{error.message}")
        end
      end
    end
  end
end
