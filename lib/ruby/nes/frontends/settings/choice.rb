# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      module Settings
        # A video row of the settings screen that turns one of the Frontends::Viewport's fields through a table of
        # values (plan 44, decision 12): ASPECT, OVERSCAN, FIT and FILTER. `names` gives each value, in the order the
        # row turns through them, the name the row shows; `field` is the viewport's field it sets. A value whose window
        # no longer fits the monitor drops the scale to the largest that does (plan 41, decision 12); one that keeps the
        # window's size (a fit, a filter) keeps the scale, so the window neither shrinks nor moves (plan 44, decision
        # 11). Off the hot path: once per press.
        Choice = Data.define(:label, :field, :names)

        class Choice
          # The viewport with its field turned a `step` (-1 or 1) through the values, at a scale that fits when the
          # window's size changed (`largest_scale` gives the largest for a viewport); the viewport as it was when the
          # row is at its end.
          def turn(viewport, step, largest_scale)
            current = viewport.public_send(field)
            value = Dial.turn(names.keys, current, step)
            return viewport if value == current

            turned = viewport.with(field => value)
            return turned if [turned.width, turned.height] == [viewport.width, viewport.height]

            turned.fitted(largest_scale.call(turned))
          end

          # The name of the viewport's value.
          def text(viewport) = names.fetch(viewport.public_send(field))
        end
      end
    end
  end
end
