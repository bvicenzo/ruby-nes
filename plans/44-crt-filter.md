# 44 — The picture in fullscreen, scanlines and a CRT filter

**Status:** done (2026-12-04)

**Depends on:** 43 (the picture placed in a window larger than it, `Viewport#placed_in`, which the filter draws into)

## Goal

Let the picture fill a fullscreen window as most emulators do: scaled to the monitor's height with its pixel aspect
kept (FIT: ASPECT, the default), or at the largest integer scale (INTEGER, plan 43's placement), or stretched to the
whole screen (STRETCH). And make the picture look like a TV if the player wants it: scanlines between the NES's lines
and, optionally, a CRT look (a slight glow, an aperture mask), chosen on the settings screen and kept in the config
file, done on the GPU so the emulator's frame rate does not move.

## Context

- **Why FIT** (found in plan 43's manual test): in fullscreen the picture stays at the largest integer scale, 4× on a
  1920 × 1080 monitor (1024 × 960), the size a window at 4× already had: the player expected the game to fill the
  screen. Scaled to the height with its aspect kept it is 1152 × 1080 (4.5×; 1317 × 1080 with 8:7 pixels, 4.82× with
  the overscan cropped); stretched, 1920 × 1080, wider than the TV's 4:3 by a third. A non-integer scale draws NES
  pixels 4 and 5 screen pixels wide by turns, which a slow scroll can show.
- **Where the picture is placed** (plan 43): `Viewport#placed_in(width:, height:)` gives the rectangle the picture is
  drawn into, the integer placement; `Frontends::RaylibDisplay` places it in the window or the monitor.
- **The picture today** (plan 32): `Frontends::RaylibPicture` uploads the frame's 0-511 values as a texture and a GLSL
  fragment shader looks each one up in the palette texture, drawn scaled into the window. A filter is a second step of
  the same shader (or a second pass on a render texture): it needs the output's size and the scale.
- **Scanlines need a scale of 2 or more**: at 1× there is no room between lines. A CRT mask needs more (3× or more to
  read as a mask).
- **This is not the hardware.** The NES's composite signal (artifact colours, dot crawl) is the NTSC video page's
  subject and stays out of scope; a filter imitates the screen, not the console.

## Scope

In: a FIT row on the settings screen (ASPECT, INTEGER, STRETCH), `video: fit:` in the config file (`aspect` by
default), the placement each gives in fullscreen (a window is always the viewport's own size, filled); a FILTER row on
the settings screen (NONE, SCANLINES, CRT), `video: filter:` in the config file, the shader variants, the filter applied
in the window and in fullscreen, the menus included; a pixel read-back spec of each variant (as `RaylibPicture`'s spec
reads what it draws, plan 32); README and architecture.

Out: NTSC composite simulation, user-supplied shaders, curvature (decision 5), a command line option (decision 9).

## Decisions

1. **FIT's default is ASPECT** (the user's choice after plan 43): the picture scaled to the screen's height, or its
   width when that is the narrower fit, its pixel aspect kept, centred, black at the sides; INTEGER keeps plan 43's
   placement and STRETCH fills the screen.
2. **FIT outside fullscreen: the row is greyed in a window**, as SCALE is in fullscreen (a window is the viewport's own
   size, so the three give the same picture there). It still turns: grey says the setting does not show now, and the
   choice is kept for fullscreen (see decision 6).
3. **One shader, a `filter_mode` uniform choosing the variant**: one compile, no switch of programs; the uniform is set
   only when the filter shown changes (`SetShaderValue` from preallocated memory, nothing allocated per frame).
4. **Scanline strength is fixed**: one GLSL constant, tuned by eye with the user.
5. **No curvature**: it bends the picture past the window's edges and costs the pixels their sharpness.
6. **Below the scale a filter needs** (SCANLINES 2, CRT 3, the vertical scale in use) the picture is drawn unfiltered
   and the FILTER row is greyed, showing the filter chosen, kept for when the scale grows. *Changed while
   implementing:* a greyed FILTER still turns. Were it not to, a player at 1× who turns NONE to SCANLINES (which does
   not fit 1×) would find the row grey and stuck until the scale grew; only SCALE in fullscreen does not turn, the
   screen deciding it (plan 43, decision 5).
7. **Scanlines by the position within the NES line** (the source's texel), not by screen row, so each NES line gets
   one scanline whatever the scale; checked by eye at 4.5×.
8. **SCALE in fullscreen shows the vertical scale in use**, rounded to one decimal ("4.5X", "4.8X"), a whole one
   without ("4X"), still grey. The frontend gives it (`Base#fullscreen_scale(viewport)` through `Viewport#scale_in`),
   as it gives `largest_scale`: in fullscreen from the screen's size, the one the picture is placed in, so the row and
   the picture agree on a scaled desktop (added in review; this closes plan 43's decision 13 for SCALE and FILTER),
   else from the monitor's.
9. **FIT and FILTER are fields of `Frontends::Viewport`** (`fit`, `filter`; the user's choice): the settings screen's
   `:viewport` outcome, `frontend.viewport=`, the config's `video:` section and the command line's `viewport_over`
   already carry a viewport, so neither needs plumbing of its own. `video: fit:` (`aspect` by default) and
   `video: filter:` (`none` by default); no command line option, as for `keep_awake`.
10. **CRT is scanlines, an aperture mask and a slight glow** (the user's choice): vertical RGB stripes every three
    screen columns with the brightness made up, and each pixel mixed with a little of its left and right neighbours.
11. **A window is resized and centred only when the viewport's size changes**: a change of FIT or FILTER must not move
    a window the player placed. A choice that keeps the size keeps the scale too, even one larger than the monitor fits
    (added in review: refitting it shrank the window). In fullscreen the window keeps the size it had as it entered,
    and leaving resizes it only when the viewport's size differs from that one (added in review: a size changed and
    changed back no longer moves the window).
12. **The video rows that turn a viewport field through a table** (ASPECT, OVERSCAN, FIT, FILTER) share one unit,
    `Settings::Choice`, out of `Settings::Video`, whose spec tree would otherwise pass 30 leaves.
13. **README screenshots are of our own settings screen** with each filter (game pictures are copyrighted). A homebrew
    game under a licence verified at its source (MIT, CC0) would show a game better; left for later.
14. **The frame-rate check is `bench/frontends.rb --filter NAME`** under YJIT, 600 frames, against the same measure
    taken at the plan's start, rather than `rake bench:frontends`'s three JITs.

## Tasks

- [x] `Frontends::Filter`: NONE, SCANLINES, CRT, their shader modes and minimum scales, TDD.
- [x] `Viewport` with `fit` and `filter`: the three placements, `scale_in`, the filter shown in a screen, TDD.
- [x] `video: fit:` and `video: filter:` read, refused when invalid and written (`Config::Video`), TDD.
- [x] `Settings::Choice` out of `Settings::Video`; the FIT and FILTER rows, their availability, SCALE's text in
      fullscreen (`Base#fullscreen_scale`), TDD.
- [x] The shader's variants (`RaylibPicture`), specs reading the pixels drawn.
- [x] The window (`Frontends::RaylibDisplay`) placing the picture by FIT, drawing the filter shown, resizing only on a
      change of size, TDD.
- [x] `--filter` for `bench/frontends.rb`; the frame-rate check with each filter against the plan's start.
- [x] README (a screenshot of each filter), `docs/architecture.md`, `docs/GLOSSARY.md`.

## Acceptance criteria

- [x] In fullscreen with FIT ASPECT (the default) the picture fills the monitor's height, its aspect kept, centred;
      INTEGER gives plan 43's picture; STRETCH fills the screen; the row changes it at once and it is kept; in a window
      the row is grey.
- [x] SCANLINES and CRT change the picture at once, in a window and in fullscreen, menus included, and are kept;
      changing FIT or FILTER neither moves nor resizes the window.
- [x] At a scale the filter does not fit, the picture is unfiltered and the row is grey.
- [x] SCALE in fullscreen shows the scale in use ("4.5X").
- [x] `bench/frontends.rb --frames 600 --filter …` under YJIT within the noise of the plan's start;
      `SLOW=1 RUBYOPT=--yjit bundle exec rake` green, branch coverage of each new unit, rubocop clean.

## Frame-rate check

`ruby --yjit bench/frontends.rb nestest.nes --backend raylib --frames 600 [--filter NAME]`, the window at 3×, unpaced,
on the user's machine (Hyprland, one 1920 × 1080 monitor), medians of 600 frames:

| Run | Filter | Present (ms) | Frame (ms) | Frames/s |
|---|---|---|---|---|
| Plan's start (0307780) | — | 0.31 | 6.50–6.57 | 152–154 |
| End | none | 0.30–0.37 | 6.45–7.91 | 126–155 |
| End | scanlines | 0.30 | 6.54–6.60 | 152–153 |
| End | crt | 0.30–0.37 | 6.62–8.04 | 124–151 |

The machine ran in two states, about 6.5 and 7.9 ms a frame, whatever the filter: runs of none and crt interleaved fell
in either. In the same state the three filters are within 0.2 ms of one another: the shader's work does not show in the
frame time.

## What was done

- **Placement:** `Frontends::Fit` (ASPECT, INTEGER, STRETCH, one module each giving the picture's size in a screen);
  `Viewport` gains `fit` and `filter` (defaults ASPECT and NONE), `#placed_in` centres the fit's size, `#scale_in` gives
  the vertical scale in use and `#filter_shown_in` the filter drawn there.
- **Filter:** `Frontends::Filter` (shader mode and the scale it needs); `RaylibPicture#draw` takes it and sets the
  shader's `filter_mode` uniform only when it changes; the shader draws scanlines by the position within the NES line,
  and for CRT a slight glow and an aperture mask; read-back specs at 3× and 4.5×.
- **Window:** `RaylibDisplay` keeps the filter shown, resizes the window only when the viewport's size changes and,
  in fullscreen, compares with the size it had as it entered; `Raylib#fullscreen_scale` from the screen's size in
  fullscreen, the monitor's otherwise (`Base#fullscreen_scale` joins the contract).
- **Settings and file:** `Settings::Choice` turns ASPECT, OVERSCAN, FIT and FILTER through their tables, a size kept
  keeping the scale; `Settings::Video` adds FIT (grey in a window) and FILTER (grey below its scale), both still turning,
  and SCALE to one decimal in fullscreen; `video: fit:` and `video: filter:` in `Config::Video`.
- **Bench:** `bench/frontends.rb --filter NAME`, the measurement naming the filter; the frame-rate check above.
- **Docs:** README (the FIT and FILTER rows, the config keys, three screenshots of the settings screen),
  `docs/architecture.md` (decisions 133-136), `docs/GLOSSARY.md` (aperture mask, CRT, scanline filter).
- **Review:** one round; fixed a choice that refitted the scale and shrank the window, a size changed and changed back
  in fullscreen moving the window, SCALE and FILTER reading the monitor while the picture read the screen; added the
  leaves that were missing (FILTER in fullscreen, CRT's scanlines, a size then a filter in fullscreen, `--filter`
  reaching the window); rows built from `ENTRIES`; comments re-wrapped.

## How to test

1. `bundle exec exe/ruby-nes roms/smb3.nes`, then F11: the picture fills the monitor's height, black at the sides.
2. Escape, SETTINGS, FIT: INTEGER gives plan 43's smaller picture at 4×, STRETCH the whole screen; SCALE shows "4.5X"
   under ASPECT. In a window FIT is grey.
3. FILTER: SCANLINES and CRT change the picture at once, in the game and the menus; judge the scanlines' strength
   (`SCANLINE_DARKNESS` in `RaylibPicture::FRAGMENT_SHADER`).
4. In a window at SCALE 1, FILTER SCANLINES is grey and the picture unfiltered; at SCALE 2 it shows.
5. In a window, changing FIT or FILTER neither moves nor resizes it.
6. Close and reopen: `~/.config/ruby-nes/config.yml` has `fit:` and `filter:` under `video:`.

## Glossary

- **Fit:** how the picture fills a screen larger than its viewport.
- **Scanline (filter):** a dark band at the bottom of each NES line, as between a CRT's lines.
- **Aperture mask:** the red, green and blue stripes in front of a colour TV's screen.
- **CRT:** cathode-ray tube, the TV the NES was played on.
- **Uniform:** a value the program hands the GPU's shader, kept between frames.

## References

- raylib cheatsheet (shaders, `SetShaderValue`, render textures) — https://www.raylib.com/cheatsheet/cheatsheet.html
- NTSC video (what the console's signal does, out of scope) — https://www.nesdev.org/wiki/NTSC_video
- Overscan (the 8:7 pixel and the lines shown, what ASPECT keeps) — https://www.nesdev.org/wiki/Overscan
- Plans 32 (the picture on the GPU, its read-back specs), 41 (the settings screen), 43 (fullscreen)
