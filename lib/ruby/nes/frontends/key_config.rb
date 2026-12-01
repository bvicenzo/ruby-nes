# frozen_string_literal: true

require 'yaml'
require_relative 'hotkeys'
require_relative 'key_config/section'

module Ruby
  module Nes
    module Frontends
      # The window's controls as the config file sets them (plan 18, decision 7; plan 36), in YAML:
      #
      #   keys:
      #     a: x
      #     b: [z, left_control]
      #     pause: space
      #   gamepad:
      #     a: right_face_right
      #   gamepad_mappings: "03000000790000001100000010010000,USB Gamepad,a:b2,b:b1,...,platform:Linux,"
      #   roms_directory: ~/games/nes
      #
      # `keys:` binds each action, a controller button (Input::Controller::BUTTONS) or a hotkey (Hotkeys::ACTIONS), to
      # keyboard keys; `gamepad:` binds the same actions to gamepad buttons, the hotkeys with none by default (plan 40,
      # decision 3). Both follow KeyConfig::Section's rules, from DEFAULTS and GAMEPAD_DEFAULTS. Names are the graphics
      # library's: Frontends::KeyBindings turns them into codes. `gamepad_mappings:` is text in the SDL
      # GameControllerDB format, one pad per line, for pads the library does not know (plan 36, decision 4).
      # `roms_directory:` is the folder the ROM browser lists when the command line names none, kept as written (plan
      # 37, decision 1). `text` is the file as the controls screen writes it back (plan 40, decision 1). Off the hot
      # path: read once, written as the controls screen closes.
      class KeyConfig
        # The file cannot be used: the message says why.
        class InvalidConfig < Error; end

        KEYS = 'keys'
        GAMEPAD = 'gamepad'
        GAMEPAD_MAPPINGS = 'gamepad_mappings'
        ROMS_DIRECTORY = 'roms_directory'
        SECTIONS = [KEYS, GAMEPAD, GAMEPAD_MAPPINGS, ROMS_DIRECTORY].freeze
        DEFAULTS = {
          a: ['x'],
          b: ['z'],
          select: ['right_shift'],
          start: ['enter'],
          up: ['up'],
          down: ['down'],
          left: ['left'],
          right: ['right'],
          pause: ['p'],
          reset: ['r'],
          # Escape opens the menus, where quitting is; a quit key is the file's to give (plan 38, decision 2).
          menu: ['escape'],
          quit: [],
          frame_rate: ['f'],
          # The save states' keys, as several emulators lay them out (plan 35, decision 3).
          save_state: ['f5'],
          load_state: ['f7'],
          previous_slot: ['f6'],
          next_slot: ['f8']
        }.freeze
        # raylib's names for a standard pad's buttons, by position (plan 36, decision 1): on a SNES pad A (right) is
        # A and B (bottom) is B, X (top) repeats A and Y (left) repeats B; the D-pad is the left face.
        GAMEPAD_DEFAULTS = {
          a: %w[right_face_right right_face_up],
          b: %w[right_face_down right_face_left],
          select: ['middle_left'],
          start: ['middle_right'],
          up: ['left_face_up'],
          down: ['left_face_down'],
          left: ['left_face_left'],
          right: ['left_face_right'],
          # Hotkeys on the pad are the player's to give (plan 40, decision 3).
          pause: [],
          reset: [],
          menu: [],
          quit: [],
          frame_rate: [],
          save_state: [],
          load_state: [],
          previous_slot: [],
          next_slot: []
        }.freeze
        # The first lines of the file the program writes; CommandLine::ConfigFile backs up a file without them.
        HEADER = <<~TEXT
          # Written by ruby-nes's controls screen: only what differs from the defaults. Comments are not kept: the last
          # file written by hand is kept beside this one, its name followed by .bak.
        TEXT
        DOCUMENT_START = "---\n"
        KEY_SECTION = Section.new(name: KEYS, kind: 'key', defaults: DEFAULTS)
        GAMEPAD_SECTION = Section.new(name: GAMEPAD, kind: 'gamepad button', defaults: GAMEPAD_DEFAULTS)

        # Each action to the names of its keys, and each controller button to the names of its gamepad buttons.
        attr_reader :keys, :gamepad_buttons
        # The extra gamepad mappings' text, or nil.
        attr_reader :gamepad_mappings
        # The ROM browser's folder as the file writes it, or nil.
        attr_reader :roms_directory

        # The config in a YAML text; raises InvalidConfig when it is not one.
        def self.parse(text)
          document = sections(load_yaml(text) || {})
          new(
            keys: KEY_SECTION.bindings(document[KEYS]),
            gamepad_buttons: GAMEPAD_SECTION.bindings(document[GAMEPAD]),
            gamepad_mappings: text(document, GAMEPAD_MAPPINGS, 'the text of SDL GameControllerDB lines'),
            roms_directory: text(document, ROMS_DIRECTORY, 'the path of a folder')
          )
        end

        def self.load_yaml(text)
          YAML.safe_load(text)
        rescue Psych::Exception => error
          raise InvalidConfig, "the config cannot be loaded as YAML: #{error.message}"
        end

        def self.sections(document)
          raise InvalidConfig, "the config is a mapping of sections: #{SECTIONS.join(', ')}" unless document.is_a?(Hash)

          other_sections = document.keys - SECTIONS
          raise InvalidConfig, "unknown sections: #{other_sections.join(', ')}" if other_sections.any?

          document
        end

        # A section that holds text, or nil when the file leaves it out; `takes` says what the text is.
        def self.text(document, section, takes)
          value = document[section]
          return value if value.nil? || value.is_a?(String)

          raise InvalidConfig, "#{section}: takes #{takes}, not #{value.inspect}"
        end

        private_class_method :load_yaml, :sections, :text

        def initialize(keys:, gamepad_buttons:, gamepad_mappings:, roms_directory:)
          @keys = keys.freeze
          @gamepad_buttons = gamepad_buttons.freeze
          @gamepad_mappings = gamepad_mappings
          @roms_directory = roms_directory
        end

        # The actions left without the key their defaults give them. Actions without a gamepad button are not named:
        # a person without a pad would always see them (plan 36, decision 4); nor is quit, which has no default key
        # (plan 38, decision 2).
        def unbound_actions = @keys.select { |action, names| names.empty? && DEFAULTS.fetch(action).any? }.keys

        # The config file's YAML text (plan 40, decision 1): HEADER, then the actions of `keys:` and `gamepad:` that
        # differ from their defaults, a single input as its name, and the text sections as read. A section with nothing
        # to write is left out. KeyConfig.parse reads it back as the same config.
        def text
          document = {
            KEYS => file_section(KEY_SECTION.changes(@keys)),
            GAMEPAD => file_section(GAMEPAD_SECTION.changes(@gamepad_buttons)),
            GAMEPAD_MAPPINGS => @gamepad_mappings,
            ROMS_DIRECTORY => @roms_directory
          }.reject { |_section, value| value.nil? || value.empty? }
          return HEADER if document.empty?

          HEADER + YAML.dump(document).delete_prefix(DOCUMENT_START)
        end

        private

        def file_section(changes) = changes.transform_values { it.one? ? it.first : it }
      end
    end
  end
end
