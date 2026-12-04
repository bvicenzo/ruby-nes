# frozen_string_literal: true

# raylib's borderless windowed mode as a window's specs see it (plan 43), so a hidden window is never made to fill the
# monitor: `toggle` stands for `ToggleBorderlessWindowed` and `state?(flag)` for `IsWindowState`. A window raylib cannot
# fill the monitor with (it finds no monitor or video mode, and only logs a warning) is `refusing: true`: its toggle
# changes nothing.
class FakeBorderlessWindow
  def initialize(refusing: false)
    @refusing = refusing
    @borderless = false
  end

  def toggle
    @borderless = !@borderless unless @refusing
  end

  # Whether the window is in the raylib state `flag` names; only the borderless windowed mode is ever set here.
  def state?(flag) = flag == ::Raylib::FLAG_BORDERLESS_WINDOWED_MODE && @borderless
end
