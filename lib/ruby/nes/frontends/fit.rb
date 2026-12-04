# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      # How the picture fills a screen larger than its Frontends::Viewport (plan 44): each fit gives the picture's size,
      # in whole screen pixels, on a screen of `width` × `height`, and the viewport centres it (Viewport#placed_in). A
      # screen of the viewport's own size (a window) is filled by each. Off the hot path: placed when the viewport or
      # the fullscreen changes.
      module Fit
        # Scaled by the largest factor, fractional, at which the picture fits, its pixel aspect kept ("exactly 8:7" or
        # square, https://www.nesdev.org/wiki/Overscan): to the screen's height on a wide screen, to its width on a tall
        # one. The default (decision 1).
        module Aspect
          def self.size_in(viewport, width:, height:)
            source = viewport.source
            picture_width = source.width * viewport.pixel_aspect
            factor = [Rational(height, source.height), Rational(width, picture_width)].min
            [(picture_width * factor).round, (source.height * factor).round]
          end
        end

        # At the largest whole scale that fits, every NES pixel the same size (plan 43, decision 2); at
        # Viewport::MINIMUM_SCALE, larger than the screen, when not even that one fits.
        module WholeScale
          def self.size_in(viewport, width:, height:)
            placed = viewport.with(scale: viewport.largest_scale(width:, height:))
            [placed.width, placed.height]
          end
        end

        # The whole screen, the pixel aspect given up.
        module Stretch
          def self.size_in(_viewport, width:, height:) = [width, height]
        end

        # The fits by the names the settings screen shows. The modules are named apart, as `Fit::Integer` would hide
        # Ruby's ::Integer from everything inside Fit.
        ASPECT = Aspect
        INTEGER = WholeScale
        STRETCH = Stretch
        # The fits by the names the config file gives them.
        NAMES = { 'aspect' => ASPECT, 'integer' => INTEGER, 'stretch' => STRETCH }.freeze
      end
    end
  end
end
