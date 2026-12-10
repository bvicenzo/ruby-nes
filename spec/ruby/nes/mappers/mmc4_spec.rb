# frozen_string_literal: true

# MMC4, iNES mapper 10 (https://www.nesdev.org/wiki/MMC4): "CPU $6000-$7FFF: 8 KB fixed PRG RAM bank", "CPU
# $8000-$BFFF: 16 KB switchable PRG ROM bank", "CPU $C000-$FFFF: 16 KB PRG ROM bank, fixed to the last bank"; $A000
# `xxxx PPPP` selects the 16 KiB bank; latch 0 responds to $0FD8-$0FDF and $0FE8-$0FEF. "For the rest of the
# registers, see MMC2": the CHR registers, the mirroring and latch 1 are Mmc2's, and its spec's (plan 47, decision 5).
# The battery-backed PRG RAM is a save (plan 34).
#
# The PRG ROM is in numbered 16 KiB banks and the CHR ROM in numbered 4 KiB banks, so a read returns the number of the
# bank behind it.
RSpec.describe Ruby::Nes::Mappers::Mmc4 do
  describe '#cpu_read' do
    subject(:board) { described_class.new(cartridge) }

    # 256 KiB of PRG ROM in sixteen numbered 16 KiB banks; 128 KiB of CHR ROM.
    let(:cartridge) do
      Cartridges.build(
        prg_rom: Cartridges.numbered_banks(count: 16, size: 16_384),
        chr_rom: Cartridges.numbered_banks(count: 32, size: 4_096),
        mapper_number: 10
      )
    end

    context 'when the address is in $6000-$7FFF' do
      before { board.cpu_write(0x7FFF, 0x42) }

      it 'returns the byte PRG RAM keeps' do
        expect(board.cpu_read(0x7FFF, 0x5A)).to eq(0x42)
      end
    end

    context 'when the address is in PRG ROM' do
      context 'and it is in $8000-$BFFF' do
        it 'returns the first bank' do
          expect(board.cpu_read(0xBFFF, 0x5A)).to eq(0)
        end
      end

      context 'and it is in $C000-$FFFF' do
        it 'returns the last bank' do
          expect(board.cpu_read(0xC000, 0x5A)).to eq(15)
        end
      end
    end
  end

  describe '#cpu_write' do
    context 'when the address is in $A000-$AFFF' do
      context 'but bits 7-4 are set' do
        subject(:board) { described_class.new(cartridge) }

        # 512 KiB of PRG ROM in thirty-two numbered 16 KiB banks: $F3 would select bank 19 of them.
        let(:cartridge) do
          Cartridges.build(
            prg_rom: Cartridges.numbered_banks(count: 32, size: 16_384),
            chr_rom: Cartridges.numbered_banks(count: 32, size: 4_096),
            mapper_number: 10
          )
        end

        before { board.cpu_write(0xA000, 0xF3) }

        it 'selects the bank of bits 3-0 only' do
          expect(board.cpu_read(0x8000, 0x5A)).to eq(3)
        end
      end

      context 'and only bits 3-0 are set' do
        subject(:board) { described_class.new(cartridge) }

        # 256 KiB of PRG ROM in numbered 16 KiB banks.
        let(:cartridge) do
          Cartridges.build(
            prg_rom: Cartridges.numbered_banks(count: 16, size: 16_384),
            chr_rom: Cartridges.numbered_banks(count: 32, size: 4_096),
            mapper_number: 10
          )
        end

        before { board.cpu_write(0xAFFF, 7) }

        it 'shows that bank at $8000-$BFFF, leaving $C000-$FFFF', :aggregate_failures do
          expect(board.cpu_read(0x8000, 0x5A)).to eq(7)
          expect(board.cpu_read(0xBFFF, 0x5A)).to eq(7)
          expect(board.cpu_read(0xC000, 0x5A)).to eq(15)
        end
      end
    end
  end

  describe '#ppu_read' do
    context 'when the address is a later row of tile $FD in plane 1 of $0000-$0FFF' do
      subject(:board) { described_class.new(cartridge) }

      # 128 KiB of CHR ROM in numbered 4 KiB banks.
      let(:cartridge) do
        Cartridges.build(
          prg_rom: Cartridges.numbered_banks(count: 16, size: 16_384),
          chr_rom: Cartridges.numbered_banks(count: 32, size: 4_096),
          mapper_number: 10
        )
      end

      # Latch 0 holds $FE (bank 3); its $FD register holds bank 5.
      before do
        board.cpu_write(0xC000, 3)
        board.cpu_write(0xB000, 5)
      end

      it 'returns the byte through the bank in use' do
        expect(board.ppu_read(0x0FDF)).to eq(3)
      end

      it "then shows latch 0's $FD bank at $0000-$0FFF, leaving $1000-$1FFF", :aggregate_failures do
        board.ppu_read(0x0FDF)
        expect(board.ppu_read(0x0000)).to eq(5)
        expect(board.ppu_read(0x1000)).to eq(0)
      end
    end
  end

  describe '#battery_ram' do
    context 'when the header has no battery flag' do
      subject(:board) { described_class.new(Cartridges.build(mapper_number: 10)) }

      it 'returns nil' do
        expect(board.battery_ram).to be_nil
      end
    end

    context 'when the header has the battery flag' do
      subject(:board) { described_class.new(Cartridges.build(mapper_number: 10, battery: true)) }

      before { board.cpu_write(0x6000, 0x42) }

      it 'returns the 8 KiB of PRG RAM', :aggregate_failures do
        expect(board.battery_ram.size).to eq(8_192)
        expect(board.battery_ram.first).to eq(0x42)
      end
    end
  end
end
