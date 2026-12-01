# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      module Settings
        # The inputs' names as the controls screen shows them (plan 40, decision 7), in Screens::PixelFont's upper case:
        # a key by the graphics library's name, its words apart; a gamepad button by its place on a SNES pad, as the
        # README names them, raylib's names (`right_face_right`) being too long for the screen. Off the hot path: once
        # per menu frame.
        module InputNames
          # raylib's gamepad buttons by their place on a SNES pad (plan 36, decision 1), the buttons it lacks as an
          # Xbox-style pad's: the second triggers, the guide button and the sticks pressed in.
          GAMEPAD_BUTTONS = {
            'left_face_up' => 'UP',
            'left_face_right' => 'RIGHT',
            'left_face_down' => 'DOWN',
            'left_face_left' => 'LEFT',
            'right_face_up' => 'X',
            'right_face_right' => 'A',
            'right_face_down' => 'B',
            'right_face_left' => 'Y',
            'left_trigger_1' => 'L',
            'left_trigger_2' => 'L2',
            'right_trigger_1' => 'R',
            'right_trigger_2' => 'R2',
            'middle_left' => 'SELECT',
            'middle' => 'GUIDE',
            'middle_right' => 'START',
            'left_thumb' => 'L3',
            'right_thumb' => 'R3'
          }.freeze
          SEPARATOR = ', '
          WORD_SEPARATOR = '_'

          # The `names` of the inputs of `device` (`:keys`, `:gamepad`) as one text of at most `width` characters;
          # raises KeyError for a gamepad button without a name on the screen.
          def self.text(device, names, width:) = labels(device, names).join(SEPARATOR)[0, width]

          # The `names` of the inputs of `device` as the screen shows each; raises KeyError as `text` does.
          def self.labels(device, names)
            device == :gamepad ? names.map { GAMEPAD_BUTTONS.fetch(it) } : names.map { key_label(it) }
          end

          def self.key_label(name) = name.upcase.tr(WORD_SEPARATOR, ' ')
          private_class_method :key_label
        end
      end
    end
  end
end
