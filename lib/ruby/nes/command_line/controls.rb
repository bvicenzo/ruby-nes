# frozen_string_literal: true

module Ruby
  module Nes
    class CommandLine
      # The controls screen in the window (plan 40), opened from the pause menu (CommandLine::Pause) and the ROM list's
      # menu (CommandLine::Browser). Each frame the window gets the screen's picture (Frontends::Settings::Editor),
      # filling the frame with silence itself (plan 41, decision 9); then the menu's key or buttons, read as the frame
      # was presented, cancel a capture going on, or else leave the screen; otherwise the editor is told controller 1's
      # presses (Frontends::Screens::ButtonPresses) and the keys pressed and the gamepad buttons tapped. A capture
      # begun, a capture cancelled or a change made starts the window's input over (Frontends::Base#resume), so the
      # button that began it, or the key just bound, is no press; a change rebinds the window at once. Leaving the
      # screen, however it is left, the controls go to the window's CommandLine::SettingsFile, which writes them when
      # they changed (decision 6) and says so, or why they could not be (plan 41); the next opening starts from them.
      # The window's hotkeys stay live meanwhile: a key or button captured that is also a hotkey does what it does,
      # which only the frame rate overlay outlives (`resume` starts the rest over). Off the hot path: once per menu
      # frame.
      class Controls
        SAVED = 'Controls saved'
        BACK = Frontends::Screens::Choices::BACK
        # What the editor says after which the window's input starts over.
        STARTING_OVER = [Frontends::Settings::Editor::CAPTURING, Frontends::Settings::Editor::CHANGED].freeze

        # `settings_file` is the window's CommandLine::SettingsFile (plan 41).
        def initialize(settings_file:)
          @settings_file = settings_file
        end

        # Runs the screen in `frontend` (Frontends::Base) until it is left or the window stops.
        def open(frontend)
          editor = Frontends::Settings::Editor.new(@settings_file.config)
          run(editor, frontend)
          @settings_file.save(editor.config, frontend, SAVED)
        end

        private

        def run(editor, frontend)
          button_presses = Frontends::Screens::ButtonPresses.new.tap { it.presses(frontend.button_states.first) }
          while frontend.running?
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
          rebind(editor.config, frontend) if outcome == Frontends::Settings::Editor::CHANGED
          frontend.resume if STARTING_OVER.include?(outcome)
          outcome
        end

        def rebind(config, frontend)
          frontend.rebind(keys: config.keys, gamepad_buttons: config.gamepad_buttons)
        end
      end
    end
  end
end
