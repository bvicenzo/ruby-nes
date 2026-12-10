# 48 — Benchmarks remeasured

**Status:** done (2026-12-10)

**Depends on:** 47 (the last of the plans that change the hot path: 44's filter, 45's PPU, 46 and 47's boards; 47
left the PPU and the other boards untouched, plan 47 decision 1)

## Goal

Measure the emulator again, every workload under no JIT, YJIT and ZJIT, on the Ruby the project runs then, after plans
42-47 (a filter, a PPU fidelity pass, new boards), and say what they cost or gained since the last measures.
Then read a profile of Super Mario Bros. 3 and say, with numbers, where the time goes and whether a next optimization
plan is worth writing.

## Context

- **What exists.** `rake bench:cpu` (nestest, CPU only), `rake bench:variants` (the hot-path variants), `rake
  bench:frames[title]` (SMB3 world 1-1 with audio, plan 25), `rake bench:frontends[frames]` (the window unpaced, plan
  17) and `rake bench:profile[frames]` (vernier under YJIT). The first three append a dated table to
  `docs/benchmarks.md`; the last two print theirs.
- **The last measures.** The CPU, interpreter and ZJIT tables (up to plan 26, 2026-11-24) were taken on a Mac (Intel
  i5-8257U, macOS). The project now runs on a Linux laptop (Intel i7-1185G7), where only YJIT frames were measured:
  2026-11-25 (89-96 fps) and plans 45 and 46 (about 90-94 fps). Digests `f0903fbc59bf` / `10369a5b40df`.
- **No ZJIT on the Linux laptop.** Its Ruby 4.0.10 is mise's precompiled binary (`configure_args` with
  `--enable-yjit` only): `ruby --zjit` warns "built without ZJIT support" and runs the interpreter, which
  `CpuBenchmark::Configuration.current` would report as `interpreter`.
- **The core since plan 33.** Plan 45 found nothing in the core changed between plan 33 and plan 41; commit `f9273dc`
  (plan 41 done, 2026-12-01) is therefore the core the 2026-11-25 table measured, and plans 42-47 are what came after.
- **The tables' machine.** `append_report` reads the CPU's name with macOS's `sysctl`; on Linux the table says
  `x86_64-pc-linux`. The machine is written by hand in each section's text, as plan 39 did.

## Scope

In: Ruby 4.0.10 rebuilt from source with both JITs; the five rake tasks re-run on it, their tables appended; an A/B of
`f9273dc` against the plan's tree on the same machine and Ruby; the top of a vernier profile under YJIT and under
ZJIT, read and summarized; a short analysis section; a recommendation (an optimization plan, or none) recorded in the
plan.

Out: any change to the code (the `sysctl`-only machine name included). A regression found is reported and becomes a
plan of its own. The window with plan 41's screens: `bench:frontends` measures nestest only, measuring menus would
need code, and plan 37 already measured the browser's loop.

## Decisions

1. **Ruby 4.0.10 rebuilt from source with YJIT and ZJIT, replacing mise's precompiled binary in place.** Same
   version, path, shims and `mise.toml`; `mise settings set ruby.compile true` so later versions are compiled too, and
   `RUBY_CONFIGURE_OPTS="--enable-yjit --enable-zjit" mise install --force ruby@4.0.10`. The installed gems are listed
   before and reinstalled after, at the same versions. One `ruby --yjit bench/frame.rb` run on the precompiled binary
   first separates the change of build from the change of code. Reason: the plan needs ZJIT on the machine the project
   runs on, and `--jit=zjit` should work there too; one Ruby keeps the machine consistent.
2. **The change since the last measures is an A/B on this laptop:** a worktree at `f9273dc` against the plan's tree,
   `bench/frame.rb` (4 alternating rounds, 6 for YJIT after the review) and `bench/cpu.rb` (3 alternating rounds)
   under each of the three configurations. The Mac's tables are compared only as ratios between configurations.
   Reason: the earlier CPU, interpreter and ZJIT tables come from another machine, and the build changed too
   (decision 1); an A/B on one machine and one Ruby isolates plans 42-47.
