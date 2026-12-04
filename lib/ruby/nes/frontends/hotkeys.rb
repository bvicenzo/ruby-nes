# frozen_string_literal: true

require_relative 'volume'

module Ruby
  module Nes
    module Frontends
      # The keys that drive the emulator rather than the controller (plan 18, decision 6), and the first gamepad's
      # buttons bound to them (plan 40, decision 3). Built from bindings, a graphics library's key or gamepad button
      # code to an action of ACTIONS; several inputs may share an action, and the controls screen binds them anew while
      # the window runs (`rebind`, plan 40). Told once per frame which bound keys were pressed during it and which
      # gamepad buttons were tapped (Frontends::ButtonTaps, decision 5): pause and the frame rate overlay toggle on each
      # frame one of their inputs is pressed, reset, the menu (plan 38, decision 2), a save state action (plan 35,
      # decision 3), a volume action (plan 41) and fullscreen (plan 43) are asked for during that frame only, quit stays
      # asked. Frontends::Driver reads `paused?`, `reset_requested?`, `menu_requested?` and `state_action` through the
      # frontend (plan 18, decision 5); the window does the volume action and fullscreen itself. Off the hot path: once
      # per frame.
      class Hotkeys
        # Saves::StateSlots::ACTIONS, in the order that picks one when several keys are pressed together.
        STATE_ACTIONS = %i[save_state load_state previous_slot next_slot].freeze
        # Frontends::Volume::ACTIONS, in the order that picks one when several keys are pressed together: the quieter
        # first (plan 41, decision 3).
        VOLUME_ACTIONS = Volume::ACTIONS.keys.freeze
        ACTIONS = [:pause, :reset, :quit, :menu, :frame_rate, *STATE_ACTIONS, *VOLUME_ACTIONS, :fullscreen].freeze

        # `bindings` map key codes to actions, `gamepad_buttons` the first gamepad's button codes; raises ArgumentError
        # when one names something that is not an action.
        def initialize(bindings, gamepad_buttons: {})
          rebind(bindings, gamepad_buttons:)
          @frame_rate_shown = true
          restart
        end

        # Binds the actions to other inputs, as `new` does, keeping the pause, the overlay and what was asked.
        def rebind(bindings, gamepad_buttons:)
          unknown_names = (bindings.values + gamepad_buttons.values).uniq - ACTIONS
          raise ArgumentError, "not hotkey actions: #{unknown_names.join(', ')}" if unknown_names.any?

          @bindings = bindings
          @gamepad_buttons = gamepad_buttons
        end

        # Starts over, as for another screen of the ROM browser (plan 37, decision 7): not quitting, not paused, nothing
        # asked. The overlay stays as the player left it.
        def restart
          @quit = false
          @paused = false
          @reset_requested = false
          @menu_requested = false
          @state_action = nil
          @volume_action = nil
          @fullscreen_requested = false
        end

        def quit? = @quit

        def paused? = @paused

        def reset_requested? = @reset_requested

        # Whether a menu key was pressed during the last poll: the pause menu in a game, the list's menu in the ROM
        # browser, closing a menu that is open (plan 38, decision 2).
        def menu_requested? = @menu_requested

        # Whether a fullscreen key was pressed during the last poll (plan 43): the window toggles it itself.
        def fullscreen_requested? = @fullscreen_requested

        def frame_rate_shown? = @frame_rate_shown

        # The save state action asked for during the last poll, or nil.
        attr_reader :state_action

        # The volume action asked for during the last poll, or nil (plan 41); the window does it itself.
        attr_reader :volume_action

        # The actions of the frame just presented: `{ |key_code| pressed? }`, asked about bound keys only, and `taps`,
        # the codes of the gamepad buttons tapped during it.
        def poll(taps: [])
          pressed = @bindings.filter_map { |key_code, action| action if yield(key_code) }
          pressed.concat(@gamepad_buttons.values_at(*taps).compact)
          @quit ||= pressed.include?(:quit)
          @paused = !@paused if pressed.include?(:pause)
          @reset_requested = pressed.include?(:reset)
          @menu_requested = pressed.include?(:menu)
          @frame_rate_shown = !@frame_rate_shown if pressed.include?(:frame_rate)
          @state_action = STATE_ACTIONS.find { pressed.include?(it) }
          @volume_action = VOLUME_ACTIONS.find { pressed.include?(it) }
          @fullscreen_requested = pressed.include?(:fullscreen)
        end
      end
    end
  end
end
