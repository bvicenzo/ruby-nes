# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      module Settings
        # Moving about the controls screen (plan 40, decision 7), told each frame the buttons pressed on controller 1
        # (Screens::ButtonPresses): every controller button and hotkey, then DEFAULTS, navigated as a menu's entries
        # (Screens::Choices), on the page of the keyboard or of the gamepad, left and right turning to the other. It
        # says what the player asked for, Settings::Editor doing it. The menu action is shown but cannot be changed: it
        # is the way out. Off the hot path: once per menu frame.
        class Menu
          BUTTONS = Input::Controller::BUTTONS
          DEVICES = %i[keys gamepad].freeze
          ENTRIES = [*Config::DEFAULTS.keys, :defaults].freeze
          FIXED = Bindings::FIXED
          # The entries Select restores nothing on.
          WITHOUT_DEFAULTS = [*FIXED, :defaults].freeze
          PAGE_TURN = Bits.set_flag(BUTTONS.fetch(:left), BUTTONS.fetch(:right))
          RESTORE = BUTTONS.fetch(:select)

          # The entries (Screens::Choices), for the screen.
          attr_reader :choices

          # The device of the page shown, `:keys` or `:gamepad`.
          attr_reader :device

          def initialize
            @choices = Screens::Choices.new(entries: ENTRIES, unavailable: FIXED, rows: Screen::ENTRY_ROWS)
            @device = DEVICES.first
          end

          # The entry in focus: an action, or :defaults.
          def action = ENTRIES.fetch(@choices.focus)

          # What the player asked for with the mask of the buttons pressed on controller 1 in this frame:
          # Screens::Choices::BACK, :capture (the action in focus's new input), :restore (its defaults), :restore_all
          # (the page's), or nil.
          def tick(presses)
            entry = @choices.tick(presses)
            return entry if entry == Screens::Choices::BACK

            @device = (DEVICES - [@device]).first if presses.anybits?(PAGE_TURN)
            return entry == :defaults ? :restore_all : :capture if entry

            :restore if presses.anybits?(RESTORE) && !WITHOUT_DEFAULTS.include?(action)
          end
        end
      end
    end
  end
end
