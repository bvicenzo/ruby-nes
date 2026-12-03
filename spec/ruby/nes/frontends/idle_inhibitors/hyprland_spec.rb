# frozen_string_literal: true

require 'ruby/nes/frontends/idle_inhibitors'

# The screen kept awake on Hyprland (plan 42, decisions 1 and 6): Hyprland's idle timers reset through its IPC socket
# ($XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock), which answers "ok" and closes the connection. The
# dispatcher is `force_idle(0)`: CIdleNotifyProtocol::setTimers restarts each idle notification's timeout, the same as
# activity now (Hyprland v0.56.2's source, see the plan's probe findings). Its text depends on Hyprland's config: a Lua
# config takes `dispatch hl.dsp.force_idle(0)`, a hyprlang one (and an older Hyprland) `dispatch forceidle 0`, answering
# "Invalid dispatcher" to the other; the Lua text is tried first, and the hyprlang one kept once the Lua one is refused
# that way. It resets them as play starts and again every 30 s while it goes on, as SDL resets X11's screensaver; as
# play stops it asks nothing, the timers running on from the last reset. A socket that is missing, an answer other than
# "ok", none within the answer's timeout, or a connection closed with no answer make the way unavailable. The clock is
# injected: here one that reads the given moments in turn, in seconds.
RSpec.describe Ruby::Nes::Frontends::IdleInhibitors::Hyprland do
  describe '.connect' do
    context 'when the environment names no Hyprland instance' do
      it 'gives no inhibitor' do
        expect(described_class.connect({ 'XDG_RUNTIME_DIR' => '/run/user/1000' })).to be_nil
      end
    end

    context 'when it names an empty one' do
      it 'gives no inhibitor' do
        environment = { 'HYPRLAND_INSTANCE_SIGNATURE' => '', 'XDG_RUNTIME_DIR' => '/run/user/1000' }
        expect(described_class.connect(environment)).to be_nil
      end
    end

    context 'when it names one' do
      context 'but its socket is missing (a variable kept from an earlier session)' do
        it 'gives no inhibitor' do
          environment = { 'HYPRLAND_INSTANCE_SIGNATURE' => 'efb50993', 'XDG_RUNTIME_DIR' => '/nonexistent' }
          expect(described_class.connect(environment)).to be_nil
        end
      end

      context 'and its socket is there' do
        let(:fake_hyprland) { FakeHyprland.new(answer: 'ok') }

        before do
          environment = {
            'HYPRLAND_INSTANCE_SIGNATURE' => FakeHyprland::INSTANCE,
            'XDG_RUNTIME_DIR' => fake_hyprland.runtime_directory
          }
          described_class.connect(environment).inhibit
        end

        after { fake_hyprland.close }

        it 'gives an inhibitor that resets its idle timers' do
          expect(fake_hyprland.requests).to eq(['dispatch hl.dsp.force_idle(0)'])
        end
      end
    end
  end

  describe '#inhibit' do
    context "when Hyprland's socket is missing" do
      subject(:hyprland) { described_class.new(socket_path: '/nonexistent/hypr/.socket.sock') }

      it 'is unavailable' do
        expect { hyprland.inhibit }
          .to raise_error(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, /Hyprland's socket/)
      end
    end

    context "when Hyprland's socket is there" do
      subject(:hyprland) { described_class.new(socket_path: fake_hyprland.socket_path, answer_timeout: 0.05) }

      after { fake_hyprland.close }

      context 'but Hyprland does not answer in time' do
        let(:fake_hyprland) { FakeHyprland.new(answer: nil) }

        it 'is unavailable' do
          expect { hyprland.inhibit }
            .to raise_error(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, /Hyprland did not answer/)
        end
      end

      context 'but Hyprland closes the connection with no answer' do
        let(:fake_hyprland) { FakeHyprland.new(answer: '') }

        it 'is unavailable' do
          expect { hyprland.inhibit }
            .to raise_error(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, /Hyprland closed the connection/)
        end
      end

      context 'but Hyprland refuses the request' do
        let(:fake_hyprland) { FakeHyprland.new(answer: 'error: Duration invalid in forceIdle') }

        it "is unavailable, with Hyprland's answer" do
          expect { hyprland.inhibit }
            .to raise_error(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, /Duration invalid in forceIdle/)
        end
      end

      context 'but Hyprland knows neither dispatcher' do
        let(:fake_hyprland) { FakeHyprland.new(answer: 'Invalid dispatcher') }

        it 'is unavailable, having tried both', :aggregate_failures do
          expect { hyprland.inhibit }
            .to raise_error(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, /Invalid dispatcher/)
          expect(fake_hyprland.requests).to eq(['dispatch hl.dsp.force_idle(0)', 'dispatch forceidle 0'])
        end
      end

      context 'and Hyprland knows only the hyprlang dispatcher' do
        let(:fake_hyprland) do
          FakeHyprland.new(
            answer: { 'dispatch hl.dsp.force_idle(0)' => 'Invalid dispatcher', 'dispatch forceidle 0' => 'ok' }
          )
        end

        before { hyprland.inhibit }

        it "resets Hyprland's idle timers with it" do
          expect(fake_hyprland.requests).to eq(['dispatch hl.dsp.force_idle(0)', 'dispatch forceidle 0'])
        end
      end

      context 'and Hyprland accepts the Lua dispatcher' do
        let(:fake_hyprland) { FakeHyprland.new(answer: 'ok') }

        before { hyprland.inhibit }

        it "resets Hyprland's idle timers with it" do
          expect(fake_hyprland.requests).to eq(['dispatch hl.dsp.force_idle(0)'])
        end
      end
    end
  end

  describe '#renew' do
    subject(:hyprland) { described_class.new(socket_path: fake_hyprland.socket_path, clock:) }

    let(:clock) { instance_double(Proc) }

    after { fake_hyprland.close }

    context "when Hyprland's socket is gone" do
      let(:fake_hyprland) { FakeHyprland.new(answer: 'ok') }

      before do
        allow(clock).to receive(:call).and_return(100.0, 130.0)
        hyprland.inhibit
        fake_hyprland.close
      end

      it 'is unavailable' do
        expect { hyprland.renew }
          .to raise_error(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, /Hyprland's socket/)
      end
    end

    context 'when less than 30 seconds passed since the timers were reset' do
      let(:fake_hyprland) { FakeHyprland.new(answer: 'ok') }

      before do
        allow(clock).to receive(:call).and_return(100.0, 129.99)
        hyprland.inhibit
        hyprland.renew
      end

      it 'asks Hyprland nothing' do
        expect(fake_hyprland.requests).to eq(['dispatch hl.dsp.force_idle(0)'])
      end
    end

    context 'when 30 seconds passed since they were reset as play started' do
      context 'and Hyprland knows only the hyprlang dispatcher' do
        let(:fake_hyprland) do
          FakeHyprland.new(
            answer: { 'dispatch hl.dsp.force_idle(0)' => 'Invalid dispatcher', 'dispatch forceidle 0' => 'ok' }
          )
        end

        before do
          allow(clock).to receive(:call).and_return(100.0, 130.0)
          hyprland.inhibit
          hyprland.renew
        end

        it 'resets them again with it alone' do
          expect(fake_hyprland.requests)
            .to eq(['dispatch hl.dsp.force_idle(0)', 'dispatch forceidle 0', 'dispatch forceidle 0'])
        end
      end

      context 'and Hyprland accepts the Lua dispatcher' do
        let(:fake_hyprland) { FakeHyprland.new(answer: 'ok') }

        before do
          allow(clock).to receive(:call).and_return(100.0, 130.0)
          hyprland.inhibit
          hyprland.renew
        end

        it 'resets them again' do
          expect(fake_hyprland.requests).to eq(['dispatch hl.dsp.force_idle(0)'] * 2)
        end
      end
    end

    context 'when 30 seconds passed since play started, but less since they were renewed' do
      let(:fake_hyprland) { FakeHyprland.new(answer: 'ok') }

      before do
        allow(clock).to receive(:call).and_return(100.0, 130.0, 145.0)
        hyprland.inhibit
        hyprland.renew
        hyprland.renew
      end

      it 'asks Hyprland nothing more' do
        expect(fake_hyprland.requests).to eq(['dispatch hl.dsp.force_idle(0)'] * 2)
      end
    end
  end

  describe '#uninhibit' do
    subject(:hyprland) { described_class.new(socket_path: fake_hyprland.socket_path) }

    let(:fake_hyprland) { FakeHyprland.new(answer: 'ok') }

    before do
      hyprland.inhibit
      hyprland.uninhibit
    end

    after { fake_hyprland.close }

    it 'asks Hyprland nothing, its timers running on from the last reset' do
      expect(fake_hyprland.requests).to eq(['dispatch hl.dsp.force_idle(0)'])
    end
  end
end
