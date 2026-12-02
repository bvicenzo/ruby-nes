# frozen_string_literal: true

require 'ruby/nes/frontends/settings'

# The settings screen (plan 41, decisions 4, 11 and 12): VOLUME, SCALE, ASPECT and OVERSCAN, one per row, navigated as a
# menu's entries; left and right turn the one in focus. The volume steps as the hotkeys step it; the scale goes no
# further than what fits the monitor, and a change of aspect or overscan that no longer fits drops it to what does.
# Its picture is the controls screen's, without pages.
RSpec.describe Ruby::Nes::Frontends::Settings::Panel do
  describe '#tick' do
    subject(:panel) { described_class.new(volume:, viewport:, largest_scale:) }

    let(:buttons) { Ruby::Nes::Input::Controller::BUTTONS }
    let(:square) { Ruby::Nes::Frontends::Viewport.new(scale: 3, pixel_aspect: 1, crop_overscan: false) }

    context 'when B is pressed' do
      let(:volume) { Ruby::Nes::Frontends::Volume.new(level: 7) }
      let(:viewport) { square }
      let(:largest_scale) { ->(_viewport) { 4 } }

      it 'goes back, turning nothing', :aggregate_failures do
        expect(panel.tick(buttons.fetch(:b) | buttons.fetch(:right)))
          .to eq(Ruby::Nes::Frontends::Screens::Choices::BACK)
        expect(panel.volume).to eq(volume)
      end
    end

    context 'when B is not pressed' do
      context 'and neither left nor right is pressed' do
        let(:volume) { Ruby::Nes::Frontends::Volume.new(level: 7) }
        let(:viewport) { square }
        let(:largest_scale) { ->(_viewport) { 4 } }

        it 'is nil, turning nothing', :aggregate_failures do
          expect(panel.tick(buttons.fetch(:down))).to be_nil
          expect(panel).to have_attributes(volume:, viewport:)
        end
      end

      context 'and the focus is on VOLUME' do
        let(:viewport) { square }
        let(:largest_scale) { ->(_viewport) { 4 } }

        context 'and left is pressed' do
          let(:volume) { Ruby::Nes::Frontends::Volume.new(level: 7) }

          it 'turns the volume a level down', :aggregate_failures do
            expect(panel.tick(buttons.fetch(:left))).to eq(:volume)
            expect(panel).to have_attributes(volume: Ruby::Nes::Frontends::Volume.new(level: 6), viewport:)
          end
        end

        context 'and right is pressed' do
          context 'and the volume is at the top' do
            let(:volume) { Ruby::Nes::Frontends::Volume::FULL }

            it 'says the volume, still full', :aggregate_failures do
              expect(panel.tick(buttons.fetch(:right))).to eq(:volume)
              expect(panel.volume).to eq(Ruby::Nes::Frontends::Volume::FULL)
            end
          end

          context 'and the volume is muted' do
            let(:volume) { Ruby::Nes::Frontends::Volume.new(level: 7, muted: true) }

            it 'turns it a level up, unmuted', :aggregate_failures do
              expect(panel.tick(buttons.fetch(:right))).to eq(:volume)
              expect(panel.volume).to eq(Ruby::Nes::Frontends::Volume.new(level: 8))
            end
          end
        end
      end

      context 'and the focus is on SCALE' do
        let(:volume) { Ruby::Nes::Frontends::Volume.new(level: 7) }

        before { panel.tick(buttons.fetch(:down)) }

        context 'and right is pressed' do
          context 'but the scale is the largest that fits the monitor' do
            let(:viewport) { square }
            let(:largest_scale) { ->(_viewport) { 3 } }

            it 'is nil, the viewport as it was', :aggregate_failures do
              expect(panel.tick(buttons.fetch(:right))).to be_nil
              expect(panel.viewport).to eq(square)
            end
          end

          context 'but the scale is larger than fits the monitor' do
            let(:viewport) { square.with(scale: 6) }
            let(:largest_scale) { ->(_viewport) { 4 } }

            it 'turns it to the largest that fits', :aggregate_failures do
              expect(panel.tick(buttons.fetch(:right))).to eq(:viewport)
              expect(panel.viewport).to eq(square.with(scale: 4))
            end
          end

          context 'and a larger one fits' do
            let(:viewport) { square }
            let(:largest_scale) { ->(_viewport) { 4 } }

            it 'turns the scale up, the volume as it was', :aggregate_failures do
              expect(panel.tick(buttons.fetch(:right))).to eq(:viewport)
              expect(panel).to have_attributes(viewport: square.with(scale: 4), volume:)
            end
          end
        end

        context 'and left is pressed' do
          context 'but the scale is larger than fits the monitor' do
            let(:viewport) { square.with(scale: 6) }
            let(:largest_scale) { ->(_viewport) { 4 } }

            it 'turns it to the largest that fits' do
              panel.tick(buttons.fetch(:left))

              expect(panel.viewport).to eq(square.with(scale: 4))
            end
          end

          context 'and the scale fits the monitor' do
            let(:viewport) { square }
            let(:largest_scale) { ->(_viewport) { 4 } }

            it 'turns the scale down' do
              panel.tick(buttons.fetch(:left))

              expect(panel.viewport).to eq(square.with(scale: 2))
            end
          end
        end
      end

      context 'and the focus is on ASPECT' do
        let(:volume) { Ruby::Nes::Frontends::Volume.new(level: 7) }

        before { 2.times { panel.tick(buttons.fetch(:down)) } }

        context 'and right is pressed' do
          context 'but the pixels are already 8:7' do
            let(:viewport) { square.with(scale: 6, pixel_aspect: Rational(8, 7)) }
            let(:largest_scale) { ->(_viewport) { 4 } }

            it 'is nil, the viewport as it was, at its own scale', :aggregate_failures do
              expect(panel.tick(buttons.fetch(:right))).to be_nil
              expect(panel.viewport).to eq(viewport)
            end
          end

          context 'and the scale still fits' do
            let(:viewport) { square }
            let(:largest_scale) { ->(_viewport) { 4 } }

            it 'stretches the pixels to 8:7', :aggregate_failures do
              expect(panel.tick(buttons.fetch(:right))).to eq(:viewport)
              expect(panel.viewport).to eq(square.with(pixel_aspect: Rational(8, 7)))
            end
          end

          context 'but the scale no longer fits' do
            let(:viewport) { square }
            let(:largest_scale) { ->(viewport) { { 1 => 3, Rational(8, 7) => 2 }.fetch(viewport.pixel_aspect) } }

            it 'stretches the pixels to 8:7 at the largest scale that fits' do
              panel.tick(buttons.fetch(:right))

              expect(panel.viewport).to eq(square.with(scale: 2, pixel_aspect: Rational(8, 7)))
            end
          end
        end
      end

      context 'and the focus is on OVERSCAN' do
        let(:volume) { Ruby::Nes::Frontends::Volume.new(level: 7) }

        before { 3.times { panel.tick(buttons.fetch(:down)) } }

        context 'and right is pressed' do
          let(:viewport) { square }
          let(:largest_scale) { ->(_viewport) { 4 } }

          it 'crops the overscan', :aggregate_failures do
            expect(panel.tick(buttons.fetch(:right))).to eq(:viewport)
            expect(panel.viewport).to eq(square.with(crop_overscan: true))
          end
        end

        context 'and left is pressed' do
          context 'but the overscan is already shown' do
            let(:viewport) { square.with(scale: 6) }
            let(:largest_scale) { ->(_viewport) { 4 } }

            it 'is nil, the viewport as it was, at its own scale', :aggregate_failures do
              expect(panel.tick(buttons.fetch(:left))).to be_nil
              expect(panel.viewport).to eq(viewport)
            end
          end

          context 'and the overscan is cropped, the scale no longer fitting once it is shown' do
            let(:viewport) { square.with(scale: 4, crop_overscan: true) }
            let(:largest_scale) { ->(viewport) { { true => 4, false => 3 }.fetch(viewport.crop_overscan) } }

            it 'shows the overscan at the largest scale that fits' do
              panel.tick(buttons.fetch(:left))

              expect(panel.viewport).to eq(square)
            end
          end
        end
      end
    end
  end

  describe '#volume=' do
    subject(:panel) do
      described_class.new(volume: Ruby::Nes::Frontends::Volume::FULL, viewport:, largest_scale: ->(_viewport) { 3 })
    end

    let(:buttons) { Ruby::Nes::Input::Controller::BUTTONS }
    let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }

    context "when a hotkey stepped the window's volume" do
      it 'shows it, the player having changed nothing', :aggregate_failures do
        panel.volume = Ruby::Nes::Frontends::Volume.new(level: 7)

        expect(ScreenText.rows(panel.picture)[5]).to eq(' ▶VOLUME        70%             ')
        expect(panel).not_to be_changed
      end

      it 'turns from it' do
        panel.volume = Ruby::Nes::Frontends::Volume.new(level: 7)
        panel.tick(buttons.fetch(:right))

        expect(panel.volume).to eq(Ruby::Nes::Frontends::Volume.new(level: 8))
      end
    end
  end

  describe '#changed?' do
    subject(:panel) do
      described_class.new(volume: Ruby::Nes::Frontends::Volume::FULL, viewport:, largest_scale: ->(_viewport) { 3 })
    end

    let(:buttons) { Ruby::Nes::Input::Controller::BUTTONS }
    let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 3, pixel_aspect: 1, crop_overscan: false) }

    context 'when nothing was turned' do
      before { panel.tick(buttons.fetch(:down)) }

      it 'is false' do
        expect(panel).not_to be_changed
      end
    end

    context 'when a video row was turned at its end' do
      before do
        panel.tick(buttons.fetch(:down))
        panel.tick(buttons.fetch(:right))
      end

      it 'is false' do
        expect(panel).not_to be_changed
      end
    end

    context 'when the volume was turned at its end' do
      before { panel.tick(buttons.fetch(:right)) }

      it 'is false' do
        expect(panel).not_to be_changed
      end
    end

    context 'when the volume changed' do
      before { panel.tick(buttons.fetch(:left)) }

      it 'is true' do
        expect(panel).to be_changed
      end
    end

    context 'when the viewport changed' do
      before do
        panel.tick(buttons.fetch(:down))
        panel.tick(buttons.fetch(:left))
      end

      it 'is true' do
        expect(panel).to be_changed
      end
    end
  end

  describe '#picture' do
    subject(:panel) { described_class.new(volume:, viewport:, largest_scale: ->(_viewport) { 4 }) }

    context 'when the volume is muted' do
      let(:volume) { Ruby::Nes::Frontends::Volume.new(level: 7, muted: true) }
      let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }

      it 'says so on the VOLUME row' do
        expect(ScreenText.rows(panel.picture)[5]).to eq(' ▶VOLUME        MUTED           ')
      end
    end

    context 'when the pixels are 8:7 and the overscan cropped' do
      let(:volume) { Ruby::Nes::Frontends::Volume::FULL }
      let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 2, pixel_aspect: Rational(8, 7), crop_overscan: true) }

      it 'names them' do
        expect(ScreenText.rows(panel.picture)[7..8])
          .to eq(['  ASPECT        8:7             ', '  OVERSCAN      CROPPED         '])
      end
    end

    context 'when the volume is not muted' do
      let(:volume) { Ruby::Nes::Frontends::Volume.new(level: 7) }
      let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }

      it 'shows the title, each setting with its value, the cursor on the first and the hints' do
        expect(ScreenText.rows(panel.picture).values_at(1, 3, 5, 6, 7, 8, 26, 27)).to eq(
          [
            '            SETTINGS            ',
            ' ' * 32,
            ' ▶VOLUME        70%             ',
            '  SCALE         3X              ',
            '  ASPECT        SQUARE          ',
            '  OVERSCAN      SHOWN           ',
            '       LEFT RIGHT CHANGE        ',
            '             B BACK             '
          ]
        )
      end
    end
  end
end
