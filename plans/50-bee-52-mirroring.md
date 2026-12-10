# 50 — Bee 52's mirroring: correcting a known bad header

**Status:** done (2026-12-10)

**Depends on:** 46 (Bee 52 runs on `Mappers::Camerica`)

## Goal

Bee 52 (the user's dump, mapper 71) draws parts of its screens with the wrong graphics. Find out why and fix it, with a
cited reference.

The plan was written as "Bee 52's mid-frame splits", on the guess that a PPUCTRL split landed late (DMC timing, the
sprite overflow flag). Its first task, tracing the title frame, disproved the guess: the cause is the dump's header,
which declares horizontal mirroring for a game that needs vertical. The plan was renamed and rewritten after that
trace (2026-12-10).

## Context

What the plan 46 probes saw while the user tried the game:

- The title screen's top lines were garbled.
- In play, rectangles of sky with clouds cut into the tree trunks.

The plan 50 probes were scripts in a scratchpad, not in the repository. The reference is a recording of the real game
that the user made from a YouTube video.

- **The split timing is by design, not late.**
  - The delay loop between the vblank PPUCTRL write (`$98`, background at `$1000`) and the switch to `$88` is
    `JSR $C810` with X = `$21`, Y = 6: plain DEX/DEY, 6,582 cycles, with no DMC DMA in that frame.
  - At boot the game measures the video system (`$CA25-$CA50` counts loop iterations between two vblanks: Y = `$09` is
    NTSC, `$0A` is PAL; bit 6 of `$07FE`). On PAL it adds a second loop (`$E7C9`).
  - On both systems the switch lands in an empty nametable row (scanline 53 NTSC, about 64 PAL). No timing fix could
    move it above the credits' rows.
- **The DMC decides nothing here.** The game never reads `$4015`, and it plays its samples without the DMC IRQ.
- **The cause is the nametable mirroring.**
  - At frame 329 the game writes 1,792 bytes from `$2000` (running into `$2400`), and mid-frame it selects nametable 1
    (`PPUCTRL $89`). It expects two distinct nametables side by side: vertical mirroring.
  - The dump's header (byte 6 = `$70`) declares horizontal mirroring, so `$2400` overwrites `$2000`:
    - on the title, the credits text overwrites the "CAMERICA presents" logo at the top;
    - in play, the cloud rows overwrite the trunks.
- **The decisive check:** a probe that forced vertical mirroring on the board showed "CAMERICA presents" on the title
  and whole trunks with the clouds behind them in play, as in the recording of the real game.
- **The NESdev's other notes are already met.** Bee 52 "needs accurate DMC timing and relies on PPUSTATUS bit 5 (sprite
  overflow) as well. Also updates the color palette mid-frame" (Tricky-to-emulate games). With the mirroring corrected,
  the title and the first stage match the recording.

## Decisions

1. **A header correction table, applied when an image is loaded.**
   - The key is the CRC32 of the image's PRG ROM and CHR ROM, without the header, the key Mesen2 uses.
   - The table starts with one entry: Bee 52, `6C93377C`, mirroring vertical.
   - Only iNES 1.0 headers are corrected: a NES 2.0 header states its fields explicitly, and Mesen2 consults its
     database only "if(!romData.Info.IsNes20Header)" (*amended after the review*).
   - Mesen2 also hashes any bytes after the CHR ROM, which the Loader drops; the keys differ only for files with such a
     tail, and no dump in the table has one.
   - Reason: the dump's data is right (its CRC32 is Bee 52's, board CAMERICA-BF9093); only the header bit is wrong.
     Emulators correct known headers by checksum.
   - Rejected: no code at all, with the user patching byte 6 of the file. Any other copy with the same header would
     stay broken.
2. **The check:**
   - a fast `local_rom:` example of `Cartridge::Loader`: Bee 52 loads with vertical mirroring;
   - the user's visual check against the recording.

   No slow console example: the mirroring itself is already specified on the boards and the nametables.
3. **No notice when a correction applies.** Mesen2 corrects silently, and the scope stays minimal.

## Tasks

- [x] Trace the title frame: is the DMC playing, does its DMA or IRQ fall in the NMI handler or the delay loop. It does
      not; the cause is the mirroring.
