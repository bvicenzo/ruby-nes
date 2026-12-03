# 46 — More boards: the discrete-logic mappers

**Status:** todo

**Depends on:** 41 (the ROM list names a ROM it cannot run; nothing in the core changed since plan 33)

## Goal

Run more of the NES's library by adding the small boards built from discrete logic (a latch or two, no ASIC), each a
few registers and a bank switch, in the shape `Mappers::Base` and `Mappers::BankWindows` already give the existing
boards (UxROM, CNROM, AxROM).

## Context

- **Supported today:** NROM (0), MMC1 (1), UxROM (2), CNROM (3), MMC3 (4), AxROM (7), iNES files (README, What is
  emulated). The ROM list shows any other board grey, with its reason (plan 37).
- **Candidates** (each to be read from its NESdev page before any spec, never from memory): GxROM / MHROM (66), Color
  Dreams (11), BNROM and NINA-001 (34, two boards behind one number, told apart by the CHR size), Camerica/Codemasters
  (71), and perhaps CPROM (13) and the UNROM 512 homebrew board (30).
- **Testing.** The project's rule: hardware facts from the pages; a test ROM when one exists (the "Holy Mapperel"
  suite covers several boards: its licence and fetch to be checked, as plan 02's manifest does for the others); a
  dump of the user's own when they have one (`local_rom:`).

## Scope

In: the boards chosen in decision 1, each with its spec from its page, its bus conflicts where the page says the board
has them, and a test ROM run when one exists; README's mapper list; the Known gaps rows a board leaves.

Out: boards with an ASIC (MMC2/MMC4 are plan 47; MMC5, VRC6/7, FME-7, Namco 163 later), expansion audio, NES 2.0
submappers beyond what decision 3 says.

## Open decisions

1. **Which boards.** Recommendation: 66, 11, 34 and 71 (the most games for the least code), then 13 and 30 if the
   pages and a test ROM make them as small.
2. **Bus conflicts.** Several of these boards have them (the written value ANDed with the ROM byte at the address).
   Recommendation: model them where the page says so, as UxROM's spec does, with a spec per board.
3. **NES 2.0.** Mapper 34's two boards, and 71's Fire Hawk variant, are told apart by NES 2.0 submappers or by
   heuristics. Recommendation: the page's heuristic (CHR size) for 34, the iNES header alone otherwise; NES 2.0 parsing
   is a plan of its own if needed.
4. **Test ROMs.** Recommendation: add Holy Mapperel to the manifest if its licence allows redistribution through the
   fetch task, as the other suites are.

## Tasks

- [ ] Read each chosen board's page; record the registers, banks, mirroring and bus conflicts in the plan, with quotes.
- [ ] Each board, TDD, on `Mappers::Base` / `BankWindows`; registered in the cartridge loader.
- [ ] Test ROMs added to the manifest and the slow suite, when licensed.
- [ ] README (mappers), `docs/architecture.md`, `docs/test-roms.md`.

## Acceptance criteria

- [ ] Each chosen board passes its test ROM (when one exists) and its specs; a game of the user's on it, if they have
      one, plays its first minutes.
- [ ] The ROM list no longer greys out those boards.
- [ ] `SLOW=1 RUBYOPT=--yjit bundle exec rake` green, `bench:frames` unchanged (NROM/MMC3 untouched), branch coverage
      of each new board, rubocop clean.

## References

- Mapper (the list of numbers and boards) — https://www.nesdev.org/wiki/Mapper
- GxROM — https://www.nesdev.org/wiki/GxROM
- Color Dreams — https://www.nesdev.org/wiki/Color_Dreams
- INES Mapper 034 — https://www.nesdev.org/wiki/INES_Mapper_034
- INES Mapper 071 — https://www.nesdev.org/wiki/INES_Mapper_071
- Bus conflict — https://www.nesdev.org/wiki/Bus_conflict
- Emulator tests (Holy Mapperel and others) — https://www.nesdev.org/wiki/Emulator_tests
- Plans 19 (UxROM, CNROM, AxROM), 20 (MMC1), 37 (the ROM list's reasons)
