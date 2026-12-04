# frozen_string_literal: true

require 'ruby/nes/frontends/config'

# The config file's `video:` section (plan 41, decision 8): `scale`, a whole number from 1 up; `aspect`, square or
# '8:7', "exactly 8:7" (https://www.nesdev.org/wiki/Overscan), which must be quoted, since YAML reads an unquoted 8:7 as
# a number; `crop_overscan`, true or false. Each defaults to Viewport::DEFAULT's (scale 3, square, the overscan shown).
# `keep_awake`, true or false, keeps the screen awake while a game plays (plan 42, decision 4), true by default;
# `fullscreen`, true or false, opens the window fullscreen (plan 43), false by default. `fit`, how the picture fills a
# fullscreen window, and `filter`, what the shader does to it, by name (plan 44), default to aspect and none. A
# boolean's checks are Config::Field.boolean's.
RSpec.describe Ruby::Nes::Frontends::Config::Video do
  describe '.settings' do
    context 'when the section is absent' do
      it 'is the default viewport, the screen kept awake, not fullscreen' do
        expect(described_class.settings(nil))
          .to eq(viewport: Ruby::Nes::Frontends::Viewport::DEFAULT, keep_awake: true, fullscreen: false)
      end
    end

    context 'when the scale is text' do
      it 'raises InvalidConfig' do
        expect { described_class.settings({ 'scale' => '3' }) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, /video: scale takes .* not "3"/)
      end
    end

    context 'when the scale is not a whole number' do
      it 'raises InvalidConfig' do
        expect { described_class.settings({ 'scale' => 2.5 }) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, /not 2.5/)
      end
    end

    context 'when the scale is 0' do
      it 'raises InvalidConfig' do
        expect { described_class.settings({ 'scale' => 0 }) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, /not 0/)
      end
    end

    context 'when the scale is 1' do
      it 'is the viewport at scale 1' do
        expect(described_class.settings({ 'scale' => 1 }).fetch(:viewport))
          .to eq(Ruby::Nes::Frontends::Viewport::DEFAULT.with(scale: 1))
      end
    end

    context 'when the aspect is not one of the names' do
      it 'raises InvalidConfig' do
        expect { described_class.settings({ 'aspect' => '4:3' }) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, /video: aspect takes .* not "4:3"/)
      end
    end

    context 'when the aspect is an unquoted 8:7' do
      it 'raises InvalidConfig asking for quotes' do
        expect { described_class.settings(YAML.safe_load("aspect: 8:7\n")) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, /'8:7' \(quoted.*not 29220/)
      end
    end

    context "when the aspect is '8:7'" do
      it 'is the viewport with 8:7 pixels' do
        expect(described_class.settings({ 'aspect' => '8:7' }).fetch(:viewport))
          .to eq(Ruby::Nes::Frontends::Viewport::DEFAULT.with(pixel_aspect: Rational(8, 7)))
      end
    end

    context 'when the aspect is square' do
      it 'is the viewport with square pixels' do
        expect(described_class.settings({ 'scale' => 2, 'aspect' => 'square' }).fetch(:viewport))
          .to eq(Ruby::Nes::Frontends::Viewport.new(scale: 2, pixel_aspect: 1, crop_overscan: false))
      end
    end

    context 'when the crop is not true or false' do
      it 'raises InvalidConfig' do
        expect { described_class.settings({ 'crop_overscan' => 'yes' }) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, /video: crop_overscan takes .* not "yes"/)
      end
    end

    context 'when the overscan is cropped' do
      it 'is the viewport with the overscan cropped' do
        expect(described_class.settings({ 'crop_overscan' => true }).fetch(:viewport))
          .to eq(Ruby::Nes::Frontends::Viewport::DEFAULT.with(crop_overscan: true))
      end
    end

    context 'when the fit is not one of the names' do
      it 'raises InvalidConfig' do
        expect { described_class.settings({ 'fit' => 'fill' }) }
          .to raise_error(
            Ruby::Nes::Frontends::Config::InvalidConfig,
            'video: fit takes aspect, integer or stretch, not "fill"'
          )
      end
    end

    context 'when the fit is integer' do
      it 'is the viewport at a whole scale' do
        expect(described_class.settings({ 'fit' => 'integer' }).fetch(:viewport))
          .to eq(Ruby::Nes::Frontends::Viewport::DEFAULT.with(fit: Ruby::Nes::Frontends::Fit::INTEGER))
      end
    end

    context 'when the filter is not one of the names' do
      it 'raises InvalidConfig' do
        expect { described_class.settings({ 'filter' => 'blur' }) }
          .to raise_error(
            Ruby::Nes::Frontends::Config::InvalidConfig,
            'video: filter takes none, scanlines or crt, not "blur"'
          )
      end
    end

    context 'when the filter is scanlines' do
      it 'is the viewport with scanlines' do
        expect(described_class.settings({ 'filter' => 'scanlines' }).fetch(:viewport))
          .to eq(Ruby::Nes::Frontends::Viewport::DEFAULT.with(filter: Ruby::Nes::Frontends::Filter::SCANLINES))
      end
    end

    context 'when keep_awake is not true or false' do
      it 'raises InvalidConfig' do
        expect { described_class.settings({ 'keep_awake' => 'no' }) }
          .to raise_error(
            Ruby::Nes::Frontends::Config::InvalidConfig,
            'video: keep_awake takes true or false, not "no"'
          )
      end
    end

    context 'when the screen is not kept awake' do
      it 'lets the screen sleep' do
        expect(described_class.settings({ 'keep_awake' => false }).fetch(:keep_awake)).to be(false)
      end
    end

    context 'when fullscreen is not true or false' do
      it 'raises InvalidConfig' do
        expect { described_class.settings({ 'fullscreen' => 'yes' }) }
          .to raise_error(
            Ruby::Nes::Frontends::Config::InvalidConfig,
            'video: fullscreen takes true or false, not "yes"'
          )
      end
    end

    context 'when fullscreen is true' do
      it 'opens fullscreen' do
        expect(described_class.settings({ 'fullscreen' => true }).fetch(:fullscreen)).to be(true)
      end
    end
  end

  describe '.changes' do
    let(:config) do
      Ruby::Nes::Frontends::Config.new(
        keys: Ruby::Nes::Frontends::Config::DEFAULTS,
        gamepad_buttons: Ruby::Nes::Frontends::Config::GAMEPAD_DEFAULTS,
        gamepad_mappings: nil,
        roms_directory: nil,
        viewport:,
        keep_awake:,
        fullscreen:
      )
    end

    context 'when every setting is its default' do
      let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }
      let(:keep_awake) { true }
      let(:fullscreen) { false }

      it 'is empty' do
        expect(described_class.changes(config)).to eq({})
      end
    end

    context 'when the scale differs' do
      let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT.with(scale: 4) }
      let(:keep_awake) { true }
      let(:fullscreen) { false }

      it 'is the scale' do
        expect(described_class.changes(config)).to eq({ 'scale' => 4 })
      end
    end

    context 'when the pixels are 8:7' do
      let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT.with(pixel_aspect: Rational(8, 7)) }
      let(:keep_awake) { true }
      let(:fullscreen) { false }

      it "is the aspect's name" do
        expect(described_class.changes(config)).to eq({ 'aspect' => '8:7' })
      end
    end

    context 'when the overscan is cropped' do
      let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT.with(crop_overscan: true) }
      let(:keep_awake) { true }
      let(:fullscreen) { false }

      it 'is the crop' do
        expect(described_class.changes(config)).to eq({ 'crop_overscan' => true })
      end
    end

    context 'when the picture is stretched' do
      let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT.with(fit: Ruby::Nes::Frontends::Fit::STRETCH) }
      let(:keep_awake) { true }
      let(:fullscreen) { false }

      it "is the fit's name" do
        expect(described_class.changes(config)).to eq({ 'fit' => 'stretch' })
      end
    end

    context 'when the picture is filtered' do
      let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT.with(filter: Ruby::Nes::Frontends::Filter::CRT) }
      let(:keep_awake) { true }
      let(:fullscreen) { false }

      it "is the filter's name" do
        expect(described_class.changes(config)).to eq({ 'filter' => 'crt' })
      end
    end

    context 'when the screen is not kept awake' do
      let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }
      let(:keep_awake) { false }
      let(:fullscreen) { false }

      it 'is the switch' do
        expect(described_class.changes(config)).to eq({ 'keep_awake' => false })
      end
    end

    context 'when the window is fullscreen' do
      let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }
      let(:keep_awake) { true }
      let(:fullscreen) { true }

      it 'is fullscreen' do
        expect(described_class.changes(config)).to eq({ 'fullscreen' => true })
      end
    end
  end
end
