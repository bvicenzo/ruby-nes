# frozen_string_literal: true

require 'ruby/nes/frontends/settings'

# The controls screen's picture (plan 40, decision 7), an NES frame of 256 × 240 palette indices on the 8 × 8 grid, as
# the other menus' (plan 38), everything within lines 8-231 (https://www.nesdev.org/wiki/Overscan), and the settings
# screen's (plan 41): its title at the top, the pages' tabs under it when it has pages, then a row per entry, its label
# from column 2 and its value (the controls' inputs, a setting's value) from column 16, the cursor in column 1 on the
# focus, in white or grey when it cannot be changed; under them a message of two rows in yellow (a capture's prompt,
# what a change moved) and two rows of hints in grey.
RSpec.describe Ruby::Nes::Frontends::Settings::Screen do
  describe '#draw' do
    subject(:screen) { described_class.new }

    let(:row_class) { described_class::Row }
    let(:hints) { ['A CHANGE  SELECT DEFAULT', 'LEFT RIGHT PAGE  B BACK'] }

    context 'when tabs are given' do
      let(:rows) { [row_class.new(label: 'A', value: 'X', available: true)] }

      it 'titles the screen and draws the tabs under it' do
        frame = screen.draw(title: 'CONTROLS', tabs: '[KEYBOARD]  GAMEPAD ', rows:, focus: 0, messages: [], hints:)

        expect(ScreenText.rows(frame)[1..3]).to eq(
          ['            CONTROLS            ', '                                ', '      [KEYBOARD]  GAMEPAD       ']
        )
      end
    end

    context 'when no tabs are given' do
      let(:rows) { [row_class.new(label: 'VOLUME', value: '70%', available: true)] }

      it 'titles the screen, the row under it empty' do
        frame = screen.draw(title: 'SETTINGS', tabs: nil, rows:, focus: 0, messages: [], hints:)

        expect(ScreenText.rows(frame)[1..3]).to eq(['            SETTINGS            ', ' ' * 32, ' ' * 32])
      end
    end

    context 'when rows are given' do
      context 'but one cannot be changed' do
        let(:rows) do
          [
            row_class.new(label: 'PAUSE', value: 'P', available: true),
            row_class.new(label: 'MENU', value: 'ESCAPE', available: false)
          ]
        end

        it 'is grey' do
          frame = screen.draw(title: 'CONTROLS', tabs: nil, rows:, focus: 0, messages: [], hints:)

          expect(ScreenText.colours(frame, row: 6, columns: 2...32)).to eq([0x10])
        end
      end

      context 'and every one can be changed' do
        let(:rows) do
          [
            row_class.new(label: 'A', value: 'X', available: true),
            row_class.new(label: 'PREVIOUS SLOT', value: 'Z, LEFT CONTROL', available: true)
          ]
        end

        it 'writes each label and its inputs in white, the cursor on the focus', :aggregate_failures do
          frame = screen.draw(title: 'CONTROLS', tabs: nil, rows:, focus: 1, messages: [], hints:)

          expect(ScreenText.rows(frame)[5..6]).to eq(
            ['  A             X               ', ' ▶PREVIOUS SLOT Z, LEFT CONTROL ']
          )
          expect(ScreenText.colours(frame, row: 6)).to eq([0x30])
        end
      end
    end

    context 'when there are no messages' do
      let(:rows) { [row_class.new(label: 'A', value: 'X', available: true)] }

      it 'leaves their rows blank, the hints in grey under them', :aggregate_failures do
        frame = screen.draw(title: 'CONTROLS', tabs: nil, rows:, focus: 0, messages: [], hints:)

        expect(ScreenText.rows(frame)[24..27]).to eq(
          [
            '                                ',
            '                                ',
            '    A CHANGE  SELECT DEFAULT    ',
            '    LEFT RIGHT PAGE  B BACK     '
          ]
        )
        expect(ScreenText.colours(frame, row: 26)).to eq([0x10])
      end
    end

    context 'when there are messages' do
      let(:rows) { [row_class.new(label: 'A', value: 'X', available: true)] }
      let(:messages) { ['RIGHT CONTROL', 'TAKEN FROM PREVIOUS SLOT'] }

      it 'writes them in yellow, one per row', :aggregate_failures do
        frame = screen.draw(title: 'CONTROLS', tabs: nil, rows:, focus: 0, messages:, hints:)

        expect(ScreenText.rows(frame)[24..25])
          .to eq(['         RIGHT CONTROL          ', '    TAKEN FROM PREVIOUS SLOT    '])
        expect(ScreenText.colours(frame, row: 25)).to eq([0x28])
      end
    end
  end
end
