# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      module Settings
        # The settings screen's video rows (plan 43, decision 10, out of Settings::Panel; plan 44): SCALE, ASPECT,
        # OVERSCAN, FULLSCREEN, FIT and FILTER, each turned a step back or forward through its values (Settings::Dial;
        # ASPECT, OVERSCAN, FIT and FILTER through their tables, Settings::Choice). The viewport's scale goes no further
        # than the largest that fits the monitor, and a change that no longer fits drops it to what does (plan 41,
        # decision 12). In fullscreen the screen decides the scale (plan 43, decision 2): SCALE shows the one in use,
        # unavailable, and does not turn (plan 43, decision 5; plan 44, decision 8). FIT is unavailable in a window,
        # where it does not show, and FILTER at a scale its filter does not fit, where it is not drawn; both still turn,
        # the choice kept for when it shows (plan 44, decisions 2 and 6). Off the hot path: once per press.
        class Video
          ENTRIES = %i[scale aspect overscan fullscreen fit filter].freeze
          CHOICES = {
            aspect: Choice.new(
              label: 'ASPECT',
              field: :pixel_aspect,
              names: Viewport::PIXEL_ASPECTS.to_h { |name, aspect| [aspect, name.upcase] }
            ),
            overscan: Choice.new(
              label: 'OVERSCAN', field: :crop_overscan, names: { false => 'SHOWN', true => 'CROPPED' }
            ),
            fit: Choice.new(label: 'FIT', field: :fit, names: Fit::NAMES.to_h { |name, fit| [fit, name.upcase] }),
            filter: Choice.new(
              label: 'FILTER', field: :filter, names: Filter::NAMES.to_h { |name, filter| [filter, name.upcase] }
            )
          }.freeze
          LABELS = { scale: 'SCALE', fullscreen: 'FULLSCREEN', **CHOICES.transform_values(&:label) }.freeze
          # The values FULLSCREEN turns through, in order.
          SWITCHES = [false, true].freeze
          FULLSCREEN_NAMES = { false => 'OFF', true => 'ON' }.freeze
          SCALE_SUFFIX = 'X'
          # A scale in use that is not whole is shown to one decimal (plan 44, decision 8).
          SCALE_DECIMALS = 1

          # The Frontends::Viewport set on the screen.
          attr_reader :viewport

          # Whether the window is fullscreen; given the window's as it changes, as the hotkey toggles it on the screen
          # too, a change the player did not make here.
          attr_accessor :fullscreen

          # Starts from the window's `viewport` and `fullscreen`; `largest_scale` gives the largest scale that fits the
          # monitor for a viewport, and `fullscreen_scale` the scale a viewport is drawn at in fullscreen.
          def initialize(viewport:, fullscreen:, largest_scale:, fullscreen_scale:)
            @viewport = viewport
            @fullscreen = fullscreen
            @largest_scale = largest_scale
            @fullscreen_scale = fullscreen_scale
          end

          # :viewport or :fullscreen when turning `entry` (one of ENTRIES) a `step` (-1 or 1) changed it; nil when it
          # changed nothing.
          def turn(entry, step)
            return turn_fullscreen(step) if entry == :fullscreen

            viewport = entry == :scale ? turned_scale(step) : CHOICES.fetch(entry).turn(@viewport, step, @largest_scale)
            return if viewport == @viewport

            @viewport = viewport
            :viewport
          end

          # The rows, in the order of ENTRIES, as Settings::Screen draws them.
          def rows
            scale = scale_shown
            values = value_texts(scale)
            available = availability(scale)
            ENTRIES.map do |entry|
              Screen::Row.new(label: LABELS.fetch(entry), value: values.fetch(entry), available: available.fetch(entry))
            end
          end

          private

          # Each row's value: the scale shown, the fullscreen's switch, each choice's name.
          def value_texts(scale)
            {
              scale: scale_text(scale),
              fullscreen: FULLSCREEN_NAMES.fetch(@fullscreen),
              **CHOICES.transform_values { it.text(@viewport) }
            }
          end

          # Whether each row can be changed and shows now, at the `scale` shown.
          def availability(scale)
            {
              scale: !@fullscreen,
              aspect: true,
              overscan: true,
              fullscreen: true,
              fit: @fullscreen,
              filter: @viewport.filter.drawable_at?(scale)
            }
          end

          def turn_fullscreen(step)
            fullscreen = Dial.turn(SWITCHES, @fullscreen, step)
            return if fullscreen == @fullscreen

            @fullscreen = fullscreen
            :fullscreen
          end

          # Nothing in fullscreen; the largest scale that fits when the window opened at a larger one (plan 41, decision
          # 12), whichever way it is turned; else the next scale that fits.
          def turned_scale(step)
            return @viewport if @fullscreen

            largest = @largest_scale.call(@viewport)
            return @viewport.with(scale: largest) if @viewport.scale > largest

            @viewport.with(scale: Dial.turn((Viewport::MINIMUM_SCALE..largest).to_a, @viewport.scale, step))
          end

          # The screen pixels per NES line the picture is drawn at: in fullscreen the screen's, else the viewport's.
          def scale_shown = @fullscreen ? @fullscreen_scale.call(@viewport) : @viewport.scale

          # "4X", or "4.8X" for a scale that is not whole.
          def scale_text(scale)
            rounded = scale.round(SCALE_DECIMALS)
            shown = rounded == rounded.to_i ? rounded.to_i : rounded.to_f
            "#{shown}#{SCALE_SUFFIX}"
          end
        end
      end
    end
  end
end
