# frozen_string_literal: true

module Ruby
  module Nes
    module Mappers
      class Mmc2 < Base
        # MMC2 and MMC4's two latches as the one watcher of the CHR memory's reads: latch 0 (LOWER) for PPU $0000-$0FFF,
        # latch 1 (UPPER) for $1000-$1FFF.
        class LatchPair
          LOWER = 0
          UPPER = 1
          # Address bit 12 tells the half of the pattern tables, so the latch.
          LATCH_SELECT_BIT = 12

          def initialize(lower:, upper:)
            @latches = [lower, upper]
          end

          # Hot path: every pattern table read goes to the latch of its half.
          def watch(address)
            @latches[(address >> LATCH_SELECT_BIT) & 1].watch(address) # glossary: bit-at
          end

          # Loads the bank the latch `latch` (LOWER or UPPER) shows in `state` (ChrLatch#select_bank).
          def select_bank(latch, state, bank)
            @latches[latch].select_bank(state, bank)
          end
        end
      end
    end
  end
end
