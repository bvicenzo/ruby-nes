# frozen_string_literal: true

# The CHR latch of one half of the pattern tables, which MMC2 and MMC4 share (plan 47, decision 7): two 4 KiB bank
# registers, one used while the latch holds $FD and one while it holds $FE, and the PPU's reads of tiles $FD and $FE
# flipping it. MMC2 (https://www.nesdev.org/wiki/MMC2): "PPU reads $0FD8: latch 0 is set to $FD for subsequent reads",
# $0FE8 sets it to $FE, $1FD8-$1FDF and $1FE8-$1FEF set latch 1, "latch 0 only responds to one address, but latch 1
# responds to a range of addresses". MMC4 (https://www.nesdev.org/wiki/MMC4): latch 0 responds to $0FD8-$0FDF and
# $0FE8-$0FEF. The pages say nothing of the power-up state: the latch holds $FE and its registers 0, as Mesen2 starts
# them (plan 47, decision 4).
#
# The latch shows its banks through the board's CHR windows, eight of 1 KiB: 4 KiB bank n of the lower half puts the
# offsets n × 4096, + 1024, + 2048 and + 3072 in windows 0-3, of the upper half in windows 4-7. A new BankWindows has
# every offset at 0, which no 4 KiB bank shows, so an untouched half reads as four zeros.
RSpec.describe Ruby::Nes::Mappers::ChrLatch do
  describe '.new' do
    # 128 KiB of CHR.
    let(:windows) do
      Ruby::Nes::Mappers::BankWindows.new(memory_size: 131_072, window_size: 1_024, window_count: 8, first_address: 0)
    end

    it "shows its $FE register's bank, 0, in its half, leaving the other half", :aggregate_failures do
      described_class.new(windows:, half_start: 0x1000, trigger_rows: described_class::EVERY_ROW)
      expect(windows.offsets.last(4)).to eq([0, 1_024, 2_048, 3_072])
      expect(windows.offsets.first(4)).to eq([0, 0, 0, 0])
    end
  end

  describe '#select_bank' do
    subject(:latch) do
      described_class.new(windows:, half_start: 0x1000, trigger_rows: described_class::EVERY_ROW)
    end

    # 128 KiB of CHR.
    let(:windows) do
      Ruby::Nes::Mappers::BankWindows.new(memory_size: 131_072, window_size: 1_024, window_count: 8, first_address: 0)
    end

    context 'when the register is for the state the latch does not hold' do
      # The latch holds $FE since power-up.
      before { latch.select_bank(described_class::ON_FD, 5) }

      it 'keeps the bank its half shows' do
        expect(windows.offsets.last(4)).to eq([0, 1_024, 2_048, 3_072])
      end
    end

    context 'when the register is for the state the latch holds' do
      before { latch.select_bank(described_class::ON_FE, 5) }

      it 'shows the bank in its half, leaving the other half', :aggregate_failures do
        expect(windows.offsets.last(4)).to eq([20_480, 21_504, 22_528, 23_552])
        expect(windows.offsets.first(4)).to eq([0, 0, 0, 0])
      end
    end
  end

  describe '#watch' do
    subject(:latch) { described_class.new(windows:, half_start:, trigger_rows:) }

    # 128 KiB of CHR.
    let(:windows) do
      Ruby::Nes::Mappers::BankWindows.new(memory_size: 131_072, window_size: 1_024, window_count: 8, first_address: 0)
    end

    context 'when the address is not a trigger' do
      let(:half_start) { 0x1000 }
      let(:trigger_rows) { described_class::EVERY_ROW }

      context 'and it is in the low plane of tile $FD' do
        # The latch holds $FE (bank 0); its $FD register holds bank 5. $1FD7: tile $FD, plane 0, row 7.
        before do
          latch.select_bank(described_class::ON_FD, 5)
          latch.watch(0x1FD7)
        end

        it 'keeps the bank its half shows' do
          expect(windows.offsets.last(4)).to eq([0, 1_024, 2_048, 3_072])
        end
      end

      context 'and it is in the low plane of tile $FE' do
        # The latch is put on $FD (bank 5); its $FE register holds bank 9. $1FE7: tile $FE, plane 0, row 7.
        before do
          latch.select_bank(described_class::ON_FD, 5)
          latch.select_bank(described_class::ON_FE, 9)
          latch.watch(0x1FD8)
          latch.watch(0x1FE7)
        end

        it 'keeps the bank its half shows' do
          expect(windows.offsets.last(4)).to eq([20_480, 21_504, 22_528, 23_552])
        end
      end

      context 'and it is in the high plane of tile $FC' do
        # The latch holds $FE (bank 0); its $FD register holds bank 5. $1FCF: tile $FC, plane 1, row 7.
        before do
          latch.select_bank(described_class::ON_FD, 5)
          latch.watch(0x1FCF)
        end

        it 'keeps the bank its half shows' do
          expect(windows.offsets.last(4)).to eq([0, 1_024, 2_048, 3_072])
        end
      end

      context 'and it is in the high plane of tile $FF' do
        # The latch is put on $FD (bank 5); its $FE register holds bank 9. $1FF8: tile $FF, plane 1, row 0.
        before do
          latch.select_bank(described_class::ON_FD, 5)
          latch.select_bank(described_class::ON_FE, 9)
          latch.watch(0x1FD8)
          latch.watch(0x1FF8)
        end

        it 'keeps the bank its half shows' do
          expect(windows.offsets.last(4)).to eq([20_480, 21_504, 22_528, 23_552])
        end
      end

      context 'and it is in the high plane of tile $ED' do
        # The latch holds $FE (bank 0); its $FD register holds bank 5. $1ED8: tile $ED, plane 1, row 0, the low bits of
        # tile $FD's first row.
        before do
          latch.select_bank(described_class::ON_FD, 5)
          latch.watch(0x1ED8)
        end

        it 'keeps the bank its half shows' do
          expect(windows.offsets.last(4)).to eq([0, 1_024, 2_048, 3_072])
        end
      end
    end

    context 'when the address is in the high plane of tile $FD' do
      context 'and the latch responds to the first row only' do
        let(:half_start) { 0x0000 }
        let(:trigger_rows) { described_class::FIRST_ROW }

        context 'but the address is the second row' do
          # The latch holds $FE (bank 0); its $FD register holds bank 5.
          before do
            latch.select_bank(described_class::ON_FD, 5)
            latch.watch(0x0FD9)
          end

          it 'keeps the bank its half shows' do
            expect(windows.offsets.first(4)).to eq([0, 1_024, 2_048, 3_072])
          end
        end

        context 'but the address is the third row' do
          # The latch holds $FE (bank 0); its $FD register holds bank 5.
          before do
            latch.select_bank(described_class::ON_FD, 5)
            latch.watch(0x0FDA)
          end

          it 'keeps the bank its half shows' do
            expect(windows.offsets.first(4)).to eq([0, 1_024, 2_048, 3_072])
          end
        end

        context 'but the address is the fifth row' do
          # The latch holds $FE (bank 0); its $FD register holds bank 5.
          before do
            latch.select_bank(described_class::ON_FD, 5)
            latch.watch(0x0FDC)
          end

          it 'keeps the bank its half shows' do
            expect(windows.offsets.first(4)).to eq([0, 1_024, 2_048, 3_072])
          end
        end

        context 'and the address is the first row' do
          # The latch holds $FE (bank 0); its $FD register holds bank 5.
          before do
            latch.select_bank(described_class::ON_FD, 5)
            latch.watch(0x0FD8)
          end

          it "shows its $FD register's bank, leaving the other half", :aggregate_failures do
            expect(windows.offsets.first(4)).to eq([20_480, 21_504, 22_528, 23_552])
            expect(windows.offsets.last(4)).to eq([0, 0, 0, 0])
          end
        end
      end

      context 'and the latch responds to every row' do
        let(:half_start) { 0x1000 }
        let(:trigger_rows) { described_class::EVERY_ROW }

        context 'and the address is the first row' do
          # The latch holds $FE (bank 0); its $FD register holds bank 5.
          before do
            latch.select_bank(described_class::ON_FD, 5)
            latch.watch(0x1FD8)
          end

          it "shows its $FD register's bank, leaving the other half", :aggregate_failures do
            expect(windows.offsets.last(4)).to eq([20_480, 21_504, 22_528, 23_552])
            expect(windows.offsets.first(4)).to eq([0, 0, 0, 0])
          end
        end

        context 'and the address is the last row' do
          # The latch holds $FE (bank 0); its $FD register holds bank 5.
          before do
            latch.select_bank(described_class::ON_FD, 5)
            latch.watch(0x1FDF)
          end

          it "shows its $FD register's bank, leaving the other half", :aggregate_failures do
            expect(windows.offsets.last(4)).to eq([20_480, 21_504, 22_528, 23_552])
            expect(windows.offsets.first(4)).to eq([0, 0, 0, 0])
          end
        end
      end
    end

    context 'when the address is in the high plane of tile $FE' do
      context 'and the latch responds to the first row only' do
        let(:half_start) { 0x0000 }
        let(:trigger_rows) { described_class::FIRST_ROW }

        context 'but the address is the second row' do
          # The latch is put on $FD (bank 5); its $FE register holds bank 9.
          before do
            latch.select_bank(described_class::ON_FD, 5)
            latch.select_bank(described_class::ON_FE, 9)
            latch.watch(0x0FD8)
            latch.watch(0x0FE9)
          end

          it 'keeps the bank its half shows' do
            expect(windows.offsets.first(4)).to eq([20_480, 21_504, 22_528, 23_552])
          end
        end

        context 'but the address is the third row' do
          # The latch is put on $FD (bank 5); its $FE register holds bank 9.
          before do
            latch.select_bank(described_class::ON_FD, 5)
            latch.select_bank(described_class::ON_FE, 9)
            latch.watch(0x0FD8)
            latch.watch(0x0FEA)
          end

          it 'keeps the bank its half shows' do
            expect(windows.offsets.first(4)).to eq([20_480, 21_504, 22_528, 23_552])
          end
        end

        context 'but the address is the fifth row' do
          # The latch is put on $FD (bank 5); its $FE register holds bank 9.
          before do
            latch.select_bank(described_class::ON_FD, 5)
            latch.select_bank(described_class::ON_FE, 9)
            latch.watch(0x0FD8)
            latch.watch(0x0FEC)
          end

          it 'keeps the bank its half shows' do
            expect(windows.offsets.first(4)).to eq([20_480, 21_504, 22_528, 23_552])
          end
        end

        context 'and the address is the first row' do
          # The latch is put on $FD (bank 5); its $FE register holds bank 9.
          before do
            latch.select_bank(described_class::ON_FD, 5)
            latch.select_bank(described_class::ON_FE, 9)
            latch.watch(0x0FD8)
            latch.watch(0x0FE8)
          end

          it "shows its $FE register's bank, leaving the other half", :aggregate_failures do
            expect(windows.offsets.first(4)).to eq([36_864, 37_888, 38_912, 39_936])
            expect(windows.offsets.last(4)).to eq([0, 0, 0, 0])
          end
        end
      end

      context 'and the latch responds to every row' do
        let(:half_start) { 0x1000 }
        let(:trigger_rows) { described_class::EVERY_ROW }

        context 'and the address is the first row' do
          # The latch is put on $FD (bank 5); its $FE register holds bank 9.
          before do
            latch.select_bank(described_class::ON_FD, 5)
            latch.select_bank(described_class::ON_FE, 9)
            latch.watch(0x1FD8)
            latch.watch(0x1FE8)
          end

          it "shows its $FE register's bank, leaving the other half", :aggregate_failures do
            expect(windows.offsets.last(4)).to eq([36_864, 37_888, 38_912, 39_936])
            expect(windows.offsets.first(4)).to eq([0, 0, 0, 0])
          end
        end

        context 'and the address is the last row' do
          # The latch is put on $FD (bank 5); its $FE register holds bank 9.
          before do
            latch.select_bank(described_class::ON_FD, 5)
            latch.select_bank(described_class::ON_FE, 9)
            latch.watch(0x1FD8)
            latch.watch(0x1FEF)
          end

          it "shows its $FE register's bank, leaving the other half", :aggregate_failures do
            expect(windows.offsets.last(4)).to eq([36_864, 37_888, 38_912, 39_936])
            expect(windows.offsets.first(4)).to eq([0, 0, 0, 0])
          end
        end
      end
    end
  end
end
