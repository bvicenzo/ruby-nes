# frozen_string_literal: true

module Ruby
  module Nes
    module Mappers
      # Color Dreams, iNES mapper 11 (https://www.nesdev.org/wiki/Color_Dreams): "up to four 32 KB banks of PRG ROM" at
      # $8000-$FFFF and "up to sixteen 8 KB banks of CHR ROM" at $0000-$1FFF. A write anywhere in $8000-$FFFF, laid out
      # `CCCC LLPP`, selects both: PP "Select 32 KiB PRG ROM bank for CPU $8000-$FFFF", CCCC "Select 8 KiB CHR bank for
      # PPU $0000-$1FFF", each wrapped by its memory size; LL is "Used for lockout defeat", which "is not necessary for
      # emulator implementation". No bus conflicts: an iNES 1.0 header is submapper 0, "Bus conflict behavior unknown:
      # default to "no bus conflicts" for safety" (plan 46, decision 2). No PRG RAM; mirroring "Fixed H or V, controlled
      # by solder pads" (the header's bit). The register starts at 0 (plan 19, decision 6).
      class ColorDreams < Base
        # Bits 1-0: the 32 KiB PRG ROM bank.
        PRG_BANK_MASK = 0x03

        def initialize(cartridge)
          super
          write_register(PRG_ROM_START, 0)
        end

        private

        def write_register(_address, value)
          select_prg_bank(PRG_ROM_START, Bits.low_bits(value, PRG_BANK_MASK), PRG_AREA_SIZE)
          # Bits 7-4: the 8 KiB CHR bank.
          select_chr_bank(CHR_START, Bits.high_nibble(value), CHR_AREA_SIZE)
        end
      end
    end
  end
end
