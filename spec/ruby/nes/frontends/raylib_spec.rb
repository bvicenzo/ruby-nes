# frozen_string_literal: true

# A smoke test of the raylib backend (plan 17, decision 4; plan 18; plan 36): little assertion on the library's calls,
# only that a hidden window opens, hands extra gamepad mappings to raylib, names raylib's keys and gamepad buttons for
# the config file, takes a frame and audio, draws a message and drops its audio (plan 35), ends its screen or the
# session and resumes from a menu (plan 38), says which keys were pressed and which gamepad buttons tapped and takes new
# bindings (plan 40), fills its monitor and back (plan 43), and closes. Its decisions are
# specified in its collaborators. Skipped when the optional `frontends` group is not installed.
RSpec.describe 'Ruby::Nes::Frontends::Raylib', frontend_library: 'ruby/nes/frontends/raylib' do
  describe 'KEY_CODES' do
    it "names raylib's keys as the config file does" do
      expect(Ruby::Nes::Frontends::Raylib::KEY_CODES).to include('right_shift' => 344, 'enter' => 257, 'x' => 88)
    end
  end

  describe 'GAMEPAD_BUTTON_CODES' do
    it "names raylib's gamepad buttons as the config file does", :aggregate_failures do
      expect(Ruby::Nes::Frontends::Raylib::GAMEPAD_BUTTON_CODES)
        .to include('right_face_right' => 6, 'middle_right' => 15, 'left_face_up' => 1)
      expect(Ruby::Nes::Frontends::Raylib::GAMEPAD_BUTTON_CODES).not_to have_key('unknown')
    end
  end

  describe '.new' do
    context 'when gamepad mappings are given' do
      let(:gamepad_mappings) do
        '03000000790000001100000010010000,Retrolink SNES Controller,a:b2,b:b1,back:b8,dpdown:+a1,dpleft:-a0,' \
          'dpright:+a0,dpup:-a1,leftshoulder:b4,rightshoulder:b5,start:b9,x:b3,y:b0,platform:Linux,'
      end

      # The library is attached first: it defines SetGamepadMappings.
      before do
        Ruby::Nes::Frontends::Raylib.load_library
        allow(Raylib).to receive(:SetGamepadMappings).and_call_original
      end

      it 'hands them to raylib' do
        frontend = Ruby::Nes::Frontends::Raylib.new(hidden: true, gamepad_mappings:)

        expect(Raylib).to have_received(:SetGamepadMappings).with(gamepad_mappings)
      ensure
        frontend&.close
      end
    end

    # The audio stream is a stand-in: the window's specs need no audio device.
    context 'when a volume is given' do
      let(:stream) do
        instance_double(
          Ruby::Nes::Frontends::RaylibAudioStream, ready?: true, room?: true, submit: nil, 'volume=': nil, close: nil
        )
      end

      before { allow(Ruby::Nes::Frontends::RaylibAudioStream).to receive(:new).and_return(stream) }

      it "sets the stream's gain to it" do
        frontend = Ruby::Nes::Frontends::Raylib.new(hidden: true, volume: Ruby::Nes::Frontends::Volume.new(level: 5))

        expect(stream).to have_received(:volume=).with(0.25)
      ensure
        frontend&.close
      end
    end

    # The picture is a stand-in, to see where it is drawn; the monitor is 1920 × 1080.
    context 'when it opens fullscreen' do
      let(:picture) { instance_double(Ruby::Nes::Frontends::RaylibPicture, draw: nil, close: nil) }

      before do
        Ruby::Nes::Frontends::Raylib.load_library
        allow(Ruby::Nes::Frontends::RaylibPicture).to receive(:new).and_return(picture)
        borderless_window = FakeBorderlessWindow.new
        allow(Raylib).to receive(:ToggleBorderlessWindowed) { borderless_window.toggle }
        allow(Raylib).to receive(:IsWindowState) { |flag| borderless_window.state?(flag) }
        allow(Raylib).to receive(:HideCursor)
        allow(Raylib).to receive_messages(GetScreenWidth: 1920, GetScreenHeight: 1080)
      end

      it "fills its monitor, the cursor hidden, the picture centred at the monitor's height", :aggregate_failures do
        frontend = Ruby::Nes::Frontends::Raylib.new(hidden: true, fullscreen: true)
        frontend.present(Array.new(Ruby::Nes::Ppu::Picture::WIDTH * Ruby::Nes::Ppu::Picture::HEIGHT, 0x16))

        expect(frontend).to be_fullscreen
        expect(Raylib).to have_received(:ToggleBorderlessWindowed).once
        expect(Raylib).to have_received(:HideCursor)
        expect(picture).to have_received(:draw)
          .with(anything, anything, having_attributes(x: 384.0, y: 0.0, width: 1152.0, height: 1080.0), anything)
      ensure
        frontend&.close
      end
    end
  end

  describe '#running?' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

    after { frontend.close }

    context 'when the screen was left' do
      before { frontend.leave }

      context 'and no screen started since' do
        it 'is false, the window still open', :aggregate_failures do
          expect(frontend).not_to be_running
          expect(frontend).not_to be_closed
        end
      end

      context 'but the next screen started' do
        before { frontend.next_screen }

        it 'is true' do
          expect(frontend).to be_running
        end
      end
    end

    context 'when the window is open' do
      it 'is true' do
        expect(frontend).to be_running
      end
    end
  end

  describe '#button_states' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

    after { frontend.close }

    context 'when no key is held' do
      it 'holds nothing on either controller' do
        expect(frontend.button_states).to eq([0, 0])
      end
    end
  end

  describe '#paused?' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

    after { frontend.close }

    context 'when no key is pressed' do
      it 'is false' do
        expect(frontend).not_to be_paused
      end
    end
  end

  describe '#reset_requested?' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

    after { frontend.close }

    context 'when no key is pressed' do
      it 'is false' do
        expect(frontend).not_to be_reset_requested
      end
    end
  end

  describe '#present' do
    let(:frame_buffer) { Array.new(Ruby::Nes::Ppu::Picture::WIDTH * Ruby::Nes::Ppu::Picture::HEIGHT, 0x16) }

    context 'when no key is pressed' do
      subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

      after { frontend.close }

      it 'draws a frame' do
        expect { frontend.present(frame_buffer) }.not_to raise_error
      end
    end

    # The audio stream is a stand-in: the window's specs need no audio device.
    context 'when the frame queued no audio' do
      subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

      let(:stream) do
        instance_double(
          Ruby::Nes::Frontends::RaylibAudioStream, ready?: true, room?: true, submit: nil, 'volume=': nil, close: nil
        )
      end

      before { allow(Ruby::Nes::Frontends::RaylibAudioStream).to receive(:new).and_return(stream) }

      after { frontend.close }

      it 'gives the stream a frame of silence' do
        frontend.present(frame_buffer)

        expect(stream).to have_received(:submit).with(Array.new(Ruby::Nes::Frontends::Base::SAMPLES_PER_FRAME, 0))
      end
    end

    context 'when the frame queued its samples' do
      subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

      let(:stream) do
        instance_double(
          Ruby::Nes::Frontends::RaylibAudioStream, ready?: true, room?: true, submit: nil, 'volume=': nil, close: nil
        )
      end
      let(:samples) { Array.new(Ruby::Nes::Frontends::Base::SAMPLES_PER_FRAME, 1000) }

      before { allow(Ruby::Nes::Frontends::RaylibAudioStream).to receive(:new).and_return(stream) }

      after { frontend.close }

      it 'gives the stream those samples alone', :aggregate_failures do
        frontend.queue_audio(samples)
        frontend.present(frame_buffer)

        expect(stream).to have_received(:submit).with(samples).once
        expect(stream).not_to have_received(:submit).with(Array.new(Ruby::Nes::Frontends::Base::SAMPLES_PER_FRAME, 0))
      end
    end

    context 'when a volume key is pressed during the frame' do
      let(:volume) { Ruby::Nes::Frontends::Volume.new(level: 7) }

      after { frontend.close }

      context 'and the audio is off' do
        subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true, volume:, audio: false) }

        before do
          frontend
          allow(Raylib).to receive(:IsKeyPressed) { |key_code| key_code == Raylib::KEY_MINUS }
          frontend.present(frame_buffer)
        end

        it 'still steps the volume' do
          expect(frontend.volume).to eq(Ruby::Nes::Frontends::Volume.new(level: 6))
        end
      end

      context 'and the audio is on' do
        subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true, volume:, audio: true) }

        let(:stream) do
          instance_double(
            Ruby::Nes::Frontends::RaylibAudioStream, ready?: true, room?: true, submit: nil, 'volume=': nil, close: nil
          )
        end

        before do
          allow(Ruby::Nes::Frontends::RaylibAudioStream).to receive(:new).and_return(stream)
          frontend
          allow(Raylib).to receive(:DrawText)
          allow(Raylib).to receive(:IsKeyPressed) { |key_code| key_code == Raylib::KEY_MINUS }
          frontend.present(frame_buffer)
          allow(Raylib).to receive(:IsKeyPressed).and_return(false)
          frontend.present(frame_buffer)
        end

        it 'steps the volume, sets the stream to it and says so', :aggregate_failures do
          expect(frontend.volume).to eq(Ruby::Nes::Frontends::Volume.new(level: 6))
          expect(stream).to have_received(:volume=).with(be_within(1e-9).of(0.36))
          expect(Raylib).to have_received(:DrawText).with('Volume 60%', any_args)
        end
      end

      context 'and the frames after it are presented' do
        subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true, volume:, audio: false, pacing:) }

        let(:pacing) { instance_double(Ruby::Nes::Frontends::FramePacing, wait: nil) }

        before do
          frontend
          allow(Raylib).to receive(:DrawText)
          allow(Raylib).to receive(:IsKeyPressed) { |key_code| key_code == Raylib::KEY_MINUS }
          frontend.present(frame_buffer)
          allow(Raylib).to receive(:IsKeyPressed).and_return(false)
          (Ruby::Nes::Frontends::Notice::FRAMES_SHOWN + 1).times { frontend.present(frame_buffer) }
        end

        it 'says so over as many of them as any notice' do
          expect(Raylib)
            .to have_received(:DrawText)
            .with('Volume 60%', any_args)
            .exactly(Ruby::Nes::Frontends::Notice::FRAMES_SHOWN)
            .times
        end
      end
    end

    context 'when the fullscreen key is pressed during the frame' do
      subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true, audio: false) }

      before do
        frontend
        borderless_window = FakeBorderlessWindow.new
        allow(Raylib).to receive(:ToggleBorderlessWindowed) { borderless_window.toggle }
        allow(Raylib).to receive(:IsWindowState) { |flag| borderless_window.state?(flag) }
        allow(Raylib).to receive(:HideCursor)
        allow(Raylib).to receive_messages(GetScreenWidth: 1920, GetScreenHeight: 1080)
        allow(Raylib).to receive(:IsKeyPressed) { |key_code| key_code == Raylib::KEY_F11 }
        frontend.present(frame_buffer)
      end

      after { frontend.close }

      it 'turns the window fullscreen', :aggregate_failures do
        expect(frontend).to be_fullscreen
        expect(Raylib).to have_received(:ToggleBorderlessWindowed)
      end
    end

    # The monitor is 1920 × 1080: the picture, its aspect kept, is 1152 × 1080, from (384, 0).
    context 'when the window is fullscreen' do
      subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true, audio: false, fullscreen: true) }

      before do
        Ruby::Nes::Frontends::Raylib.load_library
        borderless_window = FakeBorderlessWindow.new
        allow(Raylib).to receive(:ToggleBorderlessWindowed) { borderless_window.toggle }
        allow(Raylib).to receive(:IsWindowState) { |flag| borderless_window.state?(flag) }
        allow(Raylib).to receive(:HideCursor)
        allow(Raylib).to receive(:ShowCursor)
        allow(Raylib).to receive_messages(GetScreenWidth: 1920, GetScreenHeight: 1080)
        allow(Raylib).to receive(:ClearBackground).and_call_original
        allow(Raylib).to receive(:DrawText)
        frontend.notify('State 1 saved')
        frontend.present(frame_buffer)
      end

      after { frontend.close }

      it 'clears around the picture, the overlay and the notice at its corners', :aggregate_failures do
        expect(Raylib).to have_received(:ClearBackground).with(Raylib::BLACK)
        expect(Raylib).to have_received(:DrawText).with(/ \| /, 384 + 8, 0 + 8, any_args)
        expect(Raylib).to have_received(:DrawText).with('State 1 saved', 384 + 8, 0 + 1080 - 8 - 20, any_args)
      end
    end

    # The picture is a stand-in, to see what it is drawn with. CRT needs 3 screen pixels per NES line (Filter).
    context "when the viewport's filter needs a larger scale than the window's" do
      subject(:frontend) do
        Ruby::Nes::Frontends::Raylib.new(
          hidden: true,
          audio: false,
          viewport: Ruby::Nes::Frontends::Viewport::DEFAULT.with(scale: 2, filter: Ruby::Nes::Frontends::Filter::CRT)
        )
      end

      let(:picture) { instance_double(Ruby::Nes::Frontends::RaylibPicture, draw: nil, close: nil) }

      before do
        Ruby::Nes::Frontends::Raylib.load_library
        allow(Ruby::Nes::Frontends::RaylibPicture).to receive(:new).and_return(picture)
      end

      after { frontend.close }

      context 'but the window fills a monitor where it fits' do
        before do
          borderless_window = FakeBorderlessWindow.new
          allow(Raylib).to receive(:ToggleBorderlessWindowed) { borderless_window.toggle }
          allow(Raylib).to receive(:IsWindowState) { |flag| borderless_window.state?(flag) }
          allow(Raylib).to receive(:HideCursor)
          allow(Raylib).to receive(:ShowCursor)
          allow(Raylib).to receive_messages(GetScreenWidth: 1920, GetScreenHeight: 1080)
        end

        it 'draws the picture through it' do
          frontend.fullscreen = true
          frontend.present(frame_buffer)

          expect(picture).to have_received(:draw)
            .with(frame_buffer, anything, anything, Ruby::Nes::Frontends::Filter::CRT)
        end
      end

      context 'and the window is not fullscreen' do
        it 'draws the picture unfiltered' do
          frontend.present(frame_buffer)

          expect(picture).to have_received(:draw)
            .with(frame_buffer, anything, anything, Ruby::Nes::Frontends::Filter::NONE)
        end
      end
    end

    context "when the viewport's filter fits the window's scale" do
      subject(:frontend) do
        Ruby::Nes::Frontends::Raylib.new(
          hidden: true,
          audio: false,
          viewport: Ruby::Nes::Frontends::Viewport::DEFAULT.with(filter: Ruby::Nes::Frontends::Filter::CRT)
        )
      end

      let(:picture) { instance_double(Ruby::Nes::Frontends::RaylibPicture, draw: nil, close: nil) }

      before do
        Ruby::Nes::Frontends::Raylib.load_library
        allow(Ruby::Nes::Frontends::RaylibPicture).to receive(:new).and_return(picture)
      end

      after { frontend.close }

      it 'draws the picture through it' do
        frontend.present(frame_buffer)

        expect(picture).to have_received(:draw)
          .with(frame_buffer, anything, anything, Ruby::Nes::Frontends::Filter::CRT)
      end
    end

    # Plan 42, decisions 2 and 5: the screen is kept awake while frames of the game run with the window in focus.
    context 'when the window keeps the screen awake' do
      subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true, screen_awake:) }

      let(:screen_awake) do
        instance_double(Ruby::Nes::Frontends::ScreenAwake, frame_ran: nil, presented: nil, release: nil)
      end

      after { frontend.close }

      context 'and another window has the focus' do
        before do
          allow(Raylib).to receive(:IsWindowFocused).and_return(false)
          frontend.present(frame_buffer)
        end

        it 'tells the screen awake it presented a frame, out of focus' do
          expect(screen_awake).to have_received(:presented).with(focused: false)
        end
      end

      context 'and it has the focus' do
        before do
          allow(Raylib).to receive(:IsWindowFocused).and_return(true)
          frontend.present(frame_buffer)
        end

        it 'tells the screen awake it presented a frame, in focus' do
          expect(screen_awake).to have_received(:presented).with(focused: true)
        end
      end
    end
  end

  describe '#frame_ran' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true, screen_awake:) }

    let(:screen_awake) do
      instance_double(Ruby::Nes::Frontends::ScreenAwake, frame_ran: nil, presented: nil, release: nil)
    end

    before { frontend.frame_ran }

    after { frontend.close }

    it 'tells the screen awake a frame of the game ran' do
      expect(screen_awake).to have_received(:frame_ran)
    end
  end

  describe '#close' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true, screen_awake:) }

    let(:screen_awake) do
      instance_double(Ruby::Nes::Frontends::ScreenAwake, frame_ran: nil, presented: nil, release: nil)
    end

    context 'when tearing the window down fails' do
      before do
        allow(Raylib).to receive(:CloseWindow).and_wrap_original do |close_window|
          close_window.call
          raise IOError, 'the display went away'
        end
      end

      it 'lets the screen sleep again all the same', :aggregate_failures do
        expect { frontend.close }.to raise_error(IOError, 'the display went away')
        expect(screen_awake).to have_received(:release)
      end
    end

    context 'when the window closes' do
      before { frontend.close }

      it 'lets the screen sleep again' do
        expect(screen_awake).to have_received(:release)
      end
    end
  end

  describe '#queue_audio' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

    after { frontend.close }

    it 'takes a frame of samples' do
      samples = Array.new(Ruby::Nes::Frontends::Raylib::SAMPLES_PER_FRAME, 1000)

      expect { frontend.queue_audio(samples) }.not_to raise_error
    end
  end

  describe '#state_action' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

    after { frontend.close }

    context 'when no key is pressed' do
      it 'is nil' do
        expect(frontend.state_action).to be_nil
      end
    end
  end

  describe '#notify' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

    # The window opens first: it attaches the raylib library, which defines DrawText.
    before do
      frontend
      allow(Raylib).to receive(:DrawText).and_call_original
    end

    after { frontend.close }

    it 'draws the message over the next frame' do
      frontend.notify('State 3 saved')
      frontend.present(Array.new(Ruby::Nes::Ppu::Picture::WIDTH * Ruby::Nes::Ppu::Picture::HEIGHT, 0x16))

      expect(Raylib).to have_received(:DrawText).with('State 3 saved', any_args)
    end
  end

  describe '#discard_audio' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

    after { frontend.close }

    it 'takes the order to drop the samples queued' do
      frontend.queue_audio(Array.new(Ruby::Nes::Frontends::Raylib::SAMPLES_PER_FRAME * 3, 1000))

      expect { frontend.discard_audio }.not_to raise_error
    end
  end

  describe '#closed?' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

    after { frontend.close }

    context 'when the player quit from a menu' do
      before { frontend.quit }

      it 'is true' do
        expect(frontend).to be_closed
      end
    end

    context 'when the window is open' do
      it 'is false' do
        expect(frontend).not_to be_closed
      end
    end
  end

  describe '#menu_requested?' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

    after { frontend.close }

    context 'when no key or button is pressed' do
      it 'is false' do
        expect(frontend).not_to be_menu_requested
      end
    end
  end

  describe '#resume' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

    let(:x_key) { Ruby::Nes::Frontends::Raylib::KEY_CODES.fetch('x') }

    after { frontend.close }

    context 'when L + R on the gamepad closed the menu' do
      before do
        allow(Ruby::Nes::Frontends::RaylibInput).to receive_messages(
          key_down?: false, gamepad_available?: true, gamepad_button_down?: true, left_stick: [0.0, 0.0]
        )
        frontend.present(Array.new(Ruby::Nes::Ppu::Picture::WIDTH * Ruby::Nes::Ppu::Picture::HEIGHT, 0x0F))
      end

      it 'asks for the menu no more' do
        frontend.resume

        expect(frontend).not_to be_menu_requested
      end
    end

    context 'when a button is held as the menu closes' do
      before do
        allow(Ruby::Nes::Frontends::RaylibInput).to receive_messages(gamepad_available?: false)
        allow(Ruby::Nes::Frontends::RaylibInput).to receive(:key_down?) { |code| code == x_key }
      end

      it 'keeps it from the controllers until let go', :aggregate_failures do
        frontend.resume

        expect(frontend.button_states).to eq([0, 0])
        allow(Ruby::Nes::Frontends::RaylibInput).to receive(:key_down?).and_return(false)
        frontend.button_states
        allow(Ruby::Nes::Frontends::RaylibInput).to receive(:key_down?) { |code| code == x_key }
        expect(frontend.button_states).to eq([Ruby::Nes::Input::Controller::BUTTONS.fetch(:a), 0])
      end
    end
  end

  describe '#next_screen' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

    let(:x_key) { Ruby::Nes::Frontends::Raylib::KEY_CODES.fetch('x') }

    after { frontend.close }

    context 'when audio is queued' do
      it 'takes the order to start over' do
        frontend.queue_audio(Array.new(Ruby::Nes::Frontends::Raylib::SAMPLES_PER_FRAME * 3, 1000))

        expect { frontend.next_screen }.not_to raise_error
      end
    end

    context 'when L + R on the gamepad are held as the screen changes' do
      before do
        allow(Ruby::Nes::Frontends::RaylibInput).to receive_messages(
          key_down?: false, gamepad_available?: true, gamepad_button_down?: true, left_stick: [0.0, 0.0]
        )
        frontend.present(Array.new(Ruby::Nes::Ppu::Picture::WIDTH * Ruby::Nes::Ppu::Picture::HEIGHT, 0x0F))
      end

      it 'asks for the menu no more' do
        frontend.next_screen

        expect(frontend).not_to be_menu_requested
      end
    end

    # The A that chose BACK TO LIST would start the game again in the list (plan 38, review).
    context 'when a button is held as the screen changes' do
      before do
        allow(Ruby::Nes::Frontends::RaylibInput).to receive_messages(gamepad_available?: false)
        allow(Ruby::Nes::Frontends::RaylibInput).to receive(:key_down?) { |code| code == x_key }
      end

      it 'keeps it from the controllers until let go', :aggregate_failures do
        frontend.next_screen

        expect(frontend.button_states).to eq([0, 0])
        allow(Ruby::Nes::Frontends::RaylibInput).to receive(:key_down?).and_return(false)
        frontend.button_states
        allow(Ruby::Nes::Frontends::RaylibInput).to receive(:key_down?) { |code| code == x_key }
        expect(frontend.button_states).to eq([Ruby::Nes::Input::Controller::BUTTONS.fetch(:a), 0])
      end
    end
  end

  describe '#keys_pressed' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

    after { frontend.close }

    context 'when no frame was presented' do
      it 'is empty' do
        expect(frontend.keys_pressed).to be_empty
      end
    end

    context 'when keys were pressed during the frame presented' do
      let(:pressed_codes) { Ruby::Nes::Frontends::Raylib::KEY_CODES.values_at('f1', 'left_control') }

      before do
        allow(Ruby::Nes::Frontends::RaylibInput).to receive(:keys_pressed).and_return(pressed_codes)
        frontend.present(Array.new(Ruby::Nes::Ppu::Picture::WIDTH * Ruby::Nes::Ppu::Picture::HEIGHT, 0x0F))
      end

      it 'names them as the config file does' do
        expect(frontend.keys_pressed).to eq(%w[f1 left_control])
      end
    end
  end

  describe '#buttons_tapped' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

    let(:select_button) { Ruby::Nes::Frontends::Raylib::GAMEPAD_BUTTON_CODES.fetch('middle_left') }

    after { frontend.close }

    context 'when a gamepad button was let go during the frame presented' do
      before do
        allow(Ruby::Nes::Frontends::RaylibInput).to receive_messages(
          key_down?: false, gamepad_available?: true, left_stick: [0.0, 0.0]
        )
        allow(Ruby::Nes::Frontends::RaylibInput).to receive(:gamepad_button_down?).and_return(false)
        allow(Ruby::Nes::Frontends::RaylibInput).to receive(:gamepad_button_down?)
          .with(0, select_button)
          .and_return(true, false)
        2.times { frontend.present(Array.new(Ruby::Nes::Ppu::Picture::WIDTH * Ruby::Nes::Ppu::Picture::HEIGHT, 0x0F)) }
      end

      it 'names it as the config file does' do
        expect(frontend.buttons_tapped).to eq(['middle_left'])
      end
    end
  end

  describe '#rebind' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

    after { frontend.close }

    context 'when a key is bound to a controller button' do
      let(:c_key) { Ruby::Nes::Frontends::Raylib::KEY_CODES.fetch('c') }

      before do
        allow(Ruby::Nes::Frontends::RaylibInput).to receive_messages(gamepad_available?: false)
        allow(Ruby::Nes::Frontends::RaylibInput).to receive(:key_down?) { |code| code == c_key }
      end

      it 'drives that button from it' do
        frontend.rebind(
          keys: Ruby::Nes::Frontends::Config::DEFAULTS.merge(a: ['c']),
          gamepad_buttons: Ruby::Nes::Frontends::Config::GAMEPAD_DEFAULTS
        )

        expect(frontend.button_states).to eq([Ruby::Nes::Input::Controller::BUTTONS.fetch(:a), 0])
      end
    end

    context 'when a gamepad button is bound to a hotkey' do
      let(:guide_button) { Ruby::Nes::Frontends::Raylib::GAMEPAD_BUTTON_CODES.fetch('middle') }

      before do
        allow(Ruby::Nes::Frontends::RaylibInput).to receive_messages(
          key_down?: false, gamepad_available?: true, left_stick: [0.0, 0.0]
        )
        allow(Ruby::Nes::Frontends::RaylibInput).to receive(:gamepad_button_down?).and_return(false)
        allow(Ruby::Nes::Frontends::RaylibInput).to receive(:gamepad_button_down?)
          .with(0, guide_button)
          .and_return(true, false)
      end

      it 'drives that hotkey from it, as the button is let go' do
        frontend.rebind(
          keys: Ruby::Nes::Frontends::Config::DEFAULTS,
          gamepad_buttons: Ruby::Nes::Frontends::Config::GAMEPAD_DEFAULTS.merge(pause: ['middle'])
        )
        2.times { frontend.present(Array.new(Ruby::Nes::Ppu::Picture::WIDTH * Ruby::Nes::Ppu::Picture::HEIGHT, 0x0F)) }

        expect(frontend).to be_paused
      end
    end
  end

  describe '#volume=' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

    # The audio stream is a stand-in: the window's specs need no audio device.
    let(:stream) do
      instance_double(
        Ruby::Nes::Frontends::RaylibAudioStream, ready?: true, room?: true, submit: nil, 'volume=': nil, close: nil
      )
    end

    before { allow(Ruby::Nes::Frontends::RaylibAudioStream).to receive(:new).and_return(stream) }

    after { frontend.close }

    it "sets the stream's gain to the volume's", :aggregate_failures do
      frontend.volume = Ruby::Nes::Frontends::Volume.new(level: 5)

      expect(stream).to have_received(:volume=).with(0.25)
      expect(frontend.volume).to eq(Ruby::Nes::Frontends::Volume.new(level: 5))
    end
  end

  describe '#fullscreen=' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true, audio: false, fullscreen:) }

    let(:frame_buffer) { Array.new(Ruby::Nes::Ppu::Picture::WIDTH * Ruby::Nes::Ppu::Picture::HEIGHT, 0x16) }
    let(:picture) { instance_double(Ruby::Nes::Frontends::RaylibPicture, draw: nil, close: nil) }

    # One 1920 × 1080 monitor; the window opens at the default viewport, 768 × 720. The picture is a stand-in, to see
    # where it is drawn.
    before do
      Ruby::Nes::Frontends::Raylib.load_library
      allow(Ruby::Nes::Frontends::RaylibPicture).to receive(:new).and_return(picture)
      allow(Raylib).to receive(:ToggleBorderlessWindowed) { borderless_window.toggle }
      allow(Raylib).to receive(:IsWindowState) { |flag| borderless_window.state?(flag) }
      allow(Raylib).to receive(:HideCursor)
      allow(Raylib).to receive(:ShowCursor)
      allow(Raylib).to receive(:SetWindowSize)
      allow(Raylib).to receive(:SetWindowPosition)
      allow(Raylib).to receive_messages(
        GetScreenWidth: 1920,
        GetScreenHeight: 1080,
        GetCurrentMonitor: 0,
        GetMonitorPosition: Raylib::Vector2.create(0, 0),
        GetMonitorWidth: 1920,
        GetMonitorHeight: 1080
      )
    end

    after { frontend.close }

    context 'when it asks for what the window already is' do
      let(:fullscreen) { false }
      let(:borderless_window) { FakeBorderlessWindow.new }

      it 'toggles nothing', :aggregate_failures do
        frontend.fullscreen = false

        expect(Raylib).not_to have_received(:ToggleBorderlessWindowed)
        expect(frontend).not_to be_fullscreen
      end
    end

    context 'when it asks for a change' do
      context 'and the window is windowed' do
        let(:fullscreen) { false }

        # raylib finds no monitor or video mode: it logs a warning and leaves the window as it was.
        context 'but raylib cannot fill the monitor' do
          let(:borderless_window) { FakeBorderlessWindow.new(refusing: true) }

          it 'stays a window, the cursor shown, the picture filling it', :aggregate_failures do
            frontend.fullscreen = true
            frontend.present(frame_buffer)

            expect(frontend).not_to be_fullscreen
            expect(Raylib).not_to have_received(:HideCursor)
            expect(picture).to have_received(:draw)
              .with(anything, anything, having_attributes(x: 0.0, y: 0.0, width: 768.0, height: 720.0), anything)
          end
        end

        context 'and raylib fills it' do
          let(:borderless_window) { FakeBorderlessWindow.new }

          it "fills the monitor, the cursor hidden, the picture centred at the monitor's height", :aggregate_failures do
            frontend.fullscreen = true
            frontend.present(frame_buffer)

            expect(frontend).to be_fullscreen
            expect(Raylib).to have_received(:ToggleBorderlessWindowed).once
            expect(Raylib).to have_received(:HideCursor)
            expect(picture).to have_received(:draw)
              .with(anything, anything, having_attributes(x: 384.0, y: 0.0, width: 1152.0, height: 1080.0), anything)
          end
        end
      end

      context 'and the window is fullscreen' do
        let(:fullscreen) { true }
        let(:borderless_window) { FakeBorderlessWindow.new }

        context 'and the viewport did not change meanwhile' do
          it 'returns to its size and place, the cursor shown, the picture filling it', :aggregate_failures do
            frontend.fullscreen = false
            frontend.present(frame_buffer)

            expect(frontend).not_to be_fullscreen
            expect(Raylib).to have_received(:ToggleBorderlessWindowed).twice
            expect(Raylib).to have_received(:ShowCursor)
            expect(Raylib).not_to have_received(:SetWindowSize)
            expect(picture).to have_received(:draw)
              .with(anything, anything, having_attributes(x: 0.0, y: 0.0, width: 768.0, height: 720.0), anything)
          end
        end

        context 'and only the fit and the filter changed meanwhile' do
          let(:viewport) do
            Ruby::Nes::Frontends::Viewport::DEFAULT.with(
              fit: Ruby::Nes::Frontends::Fit::STRETCH, filter: Ruby::Nes::Frontends::Filter::SCANLINES
            )
          end

          it 'returns to its size and place, resizing nothing', :aggregate_failures do
            frontend.viewport = viewport
            frontend.fullscreen = false

            expect(Raylib).to have_received(:ToggleBorderlessWindowed).twice
            expect(Raylib).not_to have_received(:SetWindowSize)
          end
        end

        context "and the viewport's size changed and changed back meanwhile" do
          let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT.with(pixel_aspect: Rational(8, 7)) }

          it 'returns to its size and place, resizing nothing', :aggregate_failures do
            frontend.viewport = viewport
            frontend.viewport = Ruby::Nes::Frontends::Viewport::DEFAULT
            frontend.fullscreen = false

            expect(Raylib).to have_received(:ToggleBorderlessWindowed).twice
            expect(Raylib).not_to have_received(:SetWindowSize)
          end
        end

        context "but the viewport's size changed, then only its filter" do
          let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 2, pixel_aspect: 1, crop_overscan: true) }

          it 'resizes the window to it', :aggregate_failures do
            frontend.viewport = viewport
            frontend.viewport = viewport.with(filter: Ruby::Nes::Frontends::Filter::SCANLINES)
            frontend.fullscreen = false

            expect(Raylib).to have_received(:ToggleBorderlessWindowed).twice.ordered
            expect(Raylib).to have_received(:SetWindowSize).with(512, 448).ordered
          end
        end

        context 'but the viewport changed meanwhile' do
          let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 2, pixel_aspect: 1, crop_overscan: true) }

          it 'resizes the window to it, centred on the monitor', :aggregate_failures do
            frontend.viewport = viewport
            frontend.fullscreen = false

            expect(Raylib).to have_received(:ToggleBorderlessWindowed).twice.ordered
            expect(Raylib).to have_received(:SetWindowSize).with(512, 448).ordered
            expect(Raylib).to have_received(:SetWindowPosition).with(704, 316).ordered
          end
        end
      end
    end
  end

  describe '#viewport=' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true, fullscreen:) }

    # The second of two 1920 × 1080 monitors, side by side. The library is attached first: the stubs need its functions.
    before do
      Ruby::Nes::Frontends::Raylib.load_library
      allow(Raylib).to receive(:SetWindowSize).and_call_original
      allow(Raylib).to receive(:SetWindowPosition)
      allow(Raylib).to receive_messages(
        GetCurrentMonitor: 1,
        GetMonitorPosition: Raylib::Vector2.create(1920, 0),
        GetMonitorWidth: 1920,
        GetMonitorHeight: 1080
      )
    end

    after { frontend.close }

    context 'when the window is fullscreen' do
      let(:fullscreen) { true }
      let(:borderless_window) { FakeBorderlessWindow.new }
      let(:picture) { instance_double(Ruby::Nes::Frontends::RaylibPicture, draw: nil, close: nil) }
      let(:viewport) do
        Ruby::Nes::Frontends::Viewport.new(
          scale: 2, pixel_aspect: Rational(8, 7), crop_overscan: true, fit: Ruby::Nes::Frontends::Fit::INTEGER
        )
      end

      before do
        allow(Ruby::Nes::Frontends::RaylibPicture).to receive(:new).and_return(picture)
        allow(Raylib).to receive(:ToggleBorderlessWindowed) { borderless_window.toggle }
        allow(Raylib).to receive(:IsWindowState) { |flag| borderless_window.state?(flag) }
        allow(Raylib).to receive(:HideCursor)
        allow(Raylib).to receive(:ShowCursor)
        allow(Raylib).to receive_messages(GetScreenWidth: 1920, GetScreenHeight: 1080)
      end

      it 'places the picture in the screen by the new viewport and its fit, resizing nothing', :aggregate_failures do
        frontend.viewport = viewport
        frontend.present(Array.new(Ruby::Nes::Ppu::Picture::WIDTH * Ruby::Nes::Ppu::Picture::HEIGHT, 0x16))

        expect(Raylib).not_to have_received(:SetWindowSize)
        expect(frontend.viewport).to eq(viewport)
        expect(picture).to have_received(:draw)
          .with(anything, anything, having_attributes(x: 375.0, y: 92.0, width: 1170.0, height: 896.0), anything)
      end
    end

    context 'when the viewport changes but not its size' do
      let(:fullscreen) { false }
      let(:viewport) do
        Ruby::Nes::Frontends::Viewport::DEFAULT.with(
          fit: Ruby::Nes::Frontends::Fit::INTEGER, filter: Ruby::Nes::Frontends::Filter::CRT
        )
      end

      it 'neither resizes nor moves the window', :aggregate_failures do
        frontend.viewport = viewport

        expect(Raylib).not_to have_received(:SetWindowSize)
        expect(Raylib).not_to have_received(:SetWindowPosition)
        expect(frontend.viewport).to eq(viewport)
      end
    end

    context 'when the window is taller than its monitor' do
      let(:fullscreen) { false }
      let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 5, pixel_aspect: 1, crop_overscan: false) }

      it "places its top on the monitor's, centred across it" do
        frontend.viewport = viewport

        expect(Raylib).to have_received(:SetWindowPosition).with(2240, 0)
      end
    end

    context 'when the window fits its monitor' do
      let(:fullscreen) { false }
      let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 2, pixel_aspect: 1, crop_overscan: true) }

      it 'resizes the window to it, centred on the monitor', :aggregate_failures do
        frontend.viewport = viewport

        expect(Raylib).to have_received(:SetWindowSize).with(512, 448).ordered
        expect(Raylib).to have_received(:SetWindowPosition).with(1920 + 704, 316).ordered
        expect(frontend.viewport).to eq(viewport)
      end

      it 'draws the notice above its new bottom' do
        allow(Raylib).to receive(:DrawText)
        frontend.viewport = viewport
        frontend.notify('Settings saved')
        frontend.present(Array.new(Ruby::Nes::Ppu::Picture::WIDTH * Ruby::Nes::Ppu::Picture::HEIGHT, 0x16))

        expect(Raylib).to have_received(:DrawText).with('Settings saved', anything, 448 - 8 - 20, any_args)
      end
    end
  end

  describe '#largest_scale' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true) }

    after { frontend.close }

    context "when raylib does not know the monitor's size" do
      before do
        frontend
        allow(Raylib).to receive_messages(GetCurrentMonitor: 0, GetMonitorWidth: 0, GetMonitorHeight: 0)
      end

      context "and the viewport's own scale is at most the scale for an unknown monitor" do
        it 'is the scale for an unknown monitor' do
          expect(frontend.largest_scale(Ruby::Nes::Frontends::Viewport::DEFAULT.with(scale: 2)))
            .to eq(Ruby::Nes::Frontends::Raylib::UNKNOWN_MONITOR_SCALE)
        end
      end

      context "and the viewport's own scale is larger" do
        it "is the viewport's own scale" do
          expect(frontend.largest_scale(Ruby::Nes::Frontends::Viewport::DEFAULT.with(scale: 7))).to eq(7)
        end
      end
    end

    context "when raylib knows the monitor's size" do
      before do
        frontend
        allow(Raylib).to receive_messages(GetCurrentMonitor: 0, GetMonitorWidth: 1920, GetMonitorHeight: 1080)
      end

      it 'is the largest scale whose window fits the monitor' do
        expect(frontend.largest_scale(Ruby::Nes::Frontends::Viewport::DEFAULT)).to eq(4)
      end
    end
  end

  describe '#fullscreen_scale' do
    subject(:frontend) { Ruby::Nes::Frontends::Raylib.new(hidden: true, audio: false, fullscreen:) }

    after { frontend.close }

    # A scaled desktop: raylib gives the monitor's size in its own pixels, 3840 × 2160, and the screen the window fills
    # in the desktop's, 1920 × 1080. The default viewport keeps its aspect.
    context 'when the window is fullscreen' do
      let(:fullscreen) { true }

      before do
        Ruby::Nes::Frontends::Raylib.load_library
        borderless_window = FakeBorderlessWindow.new
        allow(Raylib).to receive(:ToggleBorderlessWindowed) { borderless_window.toggle }
        allow(Raylib).to receive(:IsWindowState) { |flag| borderless_window.state?(flag) }
        allow(Raylib).to receive(:HideCursor)
        allow(Raylib).to receive(:ShowCursor)
        allow(Raylib).to receive_messages(
          GetCurrentMonitor: 0,
          GetMonitorWidth: 3840,
          GetMonitorHeight: 2160,
          GetScreenWidth: 1920,
          GetScreenHeight: 1080
        )
      end

      it 'is the scale its fit draws it at in the screen' do
        expect(frontend.fullscreen_scale(Ruby::Nes::Frontends::Viewport::DEFAULT)).to eq(Rational(9, 2))
      end
    end

    context 'when the window is not fullscreen' do
      let(:fullscreen) { false }

      context "and raylib does not know the monitor's size" do
        before do
          frontend
          allow(Raylib).to receive_messages(GetCurrentMonitor: 0, GetMonitorWidth: 0, GetMonitorHeight: 0)
        end

        it 'is the largest scale it offers for a window' do
          expect(frontend.fullscreen_scale(Ruby::Nes::Frontends::Viewport::DEFAULT.with(scale: 2)))
            .to eq(Ruby::Nes::Frontends::Raylib::UNKNOWN_MONITOR_SCALE)
        end
      end

      # The default viewport keeps its aspect: 1080 lines over 240.
      context "and raylib knows the monitor's size" do
        before do
          frontend
          allow(Raylib).to receive_messages(GetCurrentMonitor: 0, GetMonitorWidth: 1920, GetMonitorHeight: 1080)
        end

        it 'is the scale its fit draws it at in the monitor' do
          expect(frontend.fullscreen_scale(Ruby::Nes::Frontends::Viewport::DEFAULT)).to eq(Rational(9, 2))
        end
      end
    end
  end
end
