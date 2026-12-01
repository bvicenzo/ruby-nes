# frozen_string_literal: true

require 'ruby/nes/frontends/settings'

# Moving about the controls screen (plan 40, decision 7), told each frame the buttons pressed on controller 1: its
# entries are every controller button and hotkey, then DEFAULTS, navigated as a menu's (Screens::Choices); left and
# right turn to the other page, the keyboard's or the gamepad's. It says what the player asked for: B goes back, A or
# Start on an action captures its new input, Select on an action restores its defaults, A or Start on DEFAULTS restores
# the page's. The menu action is shown but cannot be changed: it is the way out.
RSpec.describe Ruby::Nes::Frontends::Settings::Menu do
  describe '#tick' do
    subject(:menu) { described_class.new }

    let(:buttons) { Ruby::Nes::Input::Controller::BUTTONS }
    let(:menu_row) { described_class::ENTRIES.index(:menu) }
    let(:defaults_row) { described_class::ENTRIES.index(:defaults) }

    context 'when B is pressed' do
      it 'goes back' do
        expect(menu.tick(Ruby::Nes::Bits.set_flag(buttons.fetch(:b), buttons.fetch(:a))))
          .to eq(Ruby::Nes::Frontends::Screens::Choices::BACK)
      end
    end

    context 'when left is pressed' do
      it 'turns to the gamepad page, asking for nothing', :aggregate_failures do
        expect(menu.tick(buttons.fetch(:left))).to be_nil
        expect(menu.device).to eq(:gamepad)
      end
    end

    context 'when right is pressed' do
      context 'and the page was turned before' do
        before { menu.tick(buttons.fetch(:right)) }

        it 'turns back to the keyboard page' do
          menu.tick(buttons.fetch(:right))

          expect(menu.device).to eq(:keys)
        end
      end

      context 'and the page was never turned' do
        it 'turns to the gamepad page' do
          menu.tick(buttons.fetch(:right))

          expect(menu.device).to eq(:gamepad)
        end
      end
    end

    context 'when Select is pressed' do
      context 'but the focus is on the menu action' do
        before { menu_row.times { menu.tick(buttons.fetch(:down)) } }

        it 'asks for nothing' do
          expect(menu.tick(buttons.fetch(:select))).to be_nil
        end
      end

      context 'but the focus is on DEFAULTS' do
        before { defaults_row.times { menu.tick(buttons.fetch(:down)) } }

        it 'asks for nothing' do
          expect(menu.tick(buttons.fetch(:select))).to be_nil
        end
      end

      context 'and the focus is on another action' do
        it "asks for the action's defaults" do
          expect(menu.tick(buttons.fetch(:select))).to eq(:restore)
        end
      end
    end

    context 'when A or Start choose' do
      context 'but the focus is on the menu action' do
        before { menu_row.times { menu.tick(buttons.fetch(:down)) } }

        it 'asks for nothing' do
          expect(menu.tick(buttons.fetch(:a))).to be_nil
        end
      end

      context 'and the focus is on DEFAULTS' do
        before { defaults_row.times { menu.tick(buttons.fetch(:down)) } }

        it "asks for the page's defaults" do
          expect(menu.tick(buttons.fetch(:start))).to eq(:restore_all)
        end
      end

      context 'and the focus is on another action' do
        it 'asks to capture its new input' do
          expect(menu.tick(buttons.fetch(:a))).to eq(:capture)
        end
      end
    end

    context 'when down is pressed' do
      it 'moves the focus to the next action, asking for nothing', :aggregate_failures do
        expect(menu.tick(buttons.fetch(:down))).to be_nil
        expect(menu.action).to eq(:b)
      end
    end

    context 'when nothing is pressed' do
      it 'asks for nothing, the focus on the first action of the keyboard page', :aggregate_failures do
        expect(menu.tick(0)).to be_nil
        expect(menu).to have_attributes(action: :a, device: :keys)
      end
    end
  end
end
