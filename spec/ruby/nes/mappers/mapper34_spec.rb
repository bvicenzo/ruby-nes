# frozen_string_literal: true

# iNES mapper 34 is two boards (https://www.nesdev.org/wiki/INES_Mapper_034): "In the absence of valid submapper
# information, mapper 34 .NES files should be considered BNROM when the CHR-ROM size is 0-8 KiB, and NINA-001/NINA-002
# when the CHR-ROM size is above 8 KiB." The header's submapper is not read (plan 46, decision 3).
RSpec.describe Ruby::Nes::Mappers::Mapper34 do
  describe '.new' do
    context 'when the cartridge has CHR RAM' do
      let(:cartridge) { Cartridges.build(prg_rom: Array.new(65_536, 0xFF), chr_rom: [], mapper_number: 34) }

      it 'builds a BNROM board' do
        expect(described_class.new(cartridge)).to be_a(Ruby::Nes::Mappers::Bnrom)
      end
    end

    context 'when the cartridge has CHR ROM' do
      context 'and it is 8 KiB' do
        let(:cartridge) do
          Cartridges.build(prg_rom: Array.new(65_536, 0xFF), chr_rom: Array.new(8_192, 0), mapper_number: 34)
        end

        it 'builds a BNROM board' do
          expect(described_class.new(cartridge)).to be_a(Ruby::Nes::Mappers::Bnrom)
        end
      end

      context 'and it is above 8 KiB' do
        let(:cartridge) do
          Cartridges.build(prg_rom: Array.new(65_536, 0xFF), chr_rom: Array.new(16_384, 0), mapper_number: 34)
        end

        it 'builds a NINA-001 board' do
          expect(described_class.new(cartridge)).to be_a(Ruby::Nes::Mappers::Nina001)
        end
      end
    end
  end
end
