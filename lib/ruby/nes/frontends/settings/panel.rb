# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      module Settings
        # The settings screen's state (plan 41, decision 4), told each frame the buttons pressed on controller 1
        # (Screens::ButtonPresses): VOLUME, then the video rows (Settings::Video: SCALE, ASPECT, OVERSCAN, FULLSCREEN,
        # plan 43, FIT and FILTER, plan 44), navigated as a menu's entries (Screens::Choices), the one in focus turned
        # with left and right. The volume steps as the hotkeys step it (Frontends::Volume). It says what changed for
        # CommandLine::Panel to apply, and whether the player changed anything, so the file is written only then
        # (decision 11). Its picture is the controls screen's (Settings::Screen), without pages. Off the hot path: once
        # per menu frame.
        class Panel
          BUTTONS = Input::Controller::BUTTONS
          ENTRIES = [:volume, *Video::ENTRIES].freeze
          VOLUME_LABEL = 'VOLUME'
          TITLE = 'SETTINGS'
          HINTS = ['LEFT RIGHT CHANGE', 'B BACK'].freeze
          # Left turns a row back, right forward.
          TURNS = { BUTTONS.fetch(:left) => -1, BUTTONS.fetch(:right) => 1 }.freeze
          MUTED = 'MUTED'

          # The Frontends::Volume set on the screen; given the window's as it changes, as a volume hotkey steps it on
          # this screen too (plan 41, decision 10), the screen shows and turns from it, a change the player did not make
          # here.
          attr_accessor :volume

          # Starts from the window's `volume`, `viewport` and `fullscreen`; `largest_scale` gives the largest scale that
          # fits the monitor for a viewport, and `fullscreen_scale` the scale a viewport is drawn at in fullscreen.
          def initialize(volume:, viewport:, fullscreen:, largest_scale:, fullscreen_scale:)
            @volume = volume
            @video = Video.new(viewport:, fullscreen:, largest_scale:, fullscreen_scale:)
            @choices = Screens::Choices.new(entries: ENTRIES)
            @screen = Screen.new
            @changed = false
          end

          # The Frontends::Viewport set on the screen.
          def viewport = @video.viewport

          # Whether the window is fullscreen, as set on the screen.
          def fullscreen = @video.fullscreen

          # Given the window's as the fullscreen hotkey toggles it on this screen too (plan 43): the screen shows and
          # turns from it, a change the player did not make here.
          def fullscreen=(fullscreen)
            @video.fullscreen = fullscreen
          end

          # Whether the player changed anything since the screen opened.
          def changed? = @changed

          # Screens::Choices::BACK, :volume (the volume turned, even at an end), :viewport or :fullscreen (a video row
          # changed it) or nil, from the mask of the buttons pressed on controller 1 in this frame.
          def tick(presses)
            return Screens::Choices::BACK if @choices.tick(presses) == Screens::Choices::BACK

            step = TURNS.find { |button, _step| presses.anybits?(button) }&.last
            turn(ENTRIES.fetch(@choices.focus), step) if step
          end

          # The screen (docs/architecture.md, Frame buffer contract).
          def picture
            volume_text = @volume.muted ? MUTED : "#{@volume.percent}%"
            rows = [Screen::Row.new(label: VOLUME_LABEL, value: volume_text, available: true), *@video.rows]
            @screen.draw(title: TITLE, tabs: nil, rows:, focus: @choices.focus, messages: [], hints: HINTS)
          end

          private

          def turn(entry, step)
            return turn_volume(step) if entry == :volume

            outcome = @video.turn(entry, step)
            @changed ||= !outcome.nil?
            outcome
          end

          # The volume a level down or up, its tone played even at an end, where nothing changes.
          def turn_volume(step)
            volume = step.negative? ? @volume.down : @volume.up
            @changed ||= volume != @volume
            @volume = volume
            :volume
          end
        end
      end
    end
  end
end
