# frozen_string_literal: true

require 'ruby/nes/frontends/settings'

# Waiting for the new input of an action on the controls screen (plan 40, decision 4): told each frame the names of the
# inputs of the page's device pressed in it (keys pressed, or gamepad buttons tapped), it gives the first of them, or
# TIMED_OUT once TIMEOUT_FRAMES frames went by without one, about five seconds; meanwhile it says the seconds left, for
# the prompt. Escape and L + R cancel it before it is told anything (CommandLine::Controls).
RSpec.describe Ruby::Nes::Frontends::Settings::Capture do
  describe '#tick' do
    subject(:capture) { described_class.new }

    let(:frames_before) { described_class::TIMEOUT_FRAMES - 1 }

    context 'when no input was pressed' do
      context 'and time is left' do
        before { (frames_before - 1).times { capture.tick([]) } }

        it 'is nil' do
          expect(capture.tick([])).to be_nil
        end
      end

      context 'but the time runs out at this frame' do
        before { frames_before.times { capture.tick([]) } }

        it 'is TIMED_OUT' do
          expect(capture.tick([])).to eq(described_class::TIMED_OUT)
        end
      end
    end

    context 'when inputs were pressed' do
      context 'and the time runs out at this frame' do
        before { frames_before.times { capture.tick([]) } }

        it 'is the name of the input' do
          expect(capture.tick(['f1'])).to eq('f1')
        end
      end

      context 'and one was pressed' do
        it 'is its name' do
          expect(capture.tick(['left_trigger_1'])).to eq('left_trigger_1')
        end
      end

      context 'and several were pressed' do
        it 'is the name of the first' do
          expect(capture.tick(%w[q w])).to eq('q')
        end
      end
    end
  end

  describe '#seconds_left' do
    subject(:capture) { described_class.new }

    context 'when no frame went by' do
      it 'is five' do
        expect(capture.seconds_left).to eq(5)
      end
    end

    context 'when part of a second went by' do
      before { capture.tick([]) }

      it 'counts the second begun' do
        expect(capture.seconds_left).to eq(5)
      end
    end

    context 'when a whole second went by' do
      before { 60.times { capture.tick([]) } }

      it 'is one less' do
        expect(capture.seconds_left).to eq(4)
      end
    end
  end
end
