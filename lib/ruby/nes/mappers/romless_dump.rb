# frozen_string_literal: true

module Ruby
  module Nes
    module Mappers
      # How an object that holds a cartridge's ROM goes into a save state (plan 35, decision 1): every instance
      # variable, a subclass's too, with nil in place of the ones the includer's private `rom_variable?(name)` names,
      # which the game already has. The nil keeps each variable where a new object has it, so a restored one has a new
      # one's shape. Marshal.load leaves it without its ROM until the includer's `reattach_rom` hands it back. Off the
      # hot path.
      module RomlessDump
        def marshal_dump
          instance_variables.to_h { [it, rom_variable?(it) ? nil : instance_variable_get(it)] }
        end

        def marshal_load(variables)
          variables.each { |name, value| instance_variable_set(name, value) }
        end
      end
    end
  end
end
