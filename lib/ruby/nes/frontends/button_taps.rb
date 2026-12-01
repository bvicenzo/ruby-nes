# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      # The first gamepad's buttons as taps (plan 40, decision 5), for the pad's hotkeys and the controls screen's
      # captures: a button is tapped on the poll where it is let go, unless the menu's buttons (L and R in the window,
      # Frontends::MenuCombination) were held together while it was held, so a hotkey on L or R alone never fires as
      # L + R opens a menu. A gamepad is read only while the library says it is available, and one that goes away taps
      # nothing (plan 36, decision 6). Off the hot path: once per frame.
      class ButtonTaps
        GAMEPAD = 0

        # The graphics library's codes of the buttons tapped at the last poll.
        attr_reader :taps

        # `buttons` are the graphics library's codes of the gamepad buttons watched; `menu_buttons`, those held together
        # to open a menu.
        def initialize(buttons:, menu_buttons:)
          @buttons = buttons
          @menu_buttons = menu_buttons
          # Each button held at the last poll to whether it lost its tap.
          @held = {}
          @taps = []
        end

        # Starts over as a capture begins or a screen changes: the buttons held now are no taps when let go.
        def restart
          @held.transform_values! { true }
          @taps = []
        end

        # Reads the gamepad from `input` (Frontends::RaylibInput's interface: `gamepad_available?(gamepad)`,
        # `gamepad_button_down?(gamepad, code)`).
        def poll(input)
          return go_away unless input.gamepad_available?(GAMEPAD)

          held_now = @buttons.select { input.gamepad_button_down?(GAMEPAD, it) }
          @taps = @held.filter_map { |code, lost| code unless lost || held_now.include?(code) }
          menu_held = @menu_buttons.all? { held_now.include?(it) }
          @held = held_now.to_h { [it, menu_held || @held.fetch(it, false)] }
        end

        private

        # The gamepad is absent: it holds nothing and taps nothing.
        def go_away
          @held = {}
          @taps = []
        end
      end
    end
  end
end
