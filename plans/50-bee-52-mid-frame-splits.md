# 50 — Bee 52's mid-frame splits

**Status:** todo

**Depends on:** 46 (Bee 52 runs on `Mappers::Camerica`)

## Goal

Find out why Bee 52 (the user's dump, mapper 71) draws parts of its screens with the wrong graphics, and fix what the
emulator gets wrong, with a cited reference for every timing it changes. The game is on NESdev's list of tricky games:
"This needs accurate DMC timing and relies on PPUSTATUS bit 5 (sprite overflow) as well. Also updates the color
palette mid-frame" (Tricky-to-emulate games).

## Context

What plan 46 found while the user tried the game (2026-12-10). The probes were scripts in a scratchpad, not in the
repository; the facts below are what they printed, on plan 46's code.

- **The board is not the cause.** Bee 52 only writes the bank register, at `$C80C-$C80E` and `$F000` (a bus-conflict
  table: `STA $C800,X` with X the bank, values `$0C-$0E`), never `$9000-$9FFF`; the mirroring stays the header's
  (horizontal).
- **The title screen's three top lines are garbled.** Rows 1, 3 and 5 of nametable 0 hold the credits ("designed and
  programmed by", "by jonathan menzies,", "graphics by paul perrott") in the same font tiles (`$AA-$C3`) as row 7
  ("music by gavin raeburn"), which draws correctly.
- **The frame is split by PPUCTRL writes**, frame 600:
  - scanline 257 (in the NMI handler, after OAM DMA at 252): `$2000 <- $98` (background at `$1000`);
  - then a fixed delay loop (`JSR $C810` with X = `$21`, Y = 6, about 68 scanlines), and at 53,230
    `$2000 <- $88` (background at `$0000`);
  - 85: `$89` and PPUSCROLL; 164: `$88` after a PPUSTATUS read with bit 5 set, then 691 PPUSTATUS reads until
    207, where bit 6 shows: `$81`.
  So scanlines 0-53 draw with the `$1000` table, whose tiles `$AA-$C3` hold the bee's graphics (the CHR upload from
  `$A31C` to `$1A00`), not the font: the credits on scanlines 8-47 come out garbled. On the console the switch must
  land before scanline 8; what makes it earlier is the question.
- **In play**, frames from the user's recording show rectangles of sky inside the tree trunks and clouds cut off:
  likely the same splits (the status bar at the bottom, the palette changed mid-frame).
- **The RAM flags** the split routine tests (`BIT $07FE`, `BIT $40`) are written before they are read; uninitialised
  RAM is not the cause.

## Scope

In: reading the game's split code and the DMC's activity around it, the timings it depends on (DMC DMA stalls, the DMC
IRQ, the sprite overflow flag, the NMI), and the fix to the emulator, with a check that the title draws its credits.

Out: anything the game does correctly already; Bee 52 is a local dump, never committed.

## Open decisions

1. **How to check the result.** A `local_rom:` slow example of the title screen (a frame digest or the credits' pixels),
   as plan 21 did for Super Mario Bros. 3, or a manual check only.
2. **If the cause is a known gap** (DMC DMA timing, the overflow flag's dot): fix it here, or open its own plan.

## Tasks

- [ ] Trace the title frame: is the DMC playing, does its DMA or IRQ fall in the NMI handler or the delay loop, and how
      many cycles they take.
- [ ] Compare with the references (DMA, APU DMC, PPU sprite evaluation) and settle what the emulator gets wrong.
- [ ] Fix it test-first; check the gameplay splits too.
- [ ] Update `docs/test-roms.md` and the Known gaps row "Bee 52's mid-frame splits".

## Acceptance criteria

- [ ] Bee 52's title screen shows its credits; its play screens show no cut-out sky in the trunks (the user checks).
- [ ] Every timing changed is backed by a cited reference; the test ROMs that pass keep passing
      (`SLOW=1 RUBYOPT=--yjit bundle exec rake` green).

## References

- Tricky-to-emulate games (Bee 52) — https://www.nesdev.org/wiki/Tricky-to-emulate_games
- Sprite overflow games — https://www.nesdev.org/wiki/Sprite_overflow_games
- DMA — https://www.nesdev.org/wiki/DMA
- APU DMC — https://www.nesdev.org/wiki/APU_DMC
- PPU sprite evaluation — https://www.nesdev.org/wiki/PPU_sprite_evaluation
- PPU registers (PPUCTRL) — https://www.nesdev.org/wiki/PPU_registers
- Plans 22-23 (APU, DMC), 45 (sprite overflow timing), 46 (Camerica)
