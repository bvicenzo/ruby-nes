# 46 — More boards: the discrete-logic mappers

**Status:** done (2026-12-10)

**Depends on:** 41 (the ROM list names a ROM it cannot run; nothing in the core changed since plan 33)

## Goal

Run more of the NES's library by adding the small boards built from discrete logic (a latch or two, no ASIC), each a
few registers and a bank switch, in the shape `Mappers::Base` and `Mappers::BankWindows` already give the existing
boards (UxROM, CNROM, AxROM).

## Context

- **Supported today:** NROM (0), MMC1 (1), UxROM (2), CNROM (3), MMC3 (4), AxROM (7), iNES files (README, What is
  emulated). The ROM list shows any other board grey, with its reason (plan 37).
- **The user's dump on these boards:** `roms/Bee 52 (USA) (Unl).nes`, mapper 71, 64 KiB of PRG ROM, CHR RAM,
  horizontal mirroring, not the Fire Hawk variant. It "uses the sprite overflow flag ($2002.5)" (INES Mapper 071),
  timed since plan 45. A probe with a throwaway mapper 71 ran it 600 frames, its picture changing.
- **Testing.** The project's rule: hardware facts from the pages; a test ROM when one exists; a dump of the user's own
  when they have one (`local_rom:`). Holy Mapperel (Damian Yerrick, zlib licence) "Detects over a dozen mappers and
  verifies that all PRG ROM and CHR ROM banks are reachable, that PRG RAM and CHR RAM can be written and read back
  without error, and that nametable mirroring, IRQ, and WRAM protection work" (Emulator tests). Its supported boards
  include 001, 002, 004, 007, 011, 034 (BNROM) and 066 (its README), not 071 nor NINA-001. Its git repository holds
  only the source; the built ROMs are the release v0.02 asset, a 7-Zip archive of "over 8 MB of test ROMs". It reports
  on screen only: the mapper, the sizes and "The detailed code is 4 digits: WRAM, PRG ROM, IRQ, and CHR ROM/RAM.
  [...] Zero is normal; anything else reflects something unexpected."

## The boards, from their pages

- **GxROM, mapper 66** (GxROM): "CPU $8000-$FFFF: 32 KB switchable PRG ROM bank"; "PPU $0000-$1FFF: 8 KB switchable
  CHR ROM bank"; bank select at $8000-$FFFF laid out `xxPP xxCC` (PP: "Select 32 KB PRG ROM bank for CPU
  $8000-$FFFF", CC: "Select 8 KB CHR ROM bank for PPU $0000-$1FFF"); PRG RAM "None"; mirroring "Fixed H or V,
  controlled by solder pads"; bus conflicts "Yes" (the page is in "Mappers with bus conflicts").
