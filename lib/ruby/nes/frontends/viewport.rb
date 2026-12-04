# frozen_string_literal: true

require_relative 'filter'
require_relative 'fit'

module Ruby
  module Nes
    module Frontends
      # The part of the frame a window shows, and the window's size (plan 18, decision 4): the frame scaled by an
      # integer, its pixels square or stretched to "the pixel aspect ratio on a 4:3 TV", "exactly 8:7", and, with the
      # overscan cropped, only "lines 8 to 231", as "Emulators and LCD HDTVs tend to use"
      # (https://www.nesdev.org/wiki/Overscan). `pixel_aspect` is a pixel's width over its height (1, or
      # Rational(8, 7)). The settings screen changes it while the window runs (plan 41), never offering a scale the
      # monitor does not fit. `fit` is how the picture fills a larger screen (Frontends::Fit, plan 44) and `filter`
      # what the shader does to it (Frontends::Filter), so the settings screen and the config file change them as they
      # change the rest of the viewport (plan 44, decision 9). Off the hot path: built when the window opens or the
      # player changes it.
      Viewport = Data.define(:scale, :pixel_aspect, :crop_overscan, :fit, :filter)

      class Viewport
        # `fit` and `filter` default to the picture's aspect kept and no filter.
        def initialize(scale:, pixel_aspect:, crop_overscan:, fit: Fit::ASPECT, filter: Filter::NONE) = super

        # A rectangle of the frame, or of the screen the picture is drawn on, in pixels from its top left corner.
        Rectangle = Data.define(:x, :y, :width, :height)

        OVERSCAN_LINES = 8
        WHOLE_FRAME = Rectangle.new(x: 0, y: 0, width: Ppu::Picture::WIDTH, height: Ppu::Picture::HEIGHT)
        CROPPED_FRAME = Rectangle.new(
          x: 0, y: OVERSCAN_LINES, width: Ppu::Picture::WIDTH, height: Ppu::Picture::HEIGHT - (2 * OVERSCAN_LINES)
        )
        # The pixel aspects by the names the command line and the config file give them: square, or "exactly 8:7".
        PIXEL_ASPECTS = { 'square' => 1, '8:7' => Rational(8, 7) }.freeze
        MINIMUM_SCALE = 1

        # The part of the frame shown.
        def source = crop_overscan ? CROPPED_FRAME : WHOLE_FRAME

        # The window's width, in screen pixels.
        def width = (source.width * scale * pixel_aspect).round

        # The window's height, in screen pixels.
        def height = source.height * scale

        # The largest scale whose window, of this pixel aspect and crop, is no wider than `width` and no taller than
        # `height` (a monitor's size, in screen pixels); MINIMUM_SCALE when not even that one fits.
        def largest_scale(width:, height:)
          scale = [height / source.height, MINIMUM_SCALE].max
          scale -= 1 while scale > MINIMUM_SCALE && with(scale:).width > width
          scale
        end

        # Where the picture is drawn on a screen of `width` × `height` (a window's or a monitor's, in screen pixels): at
        # the size its fit gives (plan 44), centred, the space left split evenly either side, the odd pixel to the right
        # or below; overflowing evenly when larger than the screen. A screen of this viewport's own size is filled.
        def placed_in(width:, height:)
          placed_width, placed_height = fit.size_in(self, width:, height:)
          Rectangle.new(
            x: (width - placed_width) / 2,
            y: (height - placed_height) / 2,
            width: placed_width,
            height: placed_height
          )
        end

        # The screen pixels per NES line the picture is drawn at on a screen of `width` × `height`, a Rational.
        def scale_in(width:, height:) = Rational(placed_in(width:, height:).height, source.height)

        # The filter drawn on a screen of `width` × `height`: the viewport's own when it fits the scale there, else
        # Filter::NONE, the viewport's own kept for when the scale grows (plan 44, decision 6).
        def filter_shown_in(width:, height:)
          filter.drawable_at?(scale_in(width:, height:)) ? filter : Filter::NONE
        end

        # The viewport at its scale, or at `largest_scale` (what fits the monitor) when its own is larger.
        def fitted(largest_scale) = with(scale: [scale, largest_scale].min)
      end

      # The window's viewport when neither the config file nor the command line sets one.
      Viewport::DEFAULT = Viewport.new(
        scale: 3, pixel_aspect: Viewport::PIXEL_ASPECTS.fetch('square'), crop_overscan: false
      )
    end
  end
end
