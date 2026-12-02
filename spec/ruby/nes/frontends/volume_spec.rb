# frozen_string_literal: true

require 'ruby/nes/frontends/volume'

# The window's sound level as the player sets it (plan 41, decisions 1, 2, 3 and 10): a level from 0 (silent) to 10
# (the full level of the APU mixer's output), stepped down and up and muted from the hotkeys, its gain on a perceptual
# curve, the level squared, applied by the audio stream. Muting keeps the level; stepping while muted unmutes.
RSpec.describe Ruby::Nes::Frontends::Volume do
  describe '.new' do
    context 'without muted' do
      it 'is not muted' do
        expect(described_class.new(level: 7).muted).to be(false)
      end
    end
  end

  describe 'FULL' do
    it 'is the highest level, not muted' do
      expect(described_class::FULL).to eq(described_class.new(level: 10, muted: false))
    end
  end

  describe '#down' do
    subject(:volume) { described_class.new(level:, muted:) }

    context 'when not muted' do
      let(:muted) { false }

      context 'and the level is 0' do
        let(:level) { 0 }

        it 'stays at 0' do
          expect(volume.down).to eq(described_class.new(level: 0, muted: false))
        end
      end

      context 'and the level is above 0' do
        let(:level) { 1 }

        it 'is one level lower' do
          expect(volume.down).to eq(described_class.new(level: 0, muted: false))
        end
      end
    end

    context 'when muted' do
      let(:muted) { true }

      context 'and the level is 0' do
        let(:level) { 0 }

        it 'is unmuted at 0' do
          expect(volume.down).to eq(described_class.new(level: 0, muted: false))
        end
      end

      context 'and the level is above 0' do
        let(:level) { 7 }

        it 'is unmuted one level lower' do
          expect(volume.down).to eq(described_class.new(level: 6, muted: false))
        end
      end
    end
  end

  describe '#up' do
    subject(:volume) { described_class.new(level:, muted:) }

    context 'when not muted' do
      let(:muted) { false }

      context 'and the level is 10' do
        let(:level) { 10 }

        it 'stays at 10' do
          expect(volume.up).to eq(described_class.new(level: 10, muted: false))
        end
      end

      context 'and the level is below 10' do
        let(:level) { 9 }

        it 'is one level higher' do
          expect(volume.up).to eq(described_class.new(level: 10, muted: false))
        end
      end
    end

    context 'when muted' do
      let(:muted) { true }

      context 'and the level is 10' do
        let(:level) { 10 }

        it 'is unmuted at 10' do
          expect(volume.up).to eq(described_class.new(level: 10, muted: false))
        end
      end

      context 'and the level is below 10' do
        let(:level) { 3 }

        it 'is unmuted one level higher' do
          expect(volume.up).to eq(described_class.new(level: 4, muted: false))
        end
      end
    end
  end

  describe '#mute' do
    subject(:volume) { described_class.new(level: 7, muted:) }

    context 'when not muted' do
      let(:muted) { false }

      it 'is muted at the same level' do
        expect(volume.mute).to eq(described_class.new(level: 7, muted: true))
      end
    end

    context 'when muted' do
      let(:muted) { true }

      it 'is unmuted at the same level' do
        expect(volume.mute).to eq(described_class.new(level: 7, muted: false))
      end
    end
  end

  describe '#after' do
    subject(:volume) { described_class.new(level: 7) }

    context 'when the action is not a volume action' do
      it 'raises KeyError' do
        expect { volume.after(:pause) }.to raise_error(KeyError)
      end
    end

    context 'when the action is volume_down' do
      it 'is the volume one level lower' do
        expect(volume.after(:volume_down)).to eq(described_class.new(level: 6))
      end
    end

    context 'when the action is volume_up' do
      it 'is the volume one level higher' do
        expect(volume.after(:volume_up)).to eq(described_class.new(level: 8))
      end
    end

    context 'when the action is mute' do
      it 'is the volume muted' do
        expect(volume.after(:mute)).to eq(described_class.new(level: 7, muted: true))
      end
    end
  end

  describe '#gain' do
    subject(:volume) { described_class.new(level:, muted:) }

    context 'when muted' do
      let(:level) { 10 }
      let(:muted) { true }

      it 'is 0.0' do
        expect(volume.gain).to eq(0.0)
      end
    end

    context 'when not muted' do
      let(:muted) { false }

      context 'and the level is 0' do
        let(:level) { 0 }

        it 'is 0.0' do
          expect(volume.gain).to eq(0.0)
        end
      end

      context 'and the level is 5' do
        let(:level) { 5 }

        it 'is 0.25' do
          expect(volume.gain).to eq(0.25)
        end
      end

      context 'and the level is 10' do
        let(:level) { 10 }

        it 'is 1.0' do
          expect(volume.gain).to eq(1.0)
        end
      end
    end
  end

  describe '#percent' do
    subject(:volume) { described_class.new(level: 7, muted:) }

    context 'when muted' do
      let(:muted) { true }

      it 'is the level times ten' do
        expect(volume.percent).to eq(70)
      end
    end

    context 'when not muted' do
      let(:muted) { false }

      it 'is the level times ten' do
        expect(volume.percent).to eq(70)
      end
    end
  end

  describe '#to_s' do
    subject(:volume) { described_class.new(level: 7, muted:) }

    context 'when muted' do
      let(:muted) { true }

      it 'says Muted' do
        expect(volume.to_s).to eq('Muted')
      end
    end

    context 'when not muted' do
      let(:muted) { false }

      it 'says the percent' do
        expect(volume.to_s).to eq('Volume 70%')
      end
    end
  end
end
