# frozen_string_literal: true

require 'ruby/nes/frontends/settings'

# The settings screen's video rows (plan 41, decision 12; plan 43, decisions 5 and 10; plan 44): SCALE, ASPECT,
# OVERSCAN, FULLSCREEN, FIT and FILTER, each turned a step back (-1) or forward (1). The scale goes no further than what
# fits the monitor; ASPECT, OVERSCAN, FIT and FILTER turn through their tables (Settings::Choice). In fullscreen the
# screen decides the scale, so SCALE shows the one in use, grey, and does not turn. FIT is grey in a window and FILTER
# below the scale its filter needs, where neither shows, and both still turn: the choice is kept for when it shows.
RSpec.describe Ruby::Nes::Frontends::Settings::Video do
  describe '#turn' do
    subject(:video) do
      described_class.new(viewport:, fullscreen:, largest_scale:, fullscreen_scale: ->(_viewport) { 4 })
    end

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
      let(:viewport) { square }
      let(:fullscreen) { false }
      let(:largest_scale) { ->(_viewport) { 4 } }

      it 'turns the pixel aspect', :aggregate_failures do
        expect(video.turn(:aspect, 1)).to eq(:viewport)
        expect(video.viewport).to eq(square.with(pixel_aspect: Rational(8, 7)))
      end
    end

    context 'when the entry is OVERSCAN' do
      let(:fullscreen) { false }
      let(:largest_scale) { ->(_viewport) { 4 } }

      context 'but it is turned back from the overscan shown, its first value' do
        let(:viewport) { square.with(scale: 6) }

        it 'is nil, the viewport as it was, at its own scale', :aggregate_failures do
          expect(video.turn(:overscan, -1)).to be_nil
          expect(video.viewport).to eq(viewport)
        end
      end

      context 'and it is turned forward' do
        let(:viewport) { square }

        it 'crops the overscan', :aggregate_failures do
          expect(video.turn(:overscan, 1)).to eq(:viewport)
          expect(video.viewport).to eq(square.with(crop_overscan: true))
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

    # In a window the fit does not show; the row turns all the same.
    context 'when the entry is FIT' do
      let(:viewport) { square }
      let(:fullscreen) { false }
      let(:largest_scale) { ->(_viewport) { 4 } }

      it 'turns the fit', :aggregate_failures do
        expect(video.turn(:fit, 1)).to eq(:viewport)
        expect(video.viewport).to eq(square.with(fit: Ruby::Nes::Frontends::Fit::INTEGER))
      end
    end

    context 'when the entry is FILTER' do
      let(:viewport) { square }
      let(:fullscreen) { false }
      let(:largest_scale) { ->(_viewport) { 4 } }

      it 'turns the filter', :aggregate_failures do
        expect(video.turn(:filter, 1)).to eq(:viewport)
        expect(video.viewport).to eq(square.with(filter: Ruby::Nes::Frontends::Filter::SCANLINES))
      end
    end
  end

  describe '#fullscreen=' do
    subject(:video) do
      described_class.new(
        viewport: Ruby::Nes::Frontends::Viewport::DEFAULT,
        fullscreen: false,
        largest_scale: ->(_viewport) { 4 },
        fullscreen_scale: ->(_viewport) { 4 }
      )
    end

    context 'when the hotkey turned the window fullscreen' do
      it 'turns from it' do
        video.fullscreen = true

        expect(video.turn(:fullscreen, -1)).to eq(:fullscreen)
      end
    end
  end

  describe '#rows' do
    subject(:video) do
      described_class.new(viewport:, fullscreen:, largest_scale: ->(_viewport) { 4 }, fullscreen_scale:)
    end

    context 'when the window is not fullscreen' do
      let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }
      let(:fullscreen) { false }
      let(:fullscreen_scale) { ->(_viewport) { 4 } }

      it "shows each row's value, FIT unavailable" do
        expect(video.rows).to eq(
          [
            Ruby::Nes::Frontends::Settings::Screen::Row.new(label: 'SCALE', value: '3X', available: true),
            Ruby::Nes::Frontends::Settings::Screen::Row.new(label: 'ASPECT', value: 'SQUARE', available: true),
            Ruby::Nes::Frontends::Settings::Screen::Row.new(label: 'OVERSCAN', value: 'SHOWN', available: true),
            Ruby::Nes::Frontends::Settings::Screen::Row.new(label: 'FULLSCREEN', value: 'OFF', available: true),
            Ruby::Nes::Frontends::Settings::Screen::Row.new(label: 'FIT', value: 'ASPECT', available: false),
            Ruby::Nes::Frontends::Settings::Screen::Row.new(label: 'FILTER', value: 'NONE', available: true)
          ]
        )
      end
    end

    context 'when the window is fullscreen' do
      let(:fullscreen) { true }

      context 'and the scale in use is whole' do
        let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }
        let(:fullscreen_scale) { ->(_viewport) { 4 } }

        it 'shows the scale in use, unavailable, fullscreen on and FIT available', :aggregate_failures do
          expect(video.rows[0])
            .to eq(Ruby::Nes::Frontends::Settings::Screen::Row.new(label: 'SCALE', value: '4X', available: false))
          expect(video.rows[3])
            .to eq(Ruby::Nes::Frontends::Settings::Screen::Row.new(label: 'FULLSCREEN', value: 'ON', available: true))
          expect(video.rows[4])
            .to eq(Ruby::Nes::Frontends::Settings::Screen::Row.new(label: 'FIT', value: 'ASPECT', available: true))
        end
      end

      # CRT needs 3 screen pixels per NES line: the window's scale, 2, is too small; the monitor's, 4.5, is not.
      context "and the filter fits the scale in use, not the window's" do
        let(:viewport) do
          Ruby::Nes::Frontends::Viewport::DEFAULT.with(scale: 2, filter: Ruby::Nes::Frontends::Filter::CRT)
        end
        let(:fullscreen_scale) { ->(_viewport) { Rational(9, 2) } }

        it 'shows the filter available' do
          expect(video.rows[5])
            .to eq(Ruby::Nes::Frontends::Settings::Screen::Row.new(label: 'FILTER', value: 'CRT', available: true))
        end
      end

      # 1080 lines over the 224 the crop shows: 4.82.
      context 'and the scale in use is fractional' do
        let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }
        let(:fullscreen_scale) { ->(_viewport) { Rational(135, 28) } }

        it 'shows it to one decimal' do
          expect(video.rows[0].value).to eq('4.8X')
        end
      end
    end

    context "when the filter needs a larger scale than the window's" do
      let(:viewport) do
        Ruby::Nes::Frontends::Viewport::DEFAULT.with(scale: 2, filter: Ruby::Nes::Frontends::Filter::CRT)
      end
      let(:fullscreen) { false }
      let(:fullscreen_scale) { ->(_viewport) { 4 } }

      it 'shows the filter chosen, unavailable' do
        expect(video.rows[5])
          .to eq(Ruby::Nes::Frontends::Settings::Screen::Row.new(label: 'FILTER', value: 'CRT', available: false))
      end
    end

    context 'when the pixels are 8:7, the overscan cropped, the picture stretched and scanlined' do
      let(:viewport) do
        Ruby::Nes::Frontends::Viewport.new(
          scale: 2,
          pixel_aspect: Rational(8, 7),
          crop_overscan: true,
          fit: Ruby::Nes::Frontends::Fit::STRETCH,
          filter: Ruby::Nes::Frontends::Filter::SCANLINES
        )
      end
      let(:fullscreen) { false }
      let(:fullscreen_scale) { ->(_viewport) { 4 } }

      it 'names them' do
        expect(video.rows.values_at(1, 2, 4, 5).map(&:value)).to eq(%w[8:7 CROPPED STRETCH SCANLINES])
      end
    end
  end
end
