# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      module Settings
        # The settings screen's state (plan 41, decision 4), told each frame the buttons pressed on controller 1
        # (Screens::ButtonPresses): VOLUME, SCALE, ASPECT and OVERSCAN, navigated as a menu's entries
        # (Screens::Choices), the one in focus turned with left and right. The volume steps as the hotkeys step it
        # (Frontends::Volume); the viewport's scale goes no further than the largest that fits the monitor, and a change
        # of aspect or overscan that no longer fits drops it to what does (decision 12). It says what changed for
        # CommandLine::Panel to apply, and whether the player changed anything, so the file is written only then
        # (decision 11). Its picture is the controls screen's (Settings::Screen), without pages. Off the hot path: once
        # per menu frame.
        class Panel
          BUTTONS = Input::Controller::BUTTONS
          ENTRIES = %i[volume scale aspect overscan].freeze
          LABELS = { volume: 'VOLUME', scale: 'SCALE', aspect: 'ASPECT', overscan: 'OVERSCAN' }.freeze
          TITLE = 'SETTINGS'
          HINTS = ['LEFT RIGHT CHANGE', 'B BACK'].freeze
          # Left turns a row back, right forward.
          TURNS = { BUTTONS.fetch(:left) => -1, BUTTONS.fetch(:right) => 1 }.freeze
          # The values ASPECT and OVERSCAN turn through, in order.
          ASPECTS = Viewport::PIXEL_ASPECTS.values.freeze
          CROPS = [false, true].freeze
          OVERSCAN_NAMES = { false => 'SHOWN', true => 'CROPPED' }.freeze
          MUTED = 'MUTED'
          SCALE_SUFFIX = 'X'

          # The Frontends::Volume set on the screen; given the window's as it changes, as a volume hotkey steps it on
          # this screen too (plan 41, decision 10), the screen shows and turns from it, a change the player did not make
          # here.
          attr_accessor :volume

          # The Frontends::Viewport set on the screen.
          attr_reader :viewport

          # Starts from the window's `volume` and `viewport`; `largest_scale` gives the largest scale that fits the
          # monitor for a viewport.
          def initialize(volume:, viewport:, largest_scale:)
            @volume = volume
            @viewport = viewport
            @largest_scale = largest_scale
            @choices = Screens::Choices.new(entries: ENTRIES)
            @screen = Screen.new
            @changed = false
          end

          # Whether the player changed anything since the screen opened.
          def changed? = @changed

          # Screens::Choices::BACK, :volume (the volume turned, even at an end), :viewport (the viewport changed) or
          # nil, from the mask of the buttons pressed on controller 1 in this frame.
          def tick(presses)
            return Screens::Choices::BACK if @choices.tick(presses) == Screens::Choices::BACK

            step = TURNS.find { |button, _step| presses.anybits?(button) }&.last
            turn(ENTRIES.fetch(@choices.focus), step) if step
          end

          # The screen (docs/architecture.md, Frame buffer contract).
          def picture
            texts = value_texts
            rows = ENTRIES.map { Screen::Row.new(label: LABELS.fetch(it), value: texts.fetch(it), available: true) }
            @screen.draw(title: TITLE, tabs: nil, rows:, focus: @choices.focus, messages: [], hints: HINTS)
          end

          private

          def turn(entry, step)
            return turn_volume(step) if entry == :volume

            viewport = turned_viewport(entry, step)
            return if viewport == @viewport

            @viewport = viewport
            @changed = true
            :viewport
          end

          # The volume a level down or up, its tone played even at an end, where nothing changes.
          def turn_volume(step)
            volume = step.negative? ? @volume.down : @volume.up
            @changed ||= volume != @volume
            @volume = volume
            :volume
          end

          # SCALE, ASPECT, or else OVERSCAN, turned a `step`.
          def turned_viewport(entry, step)
            case entry
            when :scale then turned_scale(step)
            when :aspect then turned_row(ASPECTS, @viewport.pixel_aspect, step) { @viewport.with(pixel_aspect: it) }
            else turned_row(CROPS, @viewport.crop_overscan, step) { @viewport.with(crop_overscan: it) }
            end
          end

          # The largest scale that fits when the window opened at a larger one (decision 12), whichever way it is
          # turned; else the next scale that fits.
          def turned_scale(step)
            largest = @largest_scale.call(@viewport)
            return @viewport.with(scale: largest) if @viewport.scale > largest

            @viewport.with(scale: Dial.turn((Viewport::MINIMUM_SCALE..largest).to_a, @viewport.scale, step))
          end

          # The viewport the block gives for the row's value turned from `current` through `values`, at a scale that
          # fits; the viewport as it was when the row is at its end.
          def turned_row(values, current, step)
            value = Dial.turn(values, current, step)
            return @viewport if value == current

            viewport = yield(value)
            viewport.fitted(@largest_scale.call(viewport))
          end

          def value_texts
            {
              volume: @volume.muted ? MUTED : "#{@volume.percent}%",
              scale: "#{@viewport.scale}#{SCALE_SUFFIX}",
              aspect: Viewport::PIXEL_ASPECTS.key(@viewport.pixel_aspect).upcase,
              overscan: OVERSCAN_NAMES.fetch(@viewport.crop_overscan)
            }
          end
        end
      end
    end
  end
end
