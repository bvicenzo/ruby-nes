# frozen_string_literal: true

# The boards' own specs prove which banks each one shows; here the windows are selected by hand.
RSpec.describe Ruby::Nes::Mappers::PrgMemory do
  describe '#cpu_read' do
    context 'when the address is below PRG RAM' do
      subject(:prg_memory) { described_class.new(Array.new(16_384, 0xEA), ram: true, battery: false) }

      context 'and it is $4020' do
        it 'returns the data bus value' do
          expect(prg_memory.cpu_read(0x4020, 0x5A)).to eq(0x5A)
        end
      end

      context 'and it is $5FFF' do
        it 'returns the data bus value' do
          expect(prg_memory.cpu_read(0x5FFF, 0x5A)).to eq(0x5A)
        end
      end
    end

    context 'when the address is in the PRG RAM range' do
      context 'but there is no PRG RAM' do
        subject(:prg_memory) { described_class.new(Array.new(16_384, 0xEA), ram: false, battery: false) }

        context 'and it is $6000' do
          it 'returns the data bus value' do
            expect(prg_memory.cpu_read(0x6000, 0x5A)).to eq(0x5A)
          end
        end

        context 'and it is $7FFF' do
          it 'returns the data bus value' do
            expect(prg_memory.cpu_read(0x7FFF, 0x5A)).to eq(0x5A)
          end
        end
      end

      context 'and there is PRG RAM' do
        subject(:prg_memory) { described_class.new(Array.new(16_384, 0xEA), ram: true, battery: false) }

        context 'but it is off' do
          before do
            prg_memory.write_ram(0x6000, 0x77)
            prg_memory.enable_ram(false)
          end

          it 'returns the data bus value' do
            expect(prg_memory.cpu_read(0x6000, 0x5A)).to eq(0x5A)
          end
        end

        context 'and it is on' do
          context 'but nothing was written' do
            it 'returns zero' do
              expect(prg_memory.cpu_read(0x6000, 0x5A)).to eq(0x00)
            end
          end

          context 'and the address was written' do
            before do
              prg_memory.write_ram(0x6000, 0x11)
              prg_memory.write_ram(0x7FFF, 0x22)
            end

            it 'returns the byte written there', :aggregate_failures do
              expect(prg_memory.cpu_read(0x6000, 0x5A)).to eq(0x11)
              expect(prg_memory.cpu_read(0x7FFF, 0x5A)).to eq(0x22)
            end
          end
        end
      end
    end

    # Sixteen 8 KiB banks, each byte holding its bank's number, and another bank in each window.
    context 'when the address is in PRG ROM' do
      subject(:prg_memory) do
        described_class.new(Cartridges.numbered_banks(count: 16, size: 8_192), ram: true, battery: false)
      end

      before do
        prg_memory.select_bank(0x8000, 3, 8_192)
        prg_memory.select_bank(0xA000, 9, 8_192)
        prg_memory.select_bank(0xC000, 14, 8_192)
        prg_memory.select_bank(0xE000, 6, 8_192)
      end

      context 'and it is in the first window' do
        it 'returns a byte of the bank shown there', :aggregate_failures do
          expect(prg_memory.cpu_read(0x8000, 0x5A)).to eq(3)
          expect(prg_memory.cpu_read(0x9FFF, 0x5A)).to eq(3)
        end
      end

      context 'and it is in the second window' do
        it 'returns a byte of the bank shown there', :aggregate_failures do
          expect(prg_memory.cpu_read(0xA000, 0x5A)).to eq(9)
          expect(prg_memory.cpu_read(0xBFFF, 0x5A)).to eq(9)
        end
      end

      context 'and it is in the third window' do
        it 'returns a byte of the bank shown there', :aggregate_failures do
          expect(prg_memory.cpu_read(0xC000, 0x5A)).to eq(14)
          expect(prg_memory.cpu_read(0xDFFF, 0x5A)).to eq(14)
        end
      end

      context 'and it is in the fourth window' do
        it 'returns a byte of the bank shown there', :aggregate_failures do
          expect(prg_memory.cpu_read(0xE000, 0x5A)).to eq(6)
          expect(prg_memory.cpu_read(0xFFFF, 0x5A)).to eq(6)
        end
      end
    end
  end

  describe '#write_ram' do
    context 'when the address is below PRG RAM' do
      subject(:prg_memory) { described_class.new(Array.new(16_384, 0xEA), ram: true, battery: false) }

      before { prg_memory.write_ram(0x5FFF, 0x77) }

      it 'leaves PRG RAM unchanged' do
        expect(prg_memory.cpu_read(0x7FFF, 0x5A)).to eq(0x00)
      end
    end

    context 'when the address is in the PRG RAM range' do
      context 'but there is no PRG RAM' do
        subject(:prg_memory) { described_class.new(Array.new(16_384, 0xEA), ram: false, battery: false) }

        before { prg_memory.write_ram(0x6000, 0x77) }

        it 'keeps reading the data bus value there' do
          expect(prg_memory.cpu_read(0x6000, 0x5A)).to eq(0x5A)
        end
      end

      context 'and there is PRG RAM' do
        subject(:prg_memory) { described_class.new(Array.new(16_384, 0xEA), ram: true, battery: false) }

        context 'but it is off' do
          before do
            prg_memory.write_ram(0x6000, 0x11)
            prg_memory.enable_ram(false)
            prg_memory.write_ram(0x6000, 0x77)
            prg_memory.enable_ram(true)
          end

          it 'leaves the byte as it was' do
            expect(prg_memory.cpu_read(0x6000, 0x5A)).to eq(0x11)
          end
        end

        context 'and it is on' do
          before { prg_memory.write_ram(0x6001, 0x77) }

          it 'changes that byte only', :aggregate_failures do
            expect(prg_memory.cpu_read(0x6000, 0x5A)).to eq(0x00)
            expect(prg_memory.cpu_read(0x6001, 0x5A)).to eq(0x77)
            expect(prg_memory.cpu_read(0x6002, 0x5A)).to eq(0x00)
          end
        end
      end
    end
  end

  # How a bank fills its windows and wraps around the memory is BankWindows'.
  describe '#select_bank' do
    subject(:prg_memory) do
      described_class.new(Cartridges.numbered_banks(count: 16, size: 8_192), ram: false, battery: false)
    end

    before do
      prg_memory.select_bank(0x8000, 0, 32_768)
      prg_memory.select_bank(0xA000, 7, 8_192)
    end

    it 'shows the bank from the address on, leaving the other windows', :aggregate_failures do
      expect(prg_memory.cpu_read(0x8000, 0x5A)).to eq(0)
      expect(prg_memory.cpu_read(0xA000, 0x5A)).to eq(7)
      expect(prg_memory.cpu_read(0xC000, 0x5A)).to eq(2)
      expect(prg_memory.cpu_read(0xE000, 0x5A)).to eq(3)
    end
  end

  describe '#last_bank' do
    subject(:prg_memory) { described_class.new(Array.new(65_536, 0xEA), ram: false, battery: false) }

    it 'is the number of the last bank of that size in PRG ROM' do
      expect(prg_memory.last_bank(16_384)).to eq(3)
    end
  end

  describe '#battery_ram' do
    context 'when there is no PRG RAM' do
      subject(:prg_memory) { described_class.new(Array.new(16_384, 0xEA), ram: false, battery: true) }

      it 'is nil' do
        expect(prg_memory.battery_ram).to be_nil
      end
    end

    context 'when there is PRG RAM' do
      context 'but no battery' do
        subject(:prg_memory) { described_class.new(Array.new(16_384, 0xEA), ram: true, battery: false) }

        it 'is nil' do
          expect(prg_memory.battery_ram).to be_nil
        end
      end

      context 'and a battery' do
        subject(:prg_memory) { described_class.new(Array.new(16_384, 0xEA), ram: true, battery: true) }

        before do
          prg_memory.write_ram(0x6000, 0x11)
          prg_memory.write_ram(0x7FFF, 0x22)
        end

        context 'and the RAM is off' do
          before { prg_memory.enable_ram(false) }

          it 'is the 8 KiB written while it was on' do
            expect(prg_memory.battery_ram).to eq([0x11, *Array.new(8_190, 0x00), 0x22])
          end
        end

        context 'and the RAM is on' do
          it 'is the 8 KiB written, $6000 first and $7FFF last' do
            expect(prg_memory.battery_ram).to eq([0x11, *Array.new(8_190, 0x00), 0x22])
          end

          it 'is a copy: changing it changes nothing the CPU reads' do
            prg_memory.battery_ram[0] = 0x99

            expect(prg_memory.cpu_read(0x6000, 0x5A)).to eq(0x11)
          end
        end
      end
    end
  end

  describe '#battery_ram=' do
    subject(:prg_memory) { described_class.new(Array.new(16_384, 0xEA), ram: true, battery: true) }

    context 'when the bytes are not 8 KiB' do
      before { prg_memory.write_ram(0x6000, 0x44) }

      it 'raises ArgumentError, leaving PRG RAM as it was', :aggregate_failures do
        expect { prg_memory.battery_ram = Array.new(8_191, 0x11) }.to raise_error(ArgumentError, /8191.*8192/)
        expect(prg_memory.battery_ram).to eq([0x44, *Array.new(8_191, 0x00)])
      end
    end

    context 'when the bytes are 8 KiB' do
      let(:save) { [0x11, *Array.new(8_190, 0x00), 0x22] }

      it 'puts the bytes where the CPU reads $6000-$7FFF', :aggregate_failures do
        prg_memory.battery_ram = save

        expect(prg_memory.cpu_read(0x6000, 0x5A)).to eq(0x11)
        expect(prg_memory.cpu_read(0x6001, 0x5A)).to eq(0x00)
        expect(prg_memory.cpu_read(0x7FFF, 0x5A)).to eq(0x22)
      end

      it 'copies them: changing the given array afterwards changes nothing the CPU reads' do
        prg_memory.battery_ram = save
        save[0] = 0x99

        expect(prg_memory.cpu_read(0x6000, 0x5A)).to eq(0x11)
      end

      it 'lets the CPU write over a loaded byte' do
        prg_memory.battery_ram = save
        prg_memory.write_ram(0x6000, 0x33)

        expect(prg_memory.cpu_read(0x6000, 0x5A)).to eq(0x33)
      end
    end
  end

  # A save state carries the memory without the PRG ROM, which the game already has (plan 35, decision 1): 256 KiB here,
  # so a dump that kept it would be hundreds of KiB.
  describe '#marshal_dump' do
    subject(:prg_memory) do
      described_class.new(Cartridges.numbered_banks(count: 16, size: 16_384), ram: true, battery: false)
    end

    it 'leaves the PRG ROM out' do
      expect(Marshal.dump(prg_memory).bytesize).to be < 65_536
    end
  end

  describe '#reattach_rom' do
    subject(:prg_memory) { described_class.new(prg_rom, ram: true, battery: false) }

    let(:prg_rom) { Cartridges.numbered_banks(count: 4, size: 8_192) }
    let(:restored_memory) { Marshal.load(Marshal.dump(prg_memory)) }

    before do
      prg_memory.select_bank(0xE000, 3, 8_192)
      prg_memory.write_ram(0x6000, 0x42)
      restored_memory.reattach_rom(prg_rom)
    end

    it 'reads as the memory dumped', :aggregate_failures do
      expect(restored_memory.cpu_read(0x8000, 0x5A)).to eq(0)
      expect(restored_memory.cpu_read(0xE000, 0x5A)).to eq(3)
      expect(restored_memory.cpu_read(0x6000, 0x5A)).to eq(0x42)
    end

    it 'shows the banks selected afterwards' do
      restored_memory.select_bank(0x8000, 2, 8_192)

      expect(restored_memory.cpu_read(0x8000, 0x5A)).to eq(2)
    end

    it 'keeps the instance variables in the order of a new memory' do
      expect(restored_memory.instance_variables)
        .to eq(described_class.new(prg_rom, ram: true, battery: false).instance_variables)
    end
  end
end
