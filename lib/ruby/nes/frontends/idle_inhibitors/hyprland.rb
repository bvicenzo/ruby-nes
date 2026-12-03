# frozen_string_literal: true

require 'socket'
require_relative '../monotonic_clock'

module Ruby
  module Nes
    module Frontends
      module IdleInhibitors
        # The screen kept awake on Hyprland (plan 42, decisions 1 and 6): Hyprland's idle timers reset as play starts
        # and every RESET_PERIOD seconds while it goes on, with the dispatcher `force_idle(0)` written to its IPC
        # socket, which answers "ok" and closes the connection. It calls CIdleNotifyProtocol::setTimers, which restarts
        # each idle notification's full timeout when the time given (0) is below it: the same as activity now, for the
        # Omarchy shell's idle monitor and hypridle alike. As play stops it asks nothing: the timers run on from the
        # last reset. The window's own `idle_inhibit` property is no way: set at run time, it does not reach the
        # idle-notify protocol until the focus moves (Hyprland v0.56.2's source; the plan's probe findings).
        class Hyprland
          INSTANCE = 'HYPRLAND_INSTANCE_SIGNATURE'
          RUNTIME_DIRECTORY = 'XDG_RUNTIME_DIR'
          # Where Hyprland keeps its IPC socket: $XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock.
          DIRECTORY = 'hypr'
          SOCKET = '.socket.sock'
          # SDL resets X11's screensaver every 30 s (SDL2, src/video/x11/SDL_x11events.c): well below any idle timeout.
          RESET_PERIOD = 30
          # The dispatcher's text under a Lua config, and under a hyprlang one or a Hyprland older than the Lua config,
          # which answers UNKNOWN_DISPATCHER to the other (src/debug/HyprCtl.cpp, dispatchRequest).
          LUA_RESET = 'dispatch hl.dsp.force_idle(0)'
          HYPRLANG_RESET = 'dispatch forceidle 0'
          UNKNOWN_DISPATCHER = 'Invalid dispatcher'
          ACCEPTED = 'ok'
          # Hyprland's answers are short: "ok" or a line saying what went wrong.
          ANSWER_LIMIT = 4096
          # Hyprland answers in about 0.1 ms; a compositor silent for a second is wedged, not slow.
          ANSWER_TIMEOUT = 1

          # The inhibitor for the Hyprland instance that `environment` (ENV, or a Hash in its place) names, or nil when
          # it names none or its socket is not there (a variable kept from an earlier session).
          def self.connect(environment)
            instance = environment[INSTANCE].to_s
            return if instance.empty?

            socket_path = File.join(environment[RUNTIME_DIRECTORY].to_s, DIRECTORY, instance, SOCKET)
            new(socket_path:) if File.socket?(socket_path)
          end

          # `socket_path` is Hyprland's IPC socket; `clock` answers `call` with seconds; `answer_timeout` is how long
          # an answer is waited for, in seconds.
          def initialize(socket_path:, clock: MonotonicClock, answer_timeout: ANSWER_TIMEOUT)
            @socket_path = socket_path
            @clock = clock
            @answer_timeout = answer_timeout
            @reset_command = LUA_RESET
          end

          # Raises Unavailable when the socket cannot be reached, Hyprland refuses, does not answer in time or closes
          # the connection with no answer.
          def inhibit
            reset_idle_timers
            @reset_at = @clock.call
          end

          # Resets the timers again once RESET_PERIOD seconds passed since the last reset; raises as `inhibit` does.
          def renew
            now = @clock.call
            return if now - @reset_at < RESET_PERIOD

            reset_idle_timers
            @reset_at = now
          end

          def uninhibit = nil

          private

          def reset_idle_timers
            answer = request(@reset_command)
            if answer == UNKNOWN_DISPATCHER && @reset_command == LUA_RESET
              @reset_command = HYPRLANG_RESET
              answer = request(@reset_command)
            end
            raise Unavailable, "Hyprland answered: #{answer}" unless answer == ACCEPTED
          end

          def request(command)
            UNIXSocket.open(@socket_path) do |socket|
              socket.write(command)
              answered = socket.wait_readable(@answer_timeout)
              raise Unavailable, "Hyprland did not answer in #{@answer_timeout} s" unless answered

              socket.readpartial(ANSWER_LIMIT)
            end
          rescue EOFError
            raise Unavailable, 'Hyprland closed the connection with no answer'
          rescue SystemCallError => error
            raise Unavailable, "Hyprland's socket: #{error.message}"
          end
        end
      end
    end
  end
end
