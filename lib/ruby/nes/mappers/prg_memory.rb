# frozen_string_literal: true

module Ruby
  module Nes
    module Mappers
      # The cartridge's memory as the CPU sees it: PRG ROM through four 8 KiB windows, $8000, $A000, $C000 and $E000
      # (BankWindows), and 8 KiB of PRG RAM at $6000-$7FFF when the board has some (`ram: true`) and has not turned it
      # off. With the header's battery flag that RAM is the game's save (`battery_ram`, plan 34, decision 8).
      #
      # The board (Base) builds it, selects its banks and turns its RAM on and off; the CPU bus asks the board for it
      # once and reads from it directly. It is one class for every board on purpose, and must not be subclassed: ZJIT
      # compiles the bus's read for the class it met first and leaves its compiled code at every read of another one, so
      # a call to the board itself made a game slow after another board's (plan 53).
      class PrgMemory
        include RomlessDump

        RAM_START = 0x6000
        ROM_START = 0x8000
        # $6000-$7FFF folds onto the 8 KiB of PRG RAM.
        RAM_MIRROR_MASK = 0x1FFF
        RAM_SIZE = 8_192
        WINDOW_SIZE = 8_192
        WINDOW_COUNT = 4
        # Address bits 14-13 tell the window: $8000-$9FFF is 0 … $E000-$FFFF is 3.
        WINDOW_SELECT_MASK = 0x6000
        WINDOW_SELECT_SHIFT = 13
        # The address bits within an 8 KiB window.
        WINDOW_OFFSET_MASK = 0x1FFF

        # Every window shows the first 8 KiB of PRG ROM until the board selects its banks.
        def initialize(rom, ram:, battery:)
          @rom = rom
          @windows = BankWindows
            .new(memory_size: rom.size, window_size: WINDOW_SIZE, window_count: WINDOW_COUNT, first_address: ROM_START)
          @window_offsets = @windows.offsets
          @ram_enabled = ram
          @ram = ram ? Array.new(RAM_SIZE, 0) : []
          @battery = ram && battery
        end

        # Returns what is left on the CPU data bus: a PRG ROM byte through its window, a PRG RAM byte, or `data_bus`
        # untouched where the board does not drive the bus. The CPU bus only hands addresses from $4020.
        def cpu_read(address, data_bus)
          if address >= ROM_START
            window = (address & WINDOW_SELECT_MASK) >> WINDOW_SELECT_SHIFT # glossary: bit-field
            @rom[@window_offsets[window] + (address & WINDOW_OFFSET_MASK)] # glossary: low-bits
          elsif address >= RAM_START && @ram_enabled
            @ram[address & RAM_MIRROR_MASK] # glossary: mirror-down
          else
            data_bus
          end
        end

        # Keeps a byte written below $8000 when it falls in PRG RAM and the RAM is on.
        def write_ram(address, value)
          @ram[address & RAM_MIRROR_MASK] = value if address >= RAM_START && @ram_enabled # glossary: mirror-down
        end

        # Shows the bank `bank`, counted in banks of `size` bytes (a whole number of windows), from `address` on,
        # wrapped around PRG ROM (BankWindows). Off the hot path.
        def select_bank(address, bank, size)
          @windows.select(address, bank, size)
        end

        # The number of the last bank of `size` bytes.
        def last_bank(size) = @windows.last_bank(size)

        # Turns PRG RAM on or off, its bytes kept; only for a memory built with `ram: true`. Off the hot path.
        def enable_ram(enabled)
          @ram_enabled = enabled
        end

        # A copy of the battery-backed PRG RAM, $6000 first; nil when there is none. Off the hot path.
        def battery_ram = (@ram.dup if @battery)

        # Copies the 8 KiB of a save into the battery-backed PRG RAM, keeping the array the CPU reads; only for a memory
        # whose `battery_ram` is not nil. Raises ArgumentError for another size, leaving the RAM as it was. Off the hot
        # path.
        def battery_ram=(bytes)
          raise ArgumentError, "#{bytes.size} bytes, but a battery save has #{RAM_SIZE}" unless bytes.size == RAM_SIZE

          @ram.replace(bytes)
        end

        # Hands a memory loaded from a save state the PRG ROM it was built with.
        def reattach_rom(rom)
          @rom = rom
        end

        private

        def rom_variable?(name) = name == :@rom
      end
    end
  end
end
