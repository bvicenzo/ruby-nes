# frozen_string_literal: true

require 'ruby/nes/frontends/settings'

# The controls screen's state (plan 40), from a Frontends::Config: told each frame the buttons pressed on controller
# 1 and the inputs pressed (keys, and the first gamepad's buttons tapped), it does what the player asks in its menu
# (Settings::Menu) on its bindings (Settings::Bindings) and says what happened, for the window to follow: a capture
# begun, a change made, or the way back. While a capture is going on (Settings::Capture) the menu's buttons do nothing,
# and the first input of the page's device becomes the action's, taken from the action that held it, which the screen
# then says over two rows until the player asks for something else; the menu's inputs and L + R cancel it (`cancel`),
# which the screen names. Its picture is Settings::Screen's.
RSpec.describe Ruby::Nes::Frontends::Settings::Editor do
  describe '#tick' do
    subject(:editor) { described_class.new(config) }

    let(:buttons) { Ruby::Nes::Input::Controller::BUTTONS }
    let(:defaults) { Ruby::Nes::Frontends::Config::DEFAULTS }

    context 'when a capture is going on' do
      let(:config) { Ruby::Nes::Frontends::Config.parse('') }

      context "but only the other device's inputs were pressed" do
        before { editor.tick(buttons.fetch(:a), keys_pressed: [], buttons_tapped: []) }

        it 'changes nothing and goes on capturing', :aggregate_failures do
          expect(editor.tick(buttons.fetch(:b), keys_pressed: [], buttons_tapped: ['middle'])).to be_nil
          expect(editor).to be_capturing
          expect(editor.config.keys).to eq(defaults)
        end
      end

      context 'but the time runs out' do
        before do
          editor.tick(buttons.fetch(:a), keys_pressed: [], buttons_tapped: [])
          (Ruby::Nes::Frontends::Settings::Capture::TIMEOUT_FRAMES - 1).times do
            editor.tick(0, keys_pressed: [], buttons_tapped: [])
          end
        end

        it 'ends the capture, changing nothing', :aggregate_failures do
          expect(editor.tick(0, keys_pressed: [], buttons_tapped: [])).to be_nil
          expect(editor).not_to be_capturing
          expect(editor.config.keys).to eq(defaults)
        end
      end

      context "and an input of the page's device was pressed" do
        context "and the page is the gamepad's" do
          before do
            editor.tick(buttons.fetch(:right), keys_pressed: [], buttons_tapped: [])
            editor.tick(buttons.fetch(:down), keys_pressed: [], buttons_tapped: [])
            editor.tick(buttons.fetch(:a), keys_pressed: [], buttons_tapped: [])
          end

          it 'binds the button tapped to the action and ends the capture', :aggregate_failures do
            changed = editor.tick(0, keys_pressed: ['q'], buttons_tapped: ['left_trigger_1'])

            expect(changed).to eq(described_class::CHANGED)
            expect(editor.config.gamepad_buttons).to include(b: ['left_trigger_1'])
            expect(editor).not_to be_capturing
          end
        end

        context "and the page is the keyboard's" do
          before { editor.tick(buttons.fetch(:a), keys_pressed: [], buttons_tapped: []) }

          it 'binds the key pressed to the action and ends the capture', :aggregate_failures do
            changed = editor.tick(0, keys_pressed: ['left_control'], buttons_tapped: ['middle'])

            expect(changed).to eq(described_class::CHANGED)
            expect(editor.config.keys).to eq(defaults.merge(a: ['left_control']))
            expect(editor).not_to be_capturing
          end
        end
      end
    end

    context 'when no capture is going on' do
      context 'and the menu asks to go back' do
        let(:config) { Ruby::Nes::Frontends::Config.parse('') }

        it 'goes back' do
          expect(editor.tick(buttons.fetch(:b), keys_pressed: [], buttons_tapped: []))
            .to eq(Ruby::Nes::Frontends::Screens::Choices::BACK)
        end
      end

      context 'and it asks to capture' do
        let(:config) { Ruby::Nes::Frontends::Config.parse('') }

        it 'begins a capture', :aggregate_failures do
          capturing = editor.tick(buttons.fetch(:a), keys_pressed: ['x'], buttons_tapped: [])

          expect(capturing).to eq(described_class::CAPTURING)
          expect(editor).to be_capturing
        end
      end

      context "and it asks for the action's defaults" do
        let(:config) { Ruby::Nes::Frontends::Config.parse("keys:\n  a: c\n") }

        it 'restores them', :aggregate_failures do
          changed = editor.tick(buttons.fetch(:select), keys_pressed: [], buttons_tapped: [])

          expect(changed).to eq(described_class::CHANGED)
          expect(editor.config.keys).to eq(defaults)
        end
      end

      context "and it asks for the page's defaults" do
        let(:config) { Ruby::Nes::Frontends::Config.parse("keys:\n  a: c\n  quit: q\n") }

        before do
          (Ruby::Nes::Frontends::Settings::Menu::ENTRIES.size - 1).times do
            editor.tick(buttons.fetch(:down), keys_pressed: [], buttons_tapped: [])
          end
        end

        it 'restores them', :aggregate_failures do
          expect(editor.tick(buttons.fetch(:a), keys_pressed: [], buttons_tapped: [])).to eq(described_class::CHANGED)
          expect(editor.config.keys).to eq(defaults)
        end
      end

      context 'and it asks for nothing' do
        let(:config) { Ruby::Nes::Frontends::Config.parse('') }

        it 'changes nothing', :aggregate_failures do
          expect(editor.tick(0, keys_pressed: ['x'], buttons_tapped: [])).to be_nil
          expect(editor.config.keys).to eq(defaults)
        end
      end
    end
  end

  describe '#cancel' do
    subject(:editor) { described_class.new(Ruby::Nes::Frontends::Config.parse('')) }

    context 'when a capture is going on' do
      before do
        editor.tick(Ruby::Nes::Input::Controller::BUTTONS.fetch(:a), keys_pressed: [], buttons_tapped: [])
      end

      it 'ends it, binding nothing', :aggregate_failures do
        editor.cancel

        expect(editor).not_to be_capturing
        expect(editor.tick(0, keys_pressed: ['q'], buttons_tapped: [])).to be_nil
        expect(editor.config.keys).to eq(Ruby::Nes::Frontends::Config::DEFAULTS)
      end
    end
  end

  describe '#picture' do
    subject(:editor) { described_class.new(config) }

    let(:buttons) { Ruby::Nes::Input::Controller::BUTTONS }

    context 'when a capture is going on' do
      context "and the page is the gamepad's" do
        let(:config) { Ruby::Nes::Frontends::Config.parse('') }

        before do
          editor.tick(buttons.fetch(:left), keys_pressed: [], buttons_tapped: [])
          Ruby::Nes::Frontends::Settings::Menu::ENTRIES.index(:previous_slot).times do
            editor.tick(buttons.fetch(:down), keys_pressed: [], buttons_tapped: [])
          end
          editor.tick(buttons.fetch(:start), keys_pressed: [], buttons_tapped: [])
        end

        it 'asks for a button' do
          expect(ScreenText.rows(editor.picture)[24..25])
            .to eq(['       PRESS A BUTTON FOR       ', '         PREVIOUS SLOT          '])
        end
      end

      context "and the page is the keyboard's" do
        context "and the menu's inputs are the defaults" do
          let(:config) { Ruby::Nes::Frontends::Config.parse('') }

          before { editor.tick(buttons.fetch(:a), keys_pressed: [], buttons_tapped: []) }

          it 'asks for a key, naming what cancels and the seconds left' do
            expect(ScreenText.rows(editor.picture)[24..27]).to eq(
              [
                '        PRESS A KEY FOR         ',
                '               A                ',
                '      CANCEL: ESCAPE, L+R       ',
                '         5 SECONDS LEFT         '
              ]
            )
          end
        end

        context 'and the config gave the menu other inputs' do
          let(:config) do
            Ruby::Nes::Frontends::Config.parse("keys:\n  menu: tab\ngamepad:\n  menu: middle\n")
          end

          before { editor.tick(buttons.fetch(:a), keys_pressed: [], buttons_tapped: []) }

          it 'names them as what cancels' do
            expect(ScreenText.rows(editor.picture)[26]).to eq('    CANCEL: TAB, L+R, GUIDE     ')
          end
        end
      end
    end

    context 'when no capture is going on' do
      context 'and the last capture took its input from another action' do
        let(:config) { Ruby::Nes::Frontends::Config.parse("keys:\n  previous_slot: right_control\n") }

        before do
          editor.tick(buttons.fetch(:a), keys_pressed: [], buttons_tapped: [])
          editor.tick(0, keys_pressed: ['right_control'], buttons_tapped: [])
        end

        context 'but the player asked for something since' do
          before { editor.tick(buttons.fetch(:right), keys_pressed: [], buttons_tapped: []) }

          it 'says nothing of it' do
            expect(ScreenText.rows(editor.picture)[24..25]).to all(eq(' ' * 32))
          end
        end

        context 'and the player asked for nothing since' do
          before { editor.tick(0, keys_pressed: [], buttons_tapped: []) }

          it 'says the input and the action it was taken from' do
            expect(ScreenText.rows(editor.picture)[24..25])
              .to eq(['         RIGHT CONTROL          ', '    TAKEN FROM PREVIOUS SLOT    '])
          end
        end
      end

      context 'and no input was taken from another action' do
        let(:config) { Ruby::Nes::Frontends::Config.parse('') }

        context "and the page is the gamepad's" do
          before { editor.tick(buttons.fetch(:right), keys_pressed: [], buttons_tapped: []) }

          it 'names the buttons by their place on a SNES pad, the menu on L+R', :aggregate_failures do
            rows = ScreenText.rows(editor.picture)

            expect(rows[3]).to eq('       KEYBOARD  [GAMEPAD]      ')
            expect(rows[5]).to eq(' ▶A             A, X            ')
            expect(rows[15]).to eq('  MENU          L+R             ')
          end
        end

        context "and the page is the keyboard's" do
          context 'and the focus is on the first entry' do
            it 'shows the title, the tabs, the first actions, the menu grey and the hints', :aggregate_failures do
              frame = editor.picture
              rows = ScreenText.rows(frame)

              expect(rows[1..3]).to eq(
                ['            CONTROLS            ', ' ' * 32, '      [KEYBOARD]  GAMEPAD       ']
              )
              expect(rows[5..7]).to eq(
                [
                  ' ▶A             X               ',
                  '  B             Z               ',
                  '  SELECT        RIGHT SHIFT     '
                ]
              )
              expect(rows[15]).to eq('  MENU          ESCAPE          ')
              expect(ScreenText.colours(frame, row: 15)).to eq([0x10])
              expect(rows[21..22]).to eq(['  NEXT SLOT     F8              ', '  VOLUME DOWN   MINUS           '])
              expect(rows[24..27]).to eq(
                [' ' * 32, ' ' * 32, '    A CHANGE  SELECT DEFAULT    ', '    LEFT RIGHT PAGE  B BACK     ']
              )
            end
          end

          context 'and the focus moved to DEFAULTS' do
            before do
              (Ruby::Nes::Frontends::Settings::Menu::ENTRIES.size - 1).times do
                editor.tick(buttons.fetch(:down), keys_pressed: [], buttons_tapped: [])
              end
            end

            it 'shows the last entries, DEFAULTS in focus on the last entry row', :aggregate_failures do
              rows = ScreenText.rows(editor.picture)

              expect(rows[5]).to eq('  UP            UP              ')
              expect(rows[19..22]).to eq(
                [
                  '  VOLUME UP     EQUAL           ',
                  '  MUTE          M               ',
                  '  FULLSCREEN    F11             ',
                  ' ▶DEFAULTS                      '
                ]
              )
            end
          end
        end
      end
    end
  end
end
