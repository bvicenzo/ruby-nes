# 47 — MMC2 and MMC4

**Status:** todo

**Depends on:** 46 (the boards before it, and the conventions it settles for new mappers)

## Goal

Add the two Nintendo boards that switch CHR banks by watching the PPU fetch certain tiles: MMC2 (9, Punch-Out!!) and
MMC4 (10, the Fire Emblem and Famicom Wars games), sharing the latch logic they have in common.

## Context

- **What is new about them:** a CHR latch the PPU's own pattern fetches flip, so the board sees the PPU's address bus
  (as MMC3's A12 watch does, plan 21) and the bank in use changes in the middle of a line. The details (which tile
  numbers, which fetches, when the switch takes effect) are the pages' and must be quoted before any spec.
- **The PPU side:** the boards need each pattern fetch's address; the background per tile (plan 30) and the sprites in
  the horizontal blank (plan 31) must call the board at the dot the page implies, not per line. How cheaply this fits
  the hot path is the plan's main question.
- **MMC4** adds PRG RAM with a battery (the saves of plan 34 apply).

## Scope

In: MMC2 and MMC4 from their pages, their shared latch in one unit, the PPU's fetches reported to the board where they
happen, a test ROM or a user's dump per board (decision 2); README's mapper list.

Out: other ASIC boards (MMC5 is a plan of its own: its own scanline detection, ExRAM and audio).

## Open decisions

1. **How the board sees fetches.** (a) The PPU calls a board hook on the fetches that matter (a no-op on other boards,
   which YJIT inlines); (b) the board computes, from the line's fetches the PPU already makes, where the latch flips.
   Recommendation: (a), measured against the last `bench:frames` table (2026-11-25, on the same Ruby 4.0.10), re-run at
   the plan's start: one call per pattern fetch only on boards that ask for it (a flag read once per line).
2. **Verification.** No widely used test ROM covers the latch timing in detail (to be checked on Emulator tests).
   Recommendation: the specs from the pages, plus Punch-Out!! (a dump of the user's own, `local_rom:`) playing its
   first fight with the opponent's graphics right.

## Tasks

- [ ] Read MMC2 and MMC4's pages; quote the latch rules in the plan.
- [ ] The latch unit and the two boards, TDD.
- [ ] The PPU's fetch hook, TDD, its cost on `bench:frames` against the baseline.
- [ ] README, `docs/architecture.md`.

## Acceptance criteria

- [ ] Both boards pass their specs; a game of each, if the user has one, plays its first minutes with its graphics
      right; MMC4's battery save kept.
- [ ] `bench:frames` (an MMC3 game) within 1% of the baseline; `SLOW=1 RUBYOPT=--yjit bundle exec rake` green, branch
      coverage, rubocop clean.

## References

- MMC2 — https://www.nesdev.org/wiki/MMC2
- MMC4 — https://www.nesdev.org/wiki/MMC4
- Emulator tests — https://www.nesdev.org/wiki/Emulator_tests
- Plans 21 (MMC3's A12 watch), 30, 31 (the PPU's fetches), 34 (battery saves), 46
