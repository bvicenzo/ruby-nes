# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      module Settings
        # The controls the controls screen edits (plan 40): each device's actions to the names of their inputs, from a
        # Frontends::KeyConfig, `:keys` its `keys:` and `:gamepad` its `gamepad:`. An input assigned to an action
        # replaces its inputs (decision 2) and leaves the action that held it, as the config file's rule does
        # (KeyConfig::Section); restoring an action's defaults takes them back from the actions holding them, except
        # from the FIXED ones, which the screen never changes (decision 7). Off the hot path: once per change.
        class Bindings
          DEFAULTS = { keys: KeyConfig::DEFAULTS, gamepad: KeyConfig::GAMEPAD_DEFAULTS }.freeze
          # The way out of the menus, which keeps its inputs.
          FIXED = [:menu].freeze

          # Starts from `key_config`, which stays as it is.
          def initialize(key_config)
            @key_config = key_config
            @inputs = { keys: key_config.keys, gamepad: key_config.gamepad_buttons }.transform_values do |actions|
              actions.transform_values(&:dup)
            end
          end

          # The actions of `device` to the names of their inputs.
          def inputs(device) = @inputs.fetch(device)

          # Binds the input named `name` of `device` to `action` alone; the action it was taken from, or nil.
          def assign(device, action, name)
            actions = inputs(device)
            taken_from = actions.find { |other_action, names| other_action != action && names.include?(name) }&.first
            actions.fetch(taken_from).delete(name) if taken_from
            actions[action] = [name]
            taken_from
          end

          # Binds `action` of `device` to its default inputs, taking them from the actions holding them, but leaving the
          # FIXED actions theirs.
          def restore(device, action)
            actions = inputs(device)
            defaults = DEFAULTS.fetch(device).fetch(action) - actions.values_at(*FIXED).flatten
            actions.each_value { |names| names.replace(names.difference(defaults)) }
            actions[action] = defaults
          end

          # Binds every action of `device` to its default inputs.
          def restore_all(device)
            @inputs[device] = DEFAULTS.fetch(device).transform_values(&:dup)
          end

          # The config file's to write: these bindings, with the gamepad mappings and the ROMs folder it started from.
          def key_config
            KeyConfig.new(
              keys: inputs(:keys).transform_values(&:dup),
              gamepad_buttons: inputs(:gamepad).transform_values(&:dup),
              gamepad_mappings: @key_config.gamepad_mappings,
              roms_directory: @key_config.roms_directory
            )
          end
        end
      end
    end
  end
end
