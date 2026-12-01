# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      module Settings
        # The controls screen's picture (plan 40, decision 7), an NES frame of palette indices on the 8 × 8 grid, as the
        # other menus' (plan 38), within lines 8-231 (https://www.nesdev.org/wiki/Overscan): the title, the pages' tabs,
        # the current one in brackets, a row per entry (its label, its inputs, the cursor on the focus, grey when it
        # cannot be changed), two rows of messages and two rows of hints. One frame buffer for the life of the screen, composed
        # again on each call. Off the hot path: once per menu frame.
        class Screen
          include Screens::Colours

          # An entry's row: its label, its inputs' text (Settings::InputNames) and whether it can be changed.
          Row = Data.define(:label, :inputs, :available)

          TITLE = 'CONTROLS'
          TITLE_ROW = 1
          # The tabs, of the same width on either page, so they stay in place as the page turns.
          TABS = { keys: '[KEYBOARD]  GAMEPAD ', gamepad: ' KEYBOARD  [GAMEPAD]' }.freeze
          TABS_ROW = 3
          FIRST_ENTRY_ROW = 5
          CURSOR_COLUMN = 1
          LABEL_COLUMN = 2
          INPUTS_COLUMN = 16
          # The inputs' room, to the last column but one.
          INPUTS_WIDTH = Screens::Canvas::COLUMNS - INPUTS_COLUMN - 1
          FIRST_MESSAGE_ROW = 24
          FIRST_HINT_ROW = 26

          def initialize
            @canvas = Screens::Canvas.new(background: BACKGROUND)
          end

          # The page of `device` (`:keys`, `:gamepad`) with its `rows` (Row), the one at index `focus` in focus, and under
          # them the `messages` and the `hints`, one per row, two at most of each.
          def draw(device:, rows:, focus:, messages:, hints:)
            @canvas.clear
            @canvas.centred(TITLE, row: TITLE_ROW, colour: HIGHLIGHT)
            @canvas.centred(TABS.fetch(device), row: TABS_ROW, colour: TEXT)
            rows.each_with_index { |row, index| draw_row(row, focused: index == focus, row: FIRST_ENTRY_ROW + index) }
            draw_lines(messages, first_row: FIRST_MESSAGE_ROW, colour: HIGHLIGHT)
            draw_lines(hints, first_row: FIRST_HINT_ROW, colour: QUIET)
            @canvas.frame_buffer
          end

          private

          def draw_lines(lines, first_row:, colour:)
            lines.each_with_index { |line, index| @canvas.centred(line, row: first_row + index, colour:) }
          end

          def draw_row(entry, focused:, row:)
            colour = entry.available ? TEXT : QUIET
            @canvas.text(Screens::PixelFont::CURSOR, column: CURSOR_COLUMN, row:, colour: TEXT) if focused
            @canvas.text(entry.label, column: LABEL_COLUMN, row:, colour:)
            @canvas.text(entry.inputs, column: INPUTS_COLUMN, row:, colour:)
          end
        end
      end
    end
  end
end
