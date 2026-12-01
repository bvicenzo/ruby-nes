# frozen_string_literal: true

require 'ruby/nes/frontends/settings'

# The inputs' names as the controls screen shows them (plan 40, decision 7), in the menus' upper case font: a key by
# the graphics library's name, its words apart; a gamepad button by its place on a SNES pad, as the README names them,
# since raylib's names are too long for the screen. An action's inputs are joined by commas and cut to the room given.
RSpec.describe Ruby::Nes::Frontends::Settings::InputNames do
  describe '.text' do
    context 'when the device is the keyboard' do
      context 'and the action has no input' do
        it 'is empty' do
          expect(described_class.text(:keys, [], width: 15)).to eq('')
        end
      end

      context 'and the action has inputs' do
        context 'and they fit' do
          it 'names each key in upper case, its words apart, joined by commas' do
            expect(described_class.text(:keys, %w[z left_control], width: 15)).to eq('Z, LEFT CONTROL')
          end
        end

        context 'but they do not fit' do
          it 'is cut to the room given' do
            expect(described_class.text(:keys, %w[z left_control x], width: 15)).to eq('Z, LEFT CONTROL')
          end
        end
      end
    end

    context 'when the device is the gamepad' do
      context 'but a button has no name on the screen' do
        it 'raises KeyError' do
          expect { described_class.text(:gamepad, ['paddle_1'], width: 15) }.to raise_error(KeyError, /paddle_1/)
        end
      end

      context 'and every button has one' do
        it 'names each by its place on a SNES pad, joined by commas' do
          expect(described_class.text(:gamepad, %w[right_face_right right_face_up], width: 15)).to eq('A, X')
        end
      end
    end
  end

  describe 'GAMEPAD_BUTTONS' do
    it "names every one of raylib's gamepad buttons" do
      expect(described_class::GAMEPAD_BUTTONS).to eq(
        'left_face_up' => 'UP',
        'left_face_right' => 'RIGHT',
        'left_face_down' => 'DOWN',
        'left_face_left' => 'LEFT',
        'right_face_up' => 'X',
        'right_face_right' => 'A',
        'right_face_down' => 'B',
        'right_face_left' => 'Y',
        'left_trigger_1' => 'L',
        'left_trigger_2' => 'L2',
        'right_trigger_1' => 'R',
        'right_trigger_2' => 'R2',
        'middle_left' => 'SELECT',
        'middle' => 'GUIDE',
        'middle_right' => 'START',
        'left_thumb' => 'L3',
        'right_thumb' => 'R3'
      )
    end
  end
end
