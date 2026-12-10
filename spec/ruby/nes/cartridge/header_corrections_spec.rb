# frozen_string_literal: true

# The CRC32 literals below are Zlib.crc32 of the synthetic data, $A0 x4 (PRG ROM) and $C0 x2 (CHR ROM):
#   PRG ROM then CHR ROM: $1C747E40; PRG ROM alone: $CD868478; CHR ROM then PRG ROM: $A5FD0CA8.
# $DBCC13B7 is the CRC32 of unrelated bytes ($11 x3), matching no part of the data.
RSpec.describe Ruby::Nes::Cartridge::HeaderCorrections do
  describe '#apply' do
    subject(:corrections) { described_class.new(known_dumps) }

    let(:prg_rom) { Array.new(4, 0xA0) }

    context 'when the header is NES 2.0' do
      let(:cartridge) { Cartridges.build(prg_rom:, chr_rom: Array.new(2, 0xC0), mapper_number: 71, nes2: true) }
      let(:known_dumps) { { 0x1C747E40 => { mirroring: :vertical } } }

      it 'returns the header unchanged' do
        corrected = corrections.apply(cartridge.header, prg_rom: cartridge.prg_rom, chr_rom: cartridge.chr_rom)

        expect(corrected).to eq(cartridge.header)
      end
    end

    context 'when the header is iNES 1.0' do
      context 'but the table has no entry for the CRC32 of the PRG ROM followed by the CHR ROM' do
        let(:cartridge) { Cartridges.build(prg_rom:, chr_rom: Array.new(2, 0xC0), mapper_number: 71) }

        context 'and it has none for any part of the data' do
          let(:known_dumps) { { 0xDBCC13B7 => { mirroring: :vertical } } }

          it 'returns the header unchanged' do
            corrected = corrections.apply(cartridge.header, prg_rom: cartridge.prg_rom, chr_rom: cartridge.chr_rom)

            expect(corrected).to eq(cartridge.header)
          end
        end

        context 'but it has one for the PRG ROM alone' do
          let(:known_dumps) { { 0xCD868478 => { mirroring: :vertical } } }

          it 'returns the header unchanged' do
            corrected = corrections.apply(cartridge.header, prg_rom: cartridge.prg_rom, chr_rom: cartridge.chr_rom)

            expect(corrected).to eq(cartridge.header)
          end
        end

        context 'but it has one for the CHR ROM followed by the PRG ROM' do
          let(:known_dumps) { { 0xA5FD0CA8 => { mirroring: :vertical } } }

          it 'returns the header unchanged' do
            corrected = corrections.apply(cartridge.header, prg_rom: cartridge.prg_rom, chr_rom: cartridge.chr_rom)

            expect(corrected).to eq(cartridge.header)
          end
        end
      end

      context 'and the table has an entry for the CRC32 of the PRG ROM followed by the CHR ROM' do
        context 'and the board has CHR RAM' do
          let(:cartridge) { Cartridges.build(prg_rom:, chr_rom: [], mapper_number: 71) }
          let(:known_dumps) { { 0xCD868478 => { mirroring: :vertical } } }

          it "replaces the entry's fields and keeps the others" do
            corrected = corrections.apply(cartridge.header, prg_rom: cartridge.prg_rom, chr_rom: cartridge.chr_rom)

            expect(corrected).to eq(cartridge.header.with(mirroring: :vertical))
          end
        end

        context 'and the board has CHR ROM' do
          let(:cartridge) { Cartridges.build(prg_rom:, chr_rom: Array.new(2, 0xC0), mapper_number: 71) }
          let(:known_dumps) { { 0x1C747E40 => { mirroring: :vertical } } }

          it "replaces the entry's fields and keeps the others" do
            corrected = corrections.apply(cartridge.header, prg_rom: cartridge.prg_rom, chr_rom: cartridge.chr_rom)

            expect(corrected).to eq(cartridge.header.with(mirroring: :vertical))
          end
        end
      end
    end
  end
end
