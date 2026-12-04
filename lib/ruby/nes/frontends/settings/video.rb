# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      module Settings
        # The settings screen's video rows (plan 43, decision 10, out of Settings::Panel): SCALE, ASPECT, OVERSCAN and
        # FULLSCREEN, each turned a step back or forward through its values (Settings::Dial). The viewport's scale goes
        # no further than the largest that fits the monitor, and a change of aspect or overscan that no longer fits
        # drops it to what does (plan 41, decision 12). In fullscreen the screen decides the scale (decision 2): SCALE
        # shows the one in use, unavailable, and does not turn (decision 5). Off the hot path: once per press.
        class Video
          ENTRIES = %i[scale aspect overscan fullscreen].freeze
          LABELS = { scale: 'SCALE', aspect: 'ASPECT', overscan: 'OVERSCAN', fullscreen: 'FULLSCREEN' }.freeze
          # The values ASPECT, OVERSCAN and FULLSCREEN turn through, in order.
          ASPECTS = Viewport::PIXEL_ASPECTS.values.freeze
          SWITCHES = [false, true].freeze
          OVERSCAN_NAMES = { false => 'SHOWN', true => 'CROPPED' }.freeze
          FULLSCREEN_NAMES = { false => 'OFF', true => 'ON' }.freeze
          SCALE_SUFFIX = 'X'

          # The Frontends::Viewport set on the screen.
          attr_reader :viewport

          # Whether the window is fullscreen; given the window's as it changes, as the hotkey toggles it on the screen
          # too, a change the player did not make here.
          attr_accessor :fullscreen

          # Starts from the window's `viewport` and `fullscreen`; `largest_scale` gives the largest scale that fits the
          # monitor for a viewport.
          def initialize(viewport:, fullscreen:, largest_scale:)
            @viewport = viewport
            @fullscreen = fullscreen
            @largest_scale = largest_scale
          end

          # :viewport or :fullscreen when turning `entry` (one of ENTRIES) a `step` (-1 or 1) changed it; nil when it
          # changed nothing.
          def turn(entry, step)
            return turn_fullscreen(step) if entry == :fullscreen

            viewport = turned_viewport(entry, step)
            return if viewport == @viewport

            @viewport = viewport
            :viewport
          end

          # The rows, as Settings::Screen draws them.
          def rows
            values = value_texts
            ENTRIES.map do |entry|
              Screen::Row.new(label: LABELS.fetch(entry), value: values.fetch(entry), available: available?(entry))
            end
          end

          private

          def available?(entry) = !(entry == :scale && @fullscreen)

          def turn_fullscreen(step)
            fullscreen = Dial.turn(SWITCHES, @fullscreen, step)
            return if fullscreen == @fullscreen

            @fullscreen = fullscreen
            :fullscreen
          end

          # SCALE, ASPECT, or else OVERSCAN, turned a `step`.
          def turned_viewport(entry, step)
            case entry
            when :scale then turned_scale(step)
            when :aspect then turned_row(ASPECTS, @viewport.pixel_aspect, step) { @viewport.with(pixel_aspect: it) }
            else turned_row(SWITCHES, @viewport.crop_overscan, step) { @viewport.with(crop_overscan: it) }
            end
          end

          # Nothing in fullscreen; the largest scale that fits when the window opened at a larger one (plan 41, decision
          # 12), whichever way it is turned; else the next scale that fits.
          def turned_scale(step)
            return @viewport if @fullscreen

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

          # In fullscreen the scale in use: the largest that fits the monitor, as the window places the picture.
          def value_texts
            scale = @fullscreen ? @largest_scale.call(@viewport) : @viewport.scale
            {
              scale: "#{scale}#{SCALE_SUFFIX}",
              aspect: Viewport::PIXEL_ASPECTS.key(@viewport.pixel_aspect).upcase,
              overscan: OVERSCAN_NAMES.fetch(@viewport.crop_overscan),
              fullscreen: FULLSCREEN_NAMES.fetch(@fullscreen)
            }
          end
        end
      end
    end
  end
end
