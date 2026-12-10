# frozen_string_literal: true

module Ruby
  module Nes
    module Mappers
      # Camerica/Codemasters, iNES mapper 71 (https://www.nesdev.org/wiki/INES_Mapper_071), "largely a clone of UNROM":
      # "CPU $8000-$BFFF: Switchable" 16 KiB PRG ROM bank, `xxxx PPPP`, and $C000-$FFFF "Fixed to last bank"; "CHR
      # capacity: 8 KiB RAM"; "Subject to bus conflicts: No"; no PRG RAM. Fire Hawk's board has a mirroring register,
      # `xxxM xxxx`, M to "Select 1 KiB CIRAM bank for PPU $2000-$2FFF", which it "only writes [...] at the address
      # $9000". An iNES 1.0 header does not tell that board from the others, so FCEUX's rule serves them all (plan 46,
      # decision 3): the header's mirroring until a write to $9000-$9FFF, whose bit 4 then selects the lower (0) or
      # upper (1) single screen, as FCEUX and Nestopia drive CIRAM A10 (Mesen2 has it the other way; plan 46, decision
      # 6). A write anywhere else in $8000-$FFFF selects the bank, wrapped by the PRG ROM size, as FCEUX and Nestopia
      # decode the register (the page lists $C000-$FFFF). The CIC stun latch "is mostly unimportant for emulation
      # purposes". The bank starts at 0 (plan 19, decision 6).
      class Camerica < Base
        # FCEUX "applies single screen mirroring only once $9000-9FFF is written"
        # (https://www.nesdev.org/wiki/INES_Mapper_071; plan 46, decision 3).
        MIRRORING_REGISTERS = (0x9000..0x9FFF)
        # Bits 3-0: the 16 KiB PRG ROM bank.
        BANK_MASK = 0x0F
        # Bit 4: the single screen.
        SCREEN_FLAG = 0x10

        private

        def write_register(address, value)
          if MIRRORING_REGISTERS.cover?(address)
            self.mirroring = value.anybits?(SCREEN_FLAG) ? :single_screen_upper : :single_screen_lower
          else
            select_prg_bank(PRG_ROM_START, Bits.low_bits(value, BANK_MASK), PRG_HALF_AREA_SIZE)
          end
        end
      end
    end
  end
end
