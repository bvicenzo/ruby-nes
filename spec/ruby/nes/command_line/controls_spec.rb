# frozen_string_literal: true

require 'ruby/nes/command_line'

# The controls screen in the window (plan 40), opened from the pause menu and the ROM list's menu. Each frame the window
# gets the screen's picture (Frontends::Settings::Editor), filling the frame with silence itself (plan 41, decision 9);
# then the menu's key or buttons cancel a capture going on, or else leave the screen, or the editor is told controller
# 1's presses and the inputs pressed. A capture begun or a change made starts the window's input over
# (Frontends::Base#resume), so the button that began it, or a key just bound, is no press; a change rebinds the window
# at once. The screen starts from the window's settings file (CommandLine::SettingsFile, plan 41), and leaving it hands
# the controls to the file to save (decision 6). Masks are in report order (Input::Controller::BUTTONS).
RSpec.describe Ruby::Nes::CommandLine::Controls do
  describe '#open' do
    subject(:controls) { described_class.new(settings_file:) }

    let(:settings_file) { instance_double(Ruby::Nes::CommandLine::SettingsFile, config:, save: nil) }
    let(:config) { Ruby::Nes::Frontends::Config.parse('') }
    let(:changed_config) { Ruby::Nes::Frontends::Config.parse("keys:\n  quit: q\n") }

    before { allow(Ruby::Nes::Frontends::Settings::Editor).to receive(:new).and_return(editor) }

    context 'when the window stops running' do
      let(:frontend) { instance_double(Ruby::Nes::Frontends::Base, running?: false, button_states: [0, 0]) }
      let(:editor) { instance_double(Ruby::Nes::Frontends::Settings::Editor, config:, tick: nil) }

      it 'tells the editor nothing' do
        controls.open(frontend)

        expect(editor).not_to have_received(:tick)
      end
    end

    context 'when the window runs' do
      let(:frontend) do
        instance_double(
          Ruby::Nes::Frontends::Base,
          present: nil,
          button_states: [0, 0],
          keys_pressed: ['x'],
          buttons_tapped: ['middle'],
          resume: nil,
          rebind: nil
        )
      end

      context "and the menu's key is pressed" do
        context 'and a capture is going on' do
          let(:editor) do
            instance_double(
              Ruby::Nes::Frontends::Settings::Editor,
              picture: [0x0F],
              capturing?: true,
              cancel: nil,
              tick: nil,
              config:
            )
          end

          before do
            allow(frontend).to receive(:running?).and_return(true, true, false)
            allow(frontend).to receive(:menu_requested?).and_return(true, false)
          end

          it 'cancels it and resumes the window, staying on the screen', :aggregate_failures do
            controls.open(frontend)

            expect(editor).to have_received(:cancel)
            expect(frontend).to have_received(:resume)
            expect(editor).to have_received(:tick).once
          end
        end

        context 'and none is going on' do
          let(:editor) do
            instance_double(
              Ruby::Nes::Frontends::Settings::Editor, picture: [0x0F], capturing?: false, tick: nil, config:
            )
          end

          before { allow(frontend).to receive_messages(running?: true, menu_requested?: true) }

          it 'leaves the screen, the picture presented once', :aggregate_failures do
            controls.open(frontend)

            expect(frontend).to have_received(:present).with([0x0F]).once
            expect(editor).not_to have_received(:tick)
          end
        end
      end

      context 'and the editor goes back' do
        let(:editor) do
          instance_double(
            Ruby::Nes::Frontends::Settings::Editor,
            picture: [0x0F],
            tick: Ruby::Nes::Frontends::Screens::Choices::BACK,
            config:
          )
        end

        before { allow(frontend).to receive_messages(running?: true, menu_requested?: false) }

        it "leaves the screen, the editor told the frame's presses and inputs", :aggregate_failures do
          controls.open(frontend)

          expect(editor).to have_received(:tick).with(0, keys_pressed: ['x'], buttons_tapped: ['middle']).once
          expect(frontend).not_to have_received(:resume)
        end
      end

      context 'and the editor begins a capture' do
        let(:editor) do
          instance_double(
            Ruby::Nes::Frontends::Settings::Editor,
            picture: [0x0F],
            tick: Ruby::Nes::Frontends::Settings::Editor::CAPTURING,
            config:
          )
        end

        before do
          allow(frontend).to receive_messages(running?: true, menu_requested?: false)
          allow(frontend).to receive(:running?).and_return(true, false)
        end

        it 'starts the window over, rebinding nothing', :aggregate_failures do
          controls.open(frontend)

          expect(frontend).to have_received(:resume)
          expect(frontend).not_to have_received(:rebind)
        end
      end

      context 'and the editor makes a change' do
        let(:editor) do
          instance_double(
            Ruby::Nes::Frontends::Settings::Editor,
            picture: [0x0F],
            tick: Ruby::Nes::Frontends::Settings::Editor::CHANGED,
            config: changed_config
          )
        end

        before do
          allow(frontend).to receive_messages(menu_requested?: false)
          allow(frontend).to receive(:running?).and_return(true, false)
        end

        it 'rebinds the window to the new controls and starts it over', :aggregate_failures do
          controls.open(frontend)

          expect(frontend).to have_received(:rebind)
            .with(keys: changed_config.keys, gamepad_buttons: changed_config.gamepad_buttons)
          expect(frontend).to have_received(:resume)
        end
      end
    end

    context 'when the screen is left' do
      let(:frontend) do
        instance_double(
          Ruby::Nes::Frontends::Base,
          running?: true,
          present: nil,
          menu_requested?: true,
          button_states: [0, 0]
        )
      end
      let(:editor) do
        instance_double(
          Ruby::Nes::Frontends::Settings::Editor, picture: [0x0F], capturing?: false, config: changed_config
        )
      end

      it "starts from the settings file's config and hands it the controls to save", :aggregate_failures do
        controls.open(frontend)

        expect(Ruby::Nes::Frontends::Settings::Editor).to have_received(:new).with(config)
        expect(settings_file).to have_received(:save).with(changed_config, frontend, 'Controls saved')
      end
    end
  end
end
