# frozen_string_literal: true

require 'ruby/nes/frontends/base'

# The contract every frontend honours (plan 16): a frontend presents each frame, gives the buttons held on both
# controllers, says whether the emulation goes on, whether it is paused and whether the console is to be reset (plan
# 18), takes audio samples (ignored until plan 24), and releases what it opened when the run ends (plan 17). It may ask
# for a save state action, show a message and drop the audio it queued (plan 35); by default it does none. A window that
# outlives a game (plan 37) says whether the player closed it and starts over between screens; by default it is never
# closed and does not. It may ask for a menu, and a menu may end its screen or the session and resume the game (plan
# 38); by default it asks for none and has nothing to end or resume. It may say which keys were pressed and which
# gamepad buttons tapped during the last frame, for the controls screen to capture, and take new bindings while it runs
# (plan 40); by default it has none and binds nothing. It plays at a volume and shows a viewport the settings screen
# sets, and says the largest scale its monitor fits (plan 41); by default the full volume and the default viewport, with
# nothing to set and no larger scale. It may be fullscreen, set from the settings screen (plan 43); by default it is
# not, with no window to change.
RSpec.describe Ruby::Nes::Frontends::Base do
  describe '#present' do
    subject(:frontend) { described_class.new }

    it 'raises NotImplementedError' do
      expect { frontend.present([0x0F]) }.to raise_error(NotImplementedError, /present/)
    end
  end

  describe '#button_states' do
    subject(:frontend) { described_class.new }

    it 'raises NotImplementedError' do
      expect { frontend.button_states }.to raise_error(NotImplementedError, /button_states/)
    end
  end

  describe '#running?' do
    subject(:frontend) { described_class.new }

    it 'raises NotImplementedError' do
      expect { frontend.running? }.to raise_error(NotImplementedError, /running\?/)
    end
  end

  describe '#paused?' do
    subject(:frontend) { described_class.new }

    it 'is false' do
      expect(frontend).not_to be_paused
    end
  end

  describe '#reset_requested?' do
    subject(:frontend) { described_class.new }

    it 'is false' do
      expect(frontend).not_to be_reset_requested
    end
  end

  describe '#state_action' do
    subject(:frontend) { described_class.new }

    it 'is nil' do
      expect(frontend.state_action).to be_nil
    end
  end

  describe '#notify' do
    subject(:frontend) { described_class.new }

    it 'shows nothing' do
      expect(frontend.notify('State 3 saved')).to be_nil
    end
  end

  describe '#discard_audio' do
    subject(:frontend) { described_class.new }

    it 'has nothing to drop' do
      expect(frontend.discard_audio).to be_nil
    end
  end

  describe '#queue_audio' do
    subject(:frontend) { described_class.new }

    it 'ignores the samples' do
      expect(frontend.queue_audio([0.5, -0.5])).to be_nil
    end
  end

  describe '#frame_ran' do
    subject(:frontend) { described_class.new }

    it 'does nothing' do
      expect(frontend.frame_ran).to be_nil
    end
  end

  describe '#close' do
    subject(:frontend) { described_class.new }

    it 'has nothing to release' do
      expect(frontend.close).to be_nil
    end
  end

  describe '#closed?' do
    subject(:frontend) { described_class.new }

    it 'is false' do
      expect(frontend).not_to be_closed
    end
  end

  describe '#next_screen' do
    subject(:frontend) { described_class.new }

    it 'has nothing to start over' do
      expect(frontend.next_screen).to be_nil
    end
  end

  describe '#menu_requested?' do
    subject(:frontend) { described_class.new }

    it 'is false' do
      expect(frontend).not_to be_menu_requested
    end
  end

  describe '#leave' do
    subject(:frontend) { described_class.new }

    it 'has no screen to end' do
      expect(frontend.leave).to be_nil
    end
  end

  describe '#quit' do
    subject(:frontend) { described_class.new }

    it 'has no session to end' do
      expect(frontend.quit).to be_nil
    end
  end

  describe '#resume' do
    subject(:frontend) { described_class.new }

    it 'has nothing to resume' do
      expect(frontend.resume).to be_nil
    end
  end

  describe '#keys_pressed' do
    subject(:frontend) { described_class.new }

    it 'is empty' do
      expect(frontend.keys_pressed).to be_empty
    end
  end

  describe '#buttons_tapped' do
    subject(:frontend) { described_class.new }

    it 'is empty' do
      expect(frontend.buttons_tapped).to be_empty
    end
  end

  describe '#rebind' do
    subject(:frontend) { described_class.new }

    it 'has nothing to bind' do
      expect(frontend.rebind(keys: { a: ['x'] }, gamepad_buttons: { a: ['right_face_right'] })).to be_nil
    end
  end

  describe '#volume' do
    subject(:frontend) { described_class.new }

    it 'is the full volume' do
      expect(frontend.volume).to eq(Ruby::Nes::Frontends::Volume::FULL)
    end
  end

  describe '#volume=' do
    subject(:frontend) { described_class.new }

    it 'has no sound to set' do
      frontend.volume = Ruby::Nes::Frontends::Volume.new(level: 3)

      expect(frontend.volume).to eq(Ruby::Nes::Frontends::Volume::FULL)
    end
  end

  describe '#viewport' do
    subject(:frontend) { described_class.new }

    it 'is the default viewport' do
      expect(frontend.viewport).to eq(Ruby::Nes::Frontends::Viewport::DEFAULT)
    end
  end

  describe '#viewport=' do
    subject(:frontend) { described_class.new }

    it 'has no window to change' do
      frontend.viewport = Ruby::Nes::Frontends::Viewport::DEFAULT.with(scale: 5)

      expect(frontend.viewport).to eq(Ruby::Nes::Frontends::Viewport::DEFAULT)
    end
  end

  describe '#largest_scale' do
    subject(:frontend) { described_class.new }

    it "is the viewport's own scale" do
      expect(frontend.largest_scale(Ruby::Nes::Frontends::Viewport::DEFAULT.with(scale: 2))).to eq(2)
    end
  end

  describe '#fullscreen_scale' do
    subject(:frontend) { described_class.new }

    it "is the viewport's own scale" do
      expect(frontend.fullscreen_scale(Ruby::Nes::Frontends::Viewport::DEFAULT.with(scale: 2))).to eq(2)
    end
  end

  describe '#fullscreen?' do
    subject(:frontend) { described_class.new }

    it 'is false' do
      expect(frontend).not_to be_fullscreen
    end
  end

  describe '#fullscreen=' do
    subject(:frontend) { described_class.new }

    it 'has no window to change' do
      frontend.fullscreen = true

      expect(frontend).not_to be_fullscreen
    end
  end
end
