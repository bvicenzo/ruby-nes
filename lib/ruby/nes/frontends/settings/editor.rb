# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      module Settings
        # The controls screen's state (plan 40): told each frame the buttons pressed on controller 1 and the inputs
        # pressed, it does what the player asks in its menu (Settings::Menu) on its bindings (Settings::Bindings), and
        # says what happened for CommandLine::Controls to follow: a capture begun, a change made, the way back. While a
        # capture is going on (Settings::Capture) the menu's buttons do nothing, and the first input of the page's
        # device, keys pressed or gamepad buttons tapped (decision 5), becomes the action's, taken from the action that
        # held it, which the screen says until the player presses a button. The menu action's inputs and L + R cancel a
        # capture (`cancel`), which the screen names. Its picture is Settings::Screen's. Off the hot path: once per menu
        # frame.
        class Editor
          # What `tick` says besides Screens::Choices::BACK: a capture begun, a change made.
          CAPTURING = :capturing
          CHANGED = :changed
          LABELS = {
            a: 'A',
            b: 'B',
            select: 'SELECT',
            start: 'START',
            up: 'UP',
            down: 'DOWN',
            left: 'LEFT',
            right: 'RIGHT',
            pause: 'PAUSE',
            reset: 'RESET',
            menu: 'MENU',
            quit: 'QUIT',
            frame_rate: 'FRAME RATE',
            save_state: 'SAVE STATE',
            load_state: 'LOAD STATE',
            previous_slot: 'PREVIOUS SLOT',
            next_slot: 'NEXT SLOT',
            volume_down: 'VOLUME DOWN',
            volume_up: 'VOLUME UP',
            mute: 'MUTE',
            fullscreen: 'FULLSCREEN',
            defaults: 'DEFAULTS'
          }.freeze
          # The inputs a page shows before the bindings', fixed in the window: L + R open the menus (plan 38, decision
          # 3).
          FIXED_INPUTS = { keys: {}, gamepad: { menu: 'L+R' } }.freeze
          INPUT_KINDS = { keys: 'KEY', gamepad: 'BUTTON' }.freeze
          TITLE = 'CONTROLS'
          # The pages' tabs, of the same width on either page, so they stay in place as the page turns.
          TABS = { keys: '[KEYBOARD]  GAMEPAD ', gamepad: ' KEYBOARD  [GAMEPAD]' }.freeze
          HINTS = ['A CHANGE  SELECT DEFAULT', 'LEFT RIGHT PAGE  B BACK'].freeze
          CANCEL_LABEL = 'CANCEL: '
          # The action whose inputs cancel a capture (CommandLine::Controls).
          WAY_OUT = :menu

          # Starts from `config` (Frontends::Config), which stays as it is.
          def initialize(config)
            @bindings = Bindings.new(config)
            @menu = Menu.new
            @screen = Screen.new
            @capture = nil
            @messages = []
          end

          def capturing? = !@capture.nil?

          # The config of the bindings now, for the window and the file (Settings::Bindings#config).
          def config = @bindings.config

          # Screens::Choices::BACK, CAPTURING, CHANGED or nil, from the mask of the buttons pressed on controller 1 in
          # this frame and the names of the keys pressed and of the first gamepad's buttons tapped in it.
          def tick(presses, keys_pressed:, buttons_tapped:)
            return capture(@menu.device == :keys ? keys_pressed : buttons_tapped) if @capture

            @messages = [] unless presses.zero?
            perform(@menu.tick(presses))
          end

          # Ends the capture going on, binding nothing.
          def cancel
            @capture = nil
          end

          # The screen (docs/architecture.md, Frame buffer contract).
          def picture
            device = @menu.device
            choices = @menu.choices
            visible = choices.visible
            rows = Menu::ENTRIES[visible].map { row(device, it) }
            messages, hints = @capture ? capture_texts(device) : [@messages, HINTS]
            focus = choices.focus - visible.first
            @screen.draw(title: TITLE, tabs: TABS.fetch(device), rows:, focus:, messages:, hints:)
          end

          private

          # The capture's input bound, or nothing; either way the capture is over.
          def capture(names)
            name = @capture.tick(names)
            return unless name

            cancel
            return if name == Capture::TIMED_OUT

            assign(name)
            CHANGED
          end

          def assign(name)
            device = @menu.device
            taken_from = @bindings.assign(device, @menu.action, name)
            @messages = taken_from ? [*InputNames.labels(device, [name]), "TAKEN FROM #{LABELS.fetch(taken_from)}"] : []
          end

          def perform(command)
            case command
            when :capture then begin_capture
            when :restore then change { @bindings.restore(@menu.device, @menu.action) }
            when :restore_all then change { @bindings.restore_all(@menu.device) }
            else command
            end
          end

          def begin_capture
            @capture = Capture.new
            CAPTURING
          end

          def change
            yield
            CHANGED
          end

          def row(device, entry)
            names = entry == :defaults ? [] : @bindings.inputs(device).fetch(entry)
            text = [FIXED_INPUTS.fetch(device)[entry], InputNames.text(device, names, width: Screen::VALUE_WIDTH)]
            value = text.compact.reject(&:empty?).join(InputNames::SEPARATOR)[0, Screen::VALUE_WIDTH]
            Screen::Row.new(label: LABELS.fetch(entry), value:, available: !Menu::FIXED.include?(entry))
          end

          def capture_texts(device)
            prompt = ["PRESS A #{INPUT_KINDS.fetch(device)} FOR", LABELS.fetch(@menu.action)]
            [prompt, ["#{CANCEL_LABEL}#{way_out.join(InputNames::SEPARATOR)}", "#{@capture.seconds_left} SECONDS LEFT"]]
          end

          # What cancels a capture: the way out's inputs on either device, L + R among the gamepad's.
          def way_out
            inputs = Menu::DEVICES.flat_map do |device|
              [FIXED_INPUTS.fetch(device)[WAY_OUT], *InputNames.labels(device, @bindings.inputs(device).fetch(WAY_OUT))]
            end
            inputs.compact
          end
        end
      end
    end
  end
end
