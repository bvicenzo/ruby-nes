# 43 — Fullscreen

**Status:** done (2026-12-04)

**Depends on:** 41 (the settings screen, the viewport changed while running, the config's `video:`)

## Goal

Play in fullscreen, toggled from a hotkey and from the settings screen and kept in the config file, for every desktop,
not only for those whose compositor can be told to do it (Omarchy's `fullscreen` rule never applies today: the window
has no fullscreen mode).

## Context

- **The window today.** `Frontends::Viewport` gives the window's size from the scale, the pixel aspect and the crop;
  `Raylib#viewport=` resizes the window, centres it and draws the picture into the whole window (`place_picture`:
  source and destination rectangles), the notice at its bottom left. In fullscreen the window is the monitor's size and
  the picture no longer fills it. `present` never clears the window: the picture covered it whole.
- **raylib** has `ToggleFullscreen` (exclusive, changes the video mode), `ToggleBorderlessWindowed` (a borderless window
  the monitor's size) and `IsWindowFullscreen`; both are in the gem's bindings (raylib 6.1-dev in raylib-bindings
  0.8.4).
- **The settings screen** (`Settings::Panel`) has four rows; a FULLSCREEN row joins them. The hotkeys (`Hotkeys`,
  `Config::DEFAULTS`) take a new action, shown on the controls screen, which scrolls.

## Probe findings

On Hyprland under XWayland, one 1920 × 1080 monitor, a 768 × 720 window:

- `ToggleBorderlessWindowed` and `ToggleFullscreen` both work: Hyprland reports the window as fullscreen (`fullscreen:
  2` in `hyprctl clients -j`), 1920 × 1080 at the monitor's origin, and toggling back returns it to the size and place
  it had (768 × 720 at 576, 180).
- `GetScreenWidth`/`GetScreenHeight` give the monitor's size right after the toggle, before the next frame;
  `GetRenderWidth` follows only from the next frame.
- In borderless windowed `IsWindowFullscreen` is false (the state is `IsWindowState(FLAG_BORDERLESS_WINDOWED_MODE)`):
  the window keeps its own state.
- Toggling right after `InitWindow` (opening in fullscreen) works; toggling back gives the size `InitWindow` was given,
  centred, and a `SetWindowSize` and `SetWindowPosition` after it are honoured.

## Scope

In: a `fullscreen` hotkey (keyboard and pad, as every hotkey); a FULLSCREEN row on the settings screen; `video:
fullscreen:` in the config file, written back as the window closes when the hotkey changed it; the picture placed in a
fullscreen window as decision 2 says, the menus' frames alike, black around it; the notice and the overlay placed
relative to the picture (decision 3); README and architecture.

Out: choosing the monitor (the window's current one), a video mode or refresh rate of its own, shaders (plan 44), a
command line option (decision 8).

Note from plan 42's second review: `Config::Video` repeated the boolean field's `takes: 'true or false'` and `accepts:`
for `crop_overscan` and `keep_awake`; `fullscreen` would be the third copy, so a shared boolean field is extracted
here (`Config::Field.boolean`). `Config::Video.changes(viewport, keep_awake:)` grew a keyword per field: it takes the
config instead (decision 7).

## Decisions

1. **Borderless windowed (`ToggleBorderlessWindowed`).** No change of video mode, quick to toggle, works with
   compositors; the probe found it behaves as the exclusive mode does on Hyprland.
2. **The picture in a fullscreen window: the largest integer scale that fits, centred, black around it** (sharp
   pixels), the scale `Viewport#largest_scale` gives for the screen's size. The window clears to black each frame.
   Windowed is the same placement in a screen of the viewport's own size, which gives the whole window.
   *Revised by plan 44*: the manual test found the player expected the game to fill the screen; plan 44 adds FIT,
   ASPECT (scaled to the height, the aspect kept) by default, this integer placement being FIT INTEGER.
3. **The notice and the overlay at the picture's corners**, so they look the same windowed and fullscreen.
4. **F11, nothing on the pad by default; the mouse cursor hidden while fullscreen.** `fullscreen` is the last action of
   `Config::DEFAULTS` (after MUTE), so the controls screen's existing order stays. The hotkey works on every screen, as
   the volume hotkeys do: the window toggles itself as it presents a frame.
5. **SCALE in fullscreen shows the scale in use, grey, and does not turn**: the screen decides it. The file's `scale`
   stays the window's.
6. **No notice for the toggle**: the change is plain to see.
7. **`Config::Video.settings(value)`** gives `viewport:`, `keep_awake:` and `fullscreen:` for `Config.new`, and
   **`Video.changes(config)`** takes the config, instead of a reader and a keyword per field.
8. **No command line option**: the file, the hotkey and the screen are enough, as for `keep_awake`.
9. **A viewport changed while fullscreen** (ASPECT, OVERSCAN) only places the picture again; leaving fullscreen then
   resizes the window to it, centred. Unchanged, raylib returns the window to its size and place by itself.
10. **The video rows leave `Settings::Panel`** for `Settings::Video` (SCALE, ASPECT, OVERSCAN, FULLSCREEN): the panel's
    tree had about 26 leaves before FULLSCREEN and the grey SCALE; the panel keeps the volume, the focus, `changed?`
    and the picture.
11. **A fullscreen toggled with the hotkey is written as the window closes**, when it changed, as the volume is (plan 41,
    decision 6); the screen's change is written as the screen is left.
12. **A toggle raylib refuses changes nothing** (added in review): `ToggleBorderlessWindowed` only logs a warning when it
    finds no monitor or video mode, so the window reads the state back (`IsWindowState(FLAG_BORDERLESS_WINDOWED_MODE)`)
    and stays a window, the cursor shown, when it did not change.
13. **Known gap: SCALE in fullscreen and the picture read the screen from two places**: the row asks the window's
    `largest_scale` (the monitor's size, `UNKNOWN_MONITOR_SCALE` when raylib says 0), the picture is placed in
    `GetScreenWidth`/`GetScreenHeight`. raylib sets the screen to the monitor's video mode as it toggles, so they agree
    unless the monitor is unknown; one source would cost a call from the screen to the window for an edge case.

## Tasks

- [x] Probe: `ToggleBorderlessWindowed` and `ToggleFullscreen` on Hyprland/XWayland: the window's size after, the
      picture, toggling back to the size and place it had (see Probe findings).
- [x] `Config::Field.boolean`; `video: fullscreen:` read, refused when invalid, written back when true, kept by
      `Config#with`; `Video.settings`, `Video.changes(config)`, TDD.
- [x] `Viewport#placed_in(width:, height:)`: the picture's rectangle in a screen of that size, TDD.
- [x] `Settings::Video` out of `Settings::Panel`, with FULLSCREEN and the grey SCALE; the panel's `:fullscreen` and
      `fullscreen=`, TDD.
- [x] The hotkey (`Hotkeys#fullscreen_requested?`), its defaults and its label, TDD.
- [x] `Base#fullscreen?` and `fullscreen=`; the window: `fullscreen:` at opening, `fullscreen=`, the hotkey, the picture,
      overlay and notice placed, black around, the cursor hidden, a viewport changed while fullscreen, TDD (raylib
      stubbed where it decides nothing).
- [x] `CommandLine::Panel` following `:fullscreen`; `CommandLine::SettingsFile#close` writing it;
      `CommandLine::Window` opening at the config's, TDD.
- [x] README and `docs/architecture.md`.

## Acceptance criteria

- [x] F11 and the FULLSCREEN row switch to fullscreen and back at once, in the menus too, the window returning to its
      size and place (or to its new size, centred, when ASPECT or OVERSCAN changed meanwhile).
- [x] In fullscreen the picture is centred at the largest integer scale that fits, black around it, the menus and the
      notice placed the same way; the cursor is hidden; SCALE shows the scale in use, grey.
- [x] Reopening the program starts in fullscreen when it was left so, by the hotkey or the screen.
- [x] `SLOW=1 RUBYOPT=--yjit bundle exec rake` green, branch coverage of each new unit, rubocop clean.

## What was done

- **Config:** `Config::Field.boolean` is the shared true-or-false field (`crop_overscan`, `keep_awake`, `fullscreen`);
  `Config::Video.settings` reads the section into `Config.new`'s keywords and `Video.changes(config)` writes it back;
  `video: fullscreen:` is false by default.
- **Picture:** `Viewport#placed_in(width:, height:)` places the picture at the largest integer scale that fits a
  screen, centred: the whole window when the screen is the viewport's size, so windowed and fullscreen are one path.
- **Window:** `Frontends::RaylibDisplay` (out of `Frontends::Raylib`, which passed RuboCop's class length) holds the
  viewport and fullscreen: `ToggleBorderlessWindowed`, the state read back, the cursor hidden, the picture placed in
  `GetScreenWidth`/`GetScreenHeight`, a viewport set meanwhile applied as it leaves; the overlay and the notice at the
  picture's corners; the window cleared to black. `Base#fullscreen?`/`fullscreen=` join the contract.
- **Hotkey and screen:** `Hotkeys#fullscreen_requested?` (F11, nothing on the pad), toggled by the window on any
  screen; `Settings::Video` (out of `Settings::Panel`) turns SCALE, ASPECT, OVERSCAN and FULLSCREEN, SCALE grey with
  the scale in use in fullscreen; `CommandLine::Panel` follows `:fullscreen` and the window's state each frame.
- **File:** the screen saves `fullscreen` as it is left, `SettingsFile#close` as the window closes;
  `CommandLine::Window` opens the window fullscreen as the config says.
- **Probe:** both raylib modes work on Hyprland under XWayland, the window returning to its size and place.
- **Review:** one round; fixed a toggle raylib refuses (state read back), the panel synced before the menu's key
  leaves, overlong comments, the README's F11 paragraph and a spec leaf; the screen-size source noted (decision 13).

## How to test

1. `bundle exec exe/ruby-nes roms/smb3.nes`, then F11: the window fills the monitor, the picture centred at the
   largest whole scale, black around it, no cursor; F11 again returns it to its size and place. The same with the menu
   open (Escape).
2. Escape, SETTINGS, FULLSCREEN ON/OFF: the same; in fullscreen SCALE shows the scale in use, grey.
3. In fullscreen, change ASPECT or OVERSCAN, then leave fullscreen: the window takes its new size, centred.
4. Close in fullscreen and reopen: it opens fullscreen; `~/.config/ruby-nes/config.yml` has `video:` with
   `fullscreen: true`.

## Glossary

- **Borderless windowed:** a window without decorations the size of the monitor, with no change of video mode.
- **Exclusive fullscreen:** the program takes the monitor and may change its video mode (`ToggleFullscreen`).
- **Placement:** the rectangle of the screen the picture is drawn into.
- **Integer scale:** each NES pixel drawn as the same whole number of screen pixels, so none looks wider than another.

## References

- raylib cheatsheet (`ToggleBorderlessWindowed`, `ToggleFullscreen`, `IsWindowFullscreen`, `GetMonitorWidth`,
  `GetScreenWidth`, `ClearBackground`, `HideCursor`, `ShowCursor`) — https://www.raylib.com/cheatsheet/cheatsheet.html
- Overscan (the 8:7 pixel and the lines shown) — https://www.nesdev.org/wiki/Overscan
- Plans 18 (the viewport), 32 (the picture on the GPU), 41 (the settings screen, resizing while running), 42 (the
  boolean field's note)
