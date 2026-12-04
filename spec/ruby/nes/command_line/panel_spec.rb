# frozen_string_literal: true

require 'ruby/nes/command_line'

# The settings screen in the window (plan 41), opened from the pause menu and the ROM list's menu: the panel
# (Frontends::Settings::Panel) from the window's volume, viewport and fullscreen. Each frame a VOLUME's tone that sounds
# goes to the window, the screen's picture is presented, and the menu's key or buttons leave the screen, or the panel is
# given the window's volume and fullscreen, which hotkeys may have changed, and told controller 1's presses, and the
# window takes the volume, the viewport or the fullscreen it turned to at once, the tone starting with a volume
# (plan 43). Leaving, when the player changed anything, the settings file saves the volume, viewport and fullscreen
# shown (decision 11). Masks are in report order (Input::Controller::BUTTONS).
RSpec.describe Ruby::Nes::CommandLine::Panel do
  describe '#open' do
    subject(:screen) { described_class.new(settings_file:) }

    let(:settings_file) { instance_double(Ruby::Nes::CommandLine::SettingsFile, config:, save: nil) }
    let(:config) { Ruby::Nes::Frontends::Config.parse('') }
    let(:volume) { Ruby::Nes::Frontends::Volume.new(level: 6) }
    let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 2, pixel_aspect: 1, crop_overscan: true) }

    before do
      allow(Ruby::Nes::Frontends::Settings::Panel).to receive(:new).and_return(panel)
      allow(panel).to receive(:volume=)
      allow(panel).to receive(:fullscreen=)
    end

    context 'when the window stops running' do
      let(:frontend) do
        instance_double(
          Ruby::Nes::Frontends::Base,
          running?: false,
          button_states: [0, 0],
          volume:,
          viewport:,
          fullscreen?: false,
          largest_scale: 4,
          fullscreen_scale: 4,
          present: nil
        )
      end
      let(:panel) { instance_double(Ruby::Nes::Frontends::Settings::Panel, changed?: false) }

      it 'presents nothing and saves nothing', :aggregate_failures do
        screen.open(frontend)

        expect(frontend).not_to have_received(:present)
        expect(settings_file).not_to have_received(:save)
      end
    end

    context 'when the window runs' do
      let(:frontend) do
        instance_double(
          Ruby::Nes::Frontends::Base,
          running?: true,
          button_states: [0, 0],
          volume:,
          viewport:,
          fullscreen?: false,
          largest_scale: 4,
          fullscreen_scale: 4,
          present: nil,
          queue_audio: nil,
          menu_requested?: false
        )
      end

      context "and the menu's key is pressed" do
        let(:panel) { instance_double(Ruby::Nes::Frontends::Settings::Panel, picture: [0x0F], changed?: false) }

        before { allow(frontend).to receive(:menu_requested?).and_return(true) }

        it 'leaves the screen, the picture presented once' do
          screen.open(frontend)

          expect(frontend).to have_received(:present).with([0x0F]).once
        end
      end

      context "and a volume hotkey stepped the window's volume" do
        let(:hotkey_volume) { Ruby::Nes::Frontends::Volume.new(level: 3) }
        let(:panel) do
          instance_double(
            Ruby::Nes::Frontends::Settings::Panel,
            picture: [0x0F],
            changed?: false,
            tick: Ruby::Nes::Frontends::Screens::Choices::BACK
          )
        end

        before { allow(frontend).to receive(:volume).and_return(volume, hotkey_volume) }

        # The hotkey steps the volume as the frame is presented, so the panel turns from it in that same frame.
        it 'gives the panel the volume the frame left, before the presses', :aggregate_failures do
          screen.open(frontend)

          expect(frontend).to have_received(:present).ordered
          expect(panel).to have_received(:volume=).with(hotkey_volume).ordered
          expect(panel).to have_received(:tick).ordered
        end
      end

      context 'and the fullscreen hotkey toggled the window' do
        let(:panel) do
          instance_double(
            Ruby::Nes::Frontends::Settings::Panel,
            picture: [0x0F],
            changed?: false,
            tick: Ruby::Nes::Frontends::Screens::Choices::BACK
          )
        end

        before { allow(frontend).to receive(:fullscreen?).and_return(false, true) }

        # The hotkey toggles the window as the frame is presented, so the panel turns from it in that same frame.
        it 'gives the panel the fullscreen the frame left, before the presses', :aggregate_failures do
          screen.open(frontend)

          expect(frontend).to have_received(:present).ordered
          expect(panel).to have_received(:fullscreen=).with(true).ordered
          expect(panel).to have_received(:tick).ordered
        end
      end

      context 'and the panel goes back' do
        let(:panel) do
          instance_double(
            Ruby::Nes::Frontends::Settings::Panel,
            picture: [0x0F],
            changed?: false,
            tick: Ruby::Nes::Frontends::Screens::Choices::BACK
          )
        end

        it 'leaves the screen' do
          screen.open(frontend)

          expect(frontend).to have_received(:present).once
        end
      end

      context 'and the panel turns the volume' do
        let(:turned_volume) { Ruby::Nes::Frontends::Volume.new(level: 7) }
        let(:panel) do
          instance_double(
            Ruby::Nes::Frontends::Settings::Panel,
            picture: [0x0F],
            changed?: true,
            volume: turned_volume,
            viewport:,
            fullscreen: false
          )
        end

        before do
          allow(frontend).to receive(:volume=)
          allow(panel).to receive(:tick).and_return(:volume, Ruby::Nes::Frontends::Screens::Choices::BACK)
        end

        it 'plays at it, the tone sounding on the next frame', :aggregate_failures do
          screen.open(frontend)

          expect(frontend).to have_received(:volume=).with(turned_volume)
          expect(frontend).to have_received(:queue_audio).with(Ruby::Nes::Frontends::Tone::CHUNK).once
        end
      end

      context 'and the panel changes the viewport' do
        let(:changed_viewport) { viewport.with(scale: 3) }
        let(:panel) do
          instance_double(
            Ruby::Nes::Frontends::Settings::Panel,
            picture: [0x0F],
            changed?: true,
            volume:,
            viewport: changed_viewport,
            fullscreen: false
          )
        end

        before do
          allow(frontend).to receive(:viewport=)
          allow(panel).to receive(:tick).and_return(:viewport, Ruby::Nes::Frontends::Screens::Choices::BACK)
        end

        it 'resizes the window to it' do
          screen.open(frontend)

          expect(frontend).to have_received(:viewport=).with(changed_viewport)
        end
      end

      context 'and the panel turns fullscreen' do
        let(:panel) do
          instance_double(
            Ruby::Nes::Frontends::Settings::Panel, picture: [0x0F], changed?: true, volume:, viewport:, fullscreen: true
          )
        end

        before do
          allow(frontend).to receive(:fullscreen=)
          allow(panel).to receive(:tick).and_return(:fullscreen, Ruby::Nes::Frontends::Screens::Choices::BACK)
        end

        it 'turns the window fullscreen' do
          screen.open(frontend)

          expect(frontend).to have_received(:fullscreen=).with(true)
        end
      end

      context 'and the panel asks for nothing' do
        let(:panel) { instance_double(Ruby::Nes::Frontends::Settings::Panel, picture: [0x0F], changed?: false) }

        before do
          allow(panel).to receive(:tick).and_return(nil, Ruby::Nes::Frontends::Screens::Choices::BACK)
        end

        it 'stays on the screen, queuing no audio', :aggregate_failures do
          screen.open(frontend)

          expect(frontend).to have_received(:present).twice
          expect(frontend).not_to have_received(:queue_audio)
        end
      end
    end

    context 'when the screen is left' do
      let(:frontend) do
        instance_double(
          Ruby::Nes::Frontends::Base,
          running?: true,
          button_states: [0, 0],
          volume:,
          viewport:,
          fullscreen?: false,
          largest_scale: 4,
          fullscreen_scale: 4,
          present: nil,
          menu_requested?: true
        )
      end

      context 'and nothing was changed' do
        let(:panel) { instance_double(Ruby::Nes::Frontends::Settings::Panel, picture: [0x0F], changed?: false) }

        it 'saves nothing' do
          screen.open(frontend)

          expect(settings_file).not_to have_received(:save)
        end
      end

      # A hotkey pressed with the menu's key, in the frame the screen is left, changes the window as it is presented.
      context 'and a hotkey changed the window in the frame it was left' do
        let(:hotkey_volume) { Ruby::Nes::Frontends::Volume.new(level: 3) }
        let(:panel) do
          instance_double(
            Ruby::Nes::Frontends::Settings::Panel,
            picture: [0x0F],
            changed?: true,
            volume: hotkey_volume,
            viewport:,
            fullscreen: true
          )
        end

        before do
          allow(frontend).to receive(:volume).and_return(volume, hotkey_volume)
          allow(frontend).to receive(:fullscreen?).and_return(false, true)
        end

        it "gives the panel the window's volume and fullscreen before saving", :aggregate_failures do
          screen.open(frontend)

          expect(panel).to have_received(:volume=).with(hotkey_volume).ordered
          expect(panel).to have_received(:fullscreen=).with(true).ordered
          expect(settings_file).to have_received(:save).ordered
        end
      end

      context 'and something was changed' do
        let(:panel) do
          instance_double(
            Ruby::Nes::Frontends::Settings::Panel,
            picture: [0x0F],
            changed?: true,
            volume: Ruby::Nes::Frontends::Volume.new(level: 4),
            viewport: viewport.with(scale: 4),
            fullscreen: true
          )
        end

        it 'saves the volume, the viewport and the fullscreen shown', :aggregate_failures do
          screen.open(frontend)

          expect(Ruby::Nes::Frontends::Settings::Panel).to have_received(:new)
            .with(
              volume:,
              viewport:,
              fullscreen: false,
              largest_scale: frontend.method(:largest_scale),
              fullscreen_scale: frontend.method(:fullscreen_scale)
            )
          expect(settings_file).to have_received(:save).with(
            an_object_having_attributes(
              keys: config.keys,
              volume: Ruby::Nes::Frontends::Volume.new(level: 4),
              viewport: viewport.with(scale: 4),
              fullscreen: true
            ),
            frontend,
            'Settings saved'
          )
        end
      end
    end
  end
end
