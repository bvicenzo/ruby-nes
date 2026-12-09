# frozen_string_literal: true

# PPUDATA (https://www.nesdev.org/wiki/PPU_registers): reads return "the contents of an internal read buffer", which
# starts at $00 and is cleared by the PPU's reset signal (https://www.nesdev.org/wiki/PPU_power_up_state); palette data
# "is returned immediately instead of going to the internal read buffer", with "PPU open bus in the top 2 bits",
# greyscale "bitwise ANDing the color with $30", while "a normal read from PPU memory at the specified address,
# "underneath" the palette data" fills the buffer (plan 11, decision 8: the nametable byte $1000 below). "After access,
# the video memory address will increment by an amount determined by bit 2 of $2000"; "The highest bit [of v] is unused
# for access through $2007" (https://www.nesdev.org/wiki/PPU_scrolling); during rendering the access updates v another
# way. Outside rendering the PPU's address bus shows v, so moving v can clock a board that watches A12: MMC3 "by writing
# to $2006" (https://www.nesdev.org/wiki/MMC3), and mmc3_test_2's 3-A12_clocking by a PPUDATA read or write that takes
# v from $0FFF to $1000 (plan 21, decision 1).
RSpec.describe Ruby::Nes::Ppu::DataPort do
  describe '#read' do
    context 'when the address is below the palette' do
      subject(:data_port) { described_class.new(bus:, scroll_registers:, frame_timing:) }

      let(:latch) { Ruby::Nes::Ppu::IoLatch.new(clock:) }
      let(:clock) { instance_double(Ruby::Nes::Ppu::DotClock, elapsed_dots: 0) }

      let(:bus) { instance_double(Ruby::Nes::PpuBus, place_address: nil) }
      let(:frame_timing) { instance_double(Ruby::Nes::Ppu::FrameTiming, rendering_in_progress?: false) }

      context 'and nothing was read before' do
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x2005) }

        before { allow(bus).to receive(:read).with(0x2005).and_return(0x5A) }

        it 'returns 0' do
          expect(data_port.read(latch)).to eq(0x00)
        end
      end

      context 'and a byte was read before' do
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x2005) }

        before do
          allow(bus).to receive(:read).with(0x2005).and_return(0x5A)
          allow(bus).to receive(:read).with(0x2006).and_return(0xA5)
          data_port.read(latch)
        end

        it 'returns the byte the previous read buffered' do
          expect(data_port.read(latch)).to eq(0x5A)
        end
      end

      context 'and it is $3EFF' do
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x3EFF) }

        before { allow(bus).to receive(:read).with(0x3EFF).and_return(0x5A) }

        it 'returns the buffer, not the byte at $3EFF' do
          expect(data_port.read(latch)).to eq(0x00)
        end
      end

      context 'and the latch was loaded long before the read' do
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x2005) }

        before do
          allow(bus).to receive(:read).with(0x2005).and_return(0x5A)
          allow(bus).to receive(:read).with(0x2006).and_return(0xA5)
          latch.load(0xFF, 0xFF)
          data_port.read(latch)
          allow(clock).to receive(:elapsed_dots).and_return(1_000)
          data_port.read(latch)
          allow(clock).to receive(:elapsed_dots).and_return(Ruby::Nes::Ppu::IoLatch::DECAY_DOTS + 1)
        end

        it 'refreshes all 8 bits of the latch' do
          expect(latch.value).to eq(0x5A)
        end
      end
    end

    context 'when the address is in the palette' do
      subject(:data_port) { described_class.new(bus:, scroll_registers:, frame_timing:, greyscale:) }

      let(:latch) { Ruby::Nes::Ppu::IoLatch.new(clock:) }
      let(:clock) { instance_double(Ruby::Nes::Ppu::DotClock, elapsed_dots: 0) }

      let(:bus) { instance_double(Ruby::Nes::PpuBus, place_address: nil) }
      let(:frame_timing) { instance_double(Ruby::Nes::Ppu::FrameTiming, rendering_in_progress?: false) }

      context 'and it is $3F00' do
        let(:greyscale) { false }
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x3F00) }

        before do
          allow(bus).to receive(:read).with(0x3F00).and_return(0x2C)
          allow(bus).to receive(:read).with(0x2F00).and_return(0x77)
        end

        it 'returns the colour at once' do
          expect(data_port.read(latch)).to eq(0x2C)
        end
      end

      context 'and greyscale is off' do
        let(:greyscale) { false }
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x3F1F) }

        before do
          allow(bus).to receive(:read).with(0x3F1F).and_return(0x2C)
          allow(bus).to receive(:read).with(0x2F1F).and_return(0x77)
          latch.load(0xBF, 0xFF)
        end

        it 'returns the colour with bits 7-6 of the open bus' do
          expect(data_port.read(latch)).to eq(0xAC)
        end
      end

      context 'and greyscale is on' do
        let(:greyscale) { true }
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x3F1F) }

        before do
          allow(bus).to receive(:read).with(0x3F1F).and_return(0x2C)
          allow(bus).to receive(:read).with(0x2F1F).and_return(0x77)
          latch.load(0xBF, 0xFF)
        end

        it "returns the colour's bits 5-4 with bits 7-6 of the open bus" do
          expect(data_port.read(latch)).to eq(0xA0)
        end
      end

      context 'and the next read is below the palette' do
        let(:greyscale) { false }
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x3FFF) }

        before do
          allow(bus).to receive(:read).with(0x3FFF).and_return(0x2C)
          allow(bus).to receive(:read).with(0x2FFF).and_return(0x77)
          allow(bus).to receive(:read).with(0x0000).and_return(0x11)
          data_port.read(latch)
        end

        it 'returns the nametable byte underneath the palette' do
          expect(data_port.read(latch)).to eq(0x77)
        end
      end

      context 'and bits 7-6 of the latch were loaded long before the read' do
        let(:greyscale) { false }
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x3F00) }

        before do
          allow(bus).to receive(:read).with(0x3F00).and_return(0x2C)
          allow(bus).to receive(:read).with(0x2F00).and_return(0x77)
          latch.load(0xFF, 0xFF)
          allow(clock).to receive(:elapsed_dots).and_return(1_000)
          data_port.read(latch)
          allow(clock).to receive(:elapsed_dots).and_return(Ruby::Nes::Ppu::IoLatch::DECAY_DOTS + 1)
        end

        it 'refreshes only bits 5-0 of the latch' do
          expect(latch.value).to eq(0x2C)
        end
      end
    end

    context 'when v has its fifteenth bit set' do
      subject(:data_port) { described_class.new(bus:, scroll_registers:, frame_timing:) }

      let(:latch) { Ruby::Nes::Ppu::IoLatch.new(clock:) }
      let(:clock) { instance_double(Ruby::Nes::Ppu::DotClock, elapsed_dots: 0) }

      let(:bus) { instance_double(Ruby::Nes::PpuBus, place_address: nil) }
      let(:frame_timing) { instance_double(Ruby::Nes::Ppu::FrameTiming, rendering_in_progress?: false) }
      let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x6005) }

      before do
        allow(bus).to receive(:read).with(0x2005).and_return(0x5A)
        allow(bus).to receive(:read).with(0x2006).and_return(0xA5)
        data_port.read(latch)
      end

      it 'reads the address in its low 14 bits' do
        expect(data_port.read(latch)).to eq(0x5A)
      end
    end

    context 'when rendering is not in progress' do
      let(:frame_timing) { instance_double(Ruby::Nes::Ppu::FrameTiming, rendering_in_progress?: false) }

      context 'and the increment is 1' do
        subject(:data_port) { described_class.new(bus:, scroll_registers:, frame_timing:) }

        let(:latch) { Ruby::Nes::Ppu::IoLatch.new(clock:) }
        let(:clock) { instance_double(Ruby::Nes::Ppu::DotClock, elapsed_dots: 0) }

        let(:bus) { instance_double(Ruby::Nes::PpuBus, read: 0x00, place_address: nil) }
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x2005) }

        it 'advances v by 1' do
          expect { data_port.read(latch) }.to change(scroll_registers, :vram_address).from(0x2005).to(0x2006)
        end

        it 'places the advanced v on the bus' do
          data_port.read(latch)
          expect(bus).to have_received(:place_address).with(0x2006)
        end
      end

      context 'and the increment is 32' do
        subject(:data_port) { described_class.new(bus:, scroll_registers:, frame_timing:, increment: 32) }

        let(:latch) { Ruby::Nes::Ppu::IoLatch.new(clock:) }
        let(:clock) { instance_double(Ruby::Nes::Ppu::DotClock, elapsed_dots: 0) }

        let(:bus) { instance_double(Ruby::Nes::PpuBus, read: 0x00, place_address: nil) }
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x2005) }

        it 'advances v by 32' do
          expect { data_port.read(latch) }.to change(scroll_registers, :vram_address).from(0x2005).to(0x2025)
        end

        it 'places the advanced v on the bus' do
          data_port.read(latch)
          expect(bus).to have_received(:place_address).with(0x2025)
        end
      end
    end

    # "triggering a coarse X increment and a Y increment simultaneously", "not affected by the status of the
    # increment bit" (https://www.nesdev.org/wiki/PPU_scrolling). v: fine Y 1, nametable 0, coarse Y 0, coarse X 5.
    context 'when rendering is in progress' do
      let(:frame_timing) { instance_double(Ruby::Nes::Ppu::FrameTiming, rendering_in_progress?: true) }

      context 'and the increment is 1' do
        subject(:data_port) { described_class.new(bus:, scroll_registers:, frame_timing:) }

        let(:latch) { Ruby::Nes::Ppu::IoLatch.new(clock:) }
        let(:clock) { instance_double(Ruby::Nes::Ppu::DotClock, elapsed_dots: 0) }

        let(:bus) { instance_double(Ruby::Nes::PpuBus, read: 0x00, place_address: nil) }
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x1005) }

        it 'increments coarse X and Y of v' do
          expect { data_port.read(latch) }.to change(scroll_registers, :vram_address).from(0x1005).to(0x2006)
        end

        it 'places nothing on the bus' do
          data_port.read(latch)
          expect(bus).not_to have_received(:place_address)
        end
      end

      context 'and the increment is 32' do
        subject(:data_port) { described_class.new(bus:, scroll_registers:, frame_timing:, increment: 32) }

        let(:latch) { Ruby::Nes::Ppu::IoLatch.new(clock:) }
        let(:clock) { instance_double(Ruby::Nes::Ppu::DotClock, elapsed_dots: 0) }

        let(:bus) { instance_double(Ruby::Nes::PpuBus, read: 0x00, place_address: nil) }
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x1005) }

        it 'increments coarse X and Y of v' do
          expect { data_port.read(latch) }.to change(scroll_registers, :vram_address).from(0x1005).to(0x2006)
        end

        it 'places nothing on the bus' do
          data_port.read(latch)
          expect(bus).not_to have_received(:place_address)
        end
      end
    end
  end

  describe '#write' do
    context 'when v holds a 14-bit address' do
      subject(:data_port) { described_class.new(bus:, scroll_registers:, frame_timing:) }

      let(:bus) { instance_double(Ruby::Nes::PpuBus, write: nil, place_address: nil) }
      let(:frame_timing) { instance_double(Ruby::Nes::Ppu::FrameTiming, rendering_in_progress?: false) }
      let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x2005) }

      before { data_port.write(0x5A) }

      it 'stores the byte at v' do
        expect(bus).to have_received(:write).with(0x2005, 0x5A)
      end
    end

    context 'when v has its fifteenth bit set' do
      subject(:data_port) { described_class.new(bus:, scroll_registers:, frame_timing:) }

      let(:bus) { instance_double(Ruby::Nes::PpuBus, write: nil, place_address: nil) }
      let(:frame_timing) { instance_double(Ruby::Nes::Ppu::FrameTiming, rendering_in_progress?: false) }
      let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x6005) }

      before { data_port.write(0x5A) }

      it 'stores the byte at the address in its low 14 bits' do
        expect(bus).to have_received(:write).with(0x2005, 0x5A)
      end
    end

    context 'when rendering is not in progress' do
      let(:frame_timing) { instance_double(Ruby::Nes::Ppu::FrameTiming, rendering_in_progress?: false) }

      context 'and the increment is 1' do
        subject(:data_port) { described_class.new(bus:, scroll_registers:, frame_timing:) }

        let(:bus) { instance_double(Ruby::Nes::PpuBus, write: nil, place_address: nil) }
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x2005) }

        it 'advances v by 1' do
          expect { data_port.write(0x5A) }.to change(scroll_registers, :vram_address).from(0x2005).to(0x2006)
        end

        it 'places the advanced v on the bus' do
          data_port.write(0x5A)
          expect(bus).to have_received(:place_address).with(0x2006)
        end
      end

      context 'and the increment is 32' do
        subject(:data_port) { described_class.new(bus:, scroll_registers:, frame_timing:, increment: 32) }

        let(:bus) { instance_double(Ruby::Nes::PpuBus, write: nil, place_address: nil) }
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x2005) }

        it 'advances v by 32' do
          expect { data_port.write(0x5A) }.to change(scroll_registers, :vram_address).from(0x2005).to(0x2025)
        end

        it 'places the advanced v on the bus' do
          data_port.write(0x5A)
          expect(bus).to have_received(:place_address).with(0x2025)
        end
      end
    end

    # "triggering a coarse X increment and a Y increment simultaneously", "not affected by the status of the
    # increment bit" (https://www.nesdev.org/wiki/PPU_scrolling). v: fine Y 1, nametable 0, coarse Y 0, coarse X 5.
    context 'when rendering is in progress' do
      let(:frame_timing) { instance_double(Ruby::Nes::Ppu::FrameTiming, rendering_in_progress?: true) }

      context 'and the increment is 1' do
        subject(:data_port) { described_class.new(bus:, scroll_registers:, frame_timing:) }

        let(:bus) { instance_double(Ruby::Nes::PpuBus, write: nil, place_address: nil) }
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x1005) }

        it 'increments coarse X and Y of v' do
          expect { data_port.write(0x5A) }.to change(scroll_registers, :vram_address).from(0x1005).to(0x2006)
        end

        it 'places nothing on the bus' do
          data_port.write(0x5A)
          expect(bus).not_to have_received(:place_address)
        end
      end

      context 'and the increment is 32' do
        subject(:data_port) { described_class.new(bus:, scroll_registers:, frame_timing:, increment: 32) }

        let(:bus) { instance_double(Ruby::Nes::PpuBus, write: nil, place_address: nil) }
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x1005) }

        it 'increments coarse X and Y of v' do
          expect { data_port.write(0x5A) }.to change(scroll_registers, :vram_address).from(0x1005).to(0x2006)
        end

        it 'places nothing on the bus' do
          data_port.write(0x5A)
          expect(bus).not_to have_received(:place_address)
        end
      end
    end
  end

  describe '#show_address' do
    context 'when rendering is in progress' do
      subject(:data_port) { described_class.new(bus:, scroll_registers:, frame_timing:) }

      let(:bus) { instance_double(Ruby::Nes::PpuBus, place_address: nil) }
      let(:frame_timing) { instance_double(Ruby::Nes::Ppu::FrameTiming, rendering_in_progress?: true) }
      let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x1005) }

      before { data_port.show_address }

      it 'places nothing on the bus' do
        expect(bus).not_to have_received(:place_address)
      end
    end

    context 'when rendering is not in progress' do
      context 'and v holds a 14-bit address' do
        subject(:data_port) { described_class.new(bus:, scroll_registers:, frame_timing:) }

        let(:bus) { instance_double(Ruby::Nes::PpuBus, place_address: nil) }
        let(:frame_timing) { instance_double(Ruby::Nes::Ppu::FrameTiming, rendering_in_progress?: false) }
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x1005) }

        before { data_port.show_address }

        it 'places v on the bus' do
          expect(bus).to have_received(:place_address).with(0x1005)
        end
      end

      context 'and v has its fifteenth bit set' do
        subject(:data_port) { described_class.new(bus:, scroll_registers:, frame_timing:) }

        let(:bus) { instance_double(Ruby::Nes::PpuBus, place_address: nil) }
        let(:frame_timing) { instance_double(Ruby::Nes::Ppu::FrameTiming, rendering_in_progress?: false) }
        let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x5005) }

        before { data_port.show_address }

        it 'places its low 14 bits on the bus' do
          expect(bus).to have_received(:place_address).with(0x1005)
        end
      end
    end
  end

  describe '#clear_read_buffer' do
    subject(:data_port) { described_class.new(bus:, scroll_registers:, frame_timing:) }

    let(:latch) { Ruby::Nes::Ppu::IoLatch.new(clock:) }
    let(:clock) { instance_double(Ruby::Nes::Ppu::DotClock, elapsed_dots: 0) }

    let(:bus) { instance_double(Ruby::Nes::PpuBus, place_address: nil) }
    let(:frame_timing) { instance_double(Ruby::Nes::Ppu::FrameTiming, rendering_in_progress?: false) }
    let(:scroll_registers) { Ruby::Nes::Ppu::ScrollRegisters.new(vram_address: 0x2005) }

    before do
      allow(bus).to receive(:read).with(0x2005).and_return(0x5A)
      allow(bus).to receive(:read).with(0x2006).and_return(0xA5)
      data_port.read(latch)
      data_port.clear_read_buffer
    end

    it 'makes the next read below the palette return 0' do
      expect(data_port.read(latch)).to eq(0x00)
    end
  end
end
