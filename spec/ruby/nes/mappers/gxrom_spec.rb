# frozen_string_literal: true

# GxROM, iNES mapper 66 (https://www.nesdev.org/wiki/GxROM): one register at $8000-$FFFF laid out `xxPP xxCC`, PP the
# 32 KiB PRG ROM bank at $8000-$FFFF and CC the 8 KiB CHR ROM bank at $0000-$1FFF, with bus conflicts; no PRG RAM;
# mirroring fixed by solder pads (the header's). The register starts at 0 (plan 19, decision 6).
RSpec.describe Ruby::Nes::Mappers::Gxrom do
  describe '#cpu_read' do
    subject(:gxrom) { described_class.new(cartridge) }

    # 128 KiB, four 32 KiB banks; each holds its number at $BFFF and $20 plus its number at $C000.
    let(:cartridge) { Cartridges.build(prg_rom: Cartridges.tagged_prg_banks(count: 4)) }

    context 'when the address is in the PRG RAM range' do
      it 'returns the data bus value' do
        expect(gxrom.cpu_read(0x6000, 0x5A)).to eq(0x5A)
      end
    end

    context 'when the address is in PRG ROM' do
      context 'and it is in the lower half' do
        it "returns the first bank's lower half" do
          expect(gxrom.cpu_read(0xBFFF, 0x5A)).to eq(0x00)
        end
      end

      context 'and it is in the upper half' do
        it "returns the first bank's upper half" do
          expect(gxrom.cpu_read(0xC000, 0x5A)).to eq(0x20)
        end
      end
    end
  end

  describe '#ppu_read' do
    subject(:gxrom) { described_class.new(cartridge) }

    # 32 KiB of CHR ROM in numbered 4 KiB halves: the 8 KiB bank n shows half 2n at $0000 and 2n + 1 at $1000.
    let(:cartridge) do
      Cartridges.build(prg_rom: Array.new(32_768, 0xFF), chr_rom: Cartridges.numbered_banks(count: 8, size: 4_096))
    end

    context 'when no bank was selected yet' do
      it 'returns the first CHR bank', :aggregate_failures do
        expect(gxrom.ppu_read(0x0000)).to eq(0)
        expect(gxrom.ppu_read(0x1000)).to eq(1)
      end
    end
  end

  describe '#cpu_write' do
    subject(:gxrom) { described_class.new(cartridge) }

    context 'when the ROM byte at the address clears bits of the value' do
      # 128 KiB of PRG ROM, four 32 KiB banks each holding its number at $BFFF, all $FF but $11 at $9000 of the first
      # bank; 32 KiB of CHR ROM in numbered 4 KiB halves.
      let(:cartridge) do
        first_bank = [*Array.new(4_096, 0xFF), 0x11, *Array.new(12_286, 0xFF), 0x00, *Array.new(16_384, 0xFF)]
        other_banks = (1..3).flat_map { |bank| [*Array.new(16_383, 0xFF), bank, *Array.new(16_384, 0xFF)] }
        Cartridges.build(
          prg_rom: first_bank + other_banks,
          chr_rom: Cartridges.numbered_banks(count: 8, size: 4_096)
        )
      end

      # $33 (PRG bank 3, CHR bank 3) written where the ROM holds $11: the board sees $11, PRG bank 1 and CHR bank 1.
      before { gxrom.cpu_write(0x9000, 0x33) }

      it 'selects the banks the two have in common', :aggregate_failures do
        expect(gxrom.cpu_read(0xBFFF, 0x5A)).to eq(1)
        expect(gxrom.ppu_read(0x0000)).to eq(2)
      end
    end

    context 'when the ROM byte at the address keeps every bit of the value' do
      context 'and bits outside the two fields are set' do
        # 128 KiB of PRG ROM, four 32 KiB banks each holding its number at $BFFF; 32 KiB of CHR ROM in numbered 4 KiB
        # halves.
        let(:cartridge) do
          Cartridges.build(
            prg_rom: Cartridges.tagged_prg_banks(count: 4),
            chr_rom: Cartridges.numbered_banks(count: 8, size: 4_096)
          )
        end

        # $DE: PRG bank 1 and CHR bank 2, with bits 7-6 and 3-2 set.
        before { gxrom.cpu_write(0x8000, 0xDE) }

        it 'selects the banks of the two fields only', :aggregate_failures do
          expect(gxrom.cpu_read(0xBFFF, 0x5A)).to eq(1)
          expect(gxrom.ppu_read(0x0000)).to eq(4)
        end
      end

      context 'and only the two fields are set' do
        context 'and the banks exceed the memories' do
          # 64 KiB of PRG ROM, two 32 KiB banks each holding its number at $BFFF; 16 KiB of CHR ROM in numbered 4 KiB
          # halves.
          let(:cartridge) do
            Cartridges.build(
              prg_rom: Cartridges.tagged_prg_banks(count: 2),
              chr_rom: Cartridges.numbered_banks(count: 4, size: 4_096)
            )
          end

          # $32: PRG bank 3 and CHR bank 2, past both memories.
          before { gxrom.cpu_write(0x8000, 0x32) }

          it 'selects the banks wrapped by the memory sizes', :aggregate_failures do
            expect(gxrom.cpu_read(0xBFFF, 0x5A)).to eq(1)
            expect(gxrom.ppu_read(0x0000)).to eq(0)
          end
        end

        context 'and the banks are in the memories' do
          # 128 KiB of PRG ROM, four 32 KiB banks each holding its number at $BFFF and $20 plus its number at $C000;
          # 32 KiB of CHR ROM in numbered 4 KiB halves.
          let(:cartridge) do
            Cartridges.build(
              prg_rom: Cartridges.tagged_prg_banks(count: 4),
              chr_rom: Cartridges.numbered_banks(count: 8, size: 4_096)
            )
          end

          # $21: PRG bank 2, CHR bank 1.
          before { gxrom.cpu_write(0xFFFF, 0x21) }

          it 'shows the PRG bank at $8000-$FFFF and the CHR bank at $0000-$1FFF', :aggregate_failures do
            expect(gxrom.cpu_read(0xBFFF, 0x5A)).to eq(2)
            expect(gxrom.cpu_read(0xC000, 0x5A)).to eq(0x22)
            expect(gxrom.ppu_read(0x0000)).to eq(2)
            expect(gxrom.ppu_read(0x1000)).to eq(3)
          end
        end
      end
    end
  end

  describe '#mirroring' do
    subject(:gxrom) { described_class.new(cartridge) }

    let(:cartridge) { Cartridges.build(prg_rom: Array.new(32_768, 0xFF), mirroring: :vertical) }

    context 'when a bank was selected' do
      before { gxrom.cpu_write(0x8000, 0x11) }

      it "keeps the header's mirroring" do
        expect(gxrom.mirroring).to eq(:vertical)
      end
    end
  end
end
