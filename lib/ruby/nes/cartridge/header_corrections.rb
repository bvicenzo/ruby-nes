# frozen_string_literal: true

require 'zlib'

module Ruby
  module Nes
    class Cartridge
      # Corrects the iNES 1.0 header of dumps whose data is right but whose header is not (plan 50, decision 1).
      #
      # A dump is known by the CRC32 of its PRG ROM followed by its CHR ROM, as in Mesen2's game database
      # (https://raw.githubusercontent.com/SourMesen/Mesen2/master/UI/Dependencies/MesenNesDB.txt). Its loader skips
      # the header and the trainer, then hashes "romCrc = CRC32::GetCRC(buffer, romFile.size() - bytesRead)" into
      # "PrgChrCrc32", and consults the database only "if(!romData.Info.IsNes20Header)"
      # (https://raw.githubusercontent.com/SourMesen/Mesen2/master/Core/NES/Loaders/iNesLoader.cpp).
      #
      # Mesen2 also hashes any bytes after the CHR ROM, which the Loader drops. The two keys differ only for files
      # with such a tail, and no dump in the table has one.
      #
      # An entry names the header fields to replace. Off the hot path: once per load.
      class HeaderCorrections
        # Bee 52 (USA), CAMERICA-BF9093. Mesen2's database row is
        # "6C93377C,NesNtsc,CAMERICA-BF9093,BIC-64,BF9093,71,64,0,8,0,0,0,v,1,,0,,", whose 13th field (Mirroring) "v"
        # is vertical. Mapper 71 boards are "Hardwired H or V (most)" (https://www.nesdev.org/wiki/INES_Mapper_071).
        # The game writes two nametables side by side, and dumps whose header declares horizontal draw one over the
        # other.
        KNOWN_DUMPS = {
          0x6C93377C => { mirroring: :vertical }.freeze
        }.freeze
        UNSIGNED_BYTES = 'C*'

        def initialize(known_dumps = KNOWN_DUMPS)
          @known_dumps = known_dumps
        end

        # The header to load the dump with: `header` itself, or a copy with the known dump's fields replaced. A NES
        # 2.0 header states its fields explicitly and is kept as it is.
        def apply(header, prg_rom:, chr_rom:)
          return header if header.nes2?

          correction = @known_dumps[data_checksum(prg_rom, chr_rom)]
          correction ? header.with(**correction) : header
        end

        private

        def data_checksum(prg_rom, chr_rom)
          Zlib.crc32(chr_rom.pack(UNSIGNED_BYTES), Zlib.crc32(prg_rom.pack(UNSIGNED_BYTES)))
        end
      end
    end
  end
end
