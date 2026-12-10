# frozen_string_literal: true

module Ruby
  module Nes
    module Mappers
      # BNROM, iNES mapper 34 with 0-8 KiB of CHR (https://www.nesdev.org/wiki/INES_Mapper_034, which tells the board
      # from NINA-001 by "the CHR-ROM size": Mappers.build). A write anywhere in $8000-$FFFF selects the 32 KiB PRG ROM
      # bank at $8000-$FFFF with its bits 1-0, wrapped by the PRG ROM size. "The original BNROM board is always subject
      # to AND-type bus conflicts" (plan 46, decision 2). CHR is 8 KiB, unbanked, RAM or ROM; no PRG RAM; mirroring
      # fixed by a solder pad (the header's bit). "The power-on value is undefined": the register starts at 0 (plan 19,
      # decision 6).
      class Bnrom < Base
        # Bits 1-0: the 32 KiB PRG ROM bank.
        BANK_MASK = 0x03

        def initialize(cartridge)
          super
          select_bank(0)
        end

        private

        def write_register(address, value) = select_bank(bus_conflict(address, value))

        def select_bank(register) = select_prg_bank(PRG_ROM_START, Bits.low_bits(register, BANK_MASK), PRG_AREA_SIZE)
      end
    end
  end
end
