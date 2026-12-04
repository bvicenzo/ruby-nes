# frozen_string_literal: true

require 'ruby/nes/frontends/settings'

# The settings screen (plan 41, decisions 4 and 11; plan 43): VOLUME, then the video rows (Settings::Video: SCALE,
# ASPECT, OVERSCAN, FULLSCREEN), one per row, navigated as a menu's entries; left and right turn the one in focus. The
# volume steps as the hotkeys step it. Its picture is the controls screen's, without pages.
RSpec.describe Ruby::Nes::Frontends::Settings::Panel do
  describe '#tick' do
    subject(:panel) do
      described_class.new(volume:, viewport:, fullscreen: false, largest_scale:, fullscreen_scale: largest_scale)
    end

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

      context 'and the focus is on a video row' do
        let(:volume) { Ruby::Nes::Frontends::Volume.new(level: 7) }
        let(:viewport) { square }

        context 'but turning it changes nothing' do
          let(:largest_scale) { ->(_viewport) { 3 } }

          before { panel.tick(buttons.fetch(:down)) }

          it 'is nil, turning nothing', :aggregate_failures do
            expect(panel.tick(buttons.fetch(:right))).to be_nil
            expect(panel).to have_attributes(volume:, viewport: square, fullscreen: false)
          end
        end

        context 'and it changes the viewport' do
          let(:largest_scale) { ->(_viewport) { 4 } }

          before { panel.tick(buttons.fetch(:down)) }

          it 'says so, the volume as it was', :aggregate_failures do
            expect(panel.tick(buttons.fetch(:right))).to eq(:viewport)
            expect(panel).to have_attributes(viewport: square.with(scale: 4), volume:)
          end
        end

        context 'and it changes fullscreen' do
          let(:largest_scale) { ->(_viewport) { 4 } }

          before { 4.times { panel.tick(buttons.fetch(:down)) } }

          it 'says so', :aggregate_failures do
            expect(panel.tick(buttons.fetch(:right))).to eq(:fullscreen)
            expect(panel).to have_attributes(fullscreen: true, viewport: square)
          end
        end
      end
    end
  end

  describe '#volume=' do
    subject(:panel) do
      described_class.new(
        volume: Ruby::Nes::Frontends::Volume::FULL,
        viewport:,
        fullscreen: false,
        largest_scale: ->(_viewport) { 3 },
        fullscreen_scale: ->(_viewport) { 3 }
      )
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

  describe '#fullscreen=' do
    subject(:panel) do
      described_class.new(
        volume: Ruby::Nes::Frontends::Volume::FULL,
        viewport: Ruby::Nes::Frontends::Viewport::DEFAULT,
        fullscreen: false,
        largest_scale: ->(_viewport) { 4 },
        fullscreen_scale: ->(_viewport) { 4 }
      )
    end

    context 'when the hotkey turned the window fullscreen' do
      it 'shows it, the player having changed nothing', :aggregate_failures do
        panel.fullscreen = true

        expect(ScreenText.rows(panel.picture)[9]).to eq('  FULLSCREEN    ON              ')
        expect(panel).not_to be_changed
      end
    end
  end

  describe '#changed?' do
    subject(:panel) do
      described_class.new(
        volume: Ruby::Nes::Frontends::Volume::FULL,
        viewport:,
        fullscreen: false,
        largest_scale: ->(_viewport) { 3 },
        fullscreen_scale: ->(_viewport) { 3 }
      )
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

    context 'when fullscreen changed' do
      before do
        4.times { panel.tick(buttons.fetch(:down)) }
        panel.tick(buttons.fetch(:right))
      end

      it 'is true' do
        expect(panel).to be_changed
      end
    end
  end

  describe '#picture' do
    subject(:panel) do
      described_class.new(
        volume:,
        viewport: Ruby::Nes::Frontends::Viewport::DEFAULT,
        fullscreen: false,
        largest_scale:,
        fullscreen_scale: largest_scale
      )
    end

    let(:largest_scale) { ->(_viewport) { 4 } }

    context 'when the volume is muted' do
      let(:volume) { Ruby::Nes::Frontends::Volume.new(level: 7, muted: true) }

      it 'says so on the VOLUME row' do
        expect(ScreenText.rows(panel.picture)[5]).to eq(' ▶VOLUME        MUTED           ')
      end
    end

    context 'when the volume is not muted' do
      let(:volume) { Ruby::Nes::Frontends::Volume.new(level: 7) }

      it 'shows the title, each setting with its value, the cursor on the first and the hints' do
        expect(ScreenText.rows(panel.picture).values_at(1, 3, 5, 6, 7, 8, 9, 26, 27)).to eq(
          [
            '            SETTINGS            ',
            ' ' * 32,
            ' ▶VOLUME        70%             ',
            '  SCALE         3X              ',
            '  ASPECT        SQUARE          ',
            '  OVERSCAN      SHOWN           ',
            '  FULLSCREEN    OFF             ',
            '       LEFT RIGHT CHANGE        ',
            '             B BACK             '
          ]
        )
      end
    end
  end
end
