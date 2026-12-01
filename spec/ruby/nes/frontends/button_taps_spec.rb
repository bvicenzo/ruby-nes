# frozen_string_literal: true

require 'ruby/nes/frontends/button_taps'
require 'ruby/nes/frontends/raylib_input'

# The first gamepad's buttons as taps (plan 40, decision 5): the pad's hotkeys and the controls screen's captures fire as
# a button is let go, so L and R can be hotkeys while L + R held together opens the menus. Polled once per frame, a
# button is tapped on the poll where it is no longer held, unless the menu's buttons were held together while it was
# held. A gamepad that goes away taps nothing, and once the taps start over, the buttons held then are no taps. Button
# codes here are arbitrary integers, as raylib numbers its gamepad buttons its own way.
RSpec.describe Ruby::Nes::Frontends::ButtonTaps do
  describe '#taps' do
    subject(:button_taps) { described_class.new(buttons: [face_button, left_shoulder, right_shoulder], menu_buttons:) }

    let(:menu_buttons) { [left_shoulder, right_shoulder] }

    let(:face_button) { 6 }
    let(:left_shoulder) { 9 }
    let(:right_shoulder) { 11 }
    let(:input) { class_double(Ruby::Nes::Frontends::RaylibInput) }

    context 'when the gamepad is absent' do
      context 'and it was absent before' do
        before do
          allow(input).to receive(:gamepad_available?).with(0).and_return(false)
          allow(input).to receive(:gamepad_button_down?).and_return(true)
          2.times { button_taps.poll(input) }
        end

        it 'is empty' do
          expect(button_taps.taps).to be_empty
        end
      end

      context 'but a button was held when it went away' do
        before do
          allow(input).to receive(:gamepad_available?).with(0).and_return(true, false)
          allow(input).to receive(:gamepad_button_down?).and_return(true)
          2.times { button_taps.poll(input) }
        end

        it 'is empty' do
          expect(button_taps.taps).to be_empty
        end
      end
    end

    context 'when the gamepad is present' do
      context 'and no button was ever held' do
        before do
          allow(input).to receive(:gamepad_available?).with(0).and_return(true)
          allow(input).to receive(:gamepad_button_down?).and_return(false)
          button_taps.poll(input)
        end

        it 'is empty' do
          expect(button_taps.taps).to be_empty
        end
      end

      context 'and a button is still held' do
        before do
          allow(input).to receive(:gamepad_available?).with(0).and_return(true)
          allow(input).to receive(:gamepad_button_down?).and_return(false)
          allow(input).to receive(:gamepad_button_down?).with(0, face_button).and_return(true)
          2.times { button_taps.poll(input) }
        end

        it 'is empty' do
          expect(button_taps.taps).to be_empty
        end
      end

      context 'and a button is let go' do
        context 'but the menu buttons were held together while it was held' do
          context 'and it is one of them' do
            before do
              allow(input).to receive(:gamepad_available?).with(0).and_return(true)
              allow(input).to receive(:gamepad_button_down?).with(0, face_button).and_return(false)
              allow(input).to receive(:gamepad_button_down?).with(0, left_shoulder).and_return(true, true, false)
              allow(input).to receive(:gamepad_button_down?).with(0, right_shoulder).and_return(false, true, false)
              3.times { button_taps.poll(input) }
            end

            it 'is empty' do
              expect(button_taps.taps).to be_empty
            end
          end

          context 'and it is another button' do
            before do
              allow(input).to receive(:gamepad_available?).with(0).and_return(true)
              allow(input).to receive(:gamepad_button_down?).with(0, face_button).and_return(true, true, false)
              allow(input).to receive(:gamepad_button_down?).with(0, left_shoulder).and_return(false, true, false)
              allow(input).to receive(:gamepad_button_down?).with(0, right_shoulder).and_return(false, true, false)
              3.times { button_taps.poll(input) }
            end

            it 'is empty' do
              expect(button_taps.taps).to be_empty
            end
          end
        end

        context 'but it was held when the taps started over' do
          before do
            allow(input).to receive(:gamepad_available?).with(0).and_return(true)
            allow(input).to receive(:gamepad_button_down?).and_return(false)
            allow(input).to receive(:gamepad_button_down?).with(0, face_button).and_return(true, false)
            button_taps.poll(input)
            button_taps.restart
            button_taps.poll(input)
          end

          it 'is empty' do
            expect(button_taps.taps).to be_empty
          end
        end

        context 'and it was held without the menu buttons together' do
          context 'and it is one of the menu buttons' do
            before do
              allow(input).to receive(:gamepad_available?).with(0).and_return(true)
              allow(input).to receive(:gamepad_button_down?).and_return(false)
              allow(input).to receive(:gamepad_button_down?).with(0, left_shoulder).and_return(true, false)
              2.times { button_taps.poll(input) }
            end

            it 'is that button' do
              expect(button_taps.taps).to eq([left_shoulder])
            end
          end

          context 'and it is another button' do
            before do
              allow(input).to receive(:gamepad_available?).with(0).and_return(true)
              allow(input).to receive(:gamepad_button_down?).and_return(false)
              allow(input).to receive(:gamepad_button_down?).with(0, face_button).and_return(true, false)
              2.times { button_taps.poll(input) }
            end

            it 'is that button' do
              expect(button_taps.taps).to eq([face_button])
            end
          end

          context 'and the next poll comes' do
            before do
              allow(input).to receive(:gamepad_available?).with(0).and_return(true)
              allow(input).to receive(:gamepad_button_down?).and_return(false)
              allow(input).to receive(:gamepad_button_down?).with(0, face_button).and_return(true, false)
              3.times { button_taps.poll(input) }
            end

            it 'is empty' do
              expect(button_taps.taps).to be_empty
            end
          end
        end
      end

      context 'and two buttons are let go at once' do
        before do
          allow(input).to receive(:gamepad_available?).with(0).and_return(true)
          allow(input).to receive(:gamepad_button_down?).and_return(false)
          allow(input).to receive(:gamepad_button_down?).with(0, face_button).and_return(true, false)
          allow(input).to receive(:gamepad_button_down?).with(0, right_shoulder).and_return(true, false)
          2.times { button_taps.poll(input) }
        end

        it 'is both' do
          expect(button_taps.taps).to contain_exactly(face_button, right_shoulder)
        end
      end
    end
  end
end
