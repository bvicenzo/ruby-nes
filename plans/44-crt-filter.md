# 44 — The picture in fullscreen, scanlines and a CRT filter

**Status:** todo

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

Out: NTSC composite simulation, user-supplied shaders, curvature (open decision 4 may bring it in).

## Decisions

1. **FIT's default is ASPECT** (the user's choice after plan 43): the picture scaled to the screen's height, or its
   width when that is the narrower fit, its pixel aspect kept, centred, black at the sides; INTEGER keeps plan 43's
   placement and STRETCH fills the screen.

## Open decisions

1. **FIT outside fullscreen.** A window is sized to its viewport, so the three give the same picture there.
   Recommendation: the row works in fullscreen only and is greyed in a window, as SCALE is greyed in fullscreen; or
   STRETCH and ASPECT could follow a window the player resizes, which raylib's fixed-size window does not allow today.
2. **One shader with a mode uniform, or one shader per filter.** Recommendation: one shader, a uniform choosing the
   variant: one compile, no switch of programs per frame.
3. **Scanline strength.** A fixed darkening (for instance every second screen row at 2×, the lower third of each NES
   line at 3× and up) or a STRENGTH row. Recommendation: fixed, tuned by eye with the user, one constant to change.
4. **Curvature in CRT.** Recommendation: no: it bends the picture past the window's edges and costs the integer scale
   its sharpness; the mask and the glow are the CRT look.
5. **Below the scale a filter needs.** Recommendation: the row shows the filter greyed and the picture unfiltered, the
   setting kept for when the scale grows.
6. **Scanlines at a non-integer scale** (FIT ASPECT or STRETCH). Recommendation: the shader darkens by the position
   within the NES line (the source's texel), not by screen row, so each NES line gets one scanline whatever the scale;
   checked by eye at 4.5×.
7. **What SCALE shows in fullscreen under ASPECT or STRETCH.** Recommendation: the scale used, rounded to one decimal
   ("4.5X"), still grey.

## Tasks

- [ ] `Viewport` placing the picture by FIT (aspect kept, integer, stretched) in a screen of a given size, TDD.
- [ ] The FIT row (`Settings::Video`) and `video: fit:` read and written (`aspect` by default), TDD.
- [ ] The window (`Frontends::RaylibDisplay`) placing the picture by FIT in fullscreen, TDD.
- [ ] The shader's variants and their uniforms (`RaylibPicture`), specs reading the pixels drawn.
- [ ] The FILTER row and `video: filter:` read and written, TDD.
- [ ] The window applying the filter as the viewport and fullscreen change, TDD.
- [ ] A frame-rate check: `rake bench:frontends` with each filter, against the same measure taken at the plan's start.
- [ ] README (with a screenshot of each filter) and `docs/architecture.md`.

## Acceptance criteria

- [ ] In fullscreen with FIT ASPECT (the default) the picture fills the monitor's height, its aspect kept, centred;
      INTEGER gives plan 43's picture; STRETCH fills the screen; the row changes it at once and it is kept.
- [ ] SCANLINES and CRT change the picture at once, in a window and in fullscreen, menus included, and are kept.
- [ ] At a scale the filter does not fit, the picture is unfiltered and the row says so.
- [ ] `rake bench:frontends` within the noise of that measure; `SLOW=1 RUBYOPT=--yjit bundle exec rake` green, branch
      coverage of each new unit, rubocop clean.

## References

- raylib cheatsheet (shaders, `SetShaderValue`, render textures) — https://www.raylib.com/cheatsheet/cheatsheet.html
- NTSC video (what the console's signal does, out of scope) — https://www.nesdev.org/wiki/NTSC_video
- Overscan (the 8:7 pixel and the lines shown, what ASPECT keeps) — https://www.nesdev.org/wiki/Overscan
- Plans 32 (the picture on the GPU, its read-back specs), 41 (the settings screen), 43 (fullscreen)
