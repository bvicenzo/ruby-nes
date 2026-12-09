# 45 — A PPU fidelity pass

**Status:** done (2026-12-09)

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
| Rendering toggle delay | "Toggling rendering takes effect approximately 3-4 dots after the write" ([PPU registers](https://www.nesdev.org/wiki/PPU_registers), PPUMASK notes) | The frame timing sees PPUMASK's rendering bits at once, when it decides the odd-frame skip at dot 339 of the pre-render line (plan 13, decision 4) | `ppu_vbl_nmi/10-even_odd_timing` #3, "Clock is skipped too late, relative to enabling BG"; also the whole `ppu_vbl_nmi.nes` (tests 1-9 pass) |
| PPU I/O latch decay | "At least one bit in this value decays after 3ms to 30ms" ([PPU registers](https://www.nesdev.org/wiki/PPU_registers)) | The latch keeps its value forever (plan 12, decision 9) | `ppu_open_bus` #3, "Decay value should become zero by one second" |
| Sprite overflow timing | The flag is set on the dot the evaluation finds the ninth sprite, two dots per OAM read from dot 65 ([PPU sprite evaluation](https://www.nesdev.org/wiki/PPU_sprite_evaluation)) | The evaluation runs whole at dot 257 (plan 14, decision 2): the flag shows up to ~190 dots late | `sprite_overflow_tests/3.Timing` #5, "Set too late for first scanline" |

`mmc3_test_2/6-MMC3_alt` also fails, on purpose: it tests the MMC3A/NEC revision, and decision 55 follows MMC3B/C. It
stays out.

The PPU runs in dot ranges since plan 28 (`PPU dot ranges`), the background per tile (plan 30) and the sprites in the
horizontal blank (plan 31): a change per dot must fit those ranges, not bring back a per-dot step.

## Scope

In: the three behaviours, each from the page cited; the three ROMs (and `ppu_vbl_nmi.nes`, the multi-test build) added
to the slow suite's runs; the Known gaps rows and `docs/test-roms.md` updated; `bench:frames` against the baseline.

Out: the other Known gaps (each its own plan when a test ROM or a game needs it), PAL, the MMC3A revision, the
rendering toggle delay in the renderer itself (decision 3).

## Findings at the start

Three probes (monkeypatches outside the repository, under YJIT) settled the design before any code:

- **Decay.** `ppu_open_bus` checks more than #3: tests 5, 7, 9 and 11 need each bit refreshed on its own. The ROM's
  readme gives the table: a write loads all 8 bits; a `$2002` read loads bits 7-5 only (Open bus behavior: "Reading the
  PPU's status port loads a value onto bits 7-5 of the bus, leaving the rest unchanged"); `$2004` and a `$2007` read
  outside the palette load all 8; a palette read loads bits 5-0, its top 2 being open bus (PPU registers: "The byte
  returned when reading palettes contains PPU open bus in the top 2 bits"); a write-only register's read loads nothing.
  With that the whole ROM passes at 3 ms, 30 ms or 600 ms.
- **Rendering toggle.** The odd-frame skip decided by the rendering written up to dot 337 of the pre-render scanline (a
  later write is too late) passes all four tests of `10-even_odd_timing`; 336 and 338 fail. A CPU write lands on the
  dot the PPU was caught up to, before the CPU's φ2, so 2 dots here are NESdev's "approximately 3-4 dots"; calibrated by
  the ROM, as architecture decision 24 calibrated the NMI.
- **Overflow timing.** Option (b) as first written (keep the evaluation at dot 257) cannot work: the flag's dot
  (130-241) comes before 257. The evaluation moves to dot 65, where the hardware starts it ("Cycles 65-256: Sprite
  evaluation"), and computes the dot it reads the ninth sprite; the flag shows when the PPU reaches it. The page gives
  no dot count per sprite; it is derived from "On odd cycles, data is read from (primary) OAM" / "On even cycles, data
  is written to secondary OAM": a sprite in range takes 4 reads and 4 writes (8 dots), one out of range 2, each read of
  the diagonal search 2. `3.Timing` passes with the flag from the read's dot to 4 dots after; the read's dot is used.
  All five overflow ROMs pass, `5.Emulator` (written against predictive emulators) included, provided the earliest
  pending deadline is kept: the first probe overwrote it on every scanline before it was reached.
  OAM cannot change during rendering (OAMDATA writes are ignored), so evaluating at 65 instead of 257 differs only when
  PPUCTRL changes the sprite height between the two dots.

## Decisions

1. **Order:** the latch decay, then the rendering toggle, then the overflow timing — from the least to the most
   invasive.
2. **The decay's time base:** each bit decays 30 ms after the last read or write that loaded it, the slow end of the
   PPU registers page's "3ms to 30ms, faster when the PPU is warm" (the ROM's readme says "about 600 milliseconds";
   NESdev is the project's primary source and the ROM passes either way). Counted in PPU dots on the dot clock, which
   every register access has caught up; no wall clock.
3. **The toggle delay's scope:** only the odd-frame skip's decision, which is what the ROM proves; it costs nothing on
   the hot path and leaves the digests alone. The renderer still switches at once (Known gaps).
4. **Rendering disabled mid-evaluation:** "If PPUMASK ($2001) with both BG and sprites disabled, rendering will be
   halted immediately" (PPU sprite evaluation): an overflow deadline not reached yet is dropped, one already passed sets
   the flag. No ROM needs it, but without it the new model would set a flag the current one (and the hardware) does
   not.
5. **Overflow timing:** option (b), refined: the whole-line evaluation runs at dot 65 and leaves a deadline (the
   earliest pending one is kept); the hot path keeps its ranges, at one more flag test per tile.
6. **Speed budget:** at most 2% slower on `bench:frames` under YJIT against the baseline re-measured at the start; more
   needs the user's agreement.

## Tasks

- [x] `Ppu::IoLatch`, a latch whose bits each decay 30 ms after they were last loaded, on the dot clock; TDD.
- [x] `Ppu#cpu_read`/`#cpu_write` and `DataPort#read` load the latch with the bits each access drives;
      `ppu_open_bus` in the slow suite.
- [x] `FrameTiming`: the skip decided by the rendering written up to dot 337 of the pre-render scanline; TDD;
      `10-even_odd_timing` and `ppu_vbl_nmi.nes` in the slow suite.
- [x] `OverflowSearch` and `SpriteEvaluation` count the dots from 65 to the ninth sprite's read; `SpriteStatus` keeps the
      earliest deadline and sets the flag when the clock reaches it, dropping it when rendering stops; the evaluation
      at dot 65 (`RenderSchedule`, `Renderer`); TDD; `sprite_overflow_tests/3.Timing` in the slow suite.
- [x] `bench:frames` against the baseline; the frame digests explained if they change.
- [x] `docs/architecture.md` (Known gaps, decisions) and `docs/test-roms.md`.

## Acceptance criteria

- [x] The three ROMs, and `ppu_vbl_nmi.nes`, pass in `SLOW=1 RUBYOPT=--yjit bundle exec rake`, the rest still green
      (`sprite_overflow_tests` 1, 2, 4 and 5 and `ppu_vbl_nmi` 01-09 included).
- [x] `bench:frames` within the budget of decision 6; SMB3's digests unchanged, or the change explained frame by frame.
- [x] Branch coverage of each changed unit, rubocop clean, the hot-path rules kept (no allocation per dot).

## What was done

- **I/O latch:** `Ppu::IoLatch` (8 bits, a load dot per bit, `DECAY_DOTS` = 30 ms at 5 369 318 dots per second); a
  write, an OAMDATA read and a PPUDATA read outside the palette load all 8 bits, a PPUSTATUS read bits 7-5, a palette
  read bits 5-0 (`DataPort#read` tells the latch), every read returns the latch. The oldest load's dot is kept, so a read
  is one comparison until a bit is due to decay (a first version that checked all 8 ages cost 2.6%).
- **Odd-frame skip:** `FrameTiming#rendering_enabled=` keeps the rendering the skip follows apart, frozen after
  `SKIP_DECISION_DOT` (337, `SKIPPED_DOT - RENDERING_TOGGLE_DELAY_DOTS`) of the pre-render scanline and resynced on the
  next frame; the renderer still switches at once.
- **Sprite overflow:** `RenderSchedule` evaluates at dot 65 (the line buffer still cleared at 257), the renderer's whole
  tile at 65 calling `SpriteRenderer#evaluate` first; `OverflowSearch#reads_to_find` counts the reads,
  `SpriteEvaluation` turns them into the ninth sprite's dot (2 per read, 8 per sprite copied), `SpriteStatus` (now on
  the dot clock) keeps the earliest pending dot and sets the flag when PPUSTATUS is read on or after it;
  `Ppu#write_mask` halts it when rendering is disabled (decision 4).
- **Results:** `ppu_open_bus`, `10-even_odd_timing`, `ppu_vbl_nmi.nes` and `3.Timing` pass and joined the slow suite
  (3838 examples); `bench:frames` 0.6% slower over 4 alternating rounds, digests unchanged (`docs/benchmarks.md`).
- **Review:** an independent review's fixes applied (one latch read per PPUDATA read, `SpriteStatus#bits` treated as a
  hot path, shared constants, comments); the mid-line rendering enable it found (the line's evaluation skipped, its
  secondary OAM stale) is recorded in Known gaps. Bee 52, the game NESdev lists as relying on the overflow flag, needs
  mapper 71 (plan 46).

## How to test

1. `SLOW=1 RUBYOPT=--yjit bundle exec rspec spec/blargg/runner_spec.rb -e ppu_open_bus -e ppu_vbl_nmi -e
   sprite_overflow`: every example passes.
2. `RUBYOPT=--yjit bundle exec rake 'blargg:run[ppu_open_bus/ppu_open_bus.nes]'` (and the other three ROMs) shows
   "Passed" with its frame count.
3. `ruby --yjit bench/frame.rb`: the frame and audio digests are `f0903fbc59bf` and `10369a5b40df`, as before.
4. `bundle exec exe/ruby-nes "roms/Legend of Zelda, The (USA) (Rev 1).nes"`: Link is still hidden as he walks through
   a vertical doorway (sprite masking, which the evaluation's move to dot 65 must not change).

## Glossary

- **Open bus / I/O latch:** the value a read returns when nothing drives the data bus; the PPU keeps its own, which
  fades to 0 bit by bit.
- **Decay:** a latch bit losing its charge and reading 0 when no access has refreshed it for a while.
- **Odd-frame skip:** with rendering on, every other frame is one dot shorter.
- **Sprite overflow:** PPUSTATUS bit 5, set when the evaluation finds a ninth sprite on a scanline (with a hardware bug).
- **Sprite evaluation:** the PPU's search of OAM, during dots 65-256, for the next line's sprites.
- **Deadline:** here, the dot from which the overflow flag shows.

## References

- PPU frame timing (the odd-frame skip) — https://www.nesdev.org/wiki/PPU_frame_timing
- PPU registers (the I/O latch and its decay; PPUMASK notes, the toggle delay; palette reads) —
  https://www.nesdev.org/wiki/PPU_registers
- Open bus behavior (PPU open bus, `$2002` loading bits 7-5) — https://www.nesdev.org/wiki/Open_bus_behavior
- `ppu_open_bus/readme.txt` (the per-bit refresh table), `sprite_overflow_tests/readme.txt` and the sources of
  `10-even_odd_timing.s` and `3.Timing.a` in https://github.com/christopherpow/nes-test-roms
- PPU sprite evaluation — https://www.nesdev.org/wiki/PPU_sprite_evaluation
- Cycle reference chart (the NTSC dot rate, 21.477272 MHz ÷ 4, for the decay in dots) —
  https://www.nesdev.org/wiki/Cycle_reference_chart
- `docs/test-roms.md`, `docs/architecture.md` (Known gaps; decisions 55 and plan 12's 9), plans 13, 14, 28, 30, 31
