# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      module IdleInhibitors
        # Asks nothing: the config's switch is off, or the desktop offers no way (plan 42, decisions 1 and 4).
        module NoInhibitor
          def self.inhibit = nil

          def self.renew = nil

          def self.uninhibit = nil
        end
      end
    end
  end
end
