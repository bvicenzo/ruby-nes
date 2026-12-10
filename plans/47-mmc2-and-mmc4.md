# 47 — MMC2 and MMC4

**Status:** done (2026-12-10)

**Depends on:** 46 (the boards before it, and the conventions it settles for new mappers)

## Goal

Add the two Nintendo boards that switch CHR banks by watching the PPU fetch certain tiles: MMC2 (9, Punch-Out!!) and
MMC4 (10, the Fire Emblem and Famicom Wars games), sharing the latch logic they have in common.

## Context

- **What is new about them:** a CHR latch the PPU's own pattern fetches flip, so the board sees the PPU's address bus
  (as MMC3's A12 watch does, plan 21) and the bank in use changes in the middle of a line.
- **The PPU side is already there.** Every pattern fetch, the background's per tile (plan 30) and the sprites' in the
  horizontal blank (plan 31, the dummy fetches of tile $FF of empty slots included), reaches the board through
  `PpuBus#read` → `mapper.ppu_read`, in the hardware's order and with the dot clock on its dot: that is how MMC3's A12
  watch sees them (`Mmc3#ppu_read`). The board only has to watch its own `ppu_read`; the PPU and the other boards do
  not change (decision 1). The plan as first written made a PPU hook its main question; the code since plans 28-31
  answers it.
- **MMC4** adds PRG RAM with a battery: `Base` with `prg_ram: true` and the header's battery flag give `battery_ram`
  (plan 34). Save states (plan 35) carry the latch with the board's other instance variables.
- **A test ROM exists:** Holy Mapperel (plan 46, decision 4) has `M9_P128K_C64K.nes`, `M10_P128K_C64K_S8K.nes` and
  `M10_P128K_C64K_W8K.nes` in `release-0.02/testroms/` of the user's fork, not in the manifest yet. The user has no
  dump of an MMC2 or MMC4 game.

## The boards, from their pages

MMC2 (https://www.nesdev.org/wiki/MMC2), iNES 9, PxROM:

- PRG ROM 128 KiB: `$8000-$9FFF` an 8 KiB switchable bank; `$A000-$FFFF` "three 8 KB PRG ROM banks, fixed to the last
  three banks". No PRG RAM ("PlayChoice version only"). No bus conflicts, no IRQ.
- `$A000-$AFFF` `xxxx PPPP`: the 8 KiB PRG bank at `$8000`.
- `$B000-$BFFF` / `$C000-$CFFF` `xxxC CCCC`: the 4 KiB CHR bank at PPU `$0000-$0FFF` when latch 0 is $FD / $FE.
- `$D000-$DFFF` / `$E000-$EFFF` `xxxC CCCC`: the 4 KiB CHR bank at PPU `$1000-$1FFF` when latch 1 is $FD / $FE.
- `$F000-$FFFF` `xxxx xxxM`: mirroring, 0 vertical, 1 horizontal.
- The latches: "PPU reads $0FD8: latch 0 is set to $FD for subsequent reads"; `$0FE8` sets latch 0 to $FE; `$1FD8`
  through `$1FDF` set latch 1 to $FD, `$1FE8` through `$1FEF` to $FE: "latch 0 only responds to one address, but latch
  1 responds to a range of addresses". "The latch is updated *after* either pattern table byte is fetched, so the
  switching tiles $FD or $FE themselves are drawn using the old CHR-bank."
- With 8×16 sprites, empty slots fetch tile $FF and switch `$1000-$1FFF` to `$E000`'s bank on scanlines 7-14, 23-30…;
  the PPU's dummy fetches (`SpriteFetcher`, `SpritePatternAddress::EightBySixteen`, which keeps a row's 4 low bits and
  flips it under attributes $FF) already make those reads, so no spec of their own.

MMC4 (https://www.nesdev.org/wiki/MMC4), iNES 10, FxROM:

- PRG ROM 256 KiB: `$8000-$BFFF` a 16 KiB switchable bank (`$A000-$AFFF` `xxxx PPPP`), `$C000-$FFFF` the last 16 KiB.
  `$6000-$7FFF` 8 KiB of PRG RAM. "For the rest of the registers, see MMC2".
- The latches: `$0FD8-$0FDF` and `$0FE8-$0FEF` set latch 0 to $FD / $FE, `$1FD8-$1FDF` and `$1FE8-$1FEF` latch 1: both
  latches by range.

## Scope

In: MMC2 and MMC4 from their pages, their shared latch in one unit, Holy Mapperel's M9 and M10 builds in the slow
suite; README's mapper list, `docs/architecture.md`, `docs/test-roms.md`.

Out: other ASIC boards (MMC5 is a plan of its own: its own scanline detection, ExRAM and audio); the PlayChoice MMC2's
PRG RAM; any change to the PPU.

## Decisions

Settled with the user on 2026-12-10.

1. **The board watches its own `ppu_read`**, as MMC3 does: it reads the byte through the bank in use, then updates the
   latch. No PPU hook: every pattern fetch already reaches the board in order and at its dot, so the other boards pay
   nothing.
2. **Verification: specs from the pages, plus Holy Mapperel** M9, M10 S8K (battery) and M10 W8K in the slow suite, as
   contexts of `Blargg::Runner#run` beside plan 46's; the three ROMs enter the manifest with their SHA-256. A dump of
   the user's own is optional and manual.
3. **Only reads flip the latch**: pattern fetches and PPUDATA reads, everything that reaches the board's `ppu_read`,
   as the pages say "PPU reads". Writes and an address left on the bus (`ppu_address`) do not. Mesen2 watches every
   address change instead (`NotifyVramAddressChange`); a game only meets the latch through its fetches.
4. **Power-up: every register 0** (plan 19, decision 6) **and both latches at $FE**, as Mesen2's `MMC2.h` starts them;
   the pages say nothing of either. The mirroring is the exception: the header's until `$F000` is written, the
   convention of MMC3 and Camerica (`Base`) rather than vertical from a `$F000` at 0 (*amended after the review*).
5. **`Mmc4 < Mmc2`**: MMC4 changes only the PRG banking (16 KiB), the PRG RAM and latch 0's trigger (a range).
6. **Acceptance on speed: the frame digests unchanged and the PPU untouched**, instead of `bench:frames` within 1% of
   a baseline: with no change on the other boards' paths, a timing is noise. Plan 48 remeasures everything anyway.
7. **One `ChrLatch` per half of the pattern tables** (settled while specifying it): the pages' "latch 0" and "latch
   1", each with its state, its two 4 KiB bank registers ($FD, $FE) and its trigger rows (`FIRST_ROW` for MMC2's
   latch 0, `EVERY_ROW` otherwise). The board picks the latch by address bit 12, so MMC2's asymmetry is data, not a
   branch. A trigger always reselects its bank (no check for a state already held: four writes, only on tiles
   $FD/$FE); the board masks a register's `xxxC CCCC` before handing the bank over.

## Tasks

- [x] Read MMC2 and MMC4's pages; quote the latch rules in the plan.
- [x] `Mappers::ChrLatch`, TDD: one half's latch, its two 4 KiB CHR bank registers and the bank its half shows, its
      trigger on the first row or every row (decision 7).
- [x] `Mappers::Mmc2` and `Mappers::Mmc4`, TDD; `Mappers::BOARDS` with 9 and 10.
- [x] Holy Mapperel's M9 and M10 builds in the manifest and the slow suite; their results in `docs/test-roms.md`.
- [x] README, `docs/architecture.md` (the board table, the decisions log), `plans/README.md`'s backlog.

## Acceptance criteria

- [x] Both boards pass their specs; Holy Mapperel's M9, M10 S8K and M10 W8K report `0000` on the right board; MMC4's
      battery-backed PRG RAM is a save (`battery_ram` with the S8K header).
- [x] The `bench:frames` digests unchanged (`f0903fbc59bf` / `10369a5b40df`) and no file of the PPU changed;
      `SLOW=1 RUBYOPT=--yjit bundle exec rake` green, branch coverage, rubocop clean.

## What was done

- **Boards:** `Mappers::ChrLatch` (one per half of the pattern tables, its trigger rows as data), `Mmc2` (9) and
  `Mmc4 < Mmc2` (10), which watch their own `ppu_read`; the PPU and the other boards are untouched. MMC4's PRG RAM keeps
  the save when the header has the battery flag.
- **Holy Mapperel:** `M9_P128K_C64K`, `M10_P128K_C64K_W8K` and `M10_P128K_C64K_S8K` in the manifest and the slow suite,
  all `0000`; with the latch turned off both boards report `0003`, so the test reaches CHR through the latches.
- **Games, by hand:** the user's Mike Tyson's Punch-Out!! (MMC2) reaches its attract mode and title, and a fan
  translation of Famicom Wars (MMC4) its title, menu, world map and battle map; a battle saved through OPTN →
  SAVE/LOAD loads back after the window is closed and reopened.
- **Review:** two spec gaps closed (a tile below $FC with $FD's low bits; one row per row bit for `FIRST_ROW`, each
  checked against a mutation of the constant), the factory spec tells MMC2 from MMC4, the save-state example moved
  under `#ppu_read`, `prg_ram?` became a private hook; decision 4 amended (the mirroring is the header's until
  `$F000`).
- The frame digests are unchanged; architecture decisions 145-147.

## References

- MMC2 — https://www.nesdev.org/wiki/MMC2
- MMC4 — https://www.nesdev.org/wiki/MMC4
- Emulator tests — https://www.nesdev.org/wiki/Emulator_tests (no MMC2/MMC4 test listed; Holy Mapperel has builds)
- Mesen2's boards (power-up latches, decision 4) —
  https://github.com/SourMesen/Mesen2/blob/master/Core/NES/Mappers/Nintendo/MMC2.h
- Plans 21 (MMC3's A12 watch), 30, 31 (the PPU's fetches), 34 (battery saves), 46
