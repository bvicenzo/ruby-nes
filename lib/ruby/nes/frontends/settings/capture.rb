# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      module Settings
        # Waiting for the new input of an action on the controls screen (plan 40, decision 4): told each frame the names
        # of the inputs of the page's device pressed in it, it gives the first, or TIMED_OUT once TIMEOUT_FRAMES frames
        # went by without one. Escape and L + R cancel it before it is told anything (CommandLine::Controls). Off the
        # hot path: once per menu frame.
        class Capture
          # Five seconds at 60.0988 frames per second, rounded (https://www.nesdev.org/wiki/Cycle_reference_chart).
          FRAMES_PER_SECOND = 60
          TIMEOUT_SECONDS = 5
          TIMEOUT_FRAMES = TIMEOUT_SECONDS * FRAMES_PER_SECOND
          # What `tick` gives once the time ran out.
          TIMED_OUT = :timed_out

          def initialize
            @frames = 0
          end

          # The name of the first input in `names`, those pressed in this frame, TIMED_OUT, or nil.
          def tick(names)
            @frames += 1
            return names.first if names.any?

            TIMED_OUT if @frames >= TIMEOUT_FRAMES
          end

          # The seconds left before the time runs out, the second begun counted.
          def seconds_left = (TIMEOUT_FRAMES - @frames).ceildiv(FRAMES_PER_SECOND)
        end
      end
    end
  end
end
