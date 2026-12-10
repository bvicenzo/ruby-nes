# frozen_string_literal: true

module Ruby
  module Nes
    module Mappers
      # GxROM, iNES mapper 66 (https://www.nesdev.org/wiki/GxROM): "CPU $8000-$FFFF: 32 KB switchable PRG ROM bank";
      # "PPU $0000-$1FFF: 8 KB switchable CHR ROM bank". A write anywhere in $8000-$FFFF, laid out `xxPP xxCC`, selects
      # both: PP "Select 32 KB PRG ROM bank for CPU $8000-$FFFF", CC "Select 8 KB CHR ROM bank for PPU $0000-$1FFF",
      # each wrapped by its memory size; the other bits do nothing. Bus conflicts "Yes": the board latches the written
      # value ANDed with the PRG ROM byte at the address (plan 46, decision 2). No PRG RAM; mirroring "Fixed H or V,
      # controlled by solder pads" (the header's bit). The register starts at 0 (plan 19, decision 6).
      class Gxrom < Base
        # Bits 5-4: the 32 KiB PRG ROM bank.
        PRG_BANK_MASK = 0x30
        PRG_BANK_SHIFT = 4
        # Bits 1-0: the 8 KiB CHR ROM bank.
        CHR_BANK_MASK = 0x03

        def initialize(cartridge)
          super
          select_banks(0)
        end

        private

        def write_register(address, value) = select_banks(bus_conflict(address, value))

        def select_banks(register)
          prg_bank = Bits.bit_field(register, mask: PRG_BANK_MASK, shift: PRG_BANK_SHIFT)
          select_prg_bank(PRG_ROM_START, prg_bank, PRG_AREA_SIZE)
          select_chr_bank(CHR_START, Bits.low_bits(register, CHR_BANK_MASK), CHR_AREA_SIZE)
        end
      end
    end
  end
end
