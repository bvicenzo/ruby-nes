# 48 — Benchmarks remeasured

**Status:** todo

**Depends on:** 47 (the last of the plans that change the hot path: 44's filter, 45's PPU, 46 and 47's boards; 47
left the PPU and the other boards untouched, plan 47 decision 1)

## Goal

Measure the emulator again, every workload under no JIT, YJIT and ZJIT, on the Ruby the project runs then, after plans
42-47 (a filter, a PPU fidelity pass, new boards), and say what they cost or gained since the 2026-11-25 tables.
Then read a profile of Super Mario Bros. 3 and say, with numbers, where the time goes and whether a next optimization
plan is worth writing.

## Context

- **What exists.** `rake bench:cpu` (nestest, CPU only), `rake bench:variants` (the hot-path variants), `rake
  bench:frames[title]` (SMB3 world 1-1 with audio, plan 25), `rake bench:frontends[frames]` (the window unpaced, plan
  17) and `rake bench:profile[frames]` (vernier under YJIT). Each appends a dated table to `docs/benchmarks.md`.
- **The last measures** are from 2026-11-25 (plans 35, 37 and 39): SMB3 at about 90-96 frames per second under YJIT,
  digests `f0903fbc59bf` / `10369a5b40df`. ZJIT has moved on since (it is the JIT under the most change in Ruby 4.0).
- **Not measured yet:** the window with the plan 41 screens (menus, the settings screen's tone), and ZJIT on the frame
  workload since plan 33.

## Scope

In: the five rake tasks re-run on the current Ruby, their tables appended; a short analysis section (what changed
since 2026-11-25 and why, per JIT); the top of a vernier profile, read and summarized; a recommendation (an
optimization plan, or none) recorded in the plan.

Out: any change to the code. A regression found is reported and becomes a plan of its own.

## Open decisions

1. **Same machine, same conditions.** The earlier tables were taken on the user's laptop. Recommendation: the same
   machine, plugged in, the performance governor noted in the section (`cat
   /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor`), nothing else heavy running; runs repeated until the spread
   is under 3%, as `bench/` already reports it.
2. **ZJIT's options.** Recommendation: the defaults, as before, so the tables compare; one extra row with any option
   the ZJIT release notes recommend, labelled as such.

## Tasks

- [ ] Record the machine, the Ruby version and the governor.
- [ ] `rake bench:cpu`, `rake bench:variants`, `rake bench:frames`, `rake bench:frontends` (and the headless frame
      digests unchanged: `f0903fbc59bf` / `10369a5b40df`).
- [ ] `rake bench:profile`, its top 20 methods summarized.
- [ ] An analysis section in `docs/benchmarks.md`: the change since 2026-11-25 per workload and JIT, and its cause where
      known.
- [ ] The recommendation recorded here (`## Decisions`).

## Acceptance criteria

- [ ] Every table appended with today's date and the Ruby version; the frame digests unchanged.
- [ ] The analysis names the hottest methods under YJIT and ZJIT and the change since the last measure.
- [ ] A next step decided: an optimization plan drafted, or a reason none is needed.

## References

- `docs/benchmarks.md` (the tables so far), plans 10, 25, 29, 30, 33 (the earlier optimizations)
- Cycle reference chart (60.0988 frames per second, the real-time reference) —
  https://www.nesdev.org/wiki/Cycle_reference_chart
