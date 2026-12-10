# frozen_string_literal: true

module Ruby
  module Nes
    module Mappers
      # NINA-001, iNES mapper 34 with more than 8 KiB of CHR (https://www.nesdev.org/wiki/INES_Mapper_034, which tells
      # the board from BNROM by "the CHR-ROM size": Mappers.build). "CPU $6000-$7FFF: 8 KiB of unbanked PRG-RAM", over
      # whose last three bytes the registers sit, a write going to both: $7FFD bit 0, the 32 KiB PRG ROM bank at
      # $8000-$FFFF; $7FFE bits 3-0, the 4 KiB CHR bank at PPU $0000; $7FFF bits 3-0, the 4 KiB CHR bank at PPU $1000.
      # Each bank wraps by its memory size. No bus conflicts, and nothing at $8000-$FFFF to write; mirroring "Emulators
      # should honor the respective iNES header bit". "The power-on value is undefined": every register starts at 0
      # (plan 19, decision 6), so both pattern tables show the first 4 KiB. A register write catches the PPU up first,
      # as a write to $8000-$FFFF does (plan 46, decision 7).
      class Nina001 < Base
        PRG_BANK_REGISTER = 0x7FFD
        CHR_LOWER_BANK_REGISTER = 0x7FFE
        # Bit 0: the 32 KiB PRG ROM bank.
        PRG_BANK_MASK = 0x01
        # Bits 3-0: a 4 KiB CHR bank.
        CHR_BANK_MASK = 0x0F

        def initialize(cartridge)
          super(cartridge, prg_ram: true)
          select_prg_bank(PRG_ROM_START, 0, PRG_AREA_SIZE)
          select_chr_bank(CHR_START, 0, CHR_HALF_AREA_SIZE)
          select_chr_bank(CHR_UPPER_HALF_START, 0, CHR_HALF_AREA_SIZE)
        end

        # PRG RAM keeps every write to $6000-$7FFF, the registers' included; a write to a register also switches its
        # bank, once the PPU caught up.
        def cpu_write(address, value)
          super
          return unless address >= PRG_BANK_REGISTER && address < PRG_ROM_START

          @register_sync&.catch_up
          write_bank_register(address, value)
        end

        private

        def write_bank_register(address, value)
          case address
          when PRG_BANK_REGISTER
            select_prg_bank(PRG_ROM_START, Bits.low_bits(value, PRG_BANK_MASK), PRG_AREA_SIZE)
          when CHR_LOWER_BANK_REGISTER
            select_chr_bank(CHR_START, Bits.low_bits(value, CHR_BANK_MASK), CHR_HALF_AREA_SIZE)
          else # $7FFF, the last byte of PRG RAM
            select_chr_bank(CHR_UPPER_HALF_START, Bits.low_bits(value, CHR_BANK_MASK), CHR_HALF_AREA_SIZE)
          end
        end
      end
    end
  end
end
