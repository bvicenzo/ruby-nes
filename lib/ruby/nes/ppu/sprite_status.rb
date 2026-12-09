# frozen_string_literal: true

module Ruby
  module Nes
    class Ppu
      # The sprite flags of PPUSTATUS (https://www.nesdev.org/wiki/PPU_registers): bit 5, the "Sprite overflow flag",
      # which the evaluation sets, and bit 6, the "Sprite 0 hit flag", which the priority multiplexer sets. Both stay set
      # until they are "automatically cleared on dot 1 of the prerender scanline"; reading PPUSTATUS leaves them.
      #
      # The evaluation runs whole at dot 65 and tells the dot, a count of the shared dot clock, on which it reads the
      # ninth sprite: the flag shows from that dot on (plan 45, decision 5). The earliest dot pending is kept, since a
      # later scanline's cannot come first. "If PPUMASK ($2001) with both BG and sprites disabled, rendering will be
      # halted immediately" (https://www.nesdev.org/wiki/PPU_sprite_evaluation): a dot not reached by then is dropped
      # (decision 4). `bits` is on the hot path, one call per PPUSTATUS read, which games poll; `overflow_found_at` runs
      # once per evaluation that overflows, `evaluation_halted` once per PPUMASK write that disables rendering.
      class SpriteStatus
        OVERFLOW_FLAG = 0x20
        SPRITE_ZERO_HIT_FLAG = 0x40

        def initialize(clock:)
          @clock = clock
          @bits = 0
          @overflow_dot = nil
        end

        # PPUSTATUS bits 6-5 on the clock's dot.
        def bits
          reach_overflow
          @bits
        end

        # The evaluation reads the ninth sprite on `dot`.
        def overflow_found_at(dot)
          return if @overflow_dot

          @overflow_dot = dot
        end

        # Hot path: the priority multiplexer may tell it on every pixel of a hit.
        def sprite_zero_hit
          @bits |= SPRITE_ZERO_HIT_FLAG # glossary: set-flag
        end

        def clear
          @bits = 0
          @overflow_dot = nil
        end

        # Rendering stopped on the clock's dot: an overflow reached by then stays, a later one never comes.
        def evaluation_halted
          reach_overflow
          @overflow_dot = nil
        end

        private

        def reach_overflow
          return unless @overflow_dot && @overflow_dot <= @clock.elapsed_dots

          @bits |= OVERFLOW_FLAG # glossary: set-flag
          @overflow_dot = nil
        end
      end
    end
  end
end
