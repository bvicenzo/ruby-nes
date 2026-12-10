# frozen_string_literal: true

# MMC2, iNES mapper 9 (https://www.nesdev.org/wiki/MMC2): "CPU $8000-$9FFF: 8 KB switchable PRG ROM bank", "CPU
# $A000-$FFFF: Three 8 KB PRG ROM banks, fixed to the last three banks"; PRG RAM only on the PlayChoice version, so none
# here. Registers by 4 KiB: $A000 `xxxx PPPP` the PRG bank; $B000 and $C000 `xxxC CCCC` the 4 KiB CHR bank at PPU
# $0000 while latch 0 holds $FD and $FE; $D000 and $E000 the same at PPU $1000 for latch 1; $F000 bit 0 the mirroring,
# "0: vertical; 1: horizontal". "PPU reads $0FD8: latch 0 is set to $FD for subsequent reads", $0FE8 to $FE, $1FD8-$1FDF
# and $1FE8-$1FEF latch 1; "the latch is updated *after* either pattern table byte is fetched, so the switching tiles
# $FD or $FE themselves are drawn using the old CHR-bank". The latch's own rules are Mappers::ChrLatch's spec. Only
# reads flip a latch (plan 47, decision 3); both latches start at $FE and every register at 0 (decision 4).
#
# The PRG ROM is in numbered 8 KiB banks and the CHR ROM in numbered 4 KiB banks, so a read returns the number of the
# bank behind it. A bank register reaches 16 PRG banks and 32 CHR banks: the examples of a register's ignored bits use
# twice as much ROM, where the bits would otherwise select another bank.
RSpec.describe Ruby::Nes::Mappers::Mmc2 do
  describe '#cpu_read' do
    subject(:board) { described_class.new(cartridge) }

    # 128 KiB of PRG ROM in sixteen numbered 8 KiB banks; 128 KiB of CHR ROM.
    let(:cartridge) do
      Cartridges.build(
        prg_rom: Cartridges.numbered_banks(count: 16, size: 8_192),
        chr_rom: Cartridges.numbered_banks(count: 32, size: 4_096),
        mapper_number: 9
      )
    end

    context 'when the address is in $6000-$7FFF' do
      it 'returns the data bus untouched' do
        expect(board.cpu_read(0x6000, 0x5A)).to eq(0x5A)
      end
    end

    context 'when the address is in PRG ROM' do
      context 'and it is in $8000-$9FFF' do
        it 'returns the first bank' do
          expect(board.cpu_read(0x9FFF, 0x5A)).to eq(0)
        end
      end

      context 'and it is in $A000-$BFFF' do
        it 'returns the third-last bank' do
          expect(board.cpu_read(0xA000, 0x5A)).to eq(13)
        end
      end

      context 'and it is in $C000-$DFFF' do
        it 'returns the second-last bank' do
          expect(board.cpu_read(0xC000, 0x5A)).to eq(14)
        end
      end

      context 'and it is in $E000-$FFFF' do
        it 'returns the last bank' do
          expect(board.cpu_read(0xFFFF, 0x5A)).to eq(15)
        end
      end
    end
  end

  describe '#cpu_write' do
    context 'when the address is in $8000-$9FFF' do
      subject(:board) { described_class.new(cartridge) }

      # 128 KiB of PRG ROM in numbered 8 KiB banks; 128 KiB of CHR ROM in numbered 4 KiB banks.
      let(:cartridge) do
        Cartridges.build(
          prg_rom: Cartridges.numbered_banks(count: 16, size: 8_192),
          chr_rom: Cartridges.numbered_banks(count: 32, size: 4_096),
          mapper_number: 9
        )
      end

      before { board.cpu_write(0x9FFF, 5) }

      it 'leaves the banks as they were', :aggregate_failures do
        expect(board.cpu_read(0x8000, 0x5A)).to eq(0)
        expect(board.ppu_read(0x0000)).to eq(0)
        expect(board.ppu_read(0x1000)).to eq(0)
      end
    end

    context 'when the address is in $A000-$AFFF' do
      context 'but bits 7-4 are set' do
        subject(:board) { described_class.new(cartridge) }

        # 256 KiB of PRG ROM in thirty-two numbered 8 KiB banks: $F3 would select bank 19 of them.
        let(:cartridge) do
          Cartridges.build(
            prg_rom: Cartridges.numbered_banks(count: 32, size: 8_192),
            chr_rom: Cartridges.numbered_banks(count: 32, size: 4_096),
            mapper_number: 9
          )
        end

        before { board.cpu_write(0xA000, 0xF3) }

        it 'selects the bank of bits 3-0 only' do
          expect(board.cpu_read(0x8000, 0x5A)).to eq(3)
        end
      end

      context 'and only bits 3-0 are set' do
        subject(:board) { described_class.new(cartridge) }

        # 128 KiB of PRG ROM in numbered 8 KiB banks.
        let(:cartridge) do
          Cartridges.build(
            prg_rom: Cartridges.numbered_banks(count: 16, size: 8_192),
            chr_rom: Cartridges.numbered_banks(count: 32, size: 4_096),
            mapper_number: 9
          )
        end

        before { board.cpu_write(0xAFFF, 7) }

        it 'shows that bank at $8000, leaving $A000-$FFFF', :aggregate_failures do
          expect(board.cpu_read(0x9FFF, 0x5A)).to eq(7)
          expect(board.cpu_read(0xA000, 0x5A)).to eq(13)
          expect(board.cpu_read(0xC000, 0x5A)).to eq(14)
          expect(board.cpu_read(0xE000, 0x5A)).to eq(15)
        end
      end
    end

    context 'when the address is in $B000-$BFFF' do
      context 'but bits 7-5 are set' do
        subject(:board) { described_class.new(cartridge) }

        # 256 KiB of CHR ROM in sixty-four numbered 4 KiB banks: $E5 would select bank 37 of them.
        let(:cartridge) do
          Cartridges.build(
            prg_rom: Cartridges.numbered_banks(count: 16, size: 8_192),
            chr_rom: Cartridges.numbered_banks(count: 64, size: 4_096),
            mapper_number: 9
          )
        end

        # $0FD8 puts latch 0 on $FD.
        before do
          board.cpu_write(0xB000, 0xE5)
          board.ppu_read(0x0FD8)
        end

        it 'selects the bank of bits 4-0 only' do
          expect(board.ppu_read(0x0000)).to eq(5)
        end
      end

      context 'and only bits 4-0 are set' do
        subject(:board) { described_class.new(cartridge) }

        # 128 KiB of CHR ROM in numbered 4 KiB banks.
        let(:cartridge) do
          Cartridges.build(
            prg_rom: Cartridges.numbered_banks(count: 16, size: 8_192),
            chr_rom: Cartridges.numbered_banks(count: 32, size: 4_096),
            mapper_number: 9
          )
        end

        # $0FD8 puts latch 0 on $FD.
        before do
          board.cpu_write(0xBFFF, 9)
          board.ppu_read(0x0FD8)
        end

        it 'shows that bank at $0000-$0FFF once latch 0 holds $FD, leaving $1000-$1FFF', :aggregate_failures do
          expect(board.ppu_read(0x0FFF)).to eq(9)
          expect(board.ppu_read(0x1000)).to eq(0)
        end
      end
    end

    context 'when the address is in $C000-$CFFF' do
      context 'but bits 7-5 are set' do
        subject(:board) { described_class.new(cartridge) }

        # 256 KiB of CHR ROM in sixty-four numbered 4 KiB banks: $E5 would select bank 37 of them.
        let(:cartridge) do
          Cartridges.build(
            prg_rom: Cartridges.numbered_banks(count: 16, size: 8_192),
            chr_rom: Cartridges.numbered_banks(count: 64, size: 4_096),
            mapper_number: 9
          )
        end

        before { board.cpu_write(0xC000, 0xE5) }

        it 'selects the bank of bits 4-0 only' do
          expect(board.ppu_read(0x0000)).to eq(5)
        end
      end

      context 'and only bits 4-0 are set' do
        subject(:board) { described_class.new(cartridge) }

        # 128 KiB of CHR ROM in numbered 4 KiB banks.
        let(:cartridge) do
          Cartridges.build(
            prg_rom: Cartridges.numbered_banks(count: 16, size: 8_192),
            chr_rom: Cartridges.numbered_banks(count: 32, size: 4_096),
            mapper_number: 9
          )
        end

        # Latch 0 holds $FE since power-up.
        before { board.cpu_write(0xCFFF, 9) }

        it 'shows that bank at $0000-$0FFF, leaving $1000-$1FFF', :aggregate_failures do
          expect(board.ppu_read(0x0FFF)).to eq(9)
          expect(board.ppu_read(0x1000)).to eq(0)
        end
      end
    end

    context 'when the address is in $D000-$DFFF' do
      context 'but bits 7-5 are set' do
        subject(:board) { described_class.new(cartridge) }

        # 256 KiB of CHR ROM in sixty-four numbered 4 KiB banks: $E5 would select bank 37 of them.
        let(:cartridge) do
          Cartridges.build(
            prg_rom: Cartridges.numbered_banks(count: 16, size: 8_192),
            chr_rom: Cartridges.numbered_banks(count: 64, size: 4_096),
            mapper_number: 9
          )
        end

        # $1FD8 puts latch 1 on $FD.
        before do
          board.cpu_write(0xD000, 0xE5)
          board.ppu_read(0x1FD8)
        end

        it 'selects the bank of bits 4-0 only' do
          expect(board.ppu_read(0x1000)).to eq(5)
        end
      end

      context 'and only bits 4-0 are set' do
        subject(:board) { described_class.new(cartridge) }

        # 128 KiB of CHR ROM in numbered 4 KiB banks.
        let(:cartridge) do
          Cartridges.build(
            prg_rom: Cartridges.numbered_banks(count: 16, size: 8_192),
            chr_rom: Cartridges.numbered_banks(count: 32, size: 4_096),
            mapper_number: 9
          )
        end

        # $1FD8 puts latch 1 on $FD.
        before do
          board.cpu_write(0xDFFF, 9)
          board.ppu_read(0x1FD8)
        end

        it 'shows that bank at $1000-$1FFF once latch 1 holds $FD, leaving $0000-$0FFF', :aggregate_failures do
          expect(board.ppu_read(0x1FFF)).to eq(9)
          expect(board.ppu_read(0x0000)).to eq(0)
        end
      end
    end

    context 'when the address is in $E000-$EFFF' do
      context 'but bits 7-5 are set' do
        subject(:board) { described_class.new(cartridge) }

        # 256 KiB of CHR ROM in sixty-four numbered 4 KiB banks: $E5 would select bank 37 of them.
        let(:cartridge) do
          Cartridges.build(
            prg_rom: Cartridges.numbered_banks(count: 16, size: 8_192),
            chr_rom: Cartridges.numbered_banks(count: 64, size: 4_096),
            mapper_number: 9
          )
        end

        before { board.cpu_write(0xE000, 0xE5) }

        it 'selects the bank of bits 4-0 only' do
          expect(board.ppu_read(0x1000)).to eq(5)
        end
      end

      context 'and only bits 4-0 are set' do
        subject(:board) { described_class.new(cartridge) }

        # 128 KiB of CHR ROM in numbered 4 KiB banks.
        let(:cartridge) do
          Cartridges.build(
            prg_rom: Cartridges.numbered_banks(count: 16, size: 8_192),
            chr_rom: Cartridges.numbered_banks(count: 32, size: 4_096),
            mapper_number: 9
          )
        end

        # Latch 1 holds $FE since power-up.
        before { board.cpu_write(0xEFFF, 9) }

        it 'shows that bank at $1000-$1FFF, leaving $0000-$0FFF', :aggregate_failures do
          expect(board.ppu_read(0x1FFF)).to eq(9)
          expect(board.ppu_read(0x0000)).to eq(0)
        end
      end
    end
  end

  describe '#ppu_read' do
    subject(:board) { described_class.new(cartridge) }

    # 128 KiB of CHR ROM in thirty-two numbered 4 KiB banks.
    let(:cartridge) do
      Cartridges.build(
        prg_rom: Cartridges.numbered_banks(count: 16, size: 8_192),
        chr_rom: Cartridges.numbered_banks(count: 32, size: 4_096),
        mapper_number: 9
      )
    end

    context 'when the address is in $0000-$0FFF' do
      context 'and it is not a trigger' do
        it 'returns the byte of 4 KiB bank 0' do
          expect(board.ppu_read(0x0FFF)).to eq(0)
        end
      end

      context 'and it is a later row of tile $FD in plane 1' do
        # Latch 0 holds $FE (bank 3); its $FD register holds bank 5.
        before do
          board.cpu_write(0xC000, 3)
          board.cpu_write(0xB000, 5)
        end

        it 'returns the byte through the bank in use' do
          expect(board.ppu_read(0x0FDF)).to eq(3)
        end

        it 'keeps the bank $0000-$0FFF shows' do
          board.ppu_read(0x0FDF)
          expect(board.ppu_read(0x0000)).to eq(3)
        end
      end

      context 'and it is the first row of tile $FD in plane 1' do
        # Latch 0 holds $FE (bank 3); its $FD register holds bank 5.
        before do
          board.cpu_write(0xC000, 3)
          board.cpu_write(0xB000, 5)
        end

        it 'returns the byte through the bank in use' do
          expect(board.ppu_read(0x0FD8)).to eq(3)
        end

        it "then shows latch 0's $FD bank at $0000-$0FFF, leaving $1000-$1FFF", :aggregate_failures do
          board.ppu_read(0x0FD8)
          expect(board.ppu_read(0x0000)).to eq(5)
          expect(board.ppu_read(0x1000)).to eq(0)
        end
      end
    end

    context 'when the address is in $1000-$1FFF' do
      context 'and it is not a trigger' do
        it 'returns the byte of 4 KiB bank 0' do
          expect(board.ppu_read(0x1000)).to eq(0)
        end
      end

      context 'and it is the last row of tile $FD in plane 1' do
        # Latch 1 holds $FE (bank 3); its $FD register holds bank 5.
        before do
          board.cpu_write(0xE000, 3)
          board.cpu_write(0xD000, 5)
        end

        it 'returns the byte through the bank in use' do
          expect(board.ppu_read(0x1FDF)).to eq(3)
        end

        it "then shows latch 1's $FD bank at $1000-$1FFF, leaving $0000-$0FFF", :aggregate_failures do
          board.ppu_read(0x1FDF)
          expect(board.ppu_read(0x1000)).to eq(5)
          expect(board.ppu_read(0x0000)).to eq(0)
        end
      end
    end

    # A save state carries the board without its ROM (plan 35, decision 1): Marshal keeps the latches and the windows
    # they select in one dump.
    context 'when the board was restored from a save state' do
      let(:restored_board) { Marshal.load(Marshal.dump(board)) }

      # Latch 0 holds $FE (bank 3); its $FD register holds bank 5.
      before do
        board.cpu_write(0xC000, 3)
        board.cpu_write(0xB000, 5)
        restored_board.reattach_rom(cartridge)
      end

      it 'switches the bank its reads go through on a trigger', :aggregate_failures do
        expect(restored_board.ppu_read(0x0FD8)).to eq(3)
        expect(restored_board.ppu_read(0x0000)).to eq(5)
      end
    end
  end

  describe '#ppu_write' do
    context 'when the address is the first row of tile $FD in plane 1' do
      subject(:board) { described_class.new(cartridge) }

      # 128 KiB of CHR ROM in numbered 4 KiB banks.
      let(:cartridge) do
        Cartridges.build(
          prg_rom: Cartridges.numbered_banks(count: 16, size: 8_192),
          chr_rom: Cartridges.numbered_banks(count: 32, size: 4_096),
          mapper_number: 9
        )
      end

      # Latch 0 holds $FE (bank 3); its $FD register holds bank 5.
      before do
        board.cpu_write(0xC000, 3)
        board.cpu_write(0xB000, 5)
        board.ppu_write(0x0FD8, 0x77)
      end

      it 'leaves the banks as they were' do
        expect(board.ppu_read(0x0000)).to eq(3)
      end
    end
  end

  describe '#ppu_address' do
    context 'when the address is the first row of tile $FD in plane 1' do
      subject(:board) { described_class.new(cartridge) }

      # 128 KiB of CHR ROM in numbered 4 KiB banks.
      let(:cartridge) do
        Cartridges.build(
          prg_rom: Cartridges.numbered_banks(count: 16, size: 8_192),
          chr_rom: Cartridges.numbered_banks(count: 32, size: 4_096),
          mapper_number: 9
        )
      end

      # Latch 0 holds $FE (bank 3); its $FD register holds bank 5.
      before do
        board.cpu_write(0xC000, 3)
        board.cpu_write(0xB000, 5)
        board.ppu_address(0x0FD8)
      end

      it 'leaves the banks as they were' do
        expect(board.ppu_read(0x0000)).to eq(3)
      end
    end
  end

  describe '#mirroring' do
    context 'when $F000-$FFFF was never written' do
      subject(:board) { described_class.new(Cartridges.build(mapper_number: 9, mirroring: :horizontal)) }

      it "returns the header's" do
        expect(board.mirroring).to eq(:horizontal)
      end
    end

    context 'when $F000-$FFFF was written with bit 0 clear' do
      subject(:board) { described_class.new(Cartridges.build(mapper_number: 9, mirroring: :horizontal)) }

      # $FE: bit 0 clear, the others set.
      before { board.cpu_write(0xF000, 0xFE) }

      it 'returns vertical' do
        expect(board.mirroring).to eq(:vertical)
      end
    end

    context 'when $F000-$FFFF was written with bit 0 set' do
      subject(:board) { described_class.new(Cartridges.build(mapper_number: 9, mirroring: :vertical)) }

      before { board.cpu_write(0xFFFF, 0x01) }

      it 'returns horizontal' do
        expect(board.mirroring).to eq(:horizontal)
      end
    end
  end
end
