# 43 — Fullscreen

**Status:** todo

**Depends on:** 41 (the settings screen, the viewport changed while running, the config's `video:`)

## Goal

Play in fullscreen, toggled from a hotkey and from the settings screen and kept in the config file, for every desktop,
not only for those whose compositor can be told to do it (Omarchy's `fullscreen` rule never applies today: the window
has no fullscreen mode).

## Context

- **The window today.** `Frontends::Viewport` gives the window's size from the scale, the pixel aspect and the crop;
  `Raylib#viewport=` resizes the window, centres it and draws the picture into the whole window (`place_picture`:
  source and destination rectangles), the notice at its bottom left. In fullscreen the window is the monitor's size and
  the picture no longer fills it.
- **raylib** has `ToggleFullscreen` (exclusive, changes the video mode), `ToggleBorderlessWindowed` (a borderless window
  the monitor's size) and `IsWindowFullscreen`; both are in the gem's bindings. How each behaves on Hyprland under
  XWayland is to be found with a probe (plan 41's probe showed `SetWindowSize` honoured).
- **The settings screen** (`Settings::Panel`) has four rows; a FULLSCREEN row joins them. The hotkeys (`Hotkeys`,
  `Config::DEFAULTS`) take a new action, shown on the controls screen, which scrolls.

## Scope

In: a `fullscreen` hotkey (keyboard and pad, as every hotkey); a FULLSCREEN row on the settings screen; `video:
fullscreen:` in the config file; the picture placed in a fullscreen window as decision 2 says, the menus' frames
alike; the notice and the overlay placed relative to the picture or the screen (decision 3); README and architecture.

Out: choosing the monitor (the window's current one), a video mode or refresh rate of its own, shaders (plan 44).

Note from plan 42's second review: `Config::Video` now repeats the boolean field's `takes: 'true or false'` and
`accepts:` for `crop_overscan` and `keep_awake`; `fullscreen` would be the third copy, so extract a shared boolean field
here. `Config::Video.changes(viewport, keep_awake:)` also grows a keyword per field: pass the config, or a value of the
video settings, instead.

## Open decisions

1. **Which fullscreen.** (a) Borderless windowed (`ToggleBorderlessWindowed`): no mode switch, quick to toggle, works
   with compositors; (b) exclusive (`ToggleFullscreen`); (c) a setting choosing either. Recommendation: (a), confirmed
   by the probe.
2. **The picture in a fullscreen window.** (a) The largest integer scale that fits, centred, black around it (sharp
   pixels); (b) the largest size that keeps the pixel aspect, any scale (fills more, uneven pixels); (c) a setting.
   Recommendation: (a), the same integer scale the window would have at most (`Viewport#largest_scale`).
3. **The notice and the overlay.** At the picture's corner or the screen's. Recommendation: the picture's, so they
   look the same windowed and fullscreen.
4. **The key.** F11 (most programs) or Alt+Enter (many emulators). Recommendation: F11, with nothing on the pad by
   default; the mouse cursor hidden while fullscreen.
5. **What SCALE means in fullscreen.** Recommendation: the row shows the scale used and is greyed out (unavailable):
   the screen decides it.

## Tasks

- [ ] Probe: `ToggleBorderlessWindowed` and `ToggleFullscreen` on Hyprland/XWayland: the window's size after, the
      picture, toggling back to the size and place it had.
- [ ] `Viewport` (or a unit beside it) placing the picture in a window of a given size, TDD.
- [ ] The window: `fullscreen=`, the picture and the notice placed, the cursor hidden, TDD (raylib stubbed where it
      decides nothing).
- [ ] The hotkey, its default and label; the FULLSCREEN row; `video: fullscreen:` read and written, TDD.
- [ ] README and `docs/architecture.md`.

## Acceptance criteria

- [ ] F11 and the FULLSCREEN row switch to fullscreen and back at once, the window returning to its size and place.
- [ ] In fullscreen the picture is centred at the largest integer scale that fits, the menus and the notice placed the
      same way; reopening the program starts in fullscreen when it was left so.
- [ ] `SLOW=1 RUBYOPT=--yjit bundle exec rake` green, branch coverage of each new unit, rubocop clean.

## References

- raylib cheatsheet (`ToggleBorderlessWindowed`, `ToggleFullscreen`, `IsWindowFullscreen`, `GetMonitorWidth`,
  `HideCursor`) — https://www.raylib.com/cheatsheet/cheatsheet.html
- Overscan (the 8:7 pixel and the lines shown) — https://www.nesdev.org/wiki/Overscan
- Plans 18 (the viewport), 32 (the picture on the GPU), 41 (the settings screen, resizing while running)
