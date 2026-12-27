# frozen_string_literal: true

# The boards are loaded first: the factory's table below refers to them.
require_relative 'mappers/bank_windows'
require_relative 'mappers/romless_dump'
require_relative 'mappers/prg_memory'
require_relative 'mappers/chr_memory'
require_relative 'mappers/base'
require_relative 'mappers/nrom'
require_relative 'mappers/uxrom'
require_relative 'mappers/cnrom'
require_relative 'mappers/axrom'
require_relative 'mappers/gxrom'
require_relative 'mappers/color_dreams'
require_relative 'mappers/bnrom'
require_relative 'mappers/nina001'
require_relative 'mappers/mapper34'
require_relative 'mappers/camerica'
require_relative 'mappers/mmc1'
require_relative 'mappers/mmc3'
require_relative 'mappers/chr_latch'
require_relative 'mappers/mmc2/latch_pair'
require_relative 'mappers/mmc2'
require_relative 'mappers/mmc4'

module Ruby
  module Nes
    # The cartridge boards (https://www.nesdev.org/wiki/Mapper), one class per iNES mapper number, or for mapper 34 the
    # choice between its two boards (Mapper34). Every board answers
    # the same interface (docs/architecture.md, Mapper interface):
    #
    # - cpu_read(address, data_bus) -> the byte left on the CPU data bus; `data_bus` itself when the board does not
    #   drive the bus at that address (open bus). Addresses are $4020-$FFFF.
    #   The CPU bus reads through the board's `prg_memory` instead, which answers the same (plan 53).
    # - prg_memory                  -> the Mappers::PrgMemory with the board's PRG ROM and PRG RAM.
    # - cpu_write(address, value)   -> PRG RAM writes and mapper registers; anything else is ignored.
    # - ppu_read(address)           -> the pattern table byte, for $0000-$1FFF.
    #   The PPU bus reads through the board's `chr_memory` instead, which answers the same (plan 53).
    # - chr_memory                  -> the Mappers::ChrMemory with the board's CHR ROM or CHR RAM.
    # - ppu_write(address, value)   -> kept by CHR RAM, ignored by CHR ROM.
    # - mirroring                   -> the nametable arrangement the board selects, asked on every nametable access:
    #                                  :horizontal, :vertical, :single_screen_lower, :single_screen_upper or
    #                                  :four_screen.
    # - ppu_address(address)        -> the PPU left `address` on its bus (v outside rendering); MMC3 watches A12.
    #                                  MMC2 and MMC4 watch the reads only (their CHR latches).
    # - cpu=, ppu=, register_sync=  -> the CPU (MMC1's clock, MMC3's IRQ line), the PPU (MMC3's A12 clock) and the
    #                                  Console::PpuRegisterSync that catches the PPU up before a register write.
    #
    # Every board is a Base (mappers/base.rb), which reads PRG ROM and CHR through bank windows (its PrgMemory and
    # ChrMemory); a board with registers only turns their writes into bank selections.
    module Mappers
      # Base class of every error raised while building a board for a cartridge.
      class Error < Nes::Error; end

      # The cartridge's memories do not fit its board: no PRG ROM at all, or sizes the board does not have.
      class InvalidCartridge < Error; end

      # The cartridge's mapper number has no board here yet.
      class UnsupportedMapper < Error; end

      BOARDS = {
        0 => Nrom,
        1 => Mmc1,
        2 => Uxrom,
        3 => Cnrom,
        4 => Mmc3,
        7 => Axrom,
        9 => Mmc2,
        10 => Mmc4,
        11 => ColorDreams,
        34 => Mapper34,
        66 => Gxrom,
        71 => Camerica
      }.freeze

      # The board for the cartridge's mapper number, built with its memories. Raises InvalidCartridge when the
      # cartridge has no PRG ROM (the iNES page does not define a PRG ROM size of 0) or memories its board does not
      # take (each board checks its own sizes), and UnsupportedMapper when its mapper number is not in BOARDS.
      def self.build(cartridge)
        raise InvalidCartridge, 'the cartridge has no PRG ROM' if cartridge.prg_rom.empty?

        mapper_number = cartridge.header.mapper_number
        board = BOARDS.fetch(mapper_number) do
          raise UnsupportedMapper, "mapper #{mapper_number} is not supported (supported: #{BOARDS.keys.join(', ')})"
        end
        board.new(cartridge)
      end
    end
  end
end
