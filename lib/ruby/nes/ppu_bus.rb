# frozen_string_literal: true

module Ruby
  module Nes
    # The PPU's 14-bit view of its address space (https://www.nesdev.org/wiki/PPU_memory_map): the pattern tables on the
    # cartridge at $0000-$1FFF, read through the mapper's `chr_memory` (Mappers::ChrMemory), asked for once because
    # boards are of many classes, which ZJIT cannot call directly (plan 53), and written through its `ppu_write`; the
    # nametables at $2000-$2FFF and their $3000-$3EFF mirror, in VRAM arranged by the mapper's mirroring; and the PPU's
    # palette RAM at $3F00-$3FFF.
    # The PPU hands only 14-bit addresses ($0000-$3FFF).
    class PpuBus
      NAMETABLES_START = 0x2000
      PALETTE_START = 0x3F00
      # The bus is 14 bits wide: a 15-bit v loses its top bit.
      ADDRESS_MASK = 0x3FFF

      # The palette RAM at $3F00-$3FFF, which the picture reads without the bus (plan 25, decision 7).
      attr_reader :palette_ram

      def initialize(mapper:)
        @mapper = mapper
        @chr_memory = mapper.chr_memory
        @nametables = Nametables.new(mapper:)
        @palette_ram = PaletteRam.new
      end

      def read(address)
        if address < NAMETABLES_START
          @chr_memory.ppu_read(address)
        elsif address < PALETTE_START
          @nametables.read(address)
        else
          @palette_ram.read(address)
        end
      end

      # The earliest CPU cycle the board could assert an IRQ clocked by the PPU's fetches, the PPU standing on `cycle`
      # (plan 28, decision 3).
      def earliest_irq_cycle(cycle) = @mapper.earliest_irq_cycle(cycle)

      # The PPU leaves `address` on its bus without reading or writing (v outside rendering, plan 21 decision 1): the
      # mapper sees it, as a board watching A12 must (https://www.nesdev.org/wiki/MMC3).
      def place_address(address)
        @mapper.ppu_address(address)
      end

      def write(address, value)
        if address < NAMETABLES_START
          @mapper.ppu_write(address, value)
        elsif address < PALETTE_START
          @nametables.write(address, value)
        else
          @palette_ram.write(address, value)
        end
      end
    end
  end
end

require_relative 'ppu_bus/palette_ram'
require_relative 'ppu_bus/nametables'
