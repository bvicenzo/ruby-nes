# frozen_string_literal: true

require 'ruby/nes/frontends/settings'

# A video row of the settings screen that turns one of the viewport's fields through a table of values, each with the
# name the row shows (plan 44, decision 12): ASPECT, OVERSCAN, FIT and FILTER. A value whose window no longer fits the
# monitor drops the scale to the largest that does (plan 41, decision 12). Here, ASPECT: square, then 8:7.
RSpec.describe Ruby::Nes::Frontends::Settings::Choice do
  describe '#turn' do
    # ASPECT: a value that changes the window's width.
    context "when its values change the window's size" do
      subject(:choice) do
        described_class.new(label: 'ASPECT', field: :pixel_aspect, names: { 1 => 'SQUARE', Rational(8, 7) => '8:7' })
      end

      context 'and it is turned forward' do
        context 'but it is at its last value' do
          let(:viewport) do
            Ruby::Nes::Frontends::Viewport.new(scale: 3, pixel_aspect: Rational(8, 7), crop_overscan: false)
          end

          it 'is the viewport as it was' do
            expect(choice.turn(viewport, 1, ->(_viewport) { 4 })).to eq(viewport)
          end
        end

        context 'and the next value still fits the monitor' do
          let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 3, pixel_aspect: 1, crop_overscan: false) }

          it 'is the viewport with the next value, at its scale' do
            expect(choice.turn(viewport, 1, ->(_viewport) { 4 })).to eq(viewport.with(pixel_aspect: Rational(8, 7)))
          end
        end

        context 'but the next value no longer fits the monitor' do
          let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 4, pixel_aspect: 1, crop_overscan: false) }

          it 'is the viewport with the next value, at the largest scale that fits' do
            expect(choice.turn(viewport, 1, ->(_viewport) { 3 }))
              .to eq(viewport.with(pixel_aspect: Rational(8, 7), scale: 3))
          end
        end
      end

      context 'and it is turned back' do
        context 'but it is at its first value' do
          let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 3, pixel_aspect: 1, crop_overscan: false) }

          it 'is the viewport as it was' do
            expect(choice.turn(viewport, -1, ->(_viewport) { 4 })).to eq(viewport)
          end
        end

        context 'and there is a value before' do
          let(:viewport) do
            Ruby::Nes::Frontends::Viewport.new(scale: 3, pixel_aspect: Rational(8, 7), crop_overscan: false)
          end

          it 'is the viewport with the value before' do
            expect(choice.turn(viewport, -1, ->(_viewport) { 4 })).to eq(viewport.with(pixel_aspect: 1))
          end
        end
      end
    end

    # FILTER: a value that changes how the picture looks, not its size.
    context "when its values keep the window's size" do
      subject(:choice) do
        described_class.new(
          label: 'FILTER',
          field: :filter,
          names: {
            Ruby::Nes::Frontends::Filter::NONE => 'NONE',
            Ruby::Nes::Frontends::Filter::SCANLINES => 'SCANLINES'
          }
        )
      end

      context 'and the scale is larger than fits the monitor' do
        let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 6, pixel_aspect: 1, crop_overscan: false) }

        it 'is the viewport with the next value, at its own scale' do
          expect(choice.turn(viewport, 1, ->(_viewport) { 4 }))
            .to eq(viewport.with(filter: Ruby::Nes::Frontends::Filter::SCANLINES))
        end
      end
    end
  end

  describe '#text' do
    subject(:choice) do
      described_class.new(label: 'ASPECT', field: :pixel_aspect, names: { 1 => 'SQUARE', Rational(8, 7) => '8:7' })
    end

    let(:viewport) do
      Ruby::Nes::Frontends::Viewport.new(scale: 3, pixel_aspect: Rational(8, 7), crop_overscan: false)
    end

    it "is the name of the viewport's value" do
      expect(choice.text(viewport)).to eq('8:7')
    end
  end
end
