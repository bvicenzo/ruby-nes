# frozen_string_literal: true

require 'ruby/nes/frontends/idle_inhibitors'
require 'ruby/nes/frontends/screen_awake'

# The screen kept awake while a game plays (plan 42, decisions 2 and 5): told of each frame of the game that runs
# (Frontends::Base#frame_ran) and of each frame the window presents, with whether the window has the focus, it counts
# play as a frame of the game run since the last present with the window in focus. It asks its inhibitor
# (Frontends::IdleInhibitors) to inhibit as play starts, to renew the inhibition at each present while play goes on,
# and to uninhibit as play stops (paused, a menu, the ROM list, a screen of its own, another window in focus) and as
# the window closes.
RSpec.describe Ruby::Nes::Frontends::ScreenAwake do
  describe '#presented' do
    subject(:screen_awake) { described_class.new(inhibitor:) }

    let(:inhibitor) do
      object_double(Ruby::Nes::Frontends::IdleInhibitors::NoInhibitor, inhibit: nil, renew: nil, uninhibit: nil)
    end

    context 'when it does not hold the inhibition' do
      context 'and no frame of the game ran' do
        before { screen_awake.presented(focused: true) }

        it 'asks the inhibitor nothing', :aggregate_failures do
          expect(inhibitor).not_to have_received(:inhibit)
          expect(inhibitor).not_to have_received(:renew)
          expect(inhibitor).not_to have_received(:uninhibit)
        end
      end

      context 'and a frame of the game ran' do
        context 'but the window does not have the focus' do
          before do
            screen_awake.frame_ran
            screen_awake.presented(focused: false)
          end

          it 'asks the inhibitor nothing', :aggregate_failures do
            expect(inhibitor).not_to have_received(:inhibit)
            expect(inhibitor).not_to have_received(:renew)
            expect(inhibitor).not_to have_received(:uninhibit)
          end
        end

        context 'and the window has the focus' do
          before do
            screen_awake.frame_ran
            screen_awake.presented(focused: true)
          end

          it 'asks the inhibitor to inhibit' do
            expect(inhibitor).to have_received(:inhibit).once
          end
        end
      end
    end

    context 'when it holds the inhibition' do
      before do
        screen_awake.frame_ran
        screen_awake.presented(focused: true)
      end

      context 'and no frame of the game ran since' do
        before { screen_awake.presented(focused: true) }

        it 'asks the inhibitor to uninhibit' do
          expect(inhibitor).to have_received(:uninhibit).once
        end
      end

      context 'and a frame of the game ran since' do
        context 'but the window does not have the focus' do
          before do
            screen_awake.frame_ran
            screen_awake.presented(focused: false)
          end

          it 'asks the inhibitor to uninhibit' do
            expect(inhibitor).to have_received(:uninhibit).once
          end
        end

        context 'and the window has the focus' do
          before do
            screen_awake.frame_ran
            screen_awake.presented(focused: true)
          end

          it 'asks the inhibitor to renew it', :aggregate_failures do
            expect(inhibitor).to have_received(:renew).once
            expect(inhibitor).to have_received(:inhibit).once
            expect(inhibitor).not_to have_received(:uninhibit)
          end
        end
      end
    end

    context 'when it let the inhibition go' do
      before do
        screen_awake.frame_ran
        screen_awake.presented(focused: true)
        screen_awake.presented(focused: true)
      end

      context 'and a frame of the game ran since, with the window in focus' do
        before do
          screen_awake.frame_ran
          screen_awake.presented(focused: true)
        end

        it 'asks the inhibitor to inhibit again', :aggregate_failures do
          expect(inhibitor).to have_received(:inhibit).twice
          expect(inhibitor).not_to have_received(:renew)
        end
      end
    end
  end

  describe '#release' do
    subject(:screen_awake) { described_class.new(inhibitor:) }

    let(:inhibitor) do
      object_double(Ruby::Nes::Frontends::IdleInhibitors::NoInhibitor, inhibit: nil, renew: nil, uninhibit: nil)
    end

    context 'when it does not hold the inhibition' do
      before { screen_awake.release }

      it 'asks the inhibitor nothing' do
        expect(inhibitor).not_to have_received(:uninhibit)
      end
    end

    context 'when it holds the inhibition' do
      before do
        screen_awake.frame_ran
        screen_awake.presented(focused: true)
        screen_awake.release
      end

      it 'asks the inhibitor to uninhibit' do
        expect(inhibitor).to have_received(:uninhibit).once
      end
    end

    context 'when it released the inhibition' do
      before do
        screen_awake.frame_ran
        screen_awake.presented(focused: true)
        screen_awake.release
        screen_awake.release
      end

      it 'asks the inhibitor nothing more' do
        expect(inhibitor).to have_received(:uninhibit).once
      end
    end
  end
end
