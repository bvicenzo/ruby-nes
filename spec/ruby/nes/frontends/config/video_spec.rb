# frozen_string_literal: true

require 'ruby/nes/frontends/config'

# The config file's `video:` section (plan 41, decision 8): `scale`, a whole number from 1 up; `aspect`, square or
# '8:7', "exactly 8:7" (https://www.nesdev.org/wiki/Overscan), which must be quoted, since YAML reads an unquoted 8:7 as
# a number; `crop_overscan`, true or false. Each defaults to Viewport::DEFAULT's (scale 3, square, the overscan shown).
# `keep_awake`, true or false, keeps the screen awake while a game plays (plan 42, decision 4), true by default.
RSpec.describe Ruby::Nes::Frontends::Config::Video do
  describe '.viewport' do
    context 'when the section is absent' do
      it 'is the default viewport' do
        expect(described_class.viewport(nil)).to eq(Ruby::Nes::Frontends::Viewport::DEFAULT)
      end
    end

    context 'when the scale is text' do
      it 'raises InvalidConfig' do
        expect { described_class.viewport({ 'scale' => '3' }) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, /video: scale takes .* not "3"/)
      end
    end

    context 'when the scale is not a whole number' do
      it 'raises InvalidConfig' do
        expect { described_class.viewport({ 'scale' => 2.5 }) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, /not 2.5/)
      end
    end

    context 'when the scale is 0' do
      it 'raises InvalidConfig' do
        expect { described_class.viewport({ 'scale' => 0 }) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, /not 0/)
      end
    end

    context 'when the scale is 1' do
      it 'is the viewport at scale 1' do
        expect(described_class.viewport({ 'scale' => 1 })).to eq(Ruby::Nes::Frontends::Viewport::DEFAULT.with(scale: 1))
      end
    end

    context 'when the aspect is not one of the names' do
      it 'raises InvalidConfig' do
        expect { described_class.viewport({ 'aspect' => '4:3' }) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, /video: aspect takes .* not "4:3"/)
      end
    end

    context 'when the aspect is an unquoted 8:7' do
      it 'raises InvalidConfig asking for quotes' do
        expect { described_class.viewport(YAML.safe_load("aspect: 8:7\n")) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, /'8:7' \(quoted.*not 29220/)
      end
    end

    context "when the aspect is '8:7'" do
      it 'is the viewport with 8:7 pixels' do
        expect(described_class.viewport({ 'aspect' => '8:7' }))
          .to eq(Ruby::Nes::Frontends::Viewport::DEFAULT.with(pixel_aspect: Rational(8, 7)))
      end
    end

    context 'when the aspect is square' do
      it 'is the viewport with square pixels' do
        expect(described_class.viewport({ 'scale' => 2, 'aspect' => 'square' }))
          .to eq(Ruby::Nes::Frontends::Viewport.new(scale: 2, pixel_aspect: 1, crop_overscan: false))
      end
    end

    context 'when the crop is text' do
      it 'raises InvalidConfig' do
        expect { described_class.viewport({ 'crop_overscan' => 'yes' }) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, /video: crop_overscan takes .* not "yes"/)
      end
    end

    context 'when the crop is a number' do
      it 'raises InvalidConfig' do
        expect { described_class.viewport({ 'crop_overscan' => 1 }) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, /not 1/)
      end
    end

    context 'when the overscan is cropped' do
      it 'is the viewport with the overscan cropped' do
        expect(described_class.viewport({ 'crop_overscan' => true }))
          .to eq(Ruby::Nes::Frontends::Viewport::DEFAULT.with(crop_overscan: true))
      end
    end
  end

  describe '.keep_awake' do
    context 'when the section is absent' do
      it 'keeps the screen awake' do
        expect(described_class.keep_awake(nil)).to be(true)
      end
    end

    context 'when the section leaves it out' do
      it 'keeps the screen awake' do
        expect(described_class.keep_awake({ 'scale' => 2 })).to be(true)
      end
    end

    context 'when it is text' do
      it 'is refused, naming what it takes' do
        expect { described_class.keep_awake({ 'keep_awake' => 'no' }) }
          .to raise_error(
            Ruby::Nes::Frontends::Config::InvalidConfig,
            'video: keep_awake takes true or false, not "no"'
          )
      end
    end

    context 'when it is false' do
      it 'lets the screen sleep' do
        expect(described_class.keep_awake({ 'keep_awake' => false })).to be(false)
      end
    end

    context 'when it is true' do
      it 'keeps the screen awake' do
        expect(described_class.keep_awake({ 'keep_awake' => true })).to be(true)
      end
    end
  end

  describe '.changes' do
    context 'when the viewport is the default' do
      it 'is empty' do
        expect(described_class.changes(Ruby::Nes::Frontends::Viewport::DEFAULT, keep_awake: true)).to eq({})
      end
    end

    context 'when the scale differs' do
      it 'is the scale' do
        expect(described_class.changes(Ruby::Nes::Frontends::Viewport::DEFAULT.with(scale: 4), keep_awake: true))
          .to eq({ 'scale' => 4 })
      end
    end

    context 'when the pixels are 8:7' do
      it "is the aspect's name" do
        viewport = Ruby::Nes::Frontends::Viewport::DEFAULT.with(pixel_aspect: Rational(8, 7))
        expect(described_class.changes(viewport, keep_awake: true))
          .to eq({ 'aspect' => '8:7' })
      end
    end

    context 'when the overscan is cropped' do
      it 'is the crop' do
        viewport = Ruby::Nes::Frontends::Viewport::DEFAULT.with(crop_overscan: true)
        expect(described_class.changes(viewport, keep_awake: true))
          .to eq({ 'crop_overscan' => true })
      end
    end

    context 'when the screen is not kept awake' do
      it 'is the switch' do
        expect(described_class.changes(Ruby::Nes::Frontends::Viewport::DEFAULT, keep_awake: false))
          .to eq({ 'keep_awake' => false })
      end
    end
  end
end
