# frozen_string_literal: true

# The PPU's I/O latch "behaves as an 8-bit dynamic latch"; "At least one bit in this value decays after 3ms to 30ms"
# (https://www.nesdev.org/wiki/PPU_registers). Plan 45, decision 2: each bit decays 30 ms after it was last loaded,
# 161 079 dots of the NTSC PPU's 5 369 318 a second (https://www.nesdev.org/wiki/Cycle_reference_chart). A read loads
# only the bits it drives (ppu_open_bus's readme, https://github.com/christopherpow/nes-test-roms).
RSpec.describe Ruby::Nes::Ppu::IoLatch do
  describe '#value' do
    subject(:latch) { described_class.new(clock:) }

    let(:clock) { instance_double(Ruby::Nes::Ppu::DotClock) }

    context 'when nothing was loaded since power' do
      before { allow(clock).to receive(:elapsed_dots).and_return(1_000) }

      it 'is 0' do
        expect(latch.value).to eq(0x00)
      end
    end

    context 'when a bit was loaded with 1' do
      before do
        allow(clock).to receive(:elapsed_dots).and_return(1_000)
        latch.load(0x01, 0x01)
      end

      context 'and fewer than DECAY_DOTS dots have passed' do
        before { allow(clock).to receive(:elapsed_dots).and_return(1_000 + described_class::DECAY_DOTS - 1) }

        it 'reads the bit set' do
          expect(latch.value).to eq(0x01)
        end
      end

      context 'and exactly DECAY_DOTS dots have passed' do
        before { allow(clock).to receive(:elapsed_dots).and_return(1_000 + described_class::DECAY_DOTS) }

        it 'reads the bit set' do
          expect(latch.value).to eq(0x01)
        end
      end

      context 'and more than DECAY_DOTS dots have passed' do
        context 'and it was read before decaying' do
          before do
            allow(clock).to receive(:elapsed_dots).and_return(1_000 + described_class::DECAY_DOTS)
            latch.value
            allow(clock).to receive(:elapsed_dots).and_return(1_000 + described_class::DECAY_DOTS + 1)
          end

          it 'reads the bit clear' do
            expect(latch.value).to eq(0x00)
          end
        end

        context 'and it was never read' do
          before { allow(clock).to receive(:elapsed_dots).and_return(1_000 + described_class::DECAY_DOTS + 1) }

          it 'reads the bit clear' do
            expect(latch.value).to eq(0x00)
          end
        end
      end
    end

    context 'when two bits were loaded at different times' do
      context 'and only the earlier one is older than DECAY_DOTS' do
        before do
          allow(clock).to receive(:elapsed_dots).and_return(1_000)
          latch.load(0x80, 0x80)
          allow(clock).to receive(:elapsed_dots).and_return(2_000)
          latch.load(0x01, 0x01)
          allow(clock).to receive(:elapsed_dots).and_return(1_000 + described_class::DECAY_DOTS + 1)
        end

        it 'reads the earlier one clear and the later one set' do
          expect(latch.value).to eq(0x01)
        end
      end
    end
  end

  describe '#load' do
    subject(:latch) { described_class.new(clock:) }

    let(:clock) { instance_double(Ruby::Nes::Ppu::DotClock) }

    context 'when the mask covers a bit the latch holds set' do
      before do
        allow(clock).to receive(:elapsed_dots).and_return(1_000)
        latch.load(0x20, 0xFF)
      end

      context 'and the value has it clear' do
        it 'clears the bit' do
          latch.load(0x00, 0xE0)
          expect(latch.value).to eq(0x00)
        end
      end

      context 'and the value has it set' do
        context 'and the first load is older than DECAY_DOTS' do
          before { allow(clock).to receive(:elapsed_dots).and_return(1_000 + described_class::DECAY_DOTS) }

          it 'keeps the bit set' do
            latch.load(0x20, 0xE0)
            allow(clock).to receive(:elapsed_dots).and_return(1_000 + described_class::DECAY_DOTS + 1)
            expect(latch.value).to eq(0x20)
          end
        end
      end
    end

    context 'when the mask leaves a bit out' do
      context 'and the value has it set' do
        before { allow(clock).to receive(:elapsed_dots).and_return(1_000) }

        it 'keeps the bit clear' do
          latch.load(0xFF, 0x3F)
          expect(latch.value).to eq(0x3F)
        end
      end

      context 'and the latch holds it set' do
        before do
          allow(clock).to receive(:elapsed_dots).and_return(1_000)
          latch.load(0x80, 0xFF)
        end

        context 'and it is still within DECAY_DOTS' do
          it 'keeps the bit set' do
            allow(clock).to receive(:elapsed_dots).and_return(2_000)
            latch.load(0x00, 0x3F)
            expect(latch.value).to eq(0x80)
          end
        end

        context 'and its first load is older than DECAY_DOTS' do
          it 'reads the bit clear' do
            allow(clock).to receive(:elapsed_dots).and_return(2_000)
            latch.load(0x00, 0x3F)
            allow(clock).to receive(:elapsed_dots).and_return(1_000 + described_class::DECAY_DOTS + 1)
            expect(latch.value).to eq(0x00)
          end
        end
      end
    end
  end
end
