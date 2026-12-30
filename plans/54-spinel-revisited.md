# 54 — Spinel revisited

**Status:** done (2026-12-29)

**Depends on:** 26 (the Spinel experiment), 52 (Ruby 4.1), 53 (ZJIT across boards, the default JIT)

## Goal

Repeat plan 26's experiment with what changed since: Ruby 4.1.0, ZJIT as the default JIT, the emulator's own code
(plans 27-53) and three Spinel releases. Answer three questions: is Spinel still faster than CRuby's best JIT, which of
the bugs in `docs/spinel.md` still exist, and how far does the window get now.

## Context

Plan 26 measured Spinel 2026.10.25 on an Intel Mac under Ruby 4.0.9: 179 frames per second on Super Mario Bros. 3 with
type seeds and wrapping integers, 2.75 times YJIT. Those numbers can't be compared with new ones: the machine, the Ruby
and the emulator's code are all different now.

### What a probe found (2026-12-28)

Spinel 2026.10.25, 2026.12.22.1 (the latest release) and `master` at `f54cc291`, built on Linux (i7-1185G7, gcc
16.2.1), compiling the code of commit `7895e31` with `--rbs spinel/sig --int-overflow=wrap`.

Super Mario Bros. 3, frames per second, two short rounds, one program at a time. The rounds vary a lot, so this is a
lead and not a result:

| Configuration | Round 1 | Round 2 |
|---|---|---|
| ZJIT | 225.5 | 178.8 |
| Spinel 2026.10.25 | 179.2 | 172.5 |
| YJIT | 158.8 | 126.0 |
| Spinel 2026.12.22.1 | 115.3 | 111.8 |

- **The latest release is slower than the one plan 26 pinned**, by about 35%, on the same source and flags. Cause
  unknown.
- **ZJIT was ahead of both releases.** The CPU workload (nestest) was not measured.
- The frame and audio digests are CRuby's in the four configurations (`f0903fbc59bf` / `10369a5b40df`).
- The seeds plan 53 added (`Mappers::PrgMemory`, `Mappers::ChrMemory`) compile with both releases.

The bugs numbered in `docs/spinel.md` § Stage C:

