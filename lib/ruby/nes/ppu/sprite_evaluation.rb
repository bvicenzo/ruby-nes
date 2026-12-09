# frozen_string_literal: true

module Ruby
  module Nes
    class Ppu
      # Steps 1-2 of the sprite evaluation (https://www.nesdev.org/wiki/PPU_sprite_evaluation), run whole once per
      # visible scanline at dot 65, where "Cycles 65-256: Sprite evaluation" start, for the next one (plan 14, decision
      # 2; plan 45, decision 5): secondary OAM "is initialized to $FF", then "Starting at n = 0", each sprite whose Y is
      # "in range" has its 4 bytes copied "into secondary OAM", until "exactly 8 sprites have been found" and secondary
      # OAM is "full". Sprite 0 in range is marked: the PPU tracks "whether sprite 0 occurs on the _next_ scanline"
      # (https://www.nesdev.org/wiki/PPU_OAM). With 8 found and sprites left, the search for a ninth (step 3,
      # OverflowSearch) starts at the next one and sets "the sprite overflow flag" on the dot it reads it: "On odd
      # cycles, data is read from (primary) OAM"; "On even cycles, data is written to secondary OAM", so each read takes
      # 2 dots and a sprite copied 8, its 4 bytes (a derivation; 3.Timing passes with it). The sprite height, 8 or 16
      # (PPUCTRL bit 5, https://www.nesdev.org/wiki/PPU_registers), is told by the SpriteRenderer. Hot path: a loop over
      # OAM once per scanline.
      class SpriteEvaluation
        SPRITE_COUNT = Oam::SPRITE_COUNT
        SPRITES_PER_SCANLINE = 8
        # An OAM read and its write to secondary OAM; a sprite copied reads its 3 other bytes too.
        READ_DOTS = 2
        COPY_DOTS = (Oam::SPRITE_SIZE - 1) * READ_DOTS
        # The dots the eight sprites copied add to their Y reads.
        FULL_COPY_DOTS = SPRITES_PER_SCANLINE * COPY_DOTS

        # 8, or 16 for 8×16 sprites.
        attr_writer :sprite_height

        def initialize(oam:, secondary_oam:, status:, overflow_search: OverflowSearch.new(oam:),
                       sprite_height: SpritePatternAddress::EightByEight::HEIGHT)
          @oam = oam
          @secondary_oam = secondary_oam
          @status = status
          @overflow_search = overflow_search
          @sprite_height = sprite_height
        end

        # Selects the sprites of the scanline after `scanline`; `first_dot` is the clock's count of the evaluation's
        # first dot. With a ninth, tells the status the dot it is read on: every sprite through the eighth and every
        # search read before it took a read, the eight copied their other bytes.
        def evaluate(scanline, first_dot)
          @secondary_oam.clear
          next_sprite = select_sprites(scanline)
          return if next_sprite == SPRITE_COUNT

          reads = @overflow_search.reads_to_find(next_sprite, scanline, @sprite_height)
          return unless reads

          @status.overflow_found_at(first_dot + ((next_sprite + reads) * READ_DOTS) + FULL_COPY_DOTS)
        end

        private

        # Copies the sprites in range into secondary OAM, up to 8; returns the sprite after the eighth, or 64 once every
        # sprite was read.
        def select_sprites(scanline)
          found = 0
          sprite = 0
          while sprite < SPRITE_COUNT
            address = sprite << Oam::SPRITE_SIZE_SHIFT # glossary: place-bit-field
            y_position = @oam.byte(address)
            sprite += 1
            next unless SpriteRows.in_range?(y_position, scanline, @sprite_height)

            copy_sprite(address, y_position)
            found += 1
            break if found == SPRITES_PER_SCANLINE
          end
          sprite
        end

        def copy_sprite(address, y_position)
          tile = @oam.byte(address + Oam::TILE_OFFSET)
          attributes = @oam.byte(address + Oam::ATTRIBUTES_OFFSET)
          @secondary_oam.add(y_position, tile, attributes, @oam.byte(address + Oam::X_POSITION_OFFSET))
          @secondary_oam.select_sprite_zero if address.zero?
        end
      end
    end
  end
end
