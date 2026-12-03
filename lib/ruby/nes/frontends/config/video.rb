# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      class Config
        # The config file's `video:` section (plan 41, decision 8): `scale`, a whole number from 1 up; `aspect`, the
        # name of a pixel aspect (Viewport::PIXEL_ASPECTS: square, or "exactly 8:7",
        # https://www.nesdev.org/wiki/Overscan), which must be quoted, as YAML reads an unquoted 8:7 as a number (the
        # file the program writes quotes it); `crop_overscan`, true or false. Each defaults to Viewport::DEFAULT's.
        # `keep_awake`, true or false, keeps the screen awake while a game plays (plan 42, decision 4), true by default.
        # Off the hot path.
        module Video
          SCALE = 'scale'
          ASPECT = 'aspect'
          CROP_OVERSCAN = 'crop_overscan'
          KEEP_AWAKE = 'keep_awake'
          BOOLEANS = [true, false].freeze
          FIELDS = Fields.new(
            name: 'video',
            fields: {
              SCALE => Field.new(
                default: Viewport::DEFAULT.scale,
                takes: "a whole number from #{Viewport::MINIMUM_SCALE} up",
                accepts: ->(value) { value.is_a?(Integer) && value >= Viewport::MINIMUM_SCALE }
              ),
              ASPECT => Field.new(
                default: Viewport::PIXEL_ASPECTS.key(Viewport::DEFAULT.pixel_aspect),
                takes: "square or '8:7' (quoted, or YAML reads 8:7 as a number)",
                accepts: ->(value) { Viewport::PIXEL_ASPECTS.has_key?(value) }
              ),
              CROP_OVERSCAN => Field.new(
                default: Viewport::DEFAULT.crop_overscan,
                takes: 'true or false',
                accepts: ->(value) { BOOLEANS.include?(value) }
              ),
              KEEP_AWAKE => Field.new(
                default: true,
                takes: 'true or false',
                accepts: ->(value) { BOOLEANS.include?(value) }
              )
            }
          )

          # The Frontends::Viewport of what the file's YAML gave for the section (nil when it has none); raises
          # InvalidConfig when it is not one.
          def self.viewport(value)
            values = FIELDS.read(value)
            Viewport.new(
              scale: values.fetch(SCALE),
              pixel_aspect: Viewport::PIXEL_ASPECTS.fetch(values.fetch(ASPECT)),
              crop_overscan: values.fetch(CROP_OVERSCAN)
            )
          end

          # Whether the screen is kept awake while a game plays, from what the file's YAML gave for the section (nil
          # when it has none); raises InvalidConfig when it is not true or false.
          def self.keep_awake(value) = FIELDS.read(value).fetch(KEEP_AWAKE)

          # The section to write for `viewport` and `keep_awake`: the settings that differ from the default, the pixel
          # aspect by its name.
          def self.changes(viewport, keep_awake:)
            FIELDS.changes(
              SCALE => viewport.scale,
              ASPECT => Viewport::PIXEL_ASPECTS.key(viewport.pixel_aspect),
              CROP_OVERSCAN => viewport.crop_overscan,
              KEEP_AWAKE => keep_awake
            )
          end
        end
      end
    end
  end
end
