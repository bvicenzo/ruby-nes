# frozen_string_literal: true

# The boards' own specs prove which banks each one shows; here the windows are selected by hand.
RSpec.describe Ruby::Nes::Mappers::ChrMemory do
  describe '#ppu_read' do
    context 'when the cartridge has CHR ROM' do
      # Sixteen 1 KiB banks, each byte holding its bank's number.
      subject(:chr_memory) { described_class.new(Cartridges.numbered_banks(count: 16, size: 1_024)) }

      before do
        chr_memory.select_bank(0x0000, 9, 1_024)
        chr_memory.select_bank(0x0400, 4, 1_024)
        chr_memory.select_bank(0x1C00, 15, 1_024)
      end

      context 'and the address is in the first window' do
        it 'returns a byte of the bank shown there', :aggregate_failures do
          expect(chr_memory.ppu_read(0x0000)).to eq(9)
          expect(chr_memory.ppu_read(0x03FF)).to eq(9)
        end
      end

      context 'and the address is in the second window' do
        it 'returns a byte of the bank shown there', :aggregate_failures do
          expect(chr_memory.ppu_read(0x0400)).to eq(4)
          expect(chr_memory.ppu_read(0x07FF)).to eq(4)
        end
      end

      context 'and the address is in the last window' do
        it 'returns a byte of the bank shown there', :aggregate_failures do
          expect(chr_memory.ppu_read(0x1C00)).to eq(15)
          expect(chr_memory.ppu_read(0x1FFF)).to eq(15)
        end
      end
    end

    context 'when the cartridge has CHR RAM' do
      subject(:chr_memory) { described_class.new([]) }

      it 'returns zero before anything is written' do
        expect(chr_memory.ppu_read(0x1FFF)).to eq(0x00)
      end
    end

    # MMC2's latch "is updated *after* either pattern table byte is fetched" (https://www.nesdev.org/wiki/MMC2).
    context 'when a watcher was given' do
      subject(:chr_memory) do
        described_class.new(Cartridges.numbered_banks(count: 16, size: 1_024)).tap { |memory| memory.watcher = watcher }
      end

      let(:watcher) { instance_double(Ruby::Nes::Mappers::ChrLatch) }

      before do
        chr_memory.select_bank(0x0000, 3, 1_024)
        allow(watcher).to receive(:watch).with(0x0010) { chr_memory.select_bank(0x0000, 7, 1_024) }
      end

      it 'fetches the byte, then tells it the address', :aggregate_failures do
        expect(chr_memory.ppu_read(0x0010)).to eq(3)
        expect(chr_memory.ppu_read(0x0010)).to eq(7)
        expect(watcher).to have_received(:watch).twice
      end
    end
  end

  describe '#ppu_write' do
    context 'when the cartridge has CHR ROM' do
      subject(:chr_memory) { described_class.new([0x33, *Array.new(8_190, 0xEA), 0x44]) }

      before { chr_memory.ppu_write(0x0000, 0x77) }

      it 'leaves the byte unchanged' do
        expect(chr_memory.ppu_read(0x0000)).to eq(0x33)
      end
    end

    context 'when the cartridge has CHR RAM' do
      context 'and no watcher was given' do
        subject(:chr_memory) { described_class.new([]) }

        before do
          chr_memory.select_bank(0x0000, 0, 8_192)
          chr_memory.ppu_write(0x0000, 0x77)
          chr_memory.ppu_write(0x1FFF, 0x88)
        end

        it 'keeps each byte at its address', :aggregate_failures do
          expect(chr_memory.ppu_read(0x0000)).to eq(0x77)
          expect(chr_memory.ppu_read(0x1FFF)).to eq(0x88)
        end
      end

      context 'and a watcher was given' do
        subject(:chr_memory) { described_class.new([]).tap { |memory| memory.watcher = watcher } }

        let(:watcher) { instance_double(Ruby::Nes::Mappers::Mmc3::A12Watcher, watch: nil) }

        before { chr_memory.ppu_write(0x0000, 0x77) }

        it 'does not tell it' do
          expect(watcher).not_to have_received(:watch)
        end
      end
    end
  end

  describe '#select_bank' do
    subject(:chr_memory) { described_class.new(Cartridges.numbered_banks(count: 16, size: 1_024)) }

    before do
      chr_memory.select_bank(0x0000, 0, 8_192)
      chr_memory.select_bank(0x0800, 5, 2_048)
    end

    it 'shows the bank from the address on, leaving the other windows', :aggregate_failures do
      expect(chr_memory.ppu_read(0x0400)).to eq(1)
      expect(chr_memory.ppu_read(0x0800)).to eq(10)
      expect(chr_memory.ppu_read(0x0C00)).to eq(11)
      expect(chr_memory.ppu_read(0x1000)).to eq(4)
    end
  end

  # A save state carries the memory without its CHR ROM, which the game already has (plan 35, decision 1).
  describe '#marshal_dump' do
    context 'when the cartridge has CHR ROM' do
      subject(:chr_memory) { described_class.new(Cartridges.numbered_banks(count: 128, size: 1_024)) }

      it 'leaves the CHR ROM out' do
        expect(Marshal.dump(chr_memory).bytesize).to be < 8_192
      end
    end

    context 'when the cartridge has CHR RAM' do
      subject(:chr_memory) { described_class.new([]) }

      before do
        chr_memory.select_bank(0x0000, 0, 8_192)
        chr_memory.ppu_write(0x1FFF, 0x88)
      end

      it 'carries the CHR RAM' do
        expect(Marshal.load(Marshal.dump(chr_memory)).ppu_read(0x1FFF)).to eq(0x88)
      end
    end
  end

  describe '#reattach_rom' do
    context 'when the cartridge has CHR ROM' do
      subject(:chr_memory) { described_class.new(chr_rom) }

      let(:chr_rom) { Cartridges.numbered_banks(count: 16, size: 1_024) }
      let(:restored_memory) { Marshal.load(Marshal.dump(chr_memory)) }

      before do
        chr_memory.select_bank(0x0400, 5, 1_024)
        restored_memory.reattach_rom(chr_rom)
      end

      it 'reads as the memory dumped' do
        expect(restored_memory.ppu_read(0x0400)).to eq(5)
      end

      it 'shows the banks selected afterwards' do
        restored_memory.select_bank(0x0400, 2, 1_024)

        expect(restored_memory.ppu_read(0x0400)).to eq(2)
      end

      it 'keeps the instance variables in the order of a new memory' do
        expect(restored_memory.instance_variables).to eq(described_class.new(chr_rom).instance_variables)
      end
    end

    context 'when the cartridge has CHR RAM' do
      subject(:chr_memory) { described_class.new([]) }

      let(:restored_memory) { Marshal.load(Marshal.dump(chr_memory)) }

      before do
        chr_memory.select_bank(0x0000, 0, 8_192)
        chr_memory.ppu_write(0x0000, 0x5A)
        restored_memory.reattach_rom([])
      end

      it 'keeps the bytes that came with the state' do
        expect(restored_memory.ppu_read(0x0000)).to eq(0x5A)
      end
    end
  end
end
