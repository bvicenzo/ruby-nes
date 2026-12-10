# frozen_string_literal: true

module Ruby
  module Nes
    module Mappers
      # MMC4, iNES mapper 10 (https://www.nesdev.org/wiki/MMC4), FxROM, the Fire Emblem and Famicom Wars boards: MMC2
      # (Mmc2) with other PRG banks, PRG RAM and a range for latch 0 (plan 47, decision 5). "CPU $6000-$7FFF: 8 KB fixed
      # PRG RAM bank", a save when the header has the battery flag (plan 34); "CPU $8000-$BFFF: 16 KB switchable PRG ROM
      # bank", which $A000 `xxxx PPPP` selects; "CPU $C000-$FFFF: 16 KB PRG ROM bank, fixed to the last bank". Latch 0
      # responds to $0FD8-$0FDF and $0FE8-$0FEF, as latch 1 to its range. "For the rest of the registers, see MMC2".
      class Mmc4 < Mmc2
        private

        def prg_ram? = true

        def lower_trigger_rows = ChrLatch::EVERY_ROW

        def select_fixed_prg_banks
          select_prg_bank(PRG_UPPER_HALF_START, last_prg_bank(PRG_HALF_AREA_SIZE), PRG_HALF_AREA_SIZE)
        end

        def select_switchable_prg_bank(bank)
          select_prg_bank(PRG_ROM_START, bank, PRG_HALF_AREA_SIZE)
        end
      end
    end
  end
end
