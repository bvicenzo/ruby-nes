# frozen_string_literal: true

require 'fileutils'
require 'tmpdir'
require 'ruby/nes/command_line'

# The controls screen in the window (plan 40), opened from the pause menu and the ROM list's menu. Each frame the window
# gets a frame of silence, unless paused, and the screen's picture (Frontends::Settings::Editor); then the menu's key or
# buttons cancel a capture going on, or else leave the screen, or the editor is told controller 1's presses and the
# inputs pressed. A capture begun or a change made starts the window's input over (Frontends::Base#resume), so the
# button that began it, or a key just bound, is no press; a change rebinds the window at once. Leaving the screen, the
# controls changed are written to the config file (CommandLine::ConfigFile, decision 6) and the window says so, or why
# they could not be, to be written the next time the screen is left; the next opening starts from the controls the
# window uses either way. Masks are in report order (Input::Controller::BUTTONS).
RSpec.describe Ruby::Nes::CommandLine::Controls do
  describe '#open' do
    subject(:controls) { described_class.new(key_config:, config_path:, default_config_path:, error_output:) }

    let(:directory) { Dir.mktmpdir }
    let(:config_path) { File.join(directory, 'config.yml') }
    let(:default_config_path) { File.join(directory, 'default.yml') }
    let(:error_output) { StringIO.new }
    let(:key_config) { Ruby::Nes::Frontends::KeyConfig.parse('') }
    let(:changed_config) { Ruby::Nes::Frontends::KeyConfig.parse("keys:\n  quit: q\n") }

    before { allow(Ruby::Nes::Frontends::Settings::Editor).to receive(:new).and_return(editor) }

    after { FileUtils.remove_entry(directory) }

    context 'when the window stops running' do
      let(:frontend) { instance_double(Ruby::Nes::Frontends::Base, running?: false, button_states: [0, 0]) }
      let(:editor) { instance_double(Ruby::Nes::Frontends::Settings::Editor, key_config:, tick: nil) }

      it 'tells the editor nothing and writes nothing', :aggregate_failures do
        controls.open(frontend)

        expect(editor).not_to have_received(:tick)
        expect(File).not_to exist(config_path)
      end
    end

    context 'when the window runs' do
      let(:frontend) do
        instance_double(
          Ruby::Nes::Frontends::Base,
          paused?: false,
          queue_silence: nil,
          present: nil,
          button_states: [0, 0],
          keys_pressed: ['x'],
          buttons_tapped: ['middle'],
          resume: nil,
          rebind: nil,
          notify: nil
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
              key_config:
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
              Ruby::Nes::Frontends::Settings::Editor, picture: [0x0F], capturing?: false, tick: nil, key_config:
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

      context 'and the window is paused' do
        let(:editor) do
          instance_double(
            Ruby::Nes::Frontends::Settings::Editor,
            picture: [0x0F],
            tick: Ruby::Nes::Frontends::Screens::Choices::BACK,
            key_config:
          )
        end

        before { allow(frontend).to receive_messages(running?: true, paused?: true, menu_requested?: false) }

        it 'queues no silence, the window queuing its own' do
          controls.open(frontend)

          expect(frontend).not_to have_received(:queue_silence)
        end
      end

      context 'and the editor goes back' do
        let(:editor) do
          instance_double(
            Ruby::Nes::Frontends::Settings::Editor,
            picture: [0x0F],
            tick: Ruby::Nes::Frontends::Screens::Choices::BACK,
            key_config:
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
            key_config:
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
            key_config: changed_config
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
          paused?: false,
          queue_silence: nil,
          present: nil,
          menu_requested?: true,
          button_states: [0, 0],
          notify: nil
        )
      end

      context 'and nothing changed' do
        let(:editor) do
          instance_double(Ruby::Nes::Frontends::Settings::Editor, picture: [0x0F], capturing?: false, key_config:)
        end

        it 'writes nothing and says nothing', :aggregate_failures do
          controls.open(frontend)

          expect(File).not_to exist(config_path)
          expect(frontend).not_to have_received(:notify)
        end
      end

      context 'and the controls changed' do
        let(:editor) do
          instance_double(
            Ruby::Nes::Frontends::Settings::Editor, picture: [0x0F], capturing?: false, key_config: changed_config
          )
        end

        context 'but the config file cannot be written' do
          before { FileUtils.chmod(0o500, directory) }

          after { FileUtils.chmod(0o700, directory) }

          it 'says why in the window and on the error output', :aggregate_failures do
            controls.open(frontend)

            expect(frontend).to have_received(:notify).with(/Permission denied/)
            expect(error_output.string).to match(/\Aruby-nes: Permission denied/)
          end

          it 'starts the next opening from the controls the window uses' do
            2.times { controls.open(frontend) }

            expect(Ruby::Nes::Frontends::Settings::Editor).to have_received(:new).with(changed_config).once
          end

          it 'writes them as the screen is left again, once the file can be written' do
            controls.open(frontend)
            FileUtils.chmod(0o700, directory)
            controls.open(frontend)

            expect(File.read(config_path)).to eq(changed_config.text)
          end
        end

        context 'and the config file is written' do
          it 'holds them, the window says so, and the next opening starts from them', :aggregate_failures do
            controls.open(frontend)
            controls.open(frontend)

            expect(File.read(config_path)).to eq(changed_config.text)
            expect(frontend).to have_received(:notify).with('Controls saved').once
            expect(Ruby::Nes::Frontends::Settings::Editor).to have_received(:new).with(changed_config).once
          end
        end
      end
    end
  end
end
