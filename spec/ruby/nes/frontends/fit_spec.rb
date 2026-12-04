# frozen_string_literal: true

require 'ruby/nes/frontends/viewport'

# How the picture fills a screen larger than its viewport (plan 44): its pixel aspect kept, at a scale that may be
# fractional (ASPECT); at the largest whole scale (INTEGER, plan 43); or stretched to the whole screen (STRETCH). Pixels
# are square or "exactly 8:7"; the crop shows lines 8 to 231 (https://www.nesdev.org/wiki/Overscan).
RSpec.describe Ruby::Nes::Frontends::Fit do
  describe 'NAMES' do
    context "when the name is 'aspect'" do
      it 'is ASPECT' do
        expect(described_class::NAMES.fetch('aspect')).to eq(described_class::ASPECT)
      end
    end

    context "when the name is 'integer'" do
      it 'is INTEGER' do
        expect(described_class::NAMES.fetch('integer')).to eq(described_class::INTEGER)
      end
    end

    context "when the name is 'stretch'" do
      it 'is STRETCH' do
        expect(described_class::NAMES.fetch('stretch')).to eq(described_class::STRETCH)
      end
    end
  end

  describe 'ASPECT' do
    describe '.size_in' do
      context "when the screen is the viewport's own size" do
        context 'and the pixels are square and the overscan shown' do
          let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 3, pixel_aspect: 1, crop_overscan: false) }

          it 'is the screen' do
            expect(described_class::ASPECT.size_in(viewport, width: 768, height: 720)).to eq([768, 720])
          end
        end

        # 256 × 2 × 8/7 is 585.14, rounded down: the width, not the height, is the narrower fit, by a hair.
        context 'and the pixels are 8:7 and the overscan cropped, the width rounded down' do
          let(:viewport) do
            Ruby::Nes::Frontends::Viewport.new(scale: 2, pixel_aspect: Rational(8, 7), crop_overscan: true)
          end

          it 'is the screen' do
            expect(described_class::ASPECT.size_in(viewport, width: 585, height: 448)).to eq([585, 448])
          end
        end
      end

      context 'when the screen is wider than the picture' do
        context 'and the pixels are square and the overscan shown' do
          let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 3, pixel_aspect: 1, crop_overscan: false) }

          it "is scaled to the screen's height" do
            expect(described_class::ASPECT.size_in(viewport, width: 1920, height: 1080)).to eq([1152, 1080])
          end
        end

        # 1080 / 224 = 4.82; 256 × 8/7 × 4.82 is 1410.6.
        context 'and the pixels are 8:7 and the overscan cropped' do
          let(:viewport) do
            Ruby::Nes::Frontends::Viewport.new(scale: 3, pixel_aspect: Rational(8, 7), crop_overscan: true)
          end

          it "is scaled to the screen's height, its aspect kept" do
            expect(described_class::ASPECT.size_in(viewport, width: 1920, height: 1080)).to eq([1411, 1080])
          end
        end
      end

      # 1080 / 256 = 4.21875; 240 × 4.21875 is 1012.5, rounded up.
      context 'when the screen is taller than the picture' do
        let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 3, pixel_aspect: 1, crop_overscan: false) }

        it "is scaled to the screen's width" do
          expect(described_class::ASPECT.size_in(viewport, width: 1080, height: 1920)).to eq([1080, 1013])
        end
      end
    end
  end

  describe 'INTEGER' do
    describe '.size_in' do
      context "when the screen is the viewport's own size" do
        let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 3, pixel_aspect: 1, crop_overscan: false) }

        it 'is the screen' do
          expect(described_class::INTEGER.size_in(viewport, width: 768, height: 720)).to eq([768, 720])
        end
      end

      context 'when the screen is larger, its height the limit' do
        let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 3, pixel_aspect: 1, crop_overscan: false) }

        it 'is at the largest scale that fits' do
          expect(described_class::INTEGER.size_in(viewport, width: 1920, height: 1080)).to eq([1024, 960])
        end
      end

      context 'when the screen is larger, its width the limit' do
        let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 2, pixel_aspect: 1, crop_overscan: false) }

        it 'is at the largest scale that fits' do
          expect(described_class::INTEGER.size_in(viewport, width: 800, height: 1080)).to eq([768, 720])
        end
      end

      context 'when not even scale 1 fits' do
        let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 3, pixel_aspect: 1, crop_overscan: false) }

        it 'is at scale 1' do
          expect(described_class::INTEGER.size_in(viewport, width: 200, height: 200)).to eq([256, 240])
        end
      end
    end
  end

  describe 'STRETCH' do
    describe '.size_in' do
      let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 3, pixel_aspect: 1, crop_overscan: false) }

      it 'is the whole screen' do
        expect(described_class::STRETCH.size_in(viewport, width: 1920, height: 1080)).to eq([1920, 1080])
      end
    end
  end
end
