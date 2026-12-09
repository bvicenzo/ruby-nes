# frozen_string_literal: true

module Ruby
  module Nes
    class Ppu
      # The PPU's I/O latch, its data bus to the CPU (https://www.nesdev.org/wiki/PPU_registers), which "behaves as an
      # 8-bit dynamic latch": "At least one bit in this value decays after 3ms to 30ms, faster when the PPU is warm".
      # Each bit decays on its own, 30 ms after the access that last loaded it (plan 45, decision 2), counted on the
      # dot clock the Ppu shares; an access loads only the bits it drives (ppu_open_bus's readme). Starts at 0.
      #
      # Hot path: one `load` and one `value` per PPU register access, and games poll PPUSTATUS in loops. No allocation;
      # the oldest load is kept, so a read checks one age until a bit is due to decay. A bit that decays reads 0 as if
      # loaded with 0 then, which keeps the oldest load recent.
      class IoLatch
        # The NTSC PPU's dot rate, 21.477272 MHz ÷ 4 (https://www.nesdev.org/wiki/Cycle_reference_chart).
        DOTS_PER_SECOND = 5_369_318
        DECAY_MILLISECONDS = 30
        MILLISECONDS_PER_SECOND = 1_000
        DECAY_DOTS = DOTS_PER_SECOND * DECAY_MILLISECONDS / MILLISECONDS_PER_SECOND
        WIDTH = Bits::BYTE_WIDTH
        ALL_BITS = Bits::BYTE_MASK
        # One flag per bit of the latch, bit 0 first.
        BIT_FLAGS = Array.new(WIDTH) { 1 << it }.freeze # glossary: shift-left

        def initialize(clock:)
          @clock = clock
          @value = 0
          @loaded_at = Array.new(WIDTH, 0)
          @oldest_load = 0
        end

        # The bits set in `bits` take value's bits and are refreshed now; the others keep their value and their age.
        def load(value, bits)
          now = @clock.elapsed_dots
          @value = (@value & ~bits) | (value & bits) # glossary: clear-flag, set-flag, bitwise-and
          if bits == ALL_BITS
            @loaded_at.fill(now)
            @oldest_load = now
          else
            refresh(bits, now)
          end
        end

        # The latch now, each bit loaded more than DECAY_DOTS ago read as 0; reading refreshes nothing.
        def value
          now = @clock.elapsed_dots
          return @value if now - @oldest_load <= DECAY_DOTS

          decay(now)
          @value
        end

        private

        def refresh(bits, now)
          bit = 0
          while bit < WIDTH
            @loaded_at[bit] = now if (bits & BIT_FLAGS[bit]) != 0 # glossary: flag-set
            bit += 1
          end
          @oldest_load = @loaded_at.min
        end

        # Clears the bits loaded more than DECAY_DOTS before `now`, as if loaded with 0 now.
        def decay(now)
          bit = 0
          while bit < WIDTH
            if now - @loaded_at[bit] > DECAY_DOTS
              @value &= ~BIT_FLAGS[bit] # glossary: clear-flag
              @loaded_at[bit] = now
            end
            bit += 1
          end
          @oldest_load = @loaded_at.min
        end
      end
    end
  end
end