| # | What | 2026.12.22.1 | `master` |
|---|---|---|---|
| 1 | `fetch` with a block that reads an outer local | refused, now in 5 lines: it takes a class of the program with a `fetch` of its own | fixed (matz/spinel#18898) |
| 2 | `RubyVM` in `CommandLine::Jit` produces C that doesn't compile | not reached | not seen among the C errors |
| 3 | `OptionParser#on` raises `argument type given twice` | not tested | not tested |
| 4 | `require` of a constant built by `File.expand_path` | not resolved: `LoadError` at run time, or refused inside a method | the same |
| 5 | `Kernel.method(:sleep)` | refused | refused |
| 6 | `Gem::Specification` | exists, with no gems: `Gem::MissingSpecError` | the same |
| 7 | `@source.width` in `Frontends::Viewport` | not reached | not reached |

New ones:

- **2026.12.22.1** crashes (segmentation fault) compiling `exe/ruby-nes` with `--defer-refusals`, after repeating bug
  1's refusal in its `optparse` package 18,745 times. In that program it also refuses `latch.load` in
  `Ppu::DataPort#read`, which it compiles in `spinel/frames.rb`.
- **`master`** defers two calls of `find` on a class (`Settings::Bindings`, `CommandLine::Options`), then writes C
  that doesn't compile for `Pause::Screen#slots` (a `sp_Proc *` assigned to an integer). `spinel/frames.rb` compiles,
  but the binary stops at start-up with `comparison of String with 1 failed (ArgumentError)`.

## Scope

In:

1. **Tools.** `rake spinel:fetch` takes the release to build, the pinned one by default, each in a directory of its
   own under `tmp/spinel/`. `rake bench:spinel` measures the releases that are built side by side, each row naming its
   release, and its titles no longer say "Plan 26". What the tasks decide moves to classes with specs:
   - `SpinelBenchmark::Release`: a release's archive, directory and compiler, whether it is built, and the built ones
     from the oldest to the newest;
   - `SpinelBenchmark::Build`: a release with a set of compiler flags, the row it is named by, its command and binary;
   - `BenchmarkMachine.name`: the processor's name on macOS and on Linux, where the reports gave only the host triple.
2. **The measurement.** nestest and Super Mario Bros. 3 with no JIT, under YJIT and ZJIT, and compiled by 2026.10.25
   and 2026.12.22.1, each without seeds, with them, and with them and wrapping integers.
3. **The slowdown.** Find the release it came with (2026.11.29 lies between the two), profile the slow binary, and try
   to win the speed back with type seeds or compiler flags, `--jobs=1` first (§ Design notes).
4. **The bugs.** Test the seven again and reduce the new ones to small programs.
5. **The window.** Record how far `exe/ruby-nes` gets, on the release and on `master`.
6. **The documents.** `docs/spinel.md` rewritten for the new release, keeping plan 26's results as history;
   `docs/benchmarks.md`; the README; the index and its backlog.

Out:

- Any change to `lib/`.
- Working around Spinel's bugs to open the window, and a `bin/ruby-nes` (decision 2).
- Filing issues in Spinel's repository (decision 3).
- Spinel in CI (as in plan 26).

## Decisions

Settled with the user on 2026-12-28:

1. **The pinned release becomes 2026.12.22.1**, even if slower, with 2026.10.25 measured next to it: it separates what
   Spinel changed from what the machine and our code changed. `master` moves by the hour, so it only serves to check
   whether a bug is already fixed, always naming its commit.
2. **The window is only recorded.** `exe/ruby-nes` compiles with neither the latest release nor `master`, so
   workarounds would be written against a moving target.
3. **Bug reports are drafted, not filed.** Each goes to `docs/spinel.md` ready to file; filing them is the user's call.
4. **A compiler flag that wins speed back becomes a fourth build** of both releases. The rows with the default flags
   stay in the tables: they are what Spinel gives with no tuning. None did: `--jobs=1` gave 2% with the old seeds, and
   about 5% with the new ones, the size of the noise, so there is no fourth build.
5. **The reports name the processor** on Linux too, from now on. The old sections of `docs/benchmarks.md` stay as they
   are.

Taken while implementing, and confirmed by the user with the code on 2026-12-29:

6. **The seeds now type the instance variables** of the console, the CPU, the PPU, their buses and the cartridge's
   memories, not only the devices' signatures (§ The slowdown). The APU's and the boards' are left out: seeding them
   too gained nothing measurable on the pinned release.
7. **A spec holds the seeds against real objects** (`TypeSeeds`, `spec/spinel/type_seeds_spec.rb`), which the plan
   didn't foresee. Spinel trusts a seed about what it can't see and ignores one that names nothing, so a wrong or stale
   one would go unnoticed; the spec found a false one on its first run (`Console@audio_sample_rate` is nil without
   audio). It parses the file with the `rbs` gem, already in `Gemfile.lock` through `irb` and now named in the
   `Gemfile`.

## Design notes

- **Order of the measurements.** Rounds alternate the configurations, and the verdict rests on their medians, not on
  one pass of the rake table (plan 52, decision 2). Nothing else runs meanwhile: the probe's builds in parallel cut a
  binary's speed to a third.
- **Looking for the slowdown**, cheapest first:
  1. `--jobs=1` on both releases. Spinel compiles the generated C in several units once it reaches 4 MB, and the C
     compiler no longer inlines across them. The probe's builds of `frames.rb` point there: both took about 1m45 of
     wall time, but the new release spent 4m01 of processor time against 1m35, and its binary holds 4.7 MB of code
     against 2.0 MB.
  2. The three builds of each release: does it come with the seeds, or with wrapping?
  3. 2026.11.29.
  4. `spinel --profile` and `perf` on both binaries, counting the samples in `sp_poly_*` (boxed values, plan 26's
     cause), then `--warn-widen` and `--warn-boxed-builtin` on what the profile names. (`perf` isn't installed here; a
     small sampling library loaded with `LD_PRELOAD` took its place.)
- **Building takes long.** A release needs 22 to 43 minutes of processor time here, against about 2 minutes in all on
  the Mac: the task's description must say so, and releases are built one at a time with all the cores.
- **`tmp/spinel` changes layout**, from the build itself to one directory per release. `GIT_CEILING_DIRECTORIES` must
  still stop git below this repository (`docs/spinel.md` § Building Spinel).

### The slowdown

- **Confirmed:** 111.9 frames per second against 174.5 (-35.9%), medians of 6 alternating rounds, with the seeds of
  plan 53 and wrapping integers. Without seeds, 105.3 against 125.8 (-16%, 6 rounds).
- **`--jobs=1` is not the cause.** It takes the new release to 114.4 (+2%) and changes nothing on the old one, which
  never splits this program.
- **It came in two steps** (6 rounds, the old seeds): 176.0 frames per second with 2026.10.25, 134.7 with 2026.11.29,
  114.7 with 2026.12.22.1. 2026.11.29 also emulates the game wrongly.
- **The second step's cause is a rule** that drops an `Integer` seed of a parameter or a return value when a boxed value
  may reach it (`seed_int_box_gives_way` in `src/analyze_rbs.c`; it isn't in 2026.11.29, and still is in `master`),
  since the box may hold an integer past 64 bits. The release with only that rule switched off reaches 132.4, against
  117.1 with it in the same rounds. `--strict-rbs` lists the seeds contradicted.
- **The first step's cause wasn't found.** Ruled out: `--jobs=1` and the rule above. What is left to try is a bisection
  of Spinel's commits between 2026.10.25 and 2026.11.29.
- **The way back:** `Integer`, boolean and object seeds of instance variables hold, and typed state leaves fewer boxes
  to reach a signature: 318.5 frames per second, against 350.1 on the old release and 218.4 under ZJIT. The 9% left
  between the releases isn't the rule either: switching it off gains nothing with the new seeds.

## What was done

- `rake spinel:fetch[release]` builds a release in a directory of its own, 2026.12.22.1 by default, and
  `rake bench:spinel` measures every built one (`SpinelBenchmark::Release`, `SpinelBenchmark::Build`,
  `BenchmarkMachine`).
- **Is Spinel still faster than the best JIT? Only with the new seeds:** 318.5 frames per second against ZJIT's 218.4,
  and 105.3 without seeds. On nestest, 28.17 MHz against 23.03.
- **The bugs:** some fixed or changed, others still there and six new, each with its state on 2026.12.22.1 and on
  `master` in `docs/spinel.md`, with two issues drafted and none filed.
- **The window:** neither the release nor `master` gives an executable.
- **Left open:** the first step of the slowdown, between 2026.10.25 and 2026.11.29.

## Tasks

- [x] `SpinelBenchmark::Release`, `SpinelBenchmark::Build` and `BenchmarkMachine.name`, with their specs.
- [x] `rake spinel:fetch[release]` and `rake bench:spinel` over several releases.
- [x] The tables in `docs/benchmarks.md`, and the verdict's alternating rounds.
- [x] The slowdown's cause, or what was ruled out.
- [x] The seeds of `spinel/sig/nes.rbs` revised, if they win speed back.
- [x] The seven bugs tested again; the new ones reduced.
- [x] The window, as far as it goes.
- [x] `docs/spinel.md`, the README, `plans/README.md` and `docs/architecture.md` (its layout table names `tmp/spinel`).

## Acceptance criteria

- [x] `rake spinel:fetch` was run with the default release and with a given one.
- [x] `docs/benchmarks.md` has the tables of both programs under every configuration of scope 2, all from this machine
      and the same commit.
- [x] Every compiled binary matches CRuby: the whole nestest trace, and Super Mario Bros. 3's frame and audio digests.
- [x] The slowdown between the releases is confirmed or refuted by alternating rounds; if confirmed, its cause is
      documented, or else what was tried and ruled out. `--jobs=1` is measured on both releases.
- [x] `docs/spinel.md` gives each bug, the old and the new, its state on the pinned release and on a named commit of
      `master`, with a small reproduction or a note that none was found.
- [x] `docs/spinel.md` answers in its conclusion whether Spinel is still worth it next to ZJIT.
- [x] `lib/` is unchanged, and `bundle exec rake` is green.

## How to test by hand

1. `bundle exec rake -T spinel` shows `spinel:fetch[release]` and the pinned release.
2. `bundle exec rake spinel:fetch` builds it in `tmp/spinel/2026.12.22.1` and prints its version.
3. `bundle exec rake bench:spinel` appends two tables to `docs/benchmarks.md`, a row per release and set of flags, every
   digest the same.
4. Rename an instance variable in `spinel/sig/nes.rbs` and run `bundle exec rspec spec/spinel/type_seeds_spec.rb`: it
   fails, naming the variable.

## References

- Spinel — https://github.com/matz/spinel; the release notes of 2026.11.29, 2026.12.22 and 2026.12.22.1; its
  `docs/limitations.md`, `docs/rbs-extract.md`, `docs/profiling.md` and `docs/FFI.md`
- https://github.com/matz/spinel/issues/18898 (bug 1)
- `docs/spinel.md` and plan 26
- `docs/benchmarks.md` § Plans 26, 52 and 53
