# frozen_string_literal: true

require 'ruby/nes/frontends/settings'

# The settings screen's video rows (plan 41, decision 12; plan 43, decisions 5 and 10): SCALE, ASPECT, OVERSCAN and
# FULLSCREEN, each turned a step back (-1) or forward (1). The scale goes no further than what fits the monitor, and a
# change of aspect or overscan that no longer fits drops it to what does; in fullscreen the screen decides the scale, so
# SCALE shows the one in use, grey, and does not turn.
RSpec.describe Ruby::Nes::Frontends::Settings::Video do
  describe '#turn' do
    subject(:video) { described_class.new(viewport:, fullscreen:, largest_scale:) }

    let(:square) { Ruby::Nes::Frontends::Viewport.new(scale: 3, pixel_aspect: 1, crop_overscan: false) }

    context 'when the entry is SCALE' do
      context 'but the window is fullscreen' do
        let(:viewport) { square }
        let(:fullscreen) { true }
        let(:largest_scale) { ->(_viewport) { 4 } }

        it 'is nil, the viewport as it was', :aggregate_failures do
          expect(video.turn(:scale, 1)).to be_nil
          expect(video.viewport).to eq(square)
        end
      end

      context 'and the window is not fullscreen' do
        let(:fullscreen) { false }

        context 'and it is turned forward' do
          context 'but the scale is the largest that fits the monitor' do
            let(:viewport) { square }
            let(:largest_scale) { ->(_viewport) { 3 } }

            it 'is nil, the viewport as it was', :aggregate_failures do
              expect(video.turn(:scale, 1)).to be_nil
              expect(video.viewport).to eq(square)
            end
          end

          context 'but the scale is larger than fits the monitor' do
            let(:viewport) { square.with(scale: 6) }
            let(:largest_scale) { ->(_viewport) { 4 } }

            it 'turns it to the largest that fits', :aggregate_failures do
              expect(video.turn(:scale, 1)).to eq(:viewport)
              expect(video.viewport).to eq(square.with(scale: 4))
            end
          end

          context 'and a larger one fits' do
            let(:viewport) { square }
            let(:largest_scale) { ->(_viewport) { 4 } }

            it 'turns the scale up', :aggregate_failures do
              expect(video.turn(:scale, 1)).to eq(:viewport)
              expect(video.viewport).to eq(square.with(scale: 4))
            end
          end
        end

        context 'and it is turned back' do
          context 'but the scale is larger than fits the monitor' do
            let(:viewport) { square.with(scale: 6) }
            let(:largest_scale) { ->(_viewport) { 4 } }

            it 'turns it to the largest that fits', :aggregate_failures do
              expect(video.turn(:scale, -1)).to eq(:viewport)
              expect(video.viewport).to eq(square.with(scale: 4))
            end
          end

          context 'but the scale is the smallest' do
            let(:viewport) { square.with(scale: 1) }
            let(:largest_scale) { ->(_viewport) { 4 } }

            it 'is nil, the viewport as it was', :aggregate_failures do
              expect(video.turn(:scale, -1)).to be_nil
              expect(video.viewport).to eq(square.with(scale: 1))
            end
          end

          context 'and the scale fits the monitor' do
            let(:viewport) { square }
            let(:largest_scale) { ->(_viewport) { 4 } }

            it 'turns the scale down', :aggregate_failures do
              expect(video.turn(:scale, -1)).to eq(:viewport)
              expect(video.viewport).to eq(square.with(scale: 2))
            end
          end
        end
      end
    end

    context 'when the entry is ASPECT' do
      let(:fullscreen) { false }

      context 'and it is turned forward' do
        context 'but the pixels are already 8:7' do
          let(:viewport) { square.with(scale: 6, pixel_aspect: Rational(8, 7)) }
          let(:largest_scale) { ->(_viewport) { 4 } }

          it 'is nil, the viewport as it was, at its own scale', :aggregate_failures do
            expect(video.turn(:aspect, 1)).to be_nil
            expect(video.viewport).to eq(viewport)
          end
        end

        context 'and the scale still fits' do
          let(:viewport) { square }
          let(:largest_scale) { ->(_viewport) { 4 } }

          it 'stretches the pixels to 8:7', :aggregate_failures do
            expect(video.turn(:aspect, 1)).to eq(:viewport)
            expect(video.viewport).to eq(square.with(pixel_aspect: Rational(8, 7)))
          end
        end

        context 'but the scale no longer fits' do
          let(:viewport) { square }
          let(:largest_scale) { ->(viewport) { { 1 => 3, Rational(8, 7) => 2 }.fetch(viewport.pixel_aspect) } }

          it 'stretches the pixels to 8:7 at the largest scale that fits', :aggregate_failures do
            expect(video.turn(:aspect, 1)).to eq(:viewport)
            expect(video.viewport).to eq(square.with(scale: 2, pixel_aspect: Rational(8, 7)))
          end
        end
      end
    end

    context 'when the entry is OVERSCAN' do
      let(:fullscreen) { false }

      context 'and it is turned forward' do
        let(:viewport) { square }
        let(:largest_scale) { ->(_viewport) { 4 } }

        it 'crops the overscan', :aggregate_failures do
          expect(video.turn(:overscan, 1)).to eq(:viewport)
          expect(video.viewport).to eq(square.with(crop_overscan: true))
        end
      end

      context 'and it is turned back' do
        context 'but the overscan is already shown' do
          let(:viewport) { square.with(scale: 6) }
          let(:largest_scale) { ->(_viewport) { 4 } }

          it 'is nil, the viewport as it was, at its own scale', :aggregate_failures do
            expect(video.turn(:overscan, -1)).to be_nil
            expect(video.viewport).to eq(viewport)
          end
        end

        context 'and the overscan is cropped, the scale no longer fitting once it is shown' do
          let(:viewport) { square.with(scale: 4, crop_overscan: true) }
          let(:largest_scale) { ->(viewport) { { true => 4, false => 3 }.fetch(viewport.crop_overscan) } }

          it 'shows the overscan at the largest scale that fits', :aggregate_failures do
            expect(video.turn(:overscan, -1)).to eq(:viewport)
            expect(video.viewport).to eq(square)
          end
        end
      end
    end

    context 'when the entry is FULLSCREEN' do
      let(:viewport) { square }
      let(:largest_scale) { ->(_viewport) { 4 } }

      context 'and it is turned forward' do
        context 'but the window is already fullscreen' do
          let(:fullscreen) { true }

          it 'is nil, still fullscreen', :aggregate_failures do
            expect(video.turn(:fullscreen, 1)).to be_nil
            expect(video.fullscreen).to be(true)
          end
        end

        context 'and the window is not fullscreen' do
          let(:fullscreen) { false }

          it 'turns it fullscreen, the viewport as it was', :aggregate_failures do
            expect(video.turn(:fullscreen, 1)).to eq(:fullscreen)
            expect(video).to have_attributes(fullscreen: true, viewport: square)
          end
        end
      end

      context 'and it is turned back' do
        context 'but the window is not fullscreen' do
          let(:fullscreen) { false }

          it 'is nil, still not fullscreen', :aggregate_failures do
            expect(video.turn(:fullscreen, -1)).to be_nil
            expect(video.fullscreen).to be(false)
          end
        end

        context 'and the window is fullscreen' do
          let(:fullscreen) { true }

          it 'turns it back to a window', :aggregate_failures do
            expect(video.turn(:fullscreen, -1)).to eq(:fullscreen)
            expect(video.fullscreen).to be(false)
          end
        end
      end
    end
  end

  describe '#fullscreen=' do
    subject(:video) do
      described_class.new(viewport: Ruby::Nes::Frontends::Viewport::DEFAULT, fullscreen: false, largest_scale:)
    end

    let(:largest_scale) { ->(_viewport) { 4 } }

    context 'when the hotkey turned the window fullscreen' do
      it 'turns from it' do
        video.fullscreen = true

        expect(video.turn(:fullscreen, -1)).to eq(:fullscreen)
      end
    end
  end

  describe '#rows' do
    subject(:video) { described_class.new(viewport:, fullscreen:, largest_scale: ->(_viewport) { 4 }) }

    context 'when the window is not fullscreen' do
      let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }
      let(:fullscreen) { false }

      it "shows each row's value, every row available" do
        expect(video.rows).to eq(
          [
            Ruby::Nes::Frontends::Settings::Screen::Row.new(label: 'SCALE', value: '3X', available: true),
            Ruby::Nes::Frontends::Settings::Screen::Row.new(label: 'ASPECT', value: 'SQUARE', available: true),
            Ruby::Nes::Frontends::Settings::Screen::Row.new(label: 'OVERSCAN', value: 'SHOWN', available: true),
            Ruby::Nes::Frontends::Settings::Screen::Row.new(label: 'FULLSCREEN', value: 'OFF', available: true)
          ]
        )
      end
    end

    context 'when the window is fullscreen' do
      let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }
      let(:fullscreen) { true }

      it 'shows the scale in use, unavailable, and fullscreen on', :aggregate_failures do
        expect(video.rows.first)
          .to eq(Ruby::Nes::Frontends::Settings::Screen::Row.new(label: 'SCALE', value: '4X', available: false))
        expect(video.rows.last)
          .to eq(Ruby::Nes::Frontends::Settings::Screen::Row.new(label: 'FULLSCREEN', value: 'ON', available: true))
      end
    end

    context 'when the pixels are 8:7 and the overscan cropped' do
      let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 2, pixel_aspect: Rational(8, 7), crop_overscan: true) }
      let(:fullscreen) { false }

      it 'names them' do
        expect(video.rows[1..2].map(&:value)).to eq(%w[8:7 CROPPED])
      end
    end
  end
end
