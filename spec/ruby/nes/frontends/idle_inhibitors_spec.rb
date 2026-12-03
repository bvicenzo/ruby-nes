# frozen_string_literal: true

require 'stringio'
require 'ruby/nes/frontends/idle_inhibitors'

# The way the window asks the system to keep the screen awake (plan 42, decision 1), in this order: none when the
# config's switch is off (decision 4); Hyprland's idle timers when Hyprland is there
# (IdleInhibitors::Hyprland.connect); else the D-Bus ScreenSaver when the gem is installed and the session bus serves it
# (IdleInhibitors::ScreenSaver.connect); else none. A way found is guarded (IdleInhibitors::Guarded): its failure is
# said on the error output, not raised.
RSpec.describe Ruby::Nes::Frontends::IdleInhibitors do
  describe '.for' do
    let(:error_output) { StringIO.new }

    context 'when the switch is off' do
      it 'gives the inhibitor that asks nothing' do
        environment = { 'HYPRLAND_INSTANCE_SIGNATURE' => 'efb50993', 'XDG_RUNTIME_DIR' => '/run/user/1000' }
        expect(described_class.for(enabled: false, environment:, error_output:))
          .to be(Ruby::Nes::Frontends::IdleInhibitors::NoInhibitor)
      end
    end

    context 'when the switch is on' do
      context 'and Hyprland is there', :session_bus, frontend_library: 'dbus' do
        let(:bus) { PrivateSessionBus.new }
        let!(:screen_saver) { bus.serve(FakeScreenSaver.new) }
        let(:environment) do
          {
            'HYPRLAND_INSTANCE_SIGNATURE' => FakeHyprland::INSTANCE,
            'XDG_RUNTIME_DIR' => fake_hyprland.runtime_directory,
            'DBUS_SESSION_BUS_ADDRESS' => bus.address
          }
        end

        before { described_class.for(enabled: true, environment:, error_output:).inhibit }

        after do
          fake_hyprland.close
          bus.close
        end

        context 'but it refuses' do
          let(:fake_hyprland) { FakeHyprland.new(answer: 'error: Duration invalid') }

          it 'says why on the error output' do
            expect(error_output.string)
              .to eq("ruby-nes: cannot keep the screen awake: Hyprland answered: error: Duration invalid\n")
          end
        end

        context 'and it answers' do
          let(:fake_hyprland) { FakeHyprland.new(answer: 'ok') }

          it "resets Hyprland's idle timers, asking the session bus nothing", :aggregate_failures do
            expect(fake_hyprland.requests).to eq(['dispatch hl.dsp.force_idle(0)'])
            expect(screen_saver.calls).to be_empty
          end
        end
      end

      context 'and Hyprland is not there', :session_bus, frontend_library: 'dbus' do
        let(:bus) { PrivateSessionBus.new }
        let(:environment) do
          {
            'HYPRLAND_INSTANCE_SIGNATURE' => 'efb50993',
            'XDG_RUNTIME_DIR' => '/nonexistent',
            'DBUS_SESSION_BUS_ADDRESS' => bus.address
          }
        end

        after { bus.close }

        context 'but the D-Bus gem is not installed' do
          before { bus.serve(FakeScreenSaver.new) }

          it 'gives the inhibitor that asks nothing' do
            inhibitor = described_class.for(
              enabled: true,
              environment:,
              error_output:,
              screen_saver_library: 'ruby/nes/frontends/idle_inhibitors/absent_library'
            )
            expect(inhibitor).to be(Ruby::Nes::Frontends::IdleInhibitors::NoInhibitor)
          end
        end

        context 'and it is installed' do
          context 'but no ScreenSaver is on the session bus' do
            it 'gives the inhibitor that asks nothing' do
              expect(described_class.for(enabled: true, environment:, error_output:))
                .to be(Ruby::Nes::Frontends::IdleInhibitors::NoInhibitor)
            end
          end

          context 'and the ScreenSaver is served' do
            let!(:screen_saver) { bus.serve(FakeScreenSaver.new) }

            before { described_class.for(enabled: true, environment:, error_output:).inhibit }

            it 'asks it to inhibit' do
              expect(screen_saver.calls).to eq([[:Inhibit, 'ruby-nes', 'Playing a game']])
            end
          end
        end
      end
    end
  end
end
