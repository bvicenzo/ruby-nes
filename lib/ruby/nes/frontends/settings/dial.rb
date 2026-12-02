# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      module Settings
        # A row of the settings screen turned with left and right (plan 41): its values in order, stepped through one at
        # a time, stopping at the ends. Off the hot path: once per press.
        module Dial
          # The value `by` places (-1 or 1) from `current`, one of `values`, the first or the last past either end.
          def self.turn(values, current, by)
            values.fetch((values.index(current) + by).clamp(0, values.size - 1))
          end
        end
      end
    end
  end
end
