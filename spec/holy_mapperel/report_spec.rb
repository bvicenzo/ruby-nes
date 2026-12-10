# frozen_string_literal: true

# Holy Mapperel (https://github.com/pinobatch/holy-mapperel) prints its result on nametable 0 only, top to bottom over a
# few frames: its font has the letters A-Z at tiles $01-$1A and digits, spaces and punctuation at their ASCII codes, and
# its fourth line of results reads "DETAILED TEST RESULT: " and "4 digits: WRAM, PRG ROM, IRQ, and CHR ROM/RAM" (its
# README), two bytes printed in hexadecimal (src/main.s's puthex, whose A-F are the letters' tiles; the bytes start as
# $C0 $DE, "C0DE" when a test never writes them). The rows are written here straight through the console's PPU bus
# ($2000 is row 0, $2020 row 1, https://www.nesdev.org/wiki/PPU_nametables), the letters as their tiles.
RSpec.describe HolyMapperel::Report do
  describe '#state' do
    subject(:report) { described_class.new(console) }

    let(:console) { Ruby::Nes::Console.new(Cartridges.build) }

    context 'when no row is the result line' do
      before { HolyMapperelScreen.write(console, row: 4, text: '  002 UNROM') }

      it 'is running' do
        expect(report.state).to eq(:running)
      end
    end

    context 'when a row is the result line' do
      context 'but its four digits are not all drawn yet' do
        before { HolyMapperelScreen.write(console, row: 8, text: '  DETAILED TEST RESULT: 00') }

        it 'is running' do
          expect(report.state).to eq(:running)
        end
      end

      context 'and its four digits are drawn' do
        context 'and they are all decimal' do
          before { HolyMapperelScreen.write(console, row: 8, text: '  DETAILED TEST RESULT: 2000') }

          it 'is finished' do
            expect(report.state).to eq(:finished)
          end
        end

        context 'and some are the hexadecimal letters A-F' do
          before { HolyMapperelScreen.write(console, row: 8, text: '  DETAILED TEST RESULT: C0DE') }

          it 'is finished' do
            expect(report.state).to eq(:finished)
          end
        end
      end
    end
  end

  describe '#code' do
    subject(:report) { described_class.new(console) }

    let(:console) { Ruby::Nes::Console.new(Cartridges.build) }

    context 'when no row is the result line' do
      before { HolyMapperelScreen.write(console, row: 4, text: '  002 UNROM') }

      it 'is nil' do
        expect(report.code).to be_nil
      end
    end

    context 'when a row is the result line' do
      context 'but its four digits are not all drawn yet' do
        before { HolyMapperelScreen.write(console, row: 8, text: '  DETAILED TEST RESULT: 00') }

        it 'is nil' do
          expect(report.code).to be_nil
        end
      end

      context 'and its four digits are drawn' do
        context 'and they are all decimal' do
          before { HolyMapperelScreen.write(console, row: 8, text: '  DETAILED TEST RESULT: 2000') }

          it 'is the four digits' do
            expect(report.code).to eq('2000')
          end
        end

        context 'and some are the hexadecimal letters A-F' do
          before { HolyMapperelScreen.write(console, row: 8, text: '  DETAILED TEST RESULT: C0DE') }

          it 'is the four digits' do
            expect(report.code).to eq('C0DE')
          end
        end
      end
    end
  end

  describe '#text' do
    subject(:report) { described_class.new(console) }

    let(:console) { Ruby::Nes::Console.new(Cartridges.build) }

    context 'when a row holds letter tiles' do
      # A and Z, the ends of the letters' tiles, around M.
      before do
        [0x01, 0x0D, 0x1A].each_with_index do |tile, column|
          console.ppu_bus.write(NametableText.address(row: 0, column:), tile)
        end
      end

      it 'reads them as the letters' do
        expect(report.text).to eq('AMZ')
      end
    end

    context 'when a row holds digit, space and punctuation tiles' do
      before do
        '2013,2017 (0)'.bytes.each_with_index do |byte, column|
          console.ppu_bus.write(NametableText.address(row: 0, column:), byte)
        end
      end

      it 'reads them as their ASCII characters' do
        expect(report.text).to eq('2013,2017 (0)')
      end
    end

    context 'when rows are blank' do
      before do
        HolyMapperelScreen.write(console, row: 4, text: '  002 UNROM')
        HolyMapperelScreen.write(console, row: 5, text: ' ' * 32)
        HolyMapperelScreen.write(console, row: 6, text: '  128K PRG ROM')
      end

      it 'leaves them out, one line per row with text' do
        expect(report.text).to eq("002 UNROM\n128K PRG ROM")
      end
    end
  end
end
