# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      class Config
        # The config file's `video:` section (plan 41, decision 8): `scale`, a whole number from 1 up; `aspect`, the
        # name of a pixel aspect (Viewport::PIXEL_ASPECTS: square, or "exactly 8:7",
        # https://www.nesdev.org/wiki/Overscan), which must be quoted, as YAML reads an unquoted 8:7 as a number (the
        # file the program writes quotes it); `crop_overscan`, true or false. Each defaults to Viewport::DEFAULT's.
        # `keep_awake`, true or false, keeps the screen awake while a game plays (plan 42, decision 4), true by default;
        # `fullscreen`, true or false, opens the window fullscreen (plan 43), false by default. `fit`, how the picture
        # fills a fullscreen window (Fit::NAMES), and `filter`, what the shader does to it (Filter::NAMES), default to
        # Viewport::DEFAULT's (plan 44, decision 9). Off the hot path.
        module Video
          SCALE = 'scale'
          ASPECT = 'aspect'
          CROP_OVERSCAN = 'crop_overscan'
          KEEP_AWAKE = 'keep_awake'
          FULLSCREEN = 'fullscreen'
          FIT = 'fit'
          FILTER = 'filter'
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
              CROP_OVERSCAN => Field.boolean(default: Viewport::DEFAULT.crop_overscan),
              KEEP_AWAKE => Field.boolean(default: true),
              FULLSCREEN => Field.boolean(default: false),
              FIT => Field.new(
                default: Fit::NAMES.key(Viewport::DEFAULT.fit),
                takes: 'aspect, integer or stretch',
                accepts: ->(value) { Fit::NAMES.has_key?(value) }
              ),
              FILTER => Field.new(
                default: Filter::NAMES.key(Viewport::DEFAULT.filter),
                takes: 'none, scanlines or crt',
                accepts: ->(value) { Filter::NAMES.has_key?(value) }
              )
            }
          )

          # The window's video settings from what the file's YAML gave for the section (nil when it has none), as
          # Config.new takes them: its Frontends::Viewport, whether it keeps the screen awake and whether it opens
          # fullscreen. Raises InvalidConfig when the section is not one.
          def self.settings(value)
            values = FIELDS.read(value)
            viewport = Viewport.new(
              scale: values.fetch(SCALE),
              pixel_aspect: Viewport::PIXEL_ASPECTS.fetch(values.fetch(ASPECT)),
              crop_overscan: values.fetch(CROP_OVERSCAN),
              fit: Fit::NAMES.fetch(values.fetch(FIT)),
              filter: Filter::NAMES.fetch(values.fetch(FILTER))
            )
            { viewport:, keep_awake: values.fetch(KEEP_AWAKE), fullscreen: values.fetch(FULLSCREEN) }
          end

          # The section to write for `config` (Frontends::Config): the settings that differ from the default, the pixel
          # aspect, the fit and the filter by their names.
          def self.changes(config)
            viewport = config.viewport
            FIELDS.changes(
              SCALE => viewport.scale,
              ASPECT => Viewport::PIXEL_ASPECTS.key(viewport.pixel_aspect),
              CROP_OVERSCAN => viewport.crop_overscan,
              KEEP_AWAKE => config.keep_awake,
              FULLSCREEN => config.fullscreen,
              FIT => Fit::NAMES.key(viewport.fit),
              FILTER => Filter::NAMES.key(viewport.filter)
            )
          end
        end
      end
    end
  end
end
