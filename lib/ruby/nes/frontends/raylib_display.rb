# frozen_string_literal: true

require_relative 'viewport'

module Ruby
  module Nes
    module Frontends
      # The raylib window's place on its monitor (plans 41 and 43), for Frontends::Raylib: its size, the
      # Frontends::Viewport's, centred on the monitor as it changes, or the whole monitor in fullscreen, borderless
      # (`ToggleBorderlessWindowed`, decision 1), the cursor hidden; and where the picture is drawn in it
      # (Viewport#placed_in: the whole window, or centred in the monitor at the largest scale that fits, decision 2),
      # with the overlay's text at the picture's top left and the notice's at its bottom left (decision 3). A viewport
      # set in fullscreen only places the picture again; the window takes its size as it leaves fullscreen, raylib
      # otherwise putting it back at the size and place it had (decision 9). Off the hot path: changed from the settings
      # screen or a hotkey.
      class RaylibDisplay
        # The overlay's and the notice's text, in screen pixels from the picture's corners.
        TEXT_MARGIN = 8
        FONT_SIZE = 20

        # The Frontends::Viewport the window shows.
        attr_reader :viewport

        # The part of the frame drawn and where it is drawn (raylib Rectangles).
        attr_reader :source, :destination

        # The overlay's and the notice's text: their left, the overlay's top and the notice's top.
        attr_reader :text_left, :overlay_top, :notice_top

        # A window of `viewport`'s size, as raylib opened it.
        def initialize(viewport)
          @viewport = viewport
          @fullscreen = false
          @resize_pending = false
          place_picture
        end

        def fullscreen? = @fullscreen

        # Resizes the window to `viewport`, centred on its monitor (a window resized keeps its top left corner, so it
        # would grow off the screen), or, in fullscreen, keeps it for when the window leaves fullscreen; the picture is
        # placed again either way.
        def viewport=(viewport)
          @viewport = viewport
          if @fullscreen
            @resize_pending = true
          else
            resize_window
          end
          place_picture
        end

        # Fills the monitor, the cursor hidden, or returns to a window, the cursor shown, resized to a viewport set
        # meanwhile; the picture is placed again. Nothing happens when the window already is as asked, nor when raylib
        # left it as it was: its toggle only logs a warning when it finds no monitor or video mode.
        def fullscreen=(fullscreen)
          return if fullscreen == @fullscreen

          ::Raylib.ToggleBorderlessWindowed
          return unless ::Raylib.IsWindowState(::Raylib::FLAG_BORDERLESS_WINDOWED_MODE) == fullscreen

          @fullscreen = fullscreen
          fullscreen ? ::Raylib.HideCursor : leave_fullscreen
          place_picture
        end

        private

        def place_picture
          source = @viewport.source
          placed = @viewport.placed_in(width: screen_width, height: screen_height)
          @source = ::Raylib::Rectangle.create(source.x, source.y, source.width, source.height)
          @destination = ::Raylib::Rectangle.create(placed.x, placed.y, placed.width, placed.height)
          place_text(placed)
        end

        # The overlay at the top left of the `placed` picture (a Viewport::Rectangle), the notice at its bottom left.
        def place_text(placed)
          @text_left = placed.x + TEXT_MARGIN
          @overlay_top = placed.y + TEXT_MARGIN
          @notice_top = placed.y + placed.height - TEXT_MARGIN - FONT_SIZE
        end

        # The screen is the monitor's as soon as the window fills it (plan 43, Probe findings), else the viewport's.
        def screen_width = @fullscreen ? ::Raylib.GetScreenWidth : @viewport.width

        def screen_height = @fullscreen ? ::Raylib.GetScreenHeight : @viewport.height

        def leave_fullscreen
          ::Raylib.ShowCursor
          resize_window if @resize_pending
          @resize_pending = false
        end

        def resize_window
          ::Raylib.SetWindowSize(@viewport.width, @viewport.height)
          centre_window
        end

        # The window centred on its monitor, its top or left edge on the monitor's when it is taller or wider.
        def centre_window
          monitor = ::Raylib.GetCurrentMonitor
          origin = ::Raylib.GetMonitorPosition(monitor)
          left = origin.x.to_i + [(::Raylib.GetMonitorWidth(monitor) - @viewport.width) / 2, 0].max
          top = origin.y.to_i + [(::Raylib.GetMonitorHeight(monitor) - @viewport.height) / 2, 0].max
          ::Raylib.SetWindowPosition(left, top)
        end
      end
    end
  end
end
