# frozen_string_literal: true

# BNROM, iNES mapper 34 with 8 KiB of CHR or less (https://www.nesdev.org/wiki/INES_Mapper_034): one register at
# $8000-$FFFF whose bits 1-0 select the 32 KiB PRG ROM bank at $8000-$FFFF, "always subject to AND-type bus conflicts";
# 8 KiB of CHR, unbanked; no PRG RAM; mirroring fixed by a solder pad (the header's). "The power-on value is undefined":
# the register starts at 0 (plan 19, decision 6).
RSpec.describe Ruby::Nes::Mappers::Bnrom do
  describe '#cpu_read' do
    subject(:bnrom) { described_class.new(cartridge) }

    # 128 KiB, four 32 KiB banks; each holds its number at $BFFF and $20 plus its number at $C000.
    let(:cartridge) do
      Cartridges.build(prg_rom: Cartridges.tagged_prg_banks(count: 4), chr_rom: [])
    end

    context 'when the address is in the PRG RAM range' do
      it 'returns the data bus value' do
        expect(bnrom.cpu_read(0x6000, 0x5A)).to eq(0x5A)
      end
    end

    context 'when the address is in PRG ROM' do
      context 'and it is in the lower half' do
        it "returns the first bank's lower half" do
          expect(bnrom.cpu_read(0xBFFF, 0x5A)).to eq(0x00)
        end
      end

      context 'and it is in the upper half' do
        it "returns the first bank's upper half" do
          expect(bnrom.cpu_read(0xC000, 0x5A)).to eq(0x20)
        end
      end
    end
  end

  describe '#cpu_write' do
    subject(:bnrom) { described_class.new(cartridge) }

    context 'when the ROM byte at the address clears bits of the value' do
      # 128 KiB of PRG ROM, four 32 KiB banks each holding its number at $BFFF, all $FF but $01 at $9000 of the first
      # bank.
      let(:cartridge) do
        first_bank = [*Array.new(4_096, 0xFF), 0x01, *Array.new(12_286, 0xFF), 0x00, *Array.new(16_384, 0xFF)]
        other_banks = (1..3).flat_map { |bank| [*Array.new(16_383, 0xFF), bank, *Array.new(16_384, 0xFF)] }
        Cartridges.build(prg_rom: first_bank + other_banks, chr_rom: [])
      end

      # $03 written where the ROM holds $01: the board sees $03 AND $01.
      before { bnrom.cpu_write(0x9000, 0x03) }

      it 'selects the bank the two have in common' do
        expect(bnrom.cpu_read(0xBFFF, 0x5A)).to eq(1)
      end
    end

    context 'when the ROM byte at the address keeps every bit of the value' do
      context 'and bits above the bank field are set' do
        # 128 KiB of PRG ROM, four 32 KiB banks each holding its number at $BFFF.
        let(:cartridge) do
          Cartridges.build(
            prg_rom: Cartridges.tagged_prg_banks(count: 4),
            chr_rom: []
          )
        end

        # $FE: bank 2, with bits 7-2 set.
        before { bnrom.cpu_write(0x8000, 0xFE) }

        it 'selects the bank of the field only' do
          expect(bnrom.cpu_read(0xBFFF, 0x5A)).to eq(2)
        end
      end

      context 'and only the bank field is set' do
        context 'and the bank exceeds the PRG ROM' do
          # 64 KiB of PRG ROM, two 32 KiB banks each holding its number at $BFFF.
          let(:cartridge) do
            Cartridges.build(
              prg_rom: Cartridges.tagged_prg_banks(count: 2),
              chr_rom: []
            )
          end

          before { bnrom.cpu_write(0x8000, 3) }

          it 'selects the bank wrapped by the PRG ROM size' do
            expect(bnrom.cpu_read(0xBFFF, 0x5A)).to eq(1)
          end
        end

        context 'and the bank is in the PRG ROM' do
          # 128 KiB of PRG ROM, four 32 KiB banks each holding its number at $BFFF and $20 plus its number at $C000.
          let(:cartridge) do
            Cartridges.build(prg_rom: Cartridges.tagged_prg_banks(count: 4), chr_rom: [])
          end

          before { bnrom.cpu_write(0xFFFF, 3) }

          it 'shows that bank at $8000-$FFFF', :aggregate_failures do
            expect(bnrom.cpu_read(0xBFFF, 0x5A)).to eq(3)
            expect(bnrom.cpu_read(0xC000, 0x5A)).to eq(0x23)
          end
        end
      end
    end
  end

  describe '#mirroring' do
    subject(:bnrom) { described_class.new(cartridge) }

    let(:cartridge) { Cartridges.build(prg_rom: Array.new(65_536, 0xFF), chr_rom: [], mirroring: :vertical) }

    context 'when a bank was selected' do
      before { bnrom.cpu_write(0x8000, 1) }

      it "keeps the header's mirroring" do
        expect(bnrom.mirroring).to eq(:vertical)
      end
    end
  end
end
