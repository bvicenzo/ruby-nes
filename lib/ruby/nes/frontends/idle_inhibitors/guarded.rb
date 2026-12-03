# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      module IdleInhibitors
        # An inhibitor that keeps a failing way from stopping the game (plan 42, decision 7): it asks its strategy as
        # told, and when the strategy raises Unavailable it says why once on the error output and asks it nothing more
        # for the session. Any other error is a bug and goes through.
        class Guarded
          WARNING = 'ruby-nes: cannot keep the screen awake: '

          # `strategy` answers `inhibit`, `renew` and `uninhibit`; `error_output` is an IO.
          def initialize(strategy, error_output:)
            @strategy = strategy
            @error_output = error_output
            @given_up = false
          end

          def inhibit = ask { @strategy.inhibit }

          def renew = ask { @strategy.renew }

          def uninhibit = ask { @strategy.uninhibit }

          private

          def ask
            return if @given_up

            yield
          rescue Unavailable => error
            @given_up = true
            @error_output.puts("#{WARNING}#{error.message}")
          end
        end
      end
    end
  end
end
