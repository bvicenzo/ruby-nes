# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      # What the picture's fragment shader does to the picture (plan 44): nothing, scanlines between the NES's lines, or
      # a CRT look (scanlines, an aperture mask and a slight glow, decision 10). Not the hardware: a filter imitates a
      # TV's screen, not the console's signal (https://www.nesdev.org/wiki/NTSC_video is out of scope). `shader_mode` is
      # the value of Frontends::RaylibPicture's `filter_mode` uniform; `minimum_scale` the screen pixels per NES line
      # the filter needs to read as one (decision 6): scanlines need a line between lines, a mask three columns. Off the
      # hot path: chosen when the viewport or the fullscreen changes.
      Filter = Data.define(:shader_mode, :minimum_scale)

      class Filter
        NONE = new(shader_mode: 0, minimum_scale: 0)
        SCANLINES = new(shader_mode: 1, minimum_scale: 2)
        CRT = new(shader_mode: 2, minimum_scale: 3)
        # The filters by the names the config file gives them.
        NAMES = { 'none' => NONE, 'scanlines' => SCANLINES, 'crt' => CRT }.freeze

        # Whether the filter can be drawn at `scale` screen pixels per NES line, which may be fractional.
        def drawable_at?(scale) = scale >= minimum_scale
      end
    end
  end
end
