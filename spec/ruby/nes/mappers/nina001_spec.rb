# frozen_string_literal: true

# NINA-001, iNES mapper 34 with more than 8 KiB of CHR (https://www.nesdev.org/wiki/INES_Mapper_034): 8 KiB of PRG RAM
# at $6000-$7FFF and three registers over its last bytes, each write going to the register and to the RAM: $7FFD bit 0,
# the 32 KiB PRG ROM bank at $8000-$FFFF; $7FFE bits 3-0, the 4 KiB CHR bank at $0000; $7FFF bits 3-0, the 4 KiB CHR
# bank at $1000. No bus conflicts; mirroring from the header. "The power-on value is undefined": every register starts at
# 0 (plan 19, decision 6). A register write catches the PPU up first (plan 46, decision 7).
RSpec.describe Ruby::Nes::Mappers::Nina001 do
  describe '#cpu_read' do
    subject(:nina) { described_class.new(cartridge) }

    # 64 KiB of PRG ROM, two 32 KiB banks each holding its number at $BFFF and $20 plus its number at $C000; 64 KiB of
    # CHR ROM.
    let(:cartridge) do
      Cartridges.build(
        prg_rom: Cartridges.tagged_prg_banks(count: 2),
        chr_rom: Cartridges.numbered_banks(count: 16, size: 4_096)
      )
    end

    context 'when the address is in PRG RAM' do
      before { nina.cpu_write(0x6123, 0x5A) }

      it 'returns the byte written there' do
        expect(nina.cpu_read(0x6123, 0x00)).to eq(0x5A)
      end
    end

    context 'when the address is in PRG ROM' do
      context 'and it is in the lower half' do
        it "returns the first bank's lower half" do
          expect(nina.cpu_read(0xBFFF, 0x5A)).to eq(0x00)
        end
      end

      context 'and it is in the upper half' do
        it "returns the first bank's upper half" do
          expect(nina.cpu_read(0xC000, 0x5A)).to eq(0x20)
        end
      end
    end
  end

  describe '#ppu_read' do
    subject(:nina) { described_class.new(cartridge) }

    # 64 KiB of CHR ROM in numbered 4 KiB banks.
    let(:cartridge) do
      Cartridges.build(prg_rom: Array.new(32_768, 0xFF), chr_rom: Cartridges.numbered_banks(count: 16, size: 4_096))
    end

    context 'when no bank was selected yet' do
      it 'shows the first 4 KiB bank in both pattern tables', :aggregate_failures do
        expect(nina.ppu_read(0x0000)).to eq(0)
        expect(nina.ppu_read(0x1000)).to eq(0)
      end
    end
  end

  describe '#cpu_write' do
    subject(:nina) { described_class.new(cartridge).tap { |board| board.register_sync = register_sync } }

    let(:register_sync) { instance_double(Ruby::Nes::Console::PpuRegisterSync, catch_up: nil) }

    context 'when the address is in PRG ROM' do
      # 64 KiB of PRG ROM in two tagged 32 KiB banks; 64 KiB of CHR ROM in numbered 4 KiB banks.
      let(:cartridge) do
        Cartridges.build(
          prg_rom: Cartridges.tagged_prg_banks(count: 2),
          chr_rom: Cartridges.numbered_banks(count: 16, size: 4_096)
        )
      end

      before { nina.cpu_write(0x8000, 0x11) }

      it 'leaves the banks as they were', :aggregate_failures do
        expect(nina.cpu_read(0xBFFF, 0x5A)).to eq(0)
        expect(nina.ppu_read(0x0000)).to eq(0)
        expect(nina.ppu_read(0x1000)).to eq(0)
      end
    end

    context 'when the address is in PRG RAM below the registers' do
      # 64 KiB of PRG ROM in two tagged 32 KiB banks; 64 KiB of CHR ROM in numbered 4 KiB banks.
      let(:cartridge) do
        Cartridges.build(
          prg_rom: Cartridges.tagged_prg_banks(count: 2),
          chr_rom: Cartridges.numbered_banks(count: 16, size: 4_096)
        )
      end

      before { nina.cpu_write(0x7FFC, 0x11) }

      it 'keeps the value in PRG RAM and leaves the banks as they were', :aggregate_failures do
        expect(nina.cpu_read(0x7FFC, 0x00)).to eq(0x11)
        expect(nina.cpu_read(0xBFFF, 0x5A)).to eq(0)
        expect(nina.ppu_read(0x0000)).to eq(0)
        expect(nina.ppu_read(0x1000)).to eq(0)
      end
    end

    context 'when the address is $7FFD' do
      context 'and bits above bit 0 are set' do
        # 64 KiB of PRG ROM in two tagged 32 KiB banks.
        let(:cartridge) do
          Cartridges.build(
            prg_rom: Cartridges.tagged_prg_banks(count: 2),
            chr_rom: Cartridges.numbered_banks(count: 16, size: 4_096)
          )
        end

        # $FE: bank 0 with bits 7-1 set.
        before { nina.cpu_write(0x7FFD, 0xFE) }

        it 'selects the bank of bit 0 only' do
          expect(nina.cpu_read(0xBFFF, 0x5A)).to eq(0)
        end
      end

      context 'and only bit 0 is set' do
        context 'and the bank exceeds the PRG ROM' do
          # 32 KiB of PRG ROM, one tagged bank.
          let(:cartridge) do
            Cartridges.build(
              prg_rom: Cartridges.tagged_prg_banks(count: 1),
              chr_rom: Cartridges.numbered_banks(count: 16, size: 4_096)
            )
          end

          before { nina.cpu_write(0x7FFD, 1) }

          it 'selects the bank wrapped by the PRG ROM size' do
            expect(nina.cpu_read(0xC000, 0x5A)).to eq(0x20)
          end
        end

        context 'and the bank is in the PRG ROM' do
          # 64 KiB of PRG ROM in two tagged 32 KiB banks.
          let(:cartridge) do
            Cartridges.build(
              prg_rom: Cartridges.tagged_prg_banks(count: 2),
              chr_rom: Cartridges.numbered_banks(count: 16, size: 4_096)
            )
          end
          let(:bank_while_catching_up) { [] }

          before do
            allow(register_sync).to receive(:catch_up) { bank_while_catching_up.replace([nina.cpu_read(0xBFFF, 0x5A)]) }
            nina.cpu_write(0x7FFD, 1)
          end

          it 'shows that bank at $8000-$FFFF', :aggregate_failures do
            expect(nina.cpu_read(0xBFFF, 0x5A)).to eq(1)
            expect(nina.cpu_read(0xC000, 0x5A)).to eq(0x21)
          end

          it 'keeps the value in PRG RAM too' do
            expect(nina.cpu_read(0x7FFD, 0x00)).to eq(1)
          end

          it 'catches the PPU up before switching' do
            expect(bank_while_catching_up).to eq([0])
          end
        end
      end
    end

    context 'when the address is $7FFE' do
      context 'and bits above bits 3-0 are set' do
        # 64 KiB of CHR ROM in numbered 4 KiB banks.
        let(:cartridge) do
          Cartridges.build(
            prg_rom: Cartridges.tagged_prg_banks(count: 2),
            chr_rom: Cartridges.numbered_banks(count: 16, size: 4_096)
          )
        end

        # $F5: bank 5 with bits 7-4 set.
        before { nina.cpu_write(0x7FFE, 0xF5) }

        it 'selects the bank of bits 3-0 only' do
          expect(nina.ppu_read(0x0000)).to eq(5)
        end
      end

      context 'and only bits 3-0 are set' do
        context 'and the bank exceeds the CHR ROM' do
          # 32 KiB of CHR ROM in numbered 4 KiB banks.
          let(:cartridge) do
            Cartridges.build(
              prg_rom: Cartridges.tagged_prg_banks(count: 2),
              chr_rom: Cartridges.numbered_banks(count: 8, size: 4_096)
            )
          end

          before { nina.cpu_write(0x7FFE, 12) }

          it 'selects the bank wrapped by the CHR ROM size' do
            expect(nina.ppu_read(0x0000)).to eq(4)
          end
        end

        context 'and the bank is in the CHR ROM' do
          # 64 KiB of CHR ROM in numbered 4 KiB banks.
          let(:cartridge) do
            Cartridges.build(
              prg_rom: Cartridges.tagged_prg_banks(count: 2),
              chr_rom: Cartridges.numbered_banks(count: 16, size: 4_096)
            )
          end
          let(:bank_while_catching_up) { [] }

          before do
            allow(register_sync).to receive(:catch_up) { bank_while_catching_up.replace([nina.ppu_read(0x0000)]) }
            nina.cpu_write(0x7FFE, 9)
          end

          it 'shows that bank at $0000-$0FFF, leaving $1000-$1FFF', :aggregate_failures do
            expect(nina.ppu_read(0x0000)).to eq(9)
            expect(nina.ppu_read(0x0FFF)).to eq(9)
            expect(nina.ppu_read(0x1000)).to eq(0)
          end

          it 'keeps the value in PRG RAM too' do
            expect(nina.cpu_read(0x7FFE, 0x00)).to eq(9)
          end

          it 'catches the PPU up before switching' do
            expect(bank_while_catching_up).to eq([0])
          end
        end
      end
    end

    context 'when the address is $7FFF' do
      context 'and bits above bits 3-0 are set' do
        # 64 KiB of CHR ROM in numbered 4 KiB banks.
        let(:cartridge) do
          Cartridges.build(
            prg_rom: Cartridges.tagged_prg_banks(count: 2),
            chr_rom: Cartridges.numbered_banks(count: 16, size: 4_096)
          )
        end

        # $F5: bank 5 with bits 7-4 set.
        before { nina.cpu_write(0x7FFF, 0xF5) }

        it 'selects the bank of bits 3-0 only' do
          expect(nina.ppu_read(0x1000)).to eq(5)
        end
      end

      context 'and only bits 3-0 are set' do
        context 'and the bank exceeds the CHR ROM' do
          # 32 KiB of CHR ROM in numbered 4 KiB banks.
          let(:cartridge) do
            Cartridges.build(
              prg_rom: Cartridges.tagged_prg_banks(count: 2),
              chr_rom: Cartridges.numbered_banks(count: 8, size: 4_096)
            )
          end

          before { nina.cpu_write(0x7FFF, 12) }

          it 'selects the bank wrapped by the CHR ROM size' do
            expect(nina.ppu_read(0x1000)).to eq(4)
          end
        end

        context 'and the bank is in the CHR ROM' do
          # 64 KiB of CHR ROM in numbered 4 KiB banks.
          let(:cartridge) do
            Cartridges.build(
              prg_rom: Cartridges.tagged_prg_banks(count: 2),
              chr_rom: Cartridges.numbered_banks(count: 16, size: 4_096)
            )
          end
          let(:bank_while_catching_up) { [] }

          before do
            allow(register_sync).to receive(:catch_up) { bank_while_catching_up.replace([nina.ppu_read(0x1000)]) }
            nina.cpu_write(0x7FFF, 9)
          end

          it 'shows that bank at $1000-$1FFF, leaving $0000-$0FFF', :aggregate_failures do
            expect(nina.ppu_read(0x1000)).to eq(9)
            expect(nina.ppu_read(0x1FFF)).to eq(9)
            expect(nina.ppu_read(0x0000)).to eq(0)
          end

          it 'keeps the value in PRG RAM too' do
            expect(nina.cpu_read(0x7FFF, 0x00)).to eq(9)
          end

          it 'catches the PPU up before switching' do
            expect(bank_while_catching_up).to eq([0])
          end
        end
      end
    end
  end

  describe '#mirroring' do
    subject(:nina) { described_class.new(cartridge) }

    let(:cartridge) do
      Cartridges.build(
        prg_rom: Array.new(32_768, 0xFF),
        chr_rom: Cartridges.numbered_banks(count: 16, size: 4_096),
        mirroring: :vertical
      )
    end

    context 'when a bank was selected' do
      before { nina.cpu_write(0x7FFE, 1) }

      it "keeps the header's mirroring" do
        expect(nina.mirroring).to eq(:vertical)
      end
    end
  end
end
