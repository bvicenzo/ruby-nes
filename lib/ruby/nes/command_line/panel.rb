# frozen_string_literal: true

module Ruby
  module Nes
    class CommandLine
      # The settings screen in the window (plan 41), opened from the pause menu (CommandLine::Pause) and the ROM list's
      # menu (CommandLine::Browser): Frontends::Settings::Panel from the window's volume, viewport and fullscreen. Each
      # frame, while a change of VOLUME's tone sounds (Frontends::Tone, decision 5), its samples go to the window, which
      # fills any other frame with silence (decision 9); then the screen's picture is presented, the panel is given the
      # volume the window plays at and whether it is fullscreen, which hotkeys may have changed as the frame was
      # presented (decision 10; plan 43), and the menu's key or buttons, read as it was, leave the screen; otherwise the
      # panel is told controller 1's presses (Frontends::Screens::ButtonPresses), and the window plays at the volume it
      # turned to, starting the tone, or takes the viewport or the fullscreen it changed to, at once. Leaving the
      # screen, however it is left, when the player changed anything the settings file saves the volume, the viewport
      # and the fullscreen shown (decision 11). Off the hot path: once per menu frame.
      class Panel
        SAVED = 'Settings saved'

        # `settings_file` is the window's CommandLine::SettingsFile.
        def initialize(settings_file:)
          @settings_file = settings_file
        end

        # Runs the screen in `frontend` (Frontends::Base) until it is left or the window stops.
        def open(frontend)
          panel = Frontends::Settings::Panel.new(
            volume: frontend.volume,
            viewport: frontend.viewport,
            fullscreen: frontend.fullscreen?,
            largest_scale: frontend.method(:largest_scale),
            fullscreen_scale: frontend.method(:fullscreen_scale)
          )
          run(panel, Frontends::Tone.new, frontend)
          save(panel, frontend) if panel.changed?
        end

        private

        def run(panel, tone, frontend)
          button_presses = Frontends::Screens::ButtonPresses.new.tap { it.presses(frontend.button_states.first) }
          while frontend.running?
            samples = tone.samples
            frontend.queue_audio(samples) if samples
            frontend.present(panel.picture)
            panel.volume = frontend.volume
            panel.fullscreen = frontend.fullscreen?
            return if frontend.menu_requested?

            outcome = panel.tick(button_presses.presses(frontend.button_states.first))
            return if outcome == Frontends::Screens::Choices::BACK

            follow(outcome, panel, tone, frontend)
          end
        end

        # Does in the window what the panel turned in the frame, if anything.
        def follow(outcome, panel, tone, frontend)
          case outcome
          when :volume then turn_volume(panel, tone, frontend)
          when :viewport then frontend.viewport = panel.viewport
          when :fullscreen then frontend.fullscreen = panel.fullscreen
          end
        end

        def turn_volume(panel, tone, frontend)
          frontend.volume = panel.volume
          tone.start
        end

        def save(panel, frontend)
          settings = { volume: panel.volume, viewport: panel.viewport, fullscreen: panel.fullscreen }
          config = @settings_file.config.with(**settings)
          @settings_file.save(config, frontend, SAVED)
        end
      end
    end
  end
end