- [x] `Cartridge::HeaderCorrections`:
  - [x] built with the table (default `KNOWN_DUMPS`);
  - [x] `#apply(header, prg_rom:, chr_rom:)` returns the header unchanged when the CRC32 is not in the table, and the
        header with the entry's fields replaced when it is;
  - [x] specified with a synthetic table, with no ROM.
- [x] `Cartridge::Loader.from_bytes` passes the header through the corrections, with a `local_rom:` context for Bee 52.
- [x] `docs/architecture.md`:
  - [x] a decision for the correction table;
  - [x] the Known gap "Bee 52's mid-frame splits" removed.
- [x] `docs/test-roms.md`: the Bee 52 paragraph.
- [x] `docs/GLOSSARY.md`: CRC32, if missing.

## Acceptance criteria

- [x] `Cartridge::HeaderCorrections` and `Cartridge::Loader` pass their specs, with full branch coverage and rubocop
      clean.
- [x] Bee 52 loads with vertical mirroring. Its title shows "CAMERICA presents" and its first stage shows whole trunks
      (the user checks, against the recording).
- [x] `SLOW=1 RUBYOPT=--yjit bundle exec rake` green (3,948 examples, 0 failures). No test ROM changes: none has that CRC32.

## What was done

- **The trace:**
  - the split timing is by design, and the DMC plays no part;
  - the dump declares horizontal mirroring, but the game needs vertical;
  - a probe that forced vertical matched the recording of the real game.
- **`Cartridge::HeaderCorrections`** (new):
  - a table of known dumps, keyed by the CRC32 of the PRG ROM followed by the CHR ROM, as in Mesen2;
  - it corrects iNES 1.0 headers only;
  - one entry: Bee 52, vertical.
- **`Cartridge::Loader`** applies the corrections:
  - a synthetic example (`stub_const` on the table) proves the wiring in CI;
  - a `local_rom:` example loads the user's Bee 52 with vertical mirroring.
- **Review fixes:**
  - the NES 2.0 condition;
  - the citation of Mesen2's loader;
  - `Cartridges.build` takes `nes2:`;
  - named constants.
- **Out-of-scope text fixes:**
  - plan 46's decision 8 amended: UxROM and AxROM pass Holy Mapperel;
  - a long comment line in `Mappers::Base` wrapped.
- **Docs:**
  - architecture: decision 144 and its layout row; the Known gap removed;
  - test-roms: the Bee 52 paragraph;
  - glossary: the CRC row.
- The user checked the title and stage 1 against the recording.

## References

- **Mesen2's game database, Bee 52's row** (13th field, Mirroring; `v` is vertical):
  `6C93377C,NesNtsc,CAMERICA-BF9093,BIC-64,BF9093,71,64,0,8,0,0,0,v,1,,0,,`
  — https://raw.githubusercontent.com/SourMesen/Mesen2/master/UI/Dependencies/MesenNesDB.txt
- **Mesen2's loader**, the key and the NES 2.0 condition:
  `romCrc = CRC32::GetCRC(buffer, romFile.size() - bytesRead);`, `romData.Info.Hash.PrgChrCrc32 = romCrc;`,
  `if(!romData.Info.IsNes20Header) {` — https://raw.githubusercontent.com/SourMesen/Mesen2/master/Core/NES/Loaders/iNesLoader.cpp
- **Mesen2's decoding of that field:** `case 'v': romData.Info.Mirroring = MirroringType::Vertical; break;`
  — https://raw.githubusercontent.com/SourMesen/Mesen2/master/Core/NES/GameDatabase.cpp
- **INES Mapper 071**, mirroring: "Hardwired H or V (most) or mapper controlled 1-screen (Fire Hawk)"
  — https://www.nesdev.org/wiki/INES_Mapper_071
- **Other databases, which disagree:**
  - NES Directory, Bee 52 (USA): "Mirroring: Horizontal" — https://nesdir.github.io/6C93377C_USA.html
  - Bigass NES Mapper List: "Bee 52 … V Camerica (71)", from a list that warns "the mirroring info given isn't always
    to be trusted" — https://tuxnes.sourceforge.net/nesmapper.txt

  The recording of the real game settles it: vertical.
- **iNES, flags 6 bit 0** — https://www.nesdev.org/wiki/INES
- **Mirroring** — https://www.nesdev.org/wiki/Mirroring
- **Tricky-to-emulate games (Bee 52)** — https://www.nesdev.org/wiki/Tricky-to-emulate_games
