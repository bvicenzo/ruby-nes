# frozen_string_literal: true

require 'stringio'
require 'ruby/nes/frontends/idle_inhibitors'

# An inhibitor that keeps a failing way from stopping the game (plan 42, decision 7): it asks its strategy (Hyprland's
# idle timers, the D-Bus ScreenSaver) as told, and when the strategy says it is unavailable it says why once on the
# error output and asks it nothing more for the session. Any other error is a bug and goes through.
RSpec.describe Ruby::Nes::Frontends::IdleInhibitors::Guarded do
  describe '#inhibit' do
    subject(:guarded) { described_class.new(strategy, error_output:) }

    let(:strategy) do
      object_double(Ruby::Nes::Frontends::IdleInhibitors::NoInhibitor, inhibit: nil, renew: nil, uninhibit: nil)
    end
    let(:error_output) { StringIO.new }

    context 'when an earlier request failed' do
      before do
        allow(strategy).to receive(:uninhibit)
          .and_raise(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, 'no session bus')
        guarded.uninhibit
        guarded.inhibit
      end

      it 'asks the strategy nothing', :aggregate_failures do
        expect(strategy).not_to have_received(:inhibit)
        expect(error_output.string.lines.size).to eq(1)
      end
    end

    context 'when no request failed' do
      context 'but the strategy is unavailable' do
        before do
          allow(strategy).to receive(:inhibit)
            .and_raise(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, 'no session bus')
        end

        it 'says why on the error output' do
          guarded.inhibit
          expect(error_output.string).to eq("ruby-nes: cannot keep the screen awake: no session bus\n")
        end
      end

      context 'but the strategy fails otherwise' do
        before { allow(strategy).to receive(:inhibit).and_raise(ArgumentError, 'wrong number of arguments') }

        it 'lets the error through' do
          expect { guarded.inhibit }.to raise_error(ArgumentError, 'wrong number of arguments')
        end
      end

      context 'and the strategy answers' do
        before { guarded.inhibit }

        it 'asks the strategy', :aggregate_failures do
          expect(strategy).to have_received(:inhibit).once
          expect(error_output.string).to be_empty
        end
      end
    end
  end

  describe '#renew' do
    subject(:guarded) { described_class.new(strategy, error_output:) }

    let(:strategy) do
      object_double(Ruby::Nes::Frontends::IdleInhibitors::NoInhibitor, inhibit: nil, renew: nil, uninhibit: nil)
    end
    let(:error_output) { StringIO.new }

    context 'when an earlier request failed' do
      before do
        allow(strategy).to receive(:inhibit)
          .and_raise(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, 'no socket')
        guarded.inhibit
        guarded.renew
      end

      it 'asks the strategy nothing', :aggregate_failures do
        expect(strategy).not_to have_received(:renew)
        expect(error_output.string.lines.size).to eq(1)
      end
    end

    context 'when no request failed' do
      context 'but the strategy is unavailable' do
        before do
          allow(strategy).to receive(:renew)
            .and_raise(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, 'no socket')
        end

        it 'says why on the error output' do
          guarded.renew
          expect(error_output.string).to eq("ruby-nes: cannot keep the screen awake: no socket\n")
        end
      end

      context 'but the strategy fails otherwise' do
        before { allow(strategy).to receive(:renew).and_raise(ArgumentError, 'wrong number of arguments') }

        it 'lets the error through' do
          expect { guarded.renew }.to raise_error(ArgumentError, 'wrong number of arguments')
        end
      end

      context 'and the strategy answers' do
        before { guarded.renew }

        it 'asks the strategy', :aggregate_failures do
          expect(strategy).to have_received(:renew).once
          expect(error_output.string).to be_empty
        end
      end
    end
  end

  describe '#uninhibit' do
    subject(:guarded) { described_class.new(strategy, error_output:) }

    let(:strategy) do
      object_double(Ruby::Nes::Frontends::IdleInhibitors::NoInhibitor, inhibit: nil, renew: nil, uninhibit: nil)
    end
    let(:error_output) { StringIO.new }

    context 'when an earlier request failed' do
      before do
        allow(strategy).to receive(:inhibit)
          .and_raise(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, 'no socket')
        guarded.inhibit
        guarded.uninhibit
      end

      it 'asks the strategy nothing', :aggregate_failures do
        expect(strategy).not_to have_received(:uninhibit)
        expect(error_output.string.lines.size).to eq(1)
      end
    end

    context 'when no request failed' do
      context 'but the strategy is unavailable' do
        before do
          allow(strategy).to receive(:uninhibit)
            .and_raise(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, 'no socket')
        end

        it 'says why on the error output' do
          guarded.uninhibit
          expect(error_output.string).to eq("ruby-nes: cannot keep the screen awake: no socket\n")
        end
      end

      context 'but the strategy fails otherwise' do
        before { allow(strategy).to receive(:uninhibit).and_raise(ArgumentError, 'wrong number of arguments') }

        it 'lets the error through' do
          expect { guarded.uninhibit }.to raise_error(ArgumentError, 'wrong number of arguments')
        end
      end

      context 'and the strategy answers' do
        before { guarded.uninhibit }

        it 'asks the strategy', :aggregate_failures do
          expect(strategy).to have_received(:uninhibit).once
          expect(error_output.string).to be_empty
        end
      end
    end
  end
end
