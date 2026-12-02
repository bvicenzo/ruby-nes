# frozen_string_literal: true

require 'ruby/nes/frontends/tone'

# The tone the settings screen plays as VOLUME changes, so the level can be judged over the menus' silence (plan 41,
# decision 5): a square wave of the APU's pulse kind (https://www.nesdev.org/wiki/APU_Pulse) at 480 Hz, a period of 100
# samples at 48 kHz, so a frame of 800 samples holds 8 whole periods; at one pulse channel's level at volume 15 as the
# game carries it, pulse_table[15] of https://www.nesdev.org/wiki/APU_Mixer, half of it either side of zero. It sounds
# for 6 frames, about 100 ms, after it starts.
RSpec.describe Ruby::Nes::Frontends::Tone do
  describe 'CHUNK' do
    it "is a frame of a 480 Hz square wave at a pulse's full level", :aggregate_failures do
      chunk = described_class::CHUNK

      expect(chunk.size).to eq(800)
      expect(chunk.first(100)).to eq(Array.new(50, 2438) + Array.new(50, -2438))
      expect(chunk.each_slice(100).uniq.size).to eq(1)
    end
  end

  describe '#samples' do
    subject(:tone) { described_class.new }

    context 'when it was never started' do
      it 'is nil' do
        expect(tone.samples).to be_nil
      end
    end

    context 'when it was started' do
      before { tone.start }

      context 'and fewer than 6 frames have passed' do
        before { 5.times { tone.samples } }

        it 'is the chunk' do
          expect(tone.samples).to equal(described_class::CHUNK)
        end
      end

      context 'and 6 frames have passed' do
        before { 6.times { tone.samples } }

        it 'is nil' do
          expect(tone.samples).to be_nil
        end
      end

      context 'and it was started again while it sounded' do
        before do
          4.times { tone.samples }
          tone.start
          5.times { tone.samples }
        end

        it 'is the chunk for 6 frames from then' do
          expect(tone.samples).to equal(described_class::CHUNK)
        end
      end
    end
  end
end
