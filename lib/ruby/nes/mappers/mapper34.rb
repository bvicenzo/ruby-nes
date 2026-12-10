# frozen_string_literal: true

module Ruby
  module Nes
    module Mappers
      # iNES mapper 34, two boards behind one number (https://www.nesdev.org/wiki/INES_Mapper_034): "In the absence of
      # valid submapper information, mapper 34 .NES files should be considered BNROM when the CHR-ROM size is 0-8 KiB,
      # and NINA-001/NINA-002 when the CHR-ROM size is above 8 KiB." The header's submapper is not read (plan 46,
      # decision 3). It stands in Mappers::BOARDS where a board class does, answering `new(cartridge)` the same way.
      module Mapper34
        # The most CHR ROM a BNROM board has.
        BNROM_CHR_SIZE = 8_192

        def self.new(cartridge)
          cartridge.chr_rom.size > BNROM_CHR_SIZE ? Nina001.new(cartridge) : Bnrom.new(cartridge)
        end
      end
    end
  end
end
