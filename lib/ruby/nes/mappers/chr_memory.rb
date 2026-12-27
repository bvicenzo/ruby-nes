# frozen_string_literal: true

module Ruby
  module Nes
    module Mappers
      # The cartridge's memory as the PPU sees it: CHR ROM, or 8 KiB of CHR RAM when the cartridge has none (iNES page:
      # CHR ROM size 0 "means the board uses CHR RAM"), through eight 1 KiB windows from $0000 (BankWindows, `windows`).
      #
      # The board (Base) builds it and selects its banks; the PPU bus asks the board for it once and reads from it
      # directly. It is one class for every board, as PrgMemory is and for the same reason (plan 53), so a board that
      # reacts to the reads gives a `watcher` instead of overriding them: MMC3's A12 watcher, MMC2 and MMC4's latches.
      class ChrMemory
        include RomlessDump

        START = 0x0000
        RAM_SIZE = 8_192
        WINDOW_SIZE = 1_024
        WINDOW_COUNT = 8
        # Address bits 12-10 tell the window: $0000-$03FF is 0 … $1C00-$1FFF is 7.
        WINDOW_SELECT_MASK = 0x1C00
        WINDOW_SELECT_SHIFT = 10
        # The address bits within a 1 KiB window.
        WINDOW_OFFSET_MASK = 0x03FF

        # The BankWindows, for MMC2 and MMC4's latches, which select a bank as the PPU reads.
        attr_reader :windows
        # Told `watch(address)` after every read; nil for a board that does not react to them.
        attr_writer :watcher

        # Every window shows the first 1 KiB until the board selects its banks. An empty `rom` is a cartridge without
        # CHR ROM.
        def initialize(rom)
          @writable = rom.empty?
          @bytes = @writable ? Array.new(RAM_SIZE, 0) : rom
          @windows = BankWindows
            .new(memory_size: @bytes.size, window_size: WINDOW_SIZE, window_count: WINDOW_COUNT, first_address: START)
          @window_offsets = @windows.offsets
          @watcher = nil
        end

        # The PPU bus only hands pattern table addresses, $0000-$1FFF. The byte is fetched before the watcher is told:
        # MMC2's latch "is updated *after* either pattern table byte is fetched" (https://www.nesdev.org/wiki/MMC2), and
        # MMC3's A12 does not change what is read.
        def ppu_read(address)
          window = (address & WINDOW_SELECT_MASK) >> WINDOW_SELECT_SHIFT # glossary: bit-field
          value = @bytes[@window_offsets[window] + (address & WINDOW_OFFSET_MASK)] # glossary: low-bits
          @watcher&.watch(address)
          value
        end

        # CHR ROM ignores writes; CHR RAM keeps them. The watcher is not told: a board that watches writes does so in
        # its own `ppu_write` (MMC3).
        def ppu_write(address, value)
          return unless @writable

          window = (address & WINDOW_SELECT_MASK) >> WINDOW_SELECT_SHIFT # glossary: bit-field
          @bytes[@window_offsets[window] + (address & WINDOW_OFFSET_MASK)] = value # glossary: low-bits
        end

        # Shows the bank `bank`, counted in banks of `size` bytes (a whole number of windows), from `address` on,
        # wrapped around the memory (BankWindows). Off the hot path.
        def select_bank(address, bank, size)
          @windows.select(address, bank, size)
        end

        # Hands a memory loaded from a save state the CHR ROM it was built with; CHR RAM came with the state.
        def reattach_rom(rom)
          @bytes = rom unless @writable
        end

        private

        def rom_variable?(name) = name == :@bytes && !@writable
      end
    end
  end
end
