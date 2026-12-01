# frozen_string_literal: true

require 'ruby/nes/frontends/settings'

# The controls screen's picture (plan 40, decision 7), an NES frame of 256 × 240 palette indices on the 8 × 8 grid, as
# the other menus' (plan 38), everything within lines 8-231 (https://www.nesdev.org/wiki/Overscan): CONTROLS at the top,
# the two pages' tabs under it, the current one in brackets, then a row per entry, its label from column 2 and its
# inputs from column 16, the cursor in column 1 on the focus, in white or grey when it cannot be changed; under them a
# message of two rows in yellow (a capture's prompt, what a change moved) and two rows of hints in grey.
RSpec.describe Ruby::Nes::Frontends::Settings::Screen do
  describe '#draw' do
    subject(:screen) { described_class.new }

    let(:row_class) { described_class::Row }
    let(:hints) { ['A CHANGE  SELECT DEFAULT', 'LEFT RIGHT PAGE  B BACK'] }

    context "when the page is the keyboard's" do
      let(:rows) { [row_class.new(label: 'A', inputs: 'X', available: true)] }

      it 'titles the screen and puts the keyboard tab in brackets' do
        frame = screen.draw(device: :keys, rows:, focus: 0, messages: [], hints:)

        expect(ScreenText.rows(frame)[1..3]).to eq(
          ['            CONTROLS            ', '                                ', '      [KEYBOARD]  GAMEPAD       ']
        )
      end
    end

    context "when the page is the gamepad's" do
      let(:rows) { [row_class.new(label: 'A', inputs: 'A, X', available: true)] }

      it 'puts the gamepad tab in brackets' do
        frame = screen.draw(device: :gamepad, rows:, focus: 0, messages: [], hints:)

        expect(ScreenText.rows(frame)[3]).to eq('       KEYBOARD  [GAMEPAD]      ')
      end
    end

    context 'when rows are given' do
      context 'but one cannot be changed' do
        let(:rows) do
          [
            row_class.new(label: 'PAUSE', inputs: 'P', available: true),
            row_class.new(label: 'MENU', inputs: 'ESCAPE', available: false)
          ]
        end

        it 'is grey' do
          frame = screen.draw(device: :keys, rows:, focus: 0, messages: [], hints:)

          expect(ScreenText.colours(frame, row: 6, columns: 2...32)).to eq([0x10])
        end
      end

      context 'and every one can be changed' do
        let(:rows) do
          [
            row_class.new(label: 'A', inputs: 'X', available: true),
            row_class.new(label: 'PREVIOUS SLOT', inputs: 'Z, LEFT CONTROL', available: true)
          ]
        end

        it 'writes each label and its inputs in white, the cursor on the focus', :aggregate_failures do
          frame = screen.draw(device: :keys, rows:, focus: 1, messages: [], hints:)

          expect(ScreenText.rows(frame)[5..6]).to eq(
            ['  A             X               ', ' ▶PREVIOUS SLOT Z, LEFT CONTROL ']
          )
          expect(ScreenText.colours(frame, row: 6)).to eq([0x30])
        end
      end
    end

    context 'when there are no messages' do
      let(:rows) { [row_class.new(label: 'A', inputs: 'X', available: true)] }

      it 'leaves their rows blank, the hints in grey under them', :aggregate_failures do
        frame = screen.draw(device: :keys, rows:, focus: 0, messages: [], hints:)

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
      let(:rows) { [row_class.new(label: 'A', inputs: 'X', available: true)] }
      let(:messages) { ['RIGHT CONTROL', 'TAKEN FROM PREVIOUS SLOT'] }

      it 'writes them in yellow, one per row', :aggregate_failures do
        frame = screen.draw(device: :keys, rows:, focus: 0, messages:, hints:)

        expect(ScreenText.rows(frame)[24..25])
          .to eq(['         RIGHT CONTROL          ', '    TAKEN FROM PREVIOUS SLOT    '])
        expect(ScreenText.colours(frame, row: 25)).to eq([0x28])
      end
    end
  end
end
