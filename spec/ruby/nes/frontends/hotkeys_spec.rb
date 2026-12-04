# frozen_string_literal: true

require 'ruby/nes/frontends/hotkeys'

# The keys that drive the emulator rather than the controller (plan 18, decision 6): quit, pause, reset and the frame
# rate overlay, the save states' (plan 35, decision 3) and the menu's (plan 38, decision 2). A windowed frontend tells
# it once per frame which bound keys were pressed during that frame; pause and the overlay toggle on each frame their
# key is pressed, reset, the menu and a state action are asked for during that frame only, quit stays asked. The ROM
# browser starts them over between screens (plan 37, decision 7), keeping the overlay as the player left it. The first
# gamepad's buttons drive them too, a button counting as the frame it is tapped (plan 40, decisions 3 and 5), and the
# controls screen binds them anew while the window runs (plan 40). Key and button codes here are arbitrary integers, as
# each graphics library numbers its inputs its own way.
RSpec.describe Ruby::Nes::Frontends::Hotkeys do
  describe '.new' do
    context 'when a binding names something that is not an action' do
      let(:bindings) { { 80 => :pause, 83 => :rewind, 87 => :fast_forward } }

      it 'raises ArgumentError naming it' do
        expect { described_class.new(bindings) }.to raise_error(ArgumentError, /rewind, fast_forward/)
      end
    end

    context 'when every binding names an action' do
      context 'but a gamepad binding names something that is not an action' do
        let(:bindings) { { 80 => :pause } }
        let(:gamepad_buttons) { { 9 => :save_state, 11 => :rewind } }

        it 'raises ArgumentError naming it' do
          expect { described_class.new(bindings, gamepad_buttons:) }.to raise_error(ArgumentError, /rewind/)
        end
      end

      context 'and every gamepad binding names an action' do
        let(:bindings) { { 80 => :pause, 82 => :reset, 256 => :quit, 70 => :frame_rate, 27 => :menu } }
        let(:gamepad_buttons) { { 9 => :save_state, 11 => :load_state } }

        it 'builds hotkeys' do
          expect { described_class.new(bindings, gamepad_buttons:) }.not_to raise_error
        end
      end
    end
  end

  describe '#poll' do
    subject(:hotkeys) { described_class.new({ 80 => :pause, 82 => :reset }, gamepad_buttons:) }

    let(:gamepad_buttons) { { 9 => :pause, 11 => :reset } }

    context 'when a tapped gamepad button is bound to no hotkey' do
      before { hotkeys.poll(taps: [6]) { false } }

      it 'asks for nothing', :aggregate_failures do
        expect(hotkeys).not_to be_paused
        expect(hotkeys).not_to be_reset_requested
      end
    end

    context 'when a tapped gamepad button is bound to a hotkey' do
      before { hotkeys.poll(taps: [11]) { false } }

      it 'asks for its action' do
        expect(hotkeys).to be_reset_requested
      end
    end

    context 'when a key and a gamepad button of one toggle are pressed in the same poll' do
      before { hotkeys.poll(taps: [9]) { |key_code| key_code == 80 } }

      it 'toggles it once' do
        expect(hotkeys).to be_paused
      end
    end
  end

  describe '#quit?' do
    subject(:hotkeys) { described_class.new({ 256 => :quit, 80 => :pause }) }

    context 'when no quit key has been pressed' do
      before { hotkeys.poll { |key_code| key_code == 80 } }

      it 'is false' do
        expect(hotkeys).not_to be_quit
      end
    end

    context 'when a quit key has been pressed' do
      before do
        hotkeys.poll { |key_code| key_code == 256 }
        hotkeys.poll { false }
      end

      it 'is true' do
        expect(hotkeys).to be_quit
      end
    end
  end

  describe '#paused?' do
    subject(:hotkeys) { described_class.new({ 80 => :pause, 19 => :pause, 82 => :reset }) }

    context 'when no pause key has been pressed' do
      before { hotkeys.poll { |key_code| key_code == 82 } }

      it 'is false' do
        expect(hotkeys).not_to be_paused
      end
    end

    context 'when a pause key has been pressed once' do
      before do
        hotkeys.poll { |key_code| key_code == 80 }
        hotkeys.poll { false }
      end

      it 'is true' do
        expect(hotkeys).to be_paused
      end
    end

    context 'when pause keys have been pressed in two polls' do
      before do
        hotkeys.poll { |key_code| key_code == 80 }
        hotkeys.poll { |key_code| key_code == 19 }
      end

      it 'is false' do
        expect(hotkeys).not_to be_paused
      end
    end

    context 'when two pause keys are pressed in one poll' do
      before { hotkeys.poll { |key_code| [80, 19].include?(key_code) } }

      it 'is true' do
        expect(hotkeys).to be_paused
      end
    end
  end

  describe '#reset_requested?' do
    subject(:hotkeys) { described_class.new({ 82 => :reset, 80 => :pause }) }

    context 'when no reset key has been pressed' do
      before { hotkeys.poll { |key_code| key_code == 80 } }

      it 'is false' do
        expect(hotkeys).not_to be_reset_requested
      end
    end

    context 'when the last poll pressed a reset key' do
      before { hotkeys.poll { |key_code| key_code == 82 } }

      it 'is true' do
        expect(hotkeys).to be_reset_requested
      end
    end

    context 'when only an earlier poll pressed a reset key' do
      before do
        hotkeys.poll { |key_code| key_code == 82 }
        hotkeys.poll { false }
      end

      it 'is false' do
        expect(hotkeys).not_to be_reset_requested
      end
    end
  end

  describe '#menu_requested?' do
    subject(:hotkeys) { described_class.new({ 256 => :menu, 80 => :pause }) }

    context 'when no menu key has been pressed' do
      before { hotkeys.poll { |key_code| key_code == 80 } }

      it 'is false' do
        expect(hotkeys).not_to be_menu_requested
      end
    end

    context 'when the last poll pressed a menu key' do
      before { hotkeys.poll { |key_code| key_code == 256 } }

      it 'is true' do
        expect(hotkeys).to be_menu_requested
      end
    end

    context 'when only an earlier poll pressed a menu key' do
      before do
        hotkeys.poll { |key_code| key_code == 256 }
        hotkeys.poll { false }
      end

      it 'is false' do
        expect(hotkeys).not_to be_menu_requested
      end
    end
  end

  describe '#fullscreen_requested?' do
    subject(:hotkeys) { described_class.new({ 300 => :fullscreen, 80 => :pause }) }

    context 'when no fullscreen key has been pressed' do
      before { hotkeys.poll { |key_code| key_code == 80 } }

      it 'is false' do
        expect(hotkeys).not_to be_fullscreen_requested
      end
    end

    context 'when the last poll pressed a fullscreen key' do
      before { hotkeys.poll { |key_code| key_code == 300 } }

      it 'is true' do
        expect(hotkeys).to be_fullscreen_requested
      end
    end

    context 'when only an earlier poll pressed a fullscreen key' do
      before do
        hotkeys.poll { |key_code| key_code == 300 }
        hotkeys.poll { false }
      end

      it 'is false' do
        expect(hotkeys).not_to be_fullscreen_requested
      end
    end
  end

  describe '#frame_rate_shown?' do
    subject(:hotkeys) { described_class.new({ 70 => :frame_rate, 80 => :pause }) }

    context 'when no frame rate key has been pressed' do
      before { hotkeys.poll { |key_code| key_code == 80 } }

      it 'is true' do
        expect(hotkeys).to be_frame_rate_shown
      end
    end

    context 'when a frame rate key has been pressed once' do
      before do
        hotkeys.poll { |key_code| key_code == 70 }
        hotkeys.poll { false }
      end

      it 'is false' do
        expect(hotkeys).not_to be_frame_rate_shown
      end
    end

    context 'when frame rate keys have been pressed in two polls' do
      before { 2.times { hotkeys.poll { |key_code| key_code == 70 } } }

      it 'is true' do
        expect(hotkeys).to be_frame_rate_shown
      end
    end
  end

  # Saving, loading, and the previous and next slot (Saves::StateSlots::ACTIONS); one action a frame, the first of them
  # in that order when several keys were pressed together.
  describe '#state_action' do
    subject(:hotkeys) { described_class.new(bindings) }

    let(:bindings) do
      { 116 => :save_state, 118 => :load_state, 117 => :previous_slot, 119 => :next_slot, 80 => :pause }
    end

    context 'when no state key has been pressed' do
      before { hotkeys.poll { |key_code| key_code == 80 } }

      it 'is nil' do
        expect(hotkeys.state_action).to be_nil
      end
    end

    context 'when the last poll pressed a state key' do
      context 'and it is the save key' do
        before { hotkeys.poll { |key_code| key_code == 116 } }

        it 'is save_state' do
          expect(hotkeys.state_action).to eq(:save_state)
        end
      end

      context 'and it is the load key' do
        before { hotkeys.poll { |key_code| key_code == 118 } }

        it 'is load_state' do
          expect(hotkeys.state_action).to eq(:load_state)
        end
      end

      context 'and it is the previous slot key' do
        before { hotkeys.poll { |key_code| key_code == 117 } }

        it 'is previous_slot' do
          expect(hotkeys.state_action).to eq(:previous_slot)
        end
      end

      context 'and it is the next slot key' do
        before { hotkeys.poll { |key_code| key_code == 119 } }

        it 'is next_slot' do
          expect(hotkeys.state_action).to eq(:next_slot)
        end
      end

      context 'and the load and the save keys were both pressed' do
        before { hotkeys.poll { |key_code| [118, 116].include?(key_code) } }

        it 'is save_state' do
          expect(hotkeys.state_action).to eq(:save_state)
        end
      end
    end

    context 'when only an earlier poll pressed a state key' do
      before do
        hotkeys.poll { |key_code| key_code == 116 }
        hotkeys.poll { false }
      end

      it 'is nil' do
        expect(hotkeys.state_action).to be_nil
      end
    end
  end

  describe '#volume_action' do
    subject(:hotkeys) { described_class.new(bindings, gamepad_buttons: { 4 => :mute }) }

    let(:bindings) { { 45 => :volume_down, 61 => :volume_up, 77 => :mute, 80 => :pause } }

    context 'when no volume key has been pressed' do
      before { hotkeys.poll { |key_code| key_code == 80 } }

      it 'is nil' do
        expect(hotkeys.volume_action).to be_nil
      end
    end

    context 'when the last poll pressed a volume key' do
      context 'and it is the volume down key' do
        before { hotkeys.poll { |key_code| key_code == 45 } }

        it 'is volume_down' do
          expect(hotkeys.volume_action).to eq(:volume_down)
        end
      end

      context 'and it is the volume up key' do
        before { hotkeys.poll { |key_code| key_code == 61 } }

        it 'is volume_up' do
          expect(hotkeys.volume_action).to eq(:volume_up)
        end
      end

      context 'and it is the mute key' do
        before { hotkeys.poll { |key_code| key_code == 77 } }

        it 'is mute' do
          expect(hotkeys.volume_action).to eq(:mute)
        end
      end

      context 'and the volume down and up keys were both pressed' do
        before { hotkeys.poll { |key_code| [61, 45].include?(key_code) } }

        it 'is volume_down' do
          expect(hotkeys.volume_action).to eq(:volume_down)
        end
      end
    end

    context 'when the last poll tapped a gamepad button bound to a volume action' do
      before { hotkeys.poll(taps: [4]) { false } }

      it 'is that action' do
        expect(hotkeys.volume_action).to eq(:mute)
      end
    end

    context 'when only an earlier poll pressed a volume key' do
      before do
        hotkeys.poll { |key_code| key_code == 45 }
        hotkeys.poll { false }
      end

      it 'is nil' do
        expect(hotkeys.volume_action).to be_nil
      end
    end
  end

  describe '#restart' do
    subject(:hotkeys) do
      described_class.new(
        {
          256 => :quit,
          80 => :pause,
          82 => :reset,
          70 => :frame_rate,
          116 => :save_state,
          27 => :menu,
          77 => :mute,
          300 => :fullscreen
        }
      )
    end

    before { hotkeys.poll { true } }

    it 'starts over, not quitting, not paused and asking nothing, the overlay as it was', :aggregate_failures do
      hotkeys.restart

      expect(hotkeys).to have_attributes(
        quit?: false,
        paused?: false,
        reset_requested?: false,
        menu_requested?: false,
        state_action: nil,
        volume_action: nil,
        fullscreen_requested?: false,
        frame_rate_shown?: false
      )
    end
  end

  describe '#rebind' do
    subject(:hotkeys) { described_class.new({ 80 => :pause, 70 => :frame_rate }) }

    before do
      hotkeys.poll { |key_code| [80, 70].include?(key_code) }
    end

    context 'when the new bindings name something that is not an action' do
      it 'raises ArgumentError naming it' do
        expect { hotkeys.rebind({ 32 => :rewind }, gamepad_buttons: {}) }.to raise_error(ArgumentError, /rewind/)
      end
    end

    context 'when the new bindings name actions' do
      before do
        hotkeys.rebind({ 32 => :pause }, gamepad_buttons: { 9 => :reset })
        hotkeys.poll(taps: [9]) { |key_code| [80, 70].include?(key_code) }
      end

      it 'drives the actions from the new inputs only, the pause and the overlay as they were', :aggregate_failures do
        expect(hotkeys).to have_attributes(paused?: true, frame_rate_shown?: false, reset_requested?: true)
        hotkeys.poll { |key_code| key_code == 32 }
        expect(hotkeys).not_to be_paused
      end
    end
  end
end
