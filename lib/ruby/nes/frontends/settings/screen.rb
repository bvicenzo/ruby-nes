# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      module Settings
        # The picture of the controls screen (plan 40, decision 7) and of the settings screen (plan 41), an NES frame of
        # palette indices on the 8 × 8 grid, as the other menus' (plan 38), within lines 8-231
        # (https://www.nesdev.org/wiki/Overscan): the title, the pages' tabs when the screen has pages, a row per entry
        # (its label, its value, the cursor on the focus, grey when it cannot be changed or does not show now), two rows
        # of messages and two rows of hints. One frame buffer for the life of the screen, composed again on each call.
        # Off the hot path: once per menu frame.
        class Screen
          include Screens::Colours

          # An entry's row: its label, its value's text (the controls' inputs, Settings::InputNames, or a setting's
          # value) and whether it is available: false when it cannot be changed (SCALE in fullscreen) or does not show
          # now (FIT in a window, FILTER below the scale it needs, plan 44).
          Row = Data.define(:label, :value, :available)

          TITLE_ROW = 1
          TABS_ROW = 3
          FIRST_ENTRY_ROW = 5
          CURSOR_COLUMN = 1
          LABEL_COLUMN = 2
          VALUE_COLUMN = 16
          # The values' room, to the last column but one.
          VALUE_WIDTH = Screens::Canvas::COLUMNS - VALUE_COLUMN - 1
          FIRST_MESSAGE_ROW = 24
          FIRST_HINT_ROW = 26
          # The entries shown at a time, down to the row above the messages; the list scrolls past them (plan 41).
          ENTRY_ROWS = FIRST_MESSAGE_ROW - 1 - FIRST_ENTRY_ROW

          def initialize
            @canvas = Screens::Canvas.new(background: BACKGROUND)
          end

          # The screen titled `title`, the pages' `tabs` under it (nil for a screen without pages), with its `rows`
          # (Row) shown, ENTRY_ROWS at most, the one at index `focus` in focus, and under them the `messages` and the
          # `hints`, one per row, two at most of each.
          # rubocop:disable-next Metrics/ParameterLists
          def draw(title:, tabs:, rows:, focus:, messages:, hints:)
            @canvas.clear
            @canvas.centred(title, row: TITLE_ROW, colour: HIGHLIGHT)
            @canvas.centred(tabs, row: TABS_ROW, colour: TEXT) if tabs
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
            @canvas.text(entry.value, column: VALUE_COLUMN, row:, colour:)
          end
        end
      end
    end
  end
end
