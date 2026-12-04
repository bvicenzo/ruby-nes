# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      class Config
        # One setting of a Config::Fields section (plan 41): its `default` value, the words that say what it `takes`,
        # for the errors, and what it `accepts`, a predicate on a value from the file's YAML.
        Field = Data.define(:default, :takes, :accepts)

        class Field
          BOOLEANS = [true, false].freeze

          # A setting that takes true or false only, `default` when the file leaves it out (plan 43).
          def self.boolean(default:)
            new(default:, takes: 'true or false', accepts: ->(value) { BOOLEANS.include?(value) })
          end
        end

        # A section of the config file that maps named settings to values (plan 41, decision 8): `audio:` and `video:`.
        # The settings a section does not name keep their defaults; anything else is an error that names what is wrong.
        # Off the hot path: read once, written as a settings screen closes or the window does.
        class Fields
          # `name` is the section's in the file and `fields` maps each setting's name, as the file writes it, to its
          # Field.
          def initialize(name:, fields:)
            @name = name
            @fields = fields
          end

          # Each setting's name to its value, from what the file's YAML gave for the section (nil when it has none): the
          # file's when given, else the default. Raises InvalidConfig when it is not a mapping of these settings to
          # values they accept.
          def read(value)
            given = given_values(value.nil? ? {} : value)
            @fields.to_h { |name, field| [name, given.fetch(name, field.default)] }
          end

          # The inverse of #read, for writing the file back: from each setting's name to its value, those that differ
          # from their defaults, in the fields' order. #read reads them back as the same values.
          def changes(values)
            ordered = @fields.keys.to_h { [it, values.fetch(it)] }
            ordered.reject { |name, value| value == default(name) }
          end

          private

          def given_values(value)
            raise InvalidConfig, "#{@name}: maps #{@fields.keys.join(', ')} to their values" unless value.is_a?(Hash)

            unknown_names = value.keys - @fields.keys
            raise InvalidConfig, unknown_settings(unknown_names) if unknown_names.any?

            value.each { |name, given| check(name, given) }
          end

          def unknown_settings(names)
            "#{@name}: not settings: #{names.join(', ')} (it takes #{@fields.keys.join(', ')})"
          end

          def default(name) = @fields.fetch(name).default

          def check(name, value)
            field = @fields.fetch(name)
            return if field.accepts.call(value)

            raise InvalidConfig, "#{@name}: #{name} takes #{field.takes}, not #{value.inspect}"
          end
        end
      end
    end
  end
end
