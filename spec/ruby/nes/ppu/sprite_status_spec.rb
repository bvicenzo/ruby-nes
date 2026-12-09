# frozen_string_literal: true

# PPUSTATUS (https://www.nesdev.org/wiki/PPU_registers): bit 5 is the "Sprite overflow flag", bit 6 the "Sprite 0 hit
# flag"; both stay set until they are "automatically cleared on dot 1 of the prerender scanline". The evaluation runs
# whole at dot 65 and tells the dot it reads the ninth sprite, from which the flag shows (plan 45, decision 5; the
# earliest pending dot is kept); "If PPUMASK ($2001) with both BG and sprites disabled, rendering will be halted
# immediately" (https://www.nesdev.org/wiki/PPU_sprite_evaluation), so a dot not reached by then never comes (decision
# 4).
RSpec.describe Ruby::Nes::Ppu::SpriteStatus do
  describe '#bits' do
    subject(:status) { described_class.new(clock:) }

    let(:clock) { instance_double(Ruby::Nes::Ppu::DotClock) }

    context 'when no flag is set' do
      before { allow(clock).to receive(:elapsed_dots).and_return(1_000) }

      it 'is 0' do
        expect(status.bits).to eq(0x00)
      end
    end

    context 'when the sprites overflowed' do
      context "and the clock is before the overflow's dot" do
        before do
          status.overflow_found_at(1_000)
          allow(clock).to receive(:elapsed_dots).and_return(999)
        end

        it 'is 0' do
          expect(status.bits).to eq(0x00)
        end
      end

      context "and the clock is on the overflow's dot" do
        before do
          status.overflow_found_at(1_000)
          allow(clock).to receive(:elapsed_dots).and_return(1_000)
        end

        it 'has bit 5 set' do
          expect(status.bits).to eq(0x20)
        end
      end

      context 'and the clock is past it' do
        before do
          status.overflow_found_at(1_000)
          allow(clock).to receive(:elapsed_dots).and_return(1_001)
        end

        it 'has bit 5 set' do
          expect(status.bits).to eq(0x20)
        end
      end

      context "and a later overflow was found before the clock reached the first one's dot" do
        before do
          status.overflow_found_at(1_000)
          status.overflow_found_at(1_341)
          allow(clock).to receive(:elapsed_dots).and_return(1_000)
        end

        it 'has bit 5 set' do
          expect(status.bits).to eq(0x20)
        end
      end
    end

    context 'when sprite 0 hit' do
      before do
        status.sprite_zero_hit
        allow(clock).to receive(:elapsed_dots).and_return(1_000)
      end

      it 'has bit 6 set' do
        expect(status.bits).to eq(0x40)
      end
    end

    context 'when both happened' do
      before do
        status.overflow_found_at(1_000)
        status.sprite_zero_hit
        allow(clock).to receive(:elapsed_dots).and_return(1_000)
      end

      it 'has bits 6 and 5 set' do
        expect(status.bits).to eq(0x60)
      end
    end
  end

  describe '#clear' do
    subject(:status) { described_class.new(clock:) }

    let(:clock) { instance_double(Ruby::Nes::Ppu::DotClock) }

    context 'when both flags are set' do
      before do
        status.overflow_found_at(1_000)
        status.sprite_zero_hit
        allow(clock).to receive(:elapsed_dots).and_return(1_000)
      end

      it 'clears both flags' do
        expect { status.clear }.to change(status, :bits).from(0x60).to(0x00)
      end
    end

    context "when an overflow's dot passed without a read" do
      before do
        status.overflow_found_at(1_000)
        allow(clock).to receive(:elapsed_dots).and_return(2_000)
      end

      it 'leaves bit 5 clear afterwards' do
        status.clear
        expect(status.bits).to eq(0x00)
      end
    end
  end

  describe '#evaluation_halted' do
    subject(:status) { described_class.new(clock:) }

    let(:clock) { instance_double(Ruby::Nes::Ppu::DotClock) }

    context "when the clock has reached the overflow's dot" do
      before do
        status.overflow_found_at(1_000)
        allow(clock).to receive(:elapsed_dots).and_return(1_000)
      end

      it 'keeps bit 5 set' do
        status.evaluation_halted
        allow(clock).to receive(:elapsed_dots).and_return(2_000)
        expect(status.bits).to eq(0x20)
      end
    end

    context 'when the clock has not reached it yet' do
      before do
        status.overflow_found_at(1_000)
        allow(clock).to receive(:elapsed_dots).and_return(999)
      end

      it 'drops it, bit 5 staying clear on its dot' do
        status.evaluation_halted
        allow(clock).to receive(:elapsed_dots).and_return(1_000)
        expect(status.bits).to eq(0x00)
      end
    end
  end
end
