# frozen_string_literal: true

require 'dbus'
require 'timeout'
require_relative '../idle_inhibitors'

module Ruby
  module Nes
    module Frontends
      module IdleInhibitors
        # The idle inhibition off Hyprland (plan 42, decision 1): org.freedesktop.ScreenSaver on the session bus, as SDL
        # asks it (https://specifications.freedesktop.org/idle-inhibit-spec/latest/). Inhibit(application, reason) gives
        # a cookie and UnInhibit(cookie) lets it go; the inhibition lasts while the connection lives, so it goes if the
        # process dies. GNOME serves it through gnome-settings-daemon's screensaver proxy, KDE in its screensaver
        # module, Xfce and Cinnamon in theirs. Asked as play starts and stops; play going on asks nothing more. Through
        # the ruby-dbus gem, in the optional `frontends` Gemfile group, and only over a `unix:` address: the gem fails
        # on others in ways of its own (an unreachable `tcp:` one even calls `exit`). The calls are synchronous and take
        # a few milliseconds (decision 8).
        class ScreenSaver
          BUS_ADDRESS = 'DBUS_SESSION_BUS_ADDRESS'
          # D-Bus's server addresses are `transport:key=value,…`, several of them separated by semicolons.
          ADDRESS_SEPARATOR = ';'
          UNIX_TRANSPORT = 'unix:'
          NAME = 'org.freedesktop.ScreenSaver'
          PATH = '/org/freedesktop/ScreenSaver'
          APPLICATION = 'ruby-nes'
          # SDL's reason.
          REASON = 'Playing a game'
          # A call takes a few milliseconds; ruby-dbus waits for an answer with no limit, and GNOME's proxy may never
          # give one when gnome-session fails (bug 721054), so each call is given a second at most.
          ANSWER_TIMEOUT = 1
          # How ruby-dbus fails: StandardError, and these, which it derives from Exception.
          GEM_FAILURES = [
            StandardError,
            DBus::TypeException,
            DBus::IncompleteBufferException,
            DBus::InvalidMethodName,
            DBus::InvalidIntrospectionData,
            DBus::InvalidPacketException,
            DBus::Type::SignatureException
          ].freeze

          # The inhibitor on the session bus that `environment` (ENV, or a Hash in its place) names, through its first
          # `unix:` address, or nil when it names none, the gem cannot use it, it cannot be reached, does not answer
          # within `answer_timeout` seconds or nobody serves the ScreenSaver there: no way, and nothing to say.
          def self.connect(environment, answer_timeout: ANSWER_TIMEOUT)
            address = environment[BUS_ADDRESS].to_s.split(ADDRESS_SEPARATOR).find { it.start_with?(UNIX_TRANSPORT) }
            return unless address

            Timeout.timeout(answer_timeout) do
              bus = DBus::RemoteBus.new(address)
              new(bus, answer_timeout:) if bus.proxy.NameHasOwner(NAME).first
            end
          rescue *GEM_FAILURES
            nil
          end

          # `bus`, a ruby-dbus connection to the session bus; `answer_timeout`, how long a call is waited for.
          def initialize(bus, answer_timeout: ANSWER_TIMEOUT)
            @bus = bus
            @answer_timeout = answer_timeout
          end

          # Raises Unavailable when the ScreenSaver answers with an error or the bus is gone.
          def inhibit
            @cookie = ask { screen_saver.Inhibit(APPLICATION, REASON).first }
          end

          # The inhibition holds until UnInhibit: nothing to ask.
          def renew = nil

          # Raises Unavailable as `inhibit` does.
          def uninhibit
            ask { screen_saver.UnInhibit(@cookie) }
          end

          private

          def ask(&)
            Timeout.timeout(@answer_timeout, &)
          rescue DBus::Error => error
            # A bus that drops the connection before the answer is one too: ruby-dbus names it ...DBus.Error.Failed.
            raise Unavailable, "the session bus's ScreenSaver answered #{error.name}"
          rescue Timeout::Error
            raise Unavailable, "the session bus's ScreenSaver did not answer in #{@answer_timeout} s"
          rescue *GEM_FAILURES => error
            raise Unavailable, "the session bus: #{error.message}"
          end

          def screen_saver
            @screen_saver ||= @bus.service(NAME).object(PATH)[NAME]
          end
        end
      end
    end
  end
end
