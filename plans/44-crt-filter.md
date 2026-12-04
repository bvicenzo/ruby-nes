# 44 — Scanlines and a CRT filter

**Status:** todo

**Depends on:** 43 (the picture placed in a window larger than it, `Viewport#placed_in`, which the filter draws into)

## Goal

Make the picture look like a TV if the player wants it: scanlines between the NES's lines and, optionally, a CRT look
(a slight glow, an aperture mask), chosen on the settings screen and kept in the config file, done on the GPU so the
emulator's frame rate does not move.

## Context

- **The picture today** (plan 32): `Frontends::RaylibPicture` uploads the frame's 0-511 values as a texture and a GLSL
  fragment shader looks each one up in the palette texture, drawn scaled into the window. A filter is a second step of
  the same shader (or a second pass on a render texture): it needs the output's size and the scale.
- **Scanlines need a scale of 2 or more**: at 1× there is no room between lines. A CRT mask needs more (3× or more to
  read as a mask).
- **This is not the hardware.** The NES's composite signal (artifact colours, dot crawl) is the NTSC video page's
  subject and stays out of scope; a filter imitates the screen, not the console.

## Scope

In: a FILTER row on the settings screen (NONE, SCANLINES, CRT), `video: filter:` in the config file, the shader
variants, the filter applied in the window and in fullscreen, the menus included; a pixel read-back spec of each
variant (as `RaylibPicture`'s spec reads what it draws, plan 32); README and architecture.

Out: NTSC composite simulation, user-supplied shaders, curvature (decision 3 may bring it in).

## Open decisions

1. **One shader with a mode uniform, or one shader per filter.** Recommendation: one shader, a uniform choosing the
   variant: one compile, no switch of programs per frame.
2. **Scanline strength.** A fixed darkening (for instance every second screen row at 2×, the lower third of each NES
   line at 3× and up) or a STRENGTH row. Recommendation: fixed, tuned by eye with the user, one constant to change.
3. **Curvature in CRT.** Recommendation: no: it bends the picture past the window's edges and costs the integer scale
   its sharpness; the mask and the glow are the CRT look.
4. **Below the scale a filter needs.** Recommendation: the row shows the filter greyed and the picture unfiltered, the
   setting kept for when the scale grows.

## Tasks

- [ ] The shader's variants and their uniforms (`RaylibPicture`), specs reading the pixels drawn.
- [ ] The FILTER row and `video: filter:` read and written, TDD.
- [ ] The window applying the filter as the viewport and fullscreen change, TDD.
- [ ] A frame-rate check: `rake bench:frontends` with each filter, against the same measure taken at the plan's start.
- [ ] README (with a screenshot of each filter) and `docs/architecture.md`.

## Acceptance criteria

- [ ] SCANLINES and CRT change the picture at once, in a window and in fullscreen, menus included, and are kept.
- [ ] At a scale the filter does not fit, the picture is unfiltered and the row says so.
- [ ] `rake bench:frontends` within the noise of that measure; `SLOW=1 RUBYOPT=--yjit bundle exec rake` green, branch
      coverage of each new unit, rubocop clean.

## References

- raylib cheatsheet (shaders, `SetShaderValue`, render textures) — https://www.raylib.com/cheatsheet/cheatsheet.html
- NTSC video (what the console's signal does, out of scope) — https://www.nesdev.org/wiki/NTSC_video
- Plans 32 (the picture on the GPU, its read-back specs), 41 (the settings screen), 43 (fullscreen)
