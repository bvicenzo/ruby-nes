# frozen_string_literal: true

require 'ruby/nes/frontends/config'

# The config file's `audio:` section (plan 41, decisions 2 and 10): `volume`, a percent from 0 to 100 in steps of 10,
# 100 by default, the window's level as it opens. The file keeps the level only: a muted volume writes its level, and
# the window never opens muted.
RSpec.describe Ruby::Nes::Frontends::Config::Audio do
  describe '.volume' do
    context 'when the section is absent' do
      it 'is the full volume' do
        expect(described_class.volume(nil)).to eq(Ruby::Nes::Frontends::Volume::FULL)
      end
    end

    context 'when the volume is text' do
      it 'raises InvalidConfig' do
        expect { described_class.volume({ 'volume' => '70%' }) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, /audio: volume takes .* not "70%"/)
      end
    end

    context 'when the volume is not a whole number' do
      it 'raises InvalidConfig' do
        expect { described_class.volume({ 'volume' => 70.0 }) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, /not 70.0/)
      end
    end

    context 'when the volume is below 0' do
      it 'raises InvalidConfig' do
        expect { described_class.volume({ 'volume' => -10 }) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, /not -10/)
      end
    end

    context 'when the volume is above 100' do
      it 'raises InvalidConfig' do
        expect { described_class.volume({ 'volume' => 110 }) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, /not 110/)
      end
    end

    context 'when the volume is not a step of 10' do
      it 'raises InvalidConfig' do
        expect { described_class.volume({ 'volume' => 75 }) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, /not 75/)
      end
    end

    context 'when the volume is 0' do
      it 'is the lowest level, not muted' do
        expect(described_class.volume({ 'volume' => 0 })).to eq(Ruby::Nes::Frontends::Volume.new(level: 0))
      end
    end

    context 'when the volume is 70' do
      it 'is level 7, not muted' do
        expect(described_class.volume({ 'volume' => 70 })).to eq(Ruby::Nes::Frontends::Volume.new(level: 7))
      end
    end

    context 'when the volume is 100' do
      it 'is the full volume' do
        expect(described_class.volume({ 'volume' => 100 })).to eq(Ruby::Nes::Frontends::Volume::FULL)
      end
    end
  end

  describe '.changes' do
    context 'when the volume is full' do
      it 'is empty' do
        expect(described_class.changes(Ruby::Nes::Frontends::Volume::FULL)).to eq({})
      end
    end

    context 'when the volume is lower' do
      it 'is its percent' do
        expect(described_class.changes(Ruby::Nes::Frontends::Volume.new(level: 7))).to eq({ 'volume' => 70 })
      end
    end

    context 'when the volume is muted' do
      it "is its level's percent" do
        expect(described_class.changes(Ruby::Nes::Frontends::Volume.new(level: 7, muted: true)))
          .to eq({ 'volume' => 70 })
      end
    end
  end
end