- **Color Dreams, mapper 11** (Color Dreams): bank select at $8000-$FFFF laid out `CCCC LLPP` (PP: "Select 32 KiB PRG
  ROM bank for CPU $8000-$FFFF", LL: "Used for lockout defeat", CCCC: "Select 8 KiB CHR bank for PPU $0000-$1FFF");
  "The lockout defeat is not necessary for emulator implementation"; PRG RAM "None"; mirroring "Fixed H or V,
  controlled by solder pads"; submapper 0: "Bus conflict behavior unknown: default to "no bus conflicts" for safety",
  while "All commercially-released games are subject to bus conflicts (submapper 2)".
- **Mapper 34** (INES Mapper 034): "In the absence of valid submapper information, mapper 34 .NES files should be
  considered BNROM when the CHR-ROM size is 0-8 KiB, and NINA-001/NINA-002 when the CHR-ROM size is above 8 KiB."
  - **BNROM:** bank select at $8000-$FFFF, bits 1-0 the 32 KiB PRG bank at $8000-$FFFF; 8 KiB of CHR, unbanked (RAM
    or ROM); PRG RAM "None"; mirroring fixed by a solder pad; "The original BNROM board is always subject to AND-type
    bus conflicts".
  - **NINA-001:** $7FFD bit 0, the 32 KiB PRG bank; $7FFE bits 3-0, the 4 KiB CHR bank at PPU $0000; $7FFF bits 3-0,
    the 4 KiB CHR bank at PPU $1000; "CPU $6000-$7FFF: 8 KiB of unbanked PRG-RAM", the registers overlapping it (a
    write goes to the register and to the RAM); bus conflicts "No"; "Emulators should honor the respective iNES header
    bit" for mirroring.
  - Both: "The power-on value is undefined; games should have a reset vector and handler in all PRG-ROM banks."
- **Camerica/Codemasters, mapper 71** (INES Mapper 071): "largely a clone of UNROM"; $C000-$FFFF laid out `xxxx PPPP`,
  the 16 KiB PRG bank at $8000-$BFFF, $C000-$FFFF "Fixed to last bank"; "CHR capacity: 8 KiB RAM"; "Subject to bus
  conflicts: No"; a mirroring register at $8000-$9FFF, `xxxM xxxx`, single-screen, present only on Fire Hawk, which
  "only writes this register at the address $9000", while "Micro Machines and Ultimate Stuntman write $00 to $8000 on
  startup"; "FCEUX begins all games with fixed mirroring, and applies single screen mirroring only once $9000-9FFF is
  written, ignoring writes to $8000-8FFF"; the CIC stun latch at $E000-$FFFF "is mostly unimportant for emulation
  purposes".

## Scope

In: GxROM (66), Color Dreams (11), BNROM and NINA-001 (34) and Camerica (71), each with its spec from its page, its
bus conflicts as decision 2 says; Holy Mapperel in the slow suite through a fork of the user's; README's mapper list;
the Known gaps rows the boards and the old boards' Holy Mapperel runs leave.

Out: CPROM (13) and UNROM 512 (30); boards with an ASIC (MMC2/MMC4 are plan 47; MMC5, VRC6/7, FME-7, Namco 163
later), expansion audio, NES 2.0 submappers; fixing an old board Holy Mapperel fails (decision 8).

## Decisions

Settled with the user on 2026-12-09.

1. **Boards: 66, 11, 34 (BNROM and NINA-001) and 71.** CPROM (13) and UNROM 512 (30) stay out: no test ROM covers
   them, and UNROM 512 saves to flash.
2. **Bus conflicts: AND-type on GxROM and BNROM only among the new boards**, through a private `Base` method CNROM
   uses too. None on Color Dreams (the page's advice for submapper 0, which an iNES 1.0 header means; Free Fall's
   prototype breaks under them and the commercial games write where the ROM holds the same value), NINA-001 and
   mapper 71 ("No"). Supersedes architecture decision 47 ("CNROM only").
3. **NES 2.0 is still not read.** Mapper 34 picks its board by the CHR size, the page's heuristic. Mapper 71 follows
   FCEUX's rule, the one its page describes: the header's mirroring until a write to $9000-$9FFF, whose bit 4 then
   selects a single screen. Fire Hawk and the other games are served without a submapper. *Amended while
   implementing:* the plan first said writes to $8000-$8FFF and $A000-$BFFF are ignored, a misreading of the page's
   FCEUX note ("ignoring writes to $8000-8FFF" is about mirroring). The page lists the bank register at $C000-$FFFF
   only and says nothing of $8000-$BFFF outside $9000-$9FFF, while FCEUX (`src/boards/71.cpp`: any write outside
   $9000-$9FFF sets the bank), Nestopia (`NstBoardCamerica.cpp`: BF9093 maps the bank register on $8000-$BFFF too) and
   Mesen2 (`BF909x.h`) all select the bank there; so does this board.
4. **Holy Mapperel runs in the slow suite, from a fork of the user's.** `bvicenzo/holy-mapperel` is a public fork of
   `pinobatch/holy-mapperel` (the origin shown, the zlib LICENSE kept) with one commit adding the release v0.02 ROMs
   unmodified, in a folder of their own, and a README note on where they come from. The zlib licence allows it
   ("Permission is granted to anyone to use this software for any purpose [...] and to alter it and redistribute it
   freely"). The manifest gains a second collection with its own commit and sources, fetched file by file with its
   SHA-256 like the first, so neither the fetch task nor CI needs to open a 7-Zip archive.
5. **Register fields as the pages give them**, each bank wrapped by the memory size (plan 19, decision 5, as AxROM);
   every register starts at 0 (plan 19, decision 6; "The power-on value is undefined"). No new size check: the bank
   windows wrap, and 16 KiB of PRG ROM under 32 KiB banks shows twice.
6. **Mapper 71's bit 4 drives CIRAM A10**: 0 the lower screen, 1 the upper one. NESdev says only "Select 1 KiB CIRAM
   bank for PPU $2000-$2FFF", whose plain reading is this. *Amended while implementing:* Mesen2 (`BF909x.h`, `0x10`
   selects screen A) has it the other way, so the polarity follows FCEUX (`mirr = MI_0 + ((V >> 4) & 1)`) and Nestopia
   (`(data & 0x10) ? Ppu::NMT_1 : Ppu::NMT_0`), which agree with the page's reading. Only Fire Hawk writes it, and no
   dump of it is at hand to check.
7. **NINA-001's writes to $7FFD-$7FFF** catch the PPU up before switching CHR (`register_sync`), as writes to
   $8000-$FFFF do, and land in PRG RAM too.
8. **An old board Holy Mapperel fails is not fixed here**: a Known gaps row, and its result recorded in
   `docs/test-roms.md` instead of an example. Only the ROMs that pass join the slow suite. *Amended:* the plan listed
   MMC1, MMC3, UxROM and AxROM as candidates; UxROM and AxROM pass, and only MMC1's SNROM and MMC3 fail, on the WRAM
   digit (Known gaps: PRG RAM protection).

## Tasks

- [x] Fork `pinobatch/holy-mapperel` as `bvicenzo/holy-mapperel`; commit the release v0.02 ROMs unmodified with a
      README note on their origin; record the commit.
- [x] `TestRoms::Manifest` (and where the URLs are built): several collections, each with its commit, sources and
      files.
- [x] A reader of Holy Mapperel's on-screen result, with the interface `Blargg::Runner` expects of a report.
- [x] `Base`'s bus conflict, used by CNROM; then GxROM, Color Dreams, BNROM, NINA-001, mapper 34's choice and
      Camerica, TDD, registered in `Mappers::BOARDS`.
- [x] Holy Mapperel's ROMs for 11, 34 and 66, and those of the old boards that pass, as `slow: true` examples of
      `Blargg::Runner#run`. *Amended while implementing:* every build is NES 2.0, read as iNES 1.0, so builds that
      differ only in NES 2.0 fields run the same: the suite runs one passing build per iNES 1.0 header (13), and the
      manifest lists all 29 builds for the boards the emulator has, failing ones included, for `rake blargg:run`; each
      result is in `docs/test-roms.md`.
- [x] README (mappers), `docs/architecture.md`, `docs/GLOSSARY.md`, `docs/test-roms.md`.

## Acceptance criteria

- [x] `bvicenzo/holy-mapperel` exists, public, with the release v0.02 ROMs unmodified and the note on their origin;
      the manifest pins it at a commit.
- [x] Each new board passes its specs; 11, 34 (BNROM) and 66 pass Holy Mapperel in the slow suite.
- [x] Bee 52 plays its first minutes (the user checks); the ROM list no longer greys it out. *Amended:* it plays, the
      board's writes checked, but parts of its screens draw with the wrong pattern table: a mid-frame split lands
      late, left to plan 50. Plan 50 found the real cause: the dump's header declares horizontal mirroring for a
      game that needs vertical, corrected at load (decision 144).
- [x] `SLOW=1 RUBYOPT=--yjit bundle exec rake` green, `bench:frames` unchanged (NROM/MMC3 untouched), branch coverage
      of each new board, rubocop clean.

## What was done

- **Boards:** `Mappers::Gxrom` (66), `ColorDreams` (11), `Bnrom` and `Nina001` (34, picked by `Mapper34` from the CHR
  size), `Camerica` (71, FCEUX's mirroring rule); `Base#bus_conflict` (AND with the PRG ROM byte) on CNROM, GxROM and
  BNROM. NINA-001 overrides `cpu_write` for its registers over PRG RAM and catches the PPU up first.
- **Holy Mapperel:** the user's fork `bvicenzo/holy-mapperel` holds the release v0.02 unmodified; the test ROM manifest
  became a list of collections (`TestRoms::Collection`), each with its commit and sources, and lists the 29 builds
  for the boards the emulator has. `HolyMapperel::Report` reads its result line (four hexadecimal digits, through
  `NametableText`, which `Blargg::ScreenReport` uses too); `rake blargg:run` picks it. 13 builds, one per iNES 1.0
  header that passes, are slow examples; MMC1's SNROM (`4000`) and MMC3 (`2000`) fail the WRAM digit (Known gaps:
  PRG RAM protection).
- **Amended decisions:** 3 and 6 (mapper 71's bank decoding and screen polarity follow FCEUX and Nestopia, Mesen2
  having the screens the other way), and the task on Holy Mapperel's ROMs.
- **Bee 52** runs; what looked like late mid-frame splits went to plan 50, which traced it to the dump's mirroring.
- The benchmark is unchanged (mean within noise, same digests); architecture decisions 140-143.

## References

- Mapper (the list of numbers and boards) — https://www.nesdev.org/wiki/Mapper
- GxROM — https://www.nesdev.org/wiki/GxROM
- Color Dreams — https://www.nesdev.org/wiki/Color_Dreams
- INES Mapper 034 — https://www.nesdev.org/wiki/INES_Mapper_034
- INES Mapper 071 — https://www.nesdev.org/wiki/INES_Mapper_071
- Bus conflict — https://www.nesdev.org/wiki/Bus_conflict
- Mirroring (CIRAM A10) — https://www.nesdev.org/wiki/Mirroring
- Emulator tests (Holy Mapperel) — https://www.nesdev.org/wiki/Emulator_tests
- Holy Mapperel — https://github.com/pinobatch/holy-mapperel (README, LICENSE, release v0.02)
- Plans 02 (the test ROM harness), 19 (UxROM, CNROM, AxROM), 20 (MMC1), 37 (the ROM list's reasons)
