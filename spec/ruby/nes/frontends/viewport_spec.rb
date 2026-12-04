# frozen_string_literal: true

require 'ruby/nes/frontends/viewport'

# The part of the frame a window shows and the window's size (plan 18, decision 4). The scale is an integer; pixels
# are square or 8:7 wide, "the pixel aspect ratio on a 4:3 TV"; cropping the overscan shows lines 8 to 231, as
# "Emulators and LCD HDTVs tend to use" (https://www.nesdev.org/wiki/Overscan).
RSpec.describe Ruby::Nes::Frontends::Viewport do
  describe 'DEFAULT' do
    it 'is scale 3 with square pixels and the overscan shown' do
      expect(described_class::DEFAULT).to eq(described_class.new(scale: 3, pixel_aspect: 1, crop_overscan: false))
    end
  end

  describe 'PIXEL_ASPECTS' do
    context "when the name is 'square'" do
      it 'is 1' do
        expect(described_class::PIXEL_ASPECTS.fetch('square')).to eq(1)
      end
    end

    context "when the name is '8:7'" do
      it 'is 8/7' do
        expect(described_class::PIXEL_ASPECTS.fetch('8:7')).to eq(Rational(8, 7))
      end
    end
  end

  describe '#source' do
    context 'when the overscan is shown' do
      subject(:viewport) { described_class.new(scale: 2, pixel_aspect: 1, crop_overscan: false) }

      it 'is the whole frame' do
        expect(viewport.source).to have_attributes(x: 0, y: 0, width: 256, height: 240)
      end
    end

    context 'when the overscan is cropped' do
      subject(:viewport) { described_class.new(scale: 2, pixel_aspect: 1, crop_overscan: true) }

      it 'skips the top and bottom 8 lines' do
        expect(viewport.source).to have_attributes(x: 0, y: 8, width: 256, height: 224)
      end
    end
  end

  describe '#width' do
    context 'when pixels are square' do
      subject(:viewport) { described_class.new(scale: 3, pixel_aspect: 1, crop_overscan: false) }

      it 'is the frame width times the scale' do
        expect(viewport.width).to eq(768)
      end
    end

    context 'when pixels are 8:7' do
      subject(:viewport) { described_class.new(scale: 3, pixel_aspect: Rational(8, 7), crop_overscan: false) }

      it 'is the frame width times the scale stretched by 8/7, rounded' do
        expect(viewport.width).to eq(878)
      end
    end
  end

  describe '#height' do
    context 'when the overscan is shown' do
      subject(:viewport) { described_class.new(scale: 3, pixel_aspect: 1, crop_overscan: false) }

      it 'is 240 lines times the scale' do
        expect(viewport.height).to eq(720)
      end
    end

    context 'when the overscan is cropped' do
      subject(:viewport) { described_class.new(scale: 3, pixel_aspect: 1, crop_overscan: true) }

      it 'is 224 lines times the scale' do
        expect(viewport.height).to eq(672)
      end
    end
  end

  describe '#largest_scale' do
    subject(:viewport) { described_class.new(scale:, pixel_aspect:, crop_overscan:) }

    context 'when not even scale 1 fits the monitor' do
      let(:scale) { 3 }
      let(:pixel_aspect) { 1 }
      let(:crop_overscan) { false }

      it 'is 1' do
        expect(viewport.largest_scale(width: 200, height: 1080)).to eq(1)
      end
    end

    context "when the viewport's own scale does not fit the monitor" do
      let(:scale) { 8 }
      let(:pixel_aspect) { 1 }
      let(:crop_overscan) { false }

      it 'is the largest scale that fits' do
        expect(viewport.largest_scale(width: 1920, height: 1080)).to eq(4)
      end
    end

    context 'when scale 1 fits the monitor' do
      let(:scale) { 1 }

      context 'and the height limits the scale' do
        let(:pixel_aspect) { 1 }

        context 'and the overscan is shown' do
          let(:crop_overscan) { false }

          context "and the monitor is a line shorter than a scale's window" do
            it 'is the scale below' do
              expect(viewport.largest_scale(width: 1920, height: 959)).to eq(3)
            end
          end

          context "and the monitor is exactly as tall as a scale's window" do
            it 'is that scale' do
              expect(viewport.largest_scale(width: 1920, height: 960)).to eq(4)
            end
          end
        end

        context 'and the overscan is cropped' do
          let(:crop_overscan) { true }

          context "and the monitor is a line shorter than a scale's window" do
            it 'is the scale below' do
              expect(viewport.largest_scale(width: 1920, height: 895)).to eq(3)
            end
          end

          context "and the monitor is exactly as tall as a scale's window" do
            it 'is that scale' do
              expect(viewport.largest_scale(width: 1920, height: 896)).to eq(4)
            end
          end
        end
      end

      context 'and the width limits the scale' do
        let(:crop_overscan) { false }

        context 'and pixels are square' do
          let(:pixel_aspect) { 1 }

          context "and the monitor is a pixel narrower than a scale's window" do
            it 'is the scale below' do
              expect(viewport.largest_scale(width: 767, height: 2000)).to eq(2)
            end
          end

          context "and the monitor is exactly as wide as a scale's window" do
            it 'is that scale' do
              expect(viewport.largest_scale(width: 768, height: 2000)).to eq(3)
            end
          end
        end

        context 'and pixels are 8:7' do
          let(:pixel_aspect) { Rational(8, 7) }

          context "and the monitor is a pixel narrower than a scale's window" do
            it 'is the scale below' do
              expect(viewport.largest_scale(width: 877, height: 2000)).to eq(2)
            end
          end

          context "and the monitor is exactly as wide as a scale's window" do
            it 'is that scale' do
              expect(viewport.largest_scale(width: 878, height: 2000)).to eq(3)
            end
          end
        end
      end
    end
  end

  describe '#fitted' do
    subject(:viewport) { described_class.new(scale: 4, pixel_aspect: 1, crop_overscan: false) }

    context 'when its scale is below the largest that fits' do
      it 'keeps its scale' do
        expect(viewport.fitted(5)).to eq(viewport)
      end
    end

    context 'when its scale is the largest that fits' do
      it 'keeps its scale' do
        expect(viewport.fitted(4)).to eq(viewport)
      end
    end

    context 'when its scale is above the largest that fits' do
      it 'is at the largest' do
        expect(viewport.fitted(3)).to eq(viewport.with(scale: 3))
      end
    end
  end

  describe '#placed_in' do
    context "when the screen is the viewport's own size" do
      subject(:viewport) { described_class.new(scale: 3, pixel_aspect: 1, crop_overscan: false) }

      it 'fills it' do
        expect(viewport.placed_in(width: 768, height: 720))
          .to eq(described_class::Rectangle.new(x: 0, y: 0, width: 768, height: 720))
      end
    end

    context 'when the screen is larger, its height the limit' do
      subject(:viewport) { described_class.new(scale: 3, pixel_aspect: 1, crop_overscan: false) }

      it 'is at the largest scale that fits, centred' do
        expect(viewport.placed_in(width: 1920, height: 1080))
          .to eq(described_class::Rectangle.new(x: 448, y: 60, width: 1024, height: 960))
      end
    end

    context 'when the screen is larger, its width the limit' do
      subject(:viewport) { described_class.new(scale: 2, pixel_aspect: 1, crop_overscan: false) }

      it 'is at the largest scale that fits, centred' do
        expect(viewport.placed_in(width: 800, height: 1080))
          .to eq(described_class::Rectangle.new(x: 16, y: 180, width: 768, height: 720))
      end
    end

    context 'when the pixels are 8:7 and the overscan cropped' do
      subject(:viewport) { described_class.new(scale: 2, pixel_aspect: Rational(8, 7), crop_overscan: true) }

      it 'keeps its aspect and crop at the largest scale that fits, centred' do
        expect(viewport.placed_in(width: 1920, height: 1080))
          .to eq(described_class::Rectangle.new(x: 375, y: 92, width: 1170, height: 896))
      end
    end

    context 'when not even scale 1 fits' do
      subject(:viewport) { described_class.new(scale: 3, pixel_aspect: 1, crop_overscan: false) }

      it 'is at scale 1, centred, overflowing evenly' do
        expect(viewport.placed_in(width: 200, height: 200))
          .to eq(described_class::Rectangle.new(x: -28, y: -20, width: 256, height: 240))
      end
    end
  end
end
