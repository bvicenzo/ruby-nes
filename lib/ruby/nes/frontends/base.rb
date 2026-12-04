# frozen_string_literal: true

require_relative '../audio'
require_relative 'viewport'
require_relative 'volume'

module Ruby
  module Nes
    # Everything around the core that a person sees, hears and touches (docs/architecture.md, Frame buffer contract):
    # turning pixels into colours, presenting, pacing, reading input. The core never loads it.
    module Frontends
      # The contract between the emulator and a frontend (plan 16). Frontends::Driver runs the loop; a frontend
      # subclasses this and answers:
      #
      # - `running?`: whether to run another frame;
      # - `button_states`: the buttons held on both controllers, `[first, second]`, each a mask in report order
      #   (Input::Controller::BUTTONS, bit 0 = A … bit 7 = Right); the driver hands them to Console#controllers before
      #   each frame. Opposite directions are the frontend's to filter (plan 15, decision 2);
      # - `present(frame_buffer)`: once per frame, the frame the PPU completed, 256 × 240 pixels of 0-511 (a palette
      #   index plus the emphasis bits; Frontends::Palette turns them into RGB). The PPU draws the next frame over the
      #   same array, so a frontend that keeps it past `present` copies it;
      # - `paused?`: whether the emulation is paused: the driver then runs no frame and presents the last completed one
      #   again, so the frontend keeps drawing and pacing (plan 18, decision 5); false by default;
      # - `reset_requested?`: whether the console is to be reset (the reset button) before the next frame; false by
      #   default;
      # - `queue_audio(samples)`: the signed 16-bit audio samples of the frame just run, before it is presented (plan
      #   24); ignored by default;
      # - `frame_ran`: the driver ran a frame of the game, after its audio and before presenting it, which a paused
      #   game, a menu or a screen of its own never does, so the window keeps the screen awake while one plays (plan
      #   42, decision 2); nothing by default;
      # - `state_action`: the save state action asked for before the next frame (Saves::StateSlots::ACTIONS), or nil;
      #   nil by default (plan 35);
      # - `notify(message)`: a short message to show the player ("State 3 saved"); shown nowhere by default;
      # - `discard_audio`: drops the audio queued and not yet played, after a state is loaded; nothing by default;
      # - `closed?`: whether the player closed the window, which ends the ROM browser too (plan 37); false by default;
      # - `next_screen`: the ROM browser goes from its list to a game or back (plan 37, decision 7): the frontend starts
      #   over, not paused nor quitting, its queued audio dropped, and the buttons held then are left out of
      #   `button_states` until let go (plan 38); nothing by default;
      # - `menu_requested?`: whether the player asked for a menu (plan 38): the pause menu in a game, the list's menu in
      #   the ROM browser, closing a menu that is open; false by default;
      # - `leave`: a menu's order to end the screen, as BACK TO THE LIST does: `running?` turns false until
      #   `next_screen`; nothing by default;
      # - `quit`: a menu's order to end the session, as QUIT does: `closed?` turns true; nothing by default;
      # - `resume`: a menu closes over a game or the ROM list: the frontend starts over, not paused nor asking (a list
      #   paused with P is un-paused), and the buttons held then are left out of `button_states` until let go (plan 38,
      #   scope 3); nothing by default;
      # - `keys_pressed`: the names of the keys pressed during the last frame, as the config file writes them, for the
      #   controls screen to capture (plan 40); none by default;
      # - `buttons_tapped`: the names of the first gamepad's buttons tapped during the last frame (Frontends::ButtonTaps,
      #   plan 40, decision 5); none by default;
      # - `rebind(keys:, gamepad_buttons:)`: new bindings from the controls screen, as Frontends::Config gives them,
      #   used from the next frame on (plan 40); nothing by default;
      # - `volume`, `volume=(volume)`: the Frontends::Volume the frontend plays at, set from the settings screen (plan
      #   41); Volume::FULL by default, with no sound to set;
      # - `viewport`, `viewport=(viewport)`: the Frontends::Viewport the window shows, changed from the settings screen
      #   (plan 41); Viewport::DEFAULT by default, with no window to change;
      # - `largest_scale(viewport)`: the largest scale at which a window of `viewport`'s pixel aspect and crop fits the
      #   monitor (plan 41, decision 12); the viewport's own by default, a frontend with no monitor offering no larger;
      # - `fullscreen_scale(viewport)`: the screen pixels per NES line `viewport` is drawn at in fullscreen, as its fit
      #   places it in the monitor (plan 44, decision 8); the viewport's own scale by default, with no monitor;
      # - `fullscreen?`, `fullscreen=(fullscreen)`: whether the window fills its monitor, set from the settings screen
      #   (plan 43); false by default, with no window to change;
      # - `close`: once the run ends, however it ends, releases what the frontend opened (a window, an audio device;
      #   plan 17); nothing by default.
      class Base
        # The NTSC frame rate, rounded: 60.0988 (https://www.nesdev.org/wiki/Cycle_reference_chart).
        FRAMES_PER_SECOND = 60
        # A frame of audio at the core's rate, 800 samples (plan 24): what a frontend queues per frame.
        SAMPLES_PER_FRAME = Audio::SAMPLE_RATE / FRAMES_PER_SECOND

        def running?
          raise NotImplementedError, "#{self.class} must implement running?"
        end

        def button_states
          raise NotImplementedError, "#{self.class} must implement button_states"
        end

        def present(_frame_buffer)
          raise NotImplementedError, "#{self.class} must implement present"
        end

        def paused? = false

        def reset_requested? = false

        def queue_audio(_samples) = nil

        def frame_ran = nil

        def state_action = nil

        def notify(_message) = nil

        def discard_audio = nil

        def closed? = false

        def next_screen = nil

        def menu_requested? = false

        def leave = nil

        def quit = nil

        def resume = nil

        def keys_pressed = []

        def buttons_tapped = []

        def rebind(**) = nil

        def volume = Volume::FULL

        def volume=(_volume)
          nil
        end

        def viewport = Viewport::DEFAULT

        def viewport=(_viewport)
          nil
        end

        def largest_scale(viewport) = viewport.scale

        def fullscreen_scale(viewport) = viewport.scale

        def fullscreen? = false

        def fullscreen=(_fullscreen)
          nil
        end

        def close = nil
      end
    end
  end
end
