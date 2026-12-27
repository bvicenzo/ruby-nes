# frozen_string_literal: true

module Ruby
  module Nes
    module Mappers
      # MMC2, iNES mapper 9 (https://www.nesdev.org/wiki/MMC2), PxROM, Punch-Out!!'s board:
      #
      # - PRG: "CPU $8000-$9FFF: 8 KB switchable PRG ROM bank", "CPU $A000-$FFFF: Three 8 KB PRG ROM banks, fixed to the
      #   last three banks". PRG RAM is on the PlayChoice version only, so none here. No bus conflicts, no IRQ.
      # - Registers by address bits 15-12, each 4 KiB wide: $A000 `xxxx PPPP` the PRG bank; $B000 and $C000 `xxxC CCCC`
      #   the 4 KiB CHR bank at PPU $0000 while latch 0 holds $FD and $FE; $D000 and $E000 the same at PPU $1000 for
      #   latch 1; $F000 bit 0 the mirroring, "0: vertical; 1: horizontal", over the header's (even a four-screen one,
      #   which no MMC2 board has). $8000-$9FFF holds no register.
      # - The latches, one ChrLatch per half (plan 47, decision 7), told of every read by the ChrMemory (LatchPair):
      #   latch 0 responds to $0FD8 and $0FE8 only, latch 1 to $1FD8-$1FDF and $1FE8-$1FEF. "The latch is updated
      #   *after* either pattern table byte is fetched", so a read returns its byte first, then tells the latch of its
      #   half. Only reads do (decision 3): writes and an address left on the bus do not.
      #
      # Every register starts at 0 (plan 19, decision 6) and both latches at $FE (plan 47, decision 4), but the mirroring
      # is the header's until $F000 is written. MMC4 is this board with other PRG banks, PRG RAM and a range for latch 0
      # (Mmc4).
      class Mmc2 < Base
        PRG_BANK_SIZE = 8_192
        # The 8 KiB banks fixed at $A000, $C000 and $E000, counted from the end of PRG ROM.
        FIXED_PRG_BANKS = { 0xA000 => -3, 0xC000 => -2, 0xE000 => -1 }.freeze
        # Address bits 15-12 tell the register: $A, $B … $F.
        REGISTER_SELECT_MASK = 0xF000
        REGISTER_SELECT_SHIFT = 12
        PRG_BANK_REGISTER = 0xA
        MIRRORING_REGISTER = 0xF
        FIRST_CHR_REGISTER = 0xB
        LAST_CHR_REGISTER = 0xE
        # $B000-$E000 in order: the latch and the state each loads.
        CHR_REGISTERS = [
          [LatchPair::LOWER, ChrLatch::ON_FD].freeze,
          [LatchPair::LOWER, ChrLatch::ON_FE].freeze,
          [LatchPair::UPPER, ChrLatch::ON_FD].freeze,
          [LatchPair::UPPER, ChrLatch::ON_FE].freeze
        ].freeze
        PRG_BANK_MASK = 0x0F
        CHR_BANK_MASK = 0x1F
        MIRRORING_FLAG = 0x01
        MIRRORINGS = %i[vertical horizontal].freeze

        def initialize(cartridge)
          super(cartridge, prg_ram: prg_ram?)
          select_fixed_prg_banks
          windows = @chr_memory.windows
          @latches = LatchPair.new(
            lower: ChrLatch.new(windows:, half_start: CHR_START, trigger_rows: lower_trigger_rows),
            upper: ChrLatch.new(windows:, half_start: CHR_UPPER_HALF_START, trigger_rows: ChrLatch::EVERY_ROW)
          )
          @chr_memory.watcher = @latches
        end

        private

        # PRG RAM is on the PlayChoice version only.
        def prg_ram? = false

        # Latch 0 "only responds to one address".
        def lower_trigger_rows = ChrLatch::FIRST_ROW

        def select_fixed_prg_banks
          bank_count = last_prg_bank(PRG_BANK_SIZE) + 1
          FIXED_PRG_BANKS.each { |address, from_end| select_prg_bank(address, bank_count + from_end, PRG_BANK_SIZE) }
        end

        def select_switchable_prg_bank(bank)
          select_prg_bank(PRG_ROM_START, bank, PRG_BANK_SIZE)
        end

        def write_register(address, value)
          register = Bits.bit_field(address, mask: REGISTER_SELECT_MASK, shift: REGISTER_SELECT_SHIFT)
          case register
          when PRG_BANK_REGISTER then select_switchable_prg_bank(Bits.low_bits(value, PRG_BANK_MASK))
          when MIRRORING_REGISTER then self.mirroring = MIRRORINGS[Bits.low_bits(value, MIRRORING_FLAG)]
          when FIRST_CHR_REGISTER..LAST_CHR_REGISTER then load_chr_register(register, value)
          end
        end

        def load_chr_register(register, value)
          latch, state = CHR_REGISTERS[register - FIRST_CHR_REGISTER]
          @latches.select_bank(latch, state, Bits.low_bits(value, CHR_BANK_MASK))
        end
      end
    end
  end
end
