# frozen_string_literal: true

# Camerica/Codemasters, iNES mapper 71 (https://www.nesdev.org/wiki/INES_Mapper_071), "largely a clone of UNROM": a
# switchable 16 KiB PRG ROM bank at $8000-$BFFF, bits 3-0 of a write, and the last bank fixed at $C000-$FFFF; 8 KiB of
# CHR RAM; no bus conflicts. Fire Hawk's board selects a single screen with bit 4 of a write to $9000-$9FFF ("Select 1
# KiB CIRAM bank"); FCEUX's rule for all games (plan 46, decision 3): the header's mirroring until such a write, and a
# write anywhere else in $8000-$FFFF selects the bank, as FCEUX and Nestopia decode it. Bit 4 clear shows the lower
# screen, set the upper one (FCEUX and Nestopia; plan 46, decision 6). The bank starts at 0 (plan 19, decision 6).
RSpec.describe Ruby::Nes::Mappers::Camerica do
  describe '#cpu_read' do
    subject(:camerica) { described_class.new(cartridge) }

    # 64 KiB of PRG ROM in numbered 16 KiB banks.
    let(:cartridge) { Cartridges.build(prg_rom: Cartridges.numbered_banks(count: 4, size: 16_384), chr_rom: []) }

    context 'when the address is in the PRG RAM range' do
      it 'returns the data bus value' do
        expect(camerica.cpu_read(0x6000, 0x5A)).to eq(0x5A)
      end
    end

    context 'when the address is in PRG ROM' do
      context 'and it is in the switchable bank' do
        it 'returns the first bank' do
          expect(camerica.cpu_read(0xBFFF, 0x5A)).to eq(0)
        end
      end

      context 'and it is in the fixed bank' do
        it 'returns the last bank' do
          expect(camerica.cpu_read(0xC000, 0x5A)).to eq(3)
        end
      end
    end
  end

  describe '#mirroring' do
    subject(:camerica) { described_class.new(cartridge) }

    let(:cartridge) do
      Cartridges.build(prg_rom: Cartridges.numbered_banks(count: 4, size: 16_384), chr_rom: [], mirroring: :vertical)
    end

    context 'when $9000-$9FFF was never written' do
      before do
        camerica.cpu_write(0x8FFF, 0x10)
        camerica.cpu_write(0xA000, 0x10)
        camerica.cpu_write(0xC000, 0x11)
      end

      it "is the header's" do
        expect(camerica.mirroring).to eq(:vertical)
      end
    end
  end

  describe '#cpu_write' do
    subject(:camerica) { described_class.new(cartridge) }

    context 'when the address is $9000' do
      # 64 KiB of PRG ROM in numbered 16 KiB banks.
      let(:cartridge) do
        Cartridges.build(prg_rom: Cartridges.numbered_banks(count: 4, size: 16_384), chr_rom: [], mirroring: :vertical)
      end

      context 'and bit 4 is clear' do
        before { camerica.cpu_write(0x9000, 0x02) }

        it 'selects the lower single screen and leaves the bank as it was', :aggregate_failures do
          expect(camerica.mirroring).to eq(:single_screen_lower)
          expect(camerica.cpu_read(0x8000, 0x5A)).to eq(0)
        end
      end

      context 'and bit 4 is set' do
        before { camerica.cpu_write(0x9000, 0x12) }

        it 'selects the upper single screen and leaves the bank as it was', :aggregate_failures do
          expect(camerica.mirroring).to eq(:single_screen_upper)
          expect(camerica.cpu_read(0x8000, 0x5A)).to eq(0)
        end
      end
    end

    context 'when the address is $9FFF' do
      # 64 KiB of PRG ROM in numbered 16 KiB banks.
      let(:cartridge) do
        Cartridges.build(prg_rom: Cartridges.numbered_banks(count: 4, size: 16_384), chr_rom: [], mirroring: :vertical)
      end

      context 'and bit 4 is clear' do
        before { camerica.cpu_write(0x9FFF, 0x02) }

        it 'selects the lower single screen and leaves the bank as it was', :aggregate_failures do
          expect(camerica.mirroring).to eq(:single_screen_lower)
          expect(camerica.cpu_read(0x8000, 0x5A)).to eq(0)
        end
      end

      context 'and bit 4 is set' do
        before { camerica.cpu_write(0x9FFF, 0x12) }

        it 'selects the upper single screen and leaves the bank as it was', :aggregate_failures do
          expect(camerica.mirroring).to eq(:single_screen_upper)
          expect(camerica.cpu_read(0x8000, 0x5A)).to eq(0)
        end
      end
    end

    context 'when the address is $8FFF' do
      context 'and bits above bits 3-0 are set' do
        # 256 KiB of PRG ROM in numbered 16 KiB banks.
        let(:cartridge) { Cartridges.build(prg_rom: Cartridges.numbered_banks(count: 16, size: 16_384), chr_rom: []) }

        # $F5: bank 5 with bits 7-4 set.
        before { camerica.cpu_write(0x8FFF, 0xF5) }

        it 'selects the bank of bits 3-0 only' do
          expect(camerica.cpu_read(0x8000, 0x5A)).to eq(5)
        end
      end

      context 'and only bits 3-0 are set' do
        context 'and the bank exceeds the PRG ROM' do
          # 64 KiB of PRG ROM in numbered 16 KiB banks.
          let(:cartridge) { Cartridges.build(prg_rom: Cartridges.numbered_banks(count: 4, size: 16_384), chr_rom: []) }

          before { camerica.cpu_write(0x8FFF, 6) }

          it 'selects the bank wrapped by the PRG ROM size' do
            expect(camerica.cpu_read(0x8000, 0x5A)).to eq(2)
          end
        end

        context 'and the bank is in the PRG ROM' do
          # 256 KiB of PRG ROM in numbered 16 KiB banks.
          let(:cartridge) { Cartridges.build(prg_rom: Cartridges.numbered_banks(count: 16, size: 16_384), chr_rom: []) }

          before { camerica.cpu_write(0x8FFF, 9) }

          it 'shows that bank at $8000-$BFFF, keeping the last one at $C000-$FFFF', :aggregate_failures do
            expect(camerica.cpu_read(0x8000, 0x5A)).to eq(9)
            expect(camerica.cpu_read(0xBFFF, 0x5A)).to eq(9)
            expect(camerica.cpu_read(0xC000, 0x5A)).to eq(15)
          end
        end
      end
    end

    context 'when the address is $A000' do
      context 'and bits above bits 3-0 are set' do
        # 256 KiB of PRG ROM in numbered 16 KiB banks.
        let(:cartridge) { Cartridges.build(prg_rom: Cartridges.numbered_banks(count: 16, size: 16_384), chr_rom: []) }

        # $F5: bank 5 with bits 7-4 set.
        before { camerica.cpu_write(0xA000, 0xF5) }

        it 'selects the bank of bits 3-0 only' do
          expect(camerica.cpu_read(0x8000, 0x5A)).to eq(5)
        end
      end

      context 'and only bits 3-0 are set' do
        context 'and the bank exceeds the PRG ROM' do
          # 64 KiB of PRG ROM in numbered 16 KiB banks.
          let(:cartridge) { Cartridges.build(prg_rom: Cartridges.numbered_banks(count: 4, size: 16_384), chr_rom: []) }

          before { camerica.cpu_write(0xA000, 6) }

          it 'selects the bank wrapped by the PRG ROM size' do
            expect(camerica.cpu_read(0x8000, 0x5A)).to eq(2)
          end
        end

        context 'and the bank is in the PRG ROM' do
          # 256 KiB of PRG ROM in numbered 16 KiB banks.
          let(:cartridge) { Cartridges.build(prg_rom: Cartridges.numbered_banks(count: 16, size: 16_384), chr_rom: []) }

          before { camerica.cpu_write(0xA000, 9) }

          it 'shows that bank at $8000-$BFFF, keeping the last one at $C000-$FFFF', :aggregate_failures do
            expect(camerica.cpu_read(0x8000, 0x5A)).to eq(9)
            expect(camerica.cpu_read(0xBFFF, 0x5A)).to eq(9)
            expect(camerica.cpu_read(0xC000, 0x5A)).to eq(15)
          end
        end
      end
    end

    context 'when the address is $C000' do
      context 'and bits above bits 3-0 are set' do
        # 256 KiB of PRG ROM in numbered 16 KiB banks.
        let(:cartridge) { Cartridges.build(prg_rom: Cartridges.numbered_banks(count: 16, size: 16_384), chr_rom: []) }

        # $F5: bank 5 with bits 7-4 set.
        before { camerica.cpu_write(0xC000, 0xF5) }

        it 'selects the bank of bits 3-0 only' do
          expect(camerica.cpu_read(0x8000, 0x5A)).to eq(5)
        end
      end

      context 'and only bits 3-0 are set' do
        context 'and the bank exceeds the PRG ROM' do
          # 64 KiB of PRG ROM in numbered 16 KiB banks.
          let(:cartridge) { Cartridges.build(prg_rom: Cartridges.numbered_banks(count: 4, size: 16_384), chr_rom: []) }

          before { camerica.cpu_write(0xC000, 6) }

          it 'selects the bank wrapped by the PRG ROM size' do
            expect(camerica.cpu_read(0x8000, 0x5A)).to eq(2)
          end
        end

        context 'and the bank is in the PRG ROM' do
          # 256 KiB of PRG ROM in numbered 16 KiB banks.
          let(:cartridge) { Cartridges.build(prg_rom: Cartridges.numbered_banks(count: 16, size: 16_384), chr_rom: []) }

          before { camerica.cpu_write(0xC000, 9) }

          it 'shows that bank at $8000-$BFFF, keeping the last one at $C000-$FFFF', :aggregate_failures do
            expect(camerica.cpu_read(0x8000, 0x5A)).to eq(9)
            expect(camerica.cpu_read(0xBFFF, 0x5A)).to eq(9)
            expect(camerica.cpu_read(0xC000, 0x5A)).to eq(15)
          end
        end
      end
    end
  end
end
