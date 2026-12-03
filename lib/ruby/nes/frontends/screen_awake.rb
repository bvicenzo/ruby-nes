# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      # The screen kept awake while a game plays (plan 42, decisions 2 and 5). Told of each frame of the game that runs
      # (Frontends::Base#frame_ran) and of each frame the window presents, with whether the window has the focus, it
      # counts play as a frame of the game run since the last present with the window in focus. It asks its inhibitor
      # (Frontends::IdleInhibitors) to inhibit as play starts, to renew the inhibition at each present while play goes
      # on (the inhibitor decides how often it acts on that), and to uninhibit as play stops (paused, a menu, the ROM
      # list, a screen of its own, another window in focus) and as the window closes. Off the hot path: once per frame.
      class ScreenAwake
        def initialize(inhibitor:)
          @inhibitor = inhibitor
          @held = false
          @frame_ran = false
        end

        # A frame of the game ran.
        def frame_ran
          @frame_ran = true
        end

        # The window presented a frame; `focused` when it has the focus.
        def presented(focused:)
          playing = @frame_ran && focused
          @frame_ran = false
          if playing
            @held ? @inhibitor.renew : @inhibitor.inhibit
          elsif @held
            @inhibitor.uninhibit
          end
          @held = playing
        end

        # The window closes: the inhibition held is let go.
        def release = presented(focused: false)
      end
    end
  end
end
