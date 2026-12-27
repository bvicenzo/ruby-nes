# 53 — ZJIT across boards

**Status:** done (2026-12-27)

**Depends on:** 52 (Ruby 4.1.0, the measures of several games in one process, decision 3)

## Goal

Make ZJIT keep its speed when one process runs games of different boards, without slowing YJIT, and then decide the
default JIT again. No hardware rule changes.

## Context

Plan 52 measured, on Ruby 4.1.0 (docs/benchmarks.md, Findings, plan 52):

- On one game ZJIT is about 39% faster than YJIT (SMB3's frames: 212 fps against 152).
- Zelda takes 4.38 ms a frame alone and 9.98 ms after 700 frames of SMB3 in the same process. YJIT stays at about 6 ms
  in both cases.
- In that second case ZJIT counts 27 289 `guard_type_failure` side exits a frame, each asking for a recompilation:
  exactly the calls of `Mappers::Base#cpu_read`. Zelda alone has none at that scale.
- The ROM browser's case (previews of several games, then one played) was simulated, not measured in the window.

**Hypothesis, not proved:** the guard that fails is the one on the board's class. `cpu_read` is defined only in
`Mappers::Base`, but its receiver is an `Mmc3`, an `Mmc1` and so on, and the code compiled for the first board seems not
to be compiled again for the second.

**First probes** (2026-12-27, prototypes in memory, one run each, digests unchanged; ms per frame):

| Case | ZJIT, as it is | ZJIT, option (a) | ZJIT, option (b) | YJIT |
|---|---|---|---|---|
| Zelda alone | 3.57 | 3.46 | 3.88 | 4.92 |
| Zelda after 700 frames of SMB3 | 9.07 | 3.64 | 8.82 | 5.04 |

Option (a) is the PRG read in an object of one class, called by `CpuBus`; (b) a copy of `cpu_read` in each board. That
(b) changes nothing points at the call site in `CpuBus#read`. A second cause may exist: after 120 frames of each of 6
games, with (a), Castlevania took 9.34 ms against 4.52 alone (12.56 as it is), SMB3 4.61 against 3.92 and Zelda 4.20
against 3.61; after one or two games Castlevania stayed between 4.3 and 5.8.

**The cause, traced** (`--zjit-trace-exits`, 10 585 samples, Zelda after 700 frames of SMB3): the guard that fails is
`GuardType(class_exact: Mappers::Mmc3)` at `@mapper.cpu_read` in `CpuBus#read`. The code compiled for SMB3's board
leaves at every read of Zelda's. After 300 frames of SMB3 instead of 700 it did not happen.

**A second cause, counted:** with `PrgMemory` in place the exits are gone (about 5 800 in a whole run of 6 games), but
Punch-Out!! after 6 games took 5.06 and 8.20 ms in two runs, against 4.12 and 3.99 alone. Once the process has seen
boards of four classes, the sends ZJIT makes generic (`send_polymorphic_fallback`) go from 7 445 to 27 727 a frame. The
difference is the PPU's pattern reads (240 lines of 84, 20 160 a frame): `@mapper.ppu_read` in `PpuBus#read`. A
prototype that reads them from an object of one class brings the count back to 7 483 and Punch-Out!! after the 6 games
to 4.23 ms (one run, digests unchanged).

## Scope

In:

1. **A reproducible measure:** `bench/frame.rb --before PATH` (repeatable, played in the order given) and
   `--before-frames COUNT` (700 by default), untimed games played in the process before the measured one.
2. **The diagnosis:** the failing guard located with `--zjit-trace-exits`, after SMB3 and after the 6 games.
3. **The fix:** one prototype at a time, measured, then kept or dropped.
4. **The PPU's pattern reads** (`ppu_read`), only if the trace points at them too.
5. **The default JIT:** measured again, the window with the ROM browser included, and decided by the user.

Out: the opcode dispatch's shape (plan 10), ZJIT's internal options on the command line (plan 51), changes to Ruby
itself.

## Decisions

1. **The fix's shape: `Mappers::PrgMemory`**, a single class for every board: the cartridge's memory as the CPU sees it
   (PRG ROM through its windows, PRG RAM on or off). The board builds and controls it; `CpuBus` asks the board for it
   once (`prg_memory`) and reads from it directly, so the calls per read stay the same. Writes still go to the board,
   which holds the registers. `Base#cpu_read` stays as a delegation, for `bus_conflict` and whoever holds a board. A
   copy of the method for each board was dropped: the probe above shows it changes nothing. **`Mappers::ChrMemory`** is
   the same for the PPU's pattern reads (decision 6): a board that reacts to them (MMC3, MMC2, MMC4) gives it a
   `watcher` instead of overriding `ppu_read`.
2. **A fix is kept when**, by the median of 6 alternating rounds, each game played after others under ZJIT takes at most
   10% longer than alone, YJIT loses under 2% (plan 45's budget), and the frame digests stay the same.
3. **ZJIT becomes the default when** it is faster than YJIT in every measured case, with no perceptible loss at
   start-up. The user decides, on those numbers.
4. **A Ruby built without ZJIT**, if ZJIT becomes the default: without `--jit`, the emulator runs under YJIT and warns;
   a JIT asked for by name that is missing stays an error (architecture decision 43). Also without `--jit`, a JIT Ruby
   was already started with (`RUBYOPT=--yjit`) stays, since Ruby cannot switch and nothing was asked (the user's
   decision, after the review).
5. **Save states made before this plan may stop loading** (the user's decision: the project has no other users, and
   their own states do not matter). No migration is written. `Saves::ConsoleState`'s fingerprint of the code's shape
   already refuses such a state ("saved by another version of ruby-nes"), so no file has to be deleted. Battery saves
   are the raw PRG RAM and must keep loading.
6. **A second cause is handled in this plan:** if a game after others still takes over 10% longer than alone, the exits
   are traced again and the next fix is decided with the user. `ppu_read`, whose call site also sees several classes, is
   the first candidate. It was the second cause, and the user chose to fix it here, with `ChrMemory`.
7. **ZJIT is the default JIT** (the user's decision, 2026-12-27, on the numbers in docs/benchmarks.md). The test suite
   and CI keep running under YJIT, which runs the slow suite in half the time.
8. **Castlevania's loss under YJIT is accepted** (the user's decision, 2026-12-27), an exception to decision 2's 2%: 2.4
   to 8% in four sessions, about 6.2 ms a frame against 5.9. Its cause was not found; what was ruled out is in
   docs/benchmarks.md.
9. **Save states load after a restart again.** Checking the acceptance criterion showed that no state did, since plan
   50: the code's fingerprint took the constants as `inspect` writes them, and `Cartridge::Loader::HEADER_CORRECTIONS`
   is an object, shown with its memory address, which changes at every run. `Saves::ConstantsDigest` now drops the
   address. The ROM browser's cached previews had the same fault.

## Risks

- **A limit of ZJIT's own:** if no reasonable change on the project's side avoids the exits, the plan ends with YJIT as
  the default and the cause documented.

## What was done

- `bench/frame.rb --before PATH --before-frames COUNT` plays other games in the process before the measured one.
- The CPU and PPU buses read the cartridge from `Mappers::PrgMemory` and `Mappers::ChrMemory`, one class each for every
  board (architecture decision 152). MMC3, MMC2 and MMC4 watch the PPU's reads as `ChrMemory`'s `watcher`.
- Under ZJIT a game after others is at most 2.5% slower than alone, and ZJIT beats YJIT in every measured case. YJIT
  stays within 1% but for Castlevania (decision 8).
- ZJIT is the default JIT (architecture decision 153).
- Save states load after a restart again (decision 9).

## Tasks

- [x] The benchmark's option (TDD) and the baseline, under both JITs.
- [x] The exit trace, and the cause recorded in this plan.
- [x] The prototype, its measure and its verdict.
- [x] The kept fix implemented (TDD), and what depends on the read moved with it: the save states' dump without the ROM
      (`Base#marshal_dump`, `#reattach_rom`), the `memory_string` and `memory_io_buffer` variants of `bench/cpu.rb`
      (which still read `@prg_ram_present`, a variable that no longer exists), `spinel/sig/nes.rbs`.
- [x] The measures again, the window with the ROM browser included; the default JIT decided and, if it changes, decision
      4 implemented (TDD).
- [x] The Findings in `docs/benchmarks.md`; decision 151 and, if a trap was found, § Hot paths in
      `docs/architecture.md`; the README and the index.
- [x] The fingerprint of the code without memory addresses (TDD, decision 9).

## Acceptance criteria

- [x] The cause is shown by the trace, not deduced.
- [x] Every attempt is measured and recorded, kept or not.
- [x] Digests unchanged; `SLOW=1 RUBYOPT=--yjit bundle exec rake` green.
- [x] Save states made after the change save and load; a state from before is either loaded or refused with its message,
      never a crash. Battery saves from before load.
- [x] The default JIT decided by the user and recorded.

## How to test by hand

1. Open the ROM browser (ZJIT is the default) and move through several games, letting their previews run.
2. Play Super Mario Bros. 3 for a minute, go back to the list and open The Legend of Zelda.
3. Check that picture and sound go on without stutter.
4. Save a state, close the emulator, open the game again, load the state, and check that the game goes on from there.
5. Open a game with a battery save from before the plan and check that its progress is there.
6. Repeat with `--jit yjit`.

## References

- `docs/benchmarks.md` § Plan 52 and § Plan 51
- `docs/architecture.md` § Hot paths, decisions 43 (the JIT at runtime), 148 (ZJIT's traps) and 151 (the default JIT)
- Plans 35 (save states), 37 (the ROM browser), 51, 52
- ZJIT's documentation: https://github.com/ruby/ruby/blob/master/doc/jit/zjit.md