3. **Same conditions:** on mains power, power-profiles-daemon's `performance` profile, the governor noted
   (`intel_pstate` `powersave`), nothing else heavy running; a table whose spread is above 3% is measured again.
   Applied as: the three rake tables were run in a second session, whose CPU and frame tables stay within 3.4%; a
   variants row above 3% that a conclusion rests on is measured again alone (YJIT's `interrupt_poll_inline`, 9.6%,
   then 3 alternating rounds under 1%); an A/B whose pairs disagree gets more rounds (YJIT's frames, 6 rounds).
   Re-running the whole variants table until every row of the 18 is under 3% would cost an hour for conclusions
   that do not change.
4. **ZJIT's options:** the defaults, so the tables compare; an extra row only if the release notes recommend an
   option, labelled as such. ZJIT's documentation (`doc/jit/zjit.md`) recommends none beyond `ruby --help`'s text, so
   the tables have no extra row; `--zjit-num-profiles`, probed because the statistics pointed at it, is reported apart
   as a probe.
5. **The ZJIT profile** comes from a script outside the repository running the same workload
   (`FrameBenchmark::Workload.from_files`) under `--zjit` and vernier, since `rake bench:profile` enables YJIT itself.
6. **Recommendation: an optimization plan, [plan 51](51-zjit-fallbacks.md), ZJIT's fallbacks.** YJIT needs nothing:
   SMB3 runs at about 148% of real time and the window at 60 fps. ZJIT, the study's other JIT, shows concrete
   fallbacks with numbers: the `super` on MMC3's pattern reads (12.9 million `invokesuper` per 660 frames), 63 million
   polymorphic `getivar`s, the interrupt poll's calls on every instruction (4.9% of its samples), and the profiling
   depth (`--zjit-num-profiles=50` is +13.5%). Reason: the project's point is learning the JITs, and each fallback
   is a small, measurable step with the digests as the safety net.

## Tasks

- [x] Record the machine, the kernel, the Ruby version, the governor and the power profile.
- [x] Ruby rebuilt (decision 1); `bundle exec rake` and the slow suite green on it.
- [x] `rake bench:cpu`, `rake bench:variants`, `rake bench:frames`, `rake bench:frontends` (and the headless frame
      digests unchanged under every configuration: `f0903fbc59bf` / `10369a5b40df`).
- [x] The A/B of decision 2, its table in `docs/benchmarks.md`.
- [x] `rake bench:profile` and the ZJIT profile, their top 20 methods summarized.
- [x] An analysis section in `docs/benchmarks.md` § Findings: the change since the last measures per workload and JIT,
      and its cause where known.
- [x] The recommendation recorded here (`## Decisions`).

## Acceptance criteria

- [x] Ruby 4.0.10 built from source with YJIT and ZJIT, the gems reinstalled, the suite green on it.
- [x] Every table appended with today's date, the Ruby version and the machine; the frame digests unchanged under the
      three configurations.
- [x] The A/B of `f9273dc` against the tree, for CPU and frames under the three configurations, gives plans 42-47's
      cost in percent.
- [x] The analysis names the hottest methods under YJIT and ZJIT and the change since the last measure.
- [x] A next step decided: an optimization plan drafted, or a reason none is needed.

## What was done

- **Ruby:** mise's Ruby 4.0.10 rebuilt from source with `--enable-yjit --enable-zjit` (`ruby.compile` set globally),
  replacing the precompiled YJIT-only binary in place; the gems reinstalled at their versions; the fast and slow suites
  green on it (3916 and 4014 examples).
- **Tables:** `rake bench:cpu`, `bench:variants` and `bench:frames` in two sessions (the second quoted),
  `bench:frontends` printed and copied; the digests `f0903fbc59bf` / `10369a5b40df` unchanged under the three
  configurations. SMB3's frames: 26.9 / 88.7 / 70.8 fps; nestest 3.15 / 15.64 / 6.54 MHz.
- **A/B against `f9273dc`:** plans 42-47 cost at most 1-2% under YJIT (median -1.6% over 6 rounds) and nothing
  measurable without a JIT or under ZJIT.
- **Profiles:** one vernier profile per JIT, grouped by component (YJIT: PPU 68%, CPU 15%; ZJIT: PPU 50%, CPU 25%) and
  their top 20 methods; ZJIT's statistics (`invokesuper` on MMC3's pattern reads, polymorphic `getivar`s, call sites
  without profiles) and a probe of `--zjit-num-profiles` (+13.5% at 50); `interrupt_poll_inline` confirmed at about
  +15% under YJIT.
- **Next step:** plan 51 drafted (decision 6).
- **Review:** the YJIT A/B given 2 more rounds and its conclusion softened, the poll variant measured again alone, the
  groups and the method lists taken from the same profile, plan 51 extended to MMC2 and MMC4, architecture decision 13
  and a noise-proof acceptance; decision 3 amended (how the 3% rule was applied).

## References

- `docs/benchmarks.md` (the tables so far), plans 10, 25, 29, 30, 33 (the earlier optimizations), 45 (the core
  unchanged between plans 33 and 41)
- Cycle reference chart (60.0988 frames per second, the real-time reference) —
  https://www.nesdev.org/wiki/Cycle_reference_chart
