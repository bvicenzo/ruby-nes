# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      class Config
        # The config file's `audio:` section (plan 41, decisions 2 and 10): `volume`, a percent from 0 to 100 in steps
        # of 10 (Frontends::Volume's levels), 100 by default. The file keeps the level only, so the window never opens
        # muted. Off the hot path.
        module Audio
          VOLUME = 'volume'
          # The percents of Frontends::Volume's levels: 0, 10, … 100.
          PERCENTS = (0..Volume::MAXIMUM_LEVEL).map { it * Volume::PERCENT_PER_LEVEL }.freeze
          FIELDS = Fields.new(
            name: 'audio',
            fields: {
              VOLUME => Field.new(
                default: Volume::FULL.percent,
                takes: 'a percent from 0 to 100 in steps of 10',
                accepts: ->(value) { value.is_a?(Integer) && PERCENTS.include?(value) }
              )
            }
          )

          # The Frontends::Volume of what the file's YAML gave for the section (nil when it has none), not muted; raises
          # InvalidConfig when it is not one.
          def self.volume(value)
            Volume.new(level: FIELDS.read(value).fetch(VOLUME) / Volume::PERCENT_PER_LEVEL)
          end

          # The section to write for `volume`: its level's percent unless it is the default.
          def self.changes(volume) = FIELDS.changes(VOLUME => volume.percent)
        end
      end
    end
  end
end
