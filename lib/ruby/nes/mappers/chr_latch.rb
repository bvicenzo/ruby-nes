# frozen_string_literal: true

module Ruby
  module Nes
    module Mappers
      # The CHR latch of one half of the pattern tables, the 4 KiB at `half_start`, which MMC2 and MMC4 share (plan 47,
      # decision 7): the pages' latch 0 ($0000-$0FFF) and latch 1 ($1000-$1FFF). It holds $FD or $FE and has a 4 KiB CHR
      # bank register for each (`select_bank`); its half shows the bank of the state it holds, through the board's CHR
      # windows. The PPU's reads of tile $FD's or $FE's plane 1 flip it (`watch`): "PPU reads $0FD8: latch 0 is set to
      # $FD for subsequent reads", $0FE8 to $FE, $1FD8-$1FDF and $1FE8-$1FEF latch 1, "latch 0 only responds to one
      # address, but latch 1 responds to a range of addresses" (https://www.nesdev.org/wiki/MMC2); MMC4's latch 0
      # responds to $0FD8-$0FDF and $0FE8-$0FEF (https://www.nesdev.org/wiki/MMC4). So a latch responds to the first row
      # of the tile only (MMC2's latch 0, FIRST_ROW) or to every row (EVERY_ROW). ChrMemory calls `watch`, through
      # Mmc2::LatchPair, after it read the byte, since "the switching tiles $FD or $FE themselves are drawn using the
      # old CHR-bank". The pages say nothing of the power-up state: the latch holds $FE and both registers 0, as Mesen2
      # starts them (plan 47, decision 4).
      class ChrLatch
        # The states, each the index of its bank register.
        ON_FD = 0
        ON_FE = 1
        # The trigger rows, as the row bits (fine Y, address bits 2-0) that must be clear: none, or all three.
        EVERY_ROW = 0x00
        FIRST_ROW = 0x07
        # Tiles $FC-$FF in plane 1: address bits 11-6 and bit 3 set. Bits 5-4 then tell the tile, $FC to $FF.
        TRIGGER_MASK = 0x0FC8
        TILE_LOW_BITS_MASK = 0x0030
        TILE_LOW_BITS_SHIFT = 4
        NO_TRIGGER = -1
        TILE_STATES = [NO_TRIGGER, ON_FD, ON_FE, NO_TRIGGER].freeze
        # A latch's bank fills its half of the pattern tables.
        BANK_SIZE = Base::CHR_HALF_AREA_SIZE

        def initialize(windows:, half_start:, trigger_rows:)
          @windows = windows
          @half_start = half_start
          @trigger_rows = trigger_rows
          @banks = [0, 0]
          @state = ON_FE
          show_bank
        end

        # Keeps `bank` in the register of `state`; the half shows it at once when the latch holds that state. Off the
        # hot path: a register write.
        def select_bank(state, bank)
          @banks[state] = bank
          show_bank if state == @state
        end

        # The PPU read `address`, in this latch's half: a trigger sets the latch and shows its bank, even when it held
        # that state already. Hot path: one call per pattern read on these boards; a trigger, rare, selects 4 windows.
        def watch(address)
          return if (address & TRIGGER_MASK) != TRIGGER_MASK # glossary: all-flags-set
          return if (address & @trigger_rows) != 0 # glossary: flag-set

          state = TILE_STATES[(address & TILE_LOW_BITS_MASK) >> TILE_LOW_BITS_SHIFT] # glossary: bit-field
          return if state == NO_TRIGGER

          @state = state
          show_bank
        end

        private

        def show_bank
          @windows.select(@half_start, @banks[@state], BANK_SIZE)
        end
      end
    end
  end
end
