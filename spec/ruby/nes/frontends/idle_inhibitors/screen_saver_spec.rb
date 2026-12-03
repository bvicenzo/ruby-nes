# frozen_string_literal: true

# The idle inhibition off Hyprland (plan 42, decision 1): org.freedesktop.ScreenSaver on the session bus, as SDL asks it
# (https://specifications.freedesktop.org/idle-inhibit-spec/latest/): Inhibit(application, reason) gives a cookie,
# UnInhibit(cookie) lets it go, and the inhibition lasts while the connection lives. GNOME, KDE, Xfce and Cinnamon serve
# it. A session bus that is not named, has no `unix:` address, cannot be used or reached, or has nobody serving the name
# is no way at all, and nothing is said (ruby-dbus fails on other transports in ways of its own, an unreachable `tcp:`
# one even calls `exit`); a ScreenSaver that answers with an error, or a bus gone, makes the way unavailable. Play going
# on asks it nothing more: the inhibition holds until UnInhibit. Each call is given a second at most (decision 8): a bus
# or a ScreenSaver that does not answer in time is no way at connection, and makes the way unavailable later. Against a
# bus of the spec's own.
RSpec.describe(
  'Ruby::Nes::Frontends::IdleInhibitors::ScreenSaver',
  :session_bus,
  frontend_library: 'ruby/nes/frontends/idle_inhibitors/screen_saver'
) do
  describe '.connect' do
    context 'when the environment names no session bus' do
      it 'gives no inhibitor' do
        expect(Ruby::Nes::Frontends::IdleInhibitors::ScreenSaver.connect({})).to be_nil
      end
    end

    context 'when it names one' do
      context 'but the name is empty' do
        it 'gives no inhibitor' do
          environment = { 'DBUS_SESSION_BUS_ADDRESS' => '' }
          expect(Ruby::Nes::Frontends::IdleInhibitors::ScreenSaver.connect(environment)).to be_nil
        end
      end

      context 'but it has no unix: address' do
        it 'gives no inhibitor' do
          environment = { 'DBUS_SESSION_BUS_ADDRESS' => 'disabled:' }
          expect(Ruby::Nes::Frontends::IdleInhibitors::ScreenSaver.connect(environment)).to be_nil
        end
      end

      context 'but ruby-dbus cannot use its unix: address' do
        it 'gives no inhibitor' do
          environment = { 'DBUS_SESSION_BUS_ADDRESS' => 'unix:path' }
          expect(Ruby::Nes::Frontends::IdleInhibitors::ScreenSaver.connect(environment)).to be_nil
        end
      end

      context 'but its daemon does not answer in time' do
        let(:silent_socket) { SilentUnixSocket.new }

        after { silent_socket.close }

        it 'gives no inhibitor' do
          environment = { 'DBUS_SESSION_BUS_ADDRESS' => "unix:path=#{silent_socket.path}" }
          expect(Ruby::Nes::Frontends::IdleInhibitors::ScreenSaver.connect(environment, answer_timeout: 0.1)).to be_nil
        end
      end

      context 'but it cannot be reached' do
        it 'gives no inhibitor' do
          environment = { 'DBUS_SESSION_BUS_ADDRESS' => 'unix:path=/nonexistent/bus' }
          expect(Ruby::Nes::Frontends::IdleInhibitors::ScreenSaver.connect(environment)).to be_nil
        end
      end

      context 'and it can be reached' do
        let(:bus) { PrivateSessionBus.new }
        let(:environment) { { 'DBUS_SESSION_BUS_ADDRESS' => bus.address } }

        after { bus.close }

        context 'but nobody serves the ScreenSaver' do
          it 'gives no inhibitor' do
            expect(Ruby::Nes::Frontends::IdleInhibitors::ScreenSaver.connect(environment)).to be_nil
          end
        end

        context 'and the ScreenSaver is served' do
          let!(:screen_saver) { bus.serve(FakeScreenSaver.new) }

          it 'gives an inhibitor that asks it' do
            Ruby::Nes::Frontends::IdleInhibitors::ScreenSaver.connect(environment).inhibit
            expect(screen_saver.calls).to eq([[:Inhibit, 'ruby-nes', 'Playing a game']])
          end
        end

        context 'and its unix: address comes after one of another transport' do
          let!(:screen_saver) { bus.serve(FakeScreenSaver.new) }

          it 'gives an inhibitor that asks the ScreenSaver there' do
            environment = { 'DBUS_SESSION_BUS_ADDRESS' => "disabled:;#{bus.address}" }
            Ruby::Nes::Frontends::IdleInhibitors::ScreenSaver.connect(environment).inhibit
            expect(screen_saver.calls).to eq([[:Inhibit, 'ruby-nes', 'Playing a game']])
          end
        end
      end
    end
  end

  describe '#inhibit' do
    subject(:inhibitor) do
      Ruby::Nes::Frontends::IdleInhibitors::ScreenSaver.connect(environment, answer_timeout: 0.5)
    end

    let(:bus) { PrivateSessionBus.new }
    let(:environment) { { 'DBUS_SESSION_BUS_ADDRESS' => bus.address } }

    after { bus.close }

    context 'when the session bus is gone' do
      before do
        bus.serve(FakeScreenSaver.new)
        inhibitor
        bus.close
      end

      it 'is unavailable' do
        expect { inhibitor.inhibit }
          .to raise_error(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, /the session bus/)
      end
    end

    context 'when the session bus goes away before it answers' do
      before { bus.serve(FakeScreenSaver.new(vanishing: %i[Inhibit])) }

      it 'is unavailable' do
        expect { inhibitor.inhibit }
          .to raise_error(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, /the session bus's ScreenSaver answered/)
      end
    end

    context 'when the ScreenSaver does not answer in time' do
      before { bus.serve(FakeScreenSaver.new(stalling: %i[Inhibit])) }

      it 'is unavailable' do
        expect { inhibitor.inhibit }
          .to raise_error(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, /did not answer in 0.5 s/)
      end
    end

    context 'when the ScreenSaver fails' do
      before { bus.serve(FakeScreenSaver.new(refusing: %i[Inhibit])) }

      it 'is unavailable' do
        expect { inhibitor.inhibit }
          .to raise_error(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, /org\.freedesktop\.DBus\.Error\.Failed/)
      end
    end

    context 'when it answers' do
      let!(:screen_saver) { bus.serve(FakeScreenSaver.new) }

      before { inhibitor.inhibit }

      it 'asks it to inhibit as ruby-nes, playing a game' do
        expect(screen_saver.calls).to eq([[:Inhibit, 'ruby-nes', 'Playing a game']])
      end
    end
  end

  describe '#renew' do
    subject(:inhibitor) do
      Ruby::Nes::Frontends::IdleInhibitors::ScreenSaver.connect(environment, answer_timeout: 0.5)
    end

    let(:bus) { PrivateSessionBus.new }
    let(:environment) { { 'DBUS_SESSION_BUS_ADDRESS' => bus.address } }
    let!(:screen_saver) { bus.serve(FakeScreenSaver.new) }

    before do
      inhibitor.inhibit
      inhibitor.renew
    end

    after { bus.close }

    it 'asks the ScreenSaver nothing more' do
      expect(screen_saver.calls).to eq([[:Inhibit, 'ruby-nes', 'Playing a game']])
    end
  end

  describe '#uninhibit' do
    subject(:inhibitor) do
      Ruby::Nes::Frontends::IdleInhibitors::ScreenSaver.connect(environment, answer_timeout: 0.5)
    end

    let(:bus) { PrivateSessionBus.new }
    let(:environment) { { 'DBUS_SESSION_BUS_ADDRESS' => bus.address } }

    after { bus.close }

    context 'when the session bus is gone' do
      before do
        bus.serve(FakeScreenSaver.new)
        inhibitor.inhibit
        bus.close
      end

      it 'is unavailable' do
        expect { inhibitor.uninhibit }
          .to raise_error(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, /the session bus/)
      end
    end

    context 'when the ScreenSaver does not answer in time' do
      before do
        bus.serve(FakeScreenSaver.new(stalling: %i[UnInhibit]))
        inhibitor.inhibit
      end

      it 'is unavailable' do
        expect { inhibitor.uninhibit }
          .to raise_error(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, /did not answer in 0.5 s/)
      end
    end

    context 'when the ScreenSaver fails' do
      before do
        bus.serve(FakeScreenSaver.new(refusing: %i[UnInhibit]))
        inhibitor.inhibit
      end

      it 'is unavailable' do
        expect { inhibitor.uninhibit }
          .to raise_error(Ruby::Nes::Frontends::IdleInhibitors::Unavailable, /org\.freedesktop\.DBus\.Error\.Failed/)
      end
    end

    context 'when it answers' do
      let!(:screen_saver) { bus.serve(FakeScreenSaver.new) }

      before do
        inhibitor.inhibit
        inhibitor.uninhibit
      end

      it 'gives back the cookie it was given' do
        expect(screen_saver.calls.last).to eq([:UnInhibit, FakeScreenSaver::COOKIE])
      end
    end
  end
end
