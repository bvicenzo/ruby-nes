# 45 — A PPU fidelity pass

**Status:** todo

**Depends on:** 41 (nothing in the core changed since plan 33). The speed baseline is the last `bench:frames` table
(2026-11-25, on the same Ruby 4.0.10), re-run at the plan's start.

## Goal

Close the three PPU gaps that a test ROM the suite already fetches proves, so the three ROMs go from "failed, known"
to passing and run in the slow suite, without giving back the speed plans 28-33 won. Each gap is in the "Known gaps"
table of `docs/architecture.md` with "a later PPU pass (no plan yet)": this is that pass.

## Context

The three gaps, each with the ROM that fails on it (`docs/test-roms.md`):

| Gap | The hardware (NESdev) | Today | ROM, failure |
|---|---|---|---|
| Rendering toggle delay | "Toggling rendering takes effect approximately 3-4 dots after the write" ([PPU frame timing](https://www.nesdev.org/wiki/PPU_frame_timing)) | The frame timing sees PPUMASK's rendering bits at once, when it decides the odd-frame skip at dot 339 of the pre-render line (plan 13, decision 4) | `ppu_vbl_nmi/10-even_odd_timing` #3, "Clock is skipped too late, relative to enabling BG"; also the whole `ppu_vbl_nmi.nes` (tests 1-9 pass) |
| PPU I/O latch decay | "At least one bit in this value decays after 3ms to 30ms" ([PPU registers](https://www.nesdev.org/wiki/PPU_registers)) | The latch keeps its value forever (plan 12, decision 9) | `ppu_open_bus` #3, "Decay value should become zero by one second" |
| Sprite overflow timing | The flag is set on the dot the evaluation finds the ninth sprite, two dots per OAM read from dot 65 ([PPU sprite evaluation](https://www.nesdev.org/wiki/PPU_sprite_evaluation)) | The evaluation runs whole at dot 257 (plan 14, decision 2): the flag shows up to ~190 dots late | `sprite_overflow_tests/3.Timing` #5, "Set too late for first scanline" |

`mmc3_test_2/6-MMC3_alt` also fails, on purpose: it tests the MMC3A/NEC revision, and decision 55 follows MMC3B/C. It
stays out.

The PPU runs in dot ranges since plan 28 (`PPU dot ranges`), the background per tile (plan 30) and the sprites in the
horizontal blank (plan 31): a change per dot must fit those ranges, not bring back a per-dot step.

## Scope

In: the three behaviours, each from the page cited; the three ROMs added to the slow suite's runs; the Known gaps rows
and `docs/test-roms.md` updated; `rake bench:frames` against the baseline.

Out: the other Known gaps (each its own plan when a test ROM or a game needs it), PAL, the MMC3A revision.

## Open decisions

1. **Order.** Recommendation: the latch decay first (off the hot path: a timestamp per bit, read on a register read),
   then the rendering toggle (one delayed copy of PPUMASK's rendering bits, read where the frame timing decides), then
   the overflow timing (the most invasive).
2. **The decay's time base.** The page gives 3-30 ms, a range. Recommendation: decay after a fixed number of CPU cycles
   inside that range (the ROM checks "by one second"), counted from the last write that refreshed the bit, with the
   constant citing the page; no wall clock.
3. **Overflow timing.** (a) Run the evaluation dot by dot again on scanlines whose evaluation can overflow; (b) keep the
   whole-line evaluation and compute the dot the ninth sprite would be found, setting the flag when the PPU reaches it
   (a deadline, as plan 28's sync points do). Recommendation: (b): the hot path keeps its ranges.
4. **Speed budget.** Recommendation: at most 2% slower on `bench:frames` under YJIT against the baseline; more needs the
   user's agreement.

## Tasks

- [ ] I/O latch decay, TDD; `ppu_open_bus` in the slow suite.
- [ ] Rendering toggle delay, TDD; `10-even_odd_timing` and `ppu_vbl_nmi.nes` in the slow suite.
- [ ] Sprite overflow timing, TDD; `sprite_overflow_tests/3.Timing` in the slow suite.
- [ ] `rake bench:frames` against the baseline; the frame digests explained if they change.
- [ ] `docs/architecture.md` (Known gaps, decisions) and `docs/test-roms.md`.

## Acceptance criteria

- [ ] The three ROMs pass in `SLOW=1 RUBYOPT=--yjit bundle exec rake`, the rest still green.
- [ ] `bench:frames` within the budget of decision 4; SMB3's digests unchanged, or the change explained frame by frame.
- [ ] Branch coverage of each changed unit, rubocop clean, the hot-path rules kept (no allocation per dot).

## References

- PPU frame timing — https://www.nesdev.org/wiki/PPU_frame_timing
- PPU registers (the I/O latch) — https://www.nesdev.org/wiki/PPU_registers
- PPU sprite evaluation — https://www.nesdev.org/wiki/PPU_sprite_evaluation
- `docs/test-roms.md`, `docs/architecture.md` (Known gaps; decisions 55 and plan 12's 9), plans 13, 14, 28, 30, 31
