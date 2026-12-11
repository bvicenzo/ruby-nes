# 51 — ZJIT's fallbacks

**Status:** done (2026-12-11)

**Depends on:** 48 (the measures, the ZJIT statistics and the Ruby built with both JITs)

## Goal

Remove, one by one, the places where ZJIT leaves its compiled code on the frame workload (side exits) or falls back to
the interpreter's generic paths, and measure each change under ZJIT and YJIT. It is a study of ZJIT: YJIT already
runs Super Mario Bros. 3 at about 148% of real time, so a change is kept only if it helps ZJIT without slowing YJIT,
and the frame digests stay the same. No hardware rule changes.

## Context

Plan 48 measured, on the user's Linux laptop with Ruby 4.0.10 built with both JITs, 88.7 fps under YJIT and 70.8
under ZJIT for SMB3's frames, and 15.64 against 6.54 emulated MHz on nestest. `ruby --zjit --zjit-stats bench/frame.rb
--warm-up-frames 600 --frames 60 --runs 1` counted, over 660 frames (docs/benchmarks.md, Findings, plan 48):

- 12.9 million `invokesuper` not optimized: `Mappers::Mmc3#ppu_read` (and `#ppu_write`) watch A12, then `super`, once
  per pattern fetch. MMC2 and MMC4 do the same (`value = super`, then their latch; plan 47, architecture decision
  145). Whether the `super` itself costs ZJIT time is a hypothesis: the self samples moved from `Base#ppu_read` to
  `Mmc3#ppu_read` (YJIT 9.3% + 1.6%, ZJIT 1.4% + 6.6%), but the pair is a smaller share under ZJIT (8.0% against
  10.9%), so the shift may be attribution (what each JIT inlines) more than cost.
- 63.0 million `getivar` fallbacks, `not_monomorphic`, and 7.0 million `setivar` ones.
- 126.7 million dynamic sends whose call site had no profile (`send_without_block_no_profiles`):
  `--zjit-num-profiles=50` alone gives +13.5% (80.3 fps).
- 7.4 million side exits, 96.7% of them (7.2 million) `guard_type_failure`.
- The interrupt poll: `InterruptLines#pending` and `#acknowledge` are 4.9% of ZJIT's samples. `bench:variants`'s
  `interrupt_poll_inline` (plan 10's rules only) reads +16.1% under YJIT and +9.3% under ZJIT on nestest.
- 23.6 million `Integer#===` from the two-level `case` of `Cpu::Dispatch#execute`. Plan 10 settled that shape:
  a table of lambdas is +8.3% under ZJIT but -12.7% under YJIT.

What the refinement found (2026-12-10, same laptop and Ruby):

- **The side exits, located.** `--zjit-trace-exits --zjit-trace-exits-sample-rate=100` over 330 frames puts about 80%
  of them on one instruction: the `opt_not` of `!interrupt_disable_seen?` in `InterruptLines#pending`, which runs on
  every CPU step. ZJIT specializes `!` on the class its profile saw, `TrueClass` at boot (the I flag set), and the game
  then runs with I clear (`FalseClass`): the guard fails on almost every instruction and the rest of the method runs
  in the interpreter. The others: `opt_minus` in `Audio::LowPassFilter#filter` and `opt_plus` in
  `Audio::HighPassFilter#filter` (about 11%, Floats decaying below the flonum range, found later: decision 6),
  `opt_newarray_send` in `Ppu#next_sync_cycle` (about 3%, `[event_cycle, irq_cycle].min`, ZJIT's
  `unhandled_newarray_send_min`, which `Mappers::Base::NEVER` as an Integer did not remove: decision 5), and the
  `opt_not` of `!@occupied_tiles[...]` in `Ppu::Renderer#run_tile` (under 1%, true or false).
- **The `getivar`s are mostly unprofiled, not polymorphic.** Under `--zjit-num-profiles=50` the `getivar` fallbacks
  drop from 63.0 to 7.0 million, the `setivar` ones from 7.0 to 4.0 million, and the sends without a profile from 126.7
  to 54.3 million. ZJIT compiles a method after 30 calls from 5 profiled ones, at boot, and does not recompile it: a
  branch that did not run in those calls (most opcodes of `Cpu::Dispatch#execute`'s `case`, the code that runs only once
  rendering is on) has no profile, and its instance variable reads and sends go generic.

## Scope

In, each a step of its own, prototyped, measured and kept or dropped:

1. The side exits above.
2. A fast path in the interrupt poll when nothing can be pending, keeping every rule of plan 22.
3. The `super` on the pattern reads: MMC3, then MMC2 and MMC4 if MMC3's step is kept.
4. The profiling depth: an analysis of what `--zjit-num-profiles` shows, in the Findings, with no code change.

Out: changing the default JIT or the CLI's ZJIT options; the opcode dispatch's shape (plan 10's decision stands unless a
step changes YJIT's verdict); hunting the 7.0 million `getivar` fallbacks left under `--zjit-num-profiles=50` unless a
step finds them on the way; `Array#[]=`, `Float#+` and `Integer#>>` as ZJIT's C calls, unless a step finds a way out
that YJIT does not pay for.

## Decisions

1. **Acceptance per step.** At least 6 alternating rounds of `bench/frame.rb` under `--yjit` and `--zjit`, judged by
   the median. Each step is measured against the tree with the steps kept before it: a worktree at the base that
   receives their diff, so a step's gain is its own. No interpreter runs: the verdict does not depend on them. A step
   is kept when ZJIT's frames gain 3% or more, YJIT's lose under 2% (plan 45's budget), the digests (`f0903fbc59bf` /
   `10369a5b40df`) stay the same and the suite stays green. The poll's step also runs `bench/cpu.rb`, where nestest
   shows the poll better. Reason: plan 48's YJIT frame pairs swung from -2.4% to +6.7%, so a 1% bound cannot be
   decided in 4 rounds; `bench/frame.rb` has no `--variant`, so the A/B is between worktrees, as in plan 48.
2. **Finding the polymorphic `getivar`s.** Settled by the refinement's measure: most are reads in branches that had no
   profile, the same cause as the sends without one. The step is the analysis of scope item 4; the 7.0 million left
   under `--zjit-num-profiles=50` are out of scope. Reason: the cause is when ZJIT profiles, not the objects' shapes,
   and the biggest unprofiled site, the dispatch's `case`, is plan 10's settled shape.
3. **The `super` on the pattern reads: option (a).** `Mappers::Base` gets a private `chr_read(address)` with the two
   lines of today's `ppu_read`, and its public `ppu_read` becomes `alias_method :ppu_read, :chr_read` (one iseq, two
   names: no extra call for the other boards; the alias runs once, at load, which is no metaprogramming on the hot
   path). `Mmc3#ppu_read` and `Mmc2#ppu_read` call `chr_read` by name, a plain send instead of `invokesuper`; MMC4
   inherits MMC2's. `Mmc3#ppu_write` does the same with a private `chr_write`. Reason: (b), a watcher the base calls on
   every read, adds a call per pattern fetch to every board and redoes architecture decision 145; it is tried only if
   (a) is not kept.
4. **The interrupt poll's fast path comes after the side exits**, since step 1 changes `pending`. Its shape: one query
   on `InterruptLines` (tell, don't ask: `Cpu#step` asks one question, not its parts) answering whether `acknowledge`
   could do anything. It covers an NMI pending in `NmiDetector`, an IRQ line asserted by any source or released
   recently enough for a poll to still see it (`IrqLine#asserted_at?` answers true until `@released_cycle` is behind
   the poll), a held I (`@held_interrupt_disable` set), an early poll (`@early_poll_cycles` non-zero) and a skipped
   poll (`@skip_poll`). When it answers no, `acknowledge` would only reset what is already at rest. Plan 22's
   `cpu_interrupts_v2` and the slow suite prove no rule changed; architecture decision 13 (the poll kept out of
   `Cpu#step`; plan 10 measured inlining it at 0% to +6% under YJIT) is amended if the step is kept.
5. **The ZJIT traps become a hot-path rule** in `docs/architecture.md` § Hot paths, as plan 30's shift rule did for
   YJIT, for the kept steps only: no `!` on a value that is sometimes true and sometimes false (`if`/`unless` test its
   truth with no class guard), no Integer and Float mixed in one operation, no Float decaying below the flonum range.
   Amended at the end: `[a, b].min` with `Float::INFINITY` is not one; ZJIT 4.0 does not compile that `min` whatever
   the classes (`unhandled_newarray_send_min` stayed at 245 676 with `Mappers::Base::NEVER` an Integer), so the rule
   does not name it.
6. **The filters' silence floor** (step 1). An output below `Audio::SILENCE_FLOOR` = 2**-128 is exactly 0.0, an
   output on the floor is kept; a spec proves the filters allocate no object per sample once settled. Reason: under a
   held level the high-pass decays, and silence the low-pass, into Floats below the flonum range, each allocated and
   each a ZJIT guard failure; 2**-128 is far below one 16-bit step and keeps the high-pass's existing decay example
   positive.
7. **The poll at rest, 2b** (step 2, after its first form lost on frames). A probe found 98% of SMB3's polling steps
   coming from taken branches, which ended the rest; the user agreed to keep the rest through a branch. Ignoring the
   early poll at rest failed blargg's `5-branch_delays_irq` (an IRQ asserted later in the same instruction must still
   be seen one cycle early), so the early poll was tied to the step it belongs to (`poll_one_cycle_early(step_cycle)`,
   moved on by a stall). It passed every test ROM and ran 99% of SMB3's steps at rest, but gave +1.1% on frames:
   dropped by decision 1, as the user chose; the patch is not kept.
8. **Verdicts.** Step 1 kept (ZJIT +8.4%, YJIT +1.1%); steps 2, 2b and 3 dropped (ZJIT -1.9%, +1.1%, +2.3%), each
   recorded in `docs/benchmarks.md`; MMC2 and MMC4 unchanged, since MMC3's step was not kept. Architecture decision 13
   stands; decision 148 records step 1.

## Tasks

- [x] Baseline: `rake bench:frames`, `--zjit-stats` (default and `--zjit-num-profiles=50`) and `--zjit-trace-exits` at
      the plan's start.
- [x] Step 1, the side exits: `InterruptLines#pending`, the audio filters (a silence floor, TDD, decision 6),
      `LengthCounter#active?` and `LinearCounter#active?`, `Ppu::Renderer#run_tile`, `Mappers::Base::NEVER` an
      Integer; behaviour otherwise unchanged, covered by the existing specs. Kept as a whole (YJIT did not lose).
- [x] Step 2, the poll at rest: the query on `InterruptLines` (TDD) and its use in `Cpu#step`; then 2b (decision 7).
      Both dropped.
- [x] Step 3, the `super` on the pattern reads (decision 3): MMC3. Dropped, so MMC2 and MMC4 were left alone.
- [x] Step 4, the profiling depth: analysis in the Findings.
- [x] The ZJIT statistics and exit trace again at the end; the counters each kept step removed.
- [x] Findings in `docs/benchmarks.md`; the hot-path rule (decision 5) and architecture decision 148 for step 1;
      glossary entries for flonum and side exit.

## Acceptance criteria

- [x] Every step measured and its verdict recorded, kept or not.
- [x] Digests unchanged; `SLOW=1 RUBYOPT=--yjit bundle exec rake` green.
- [x] ZJIT's frames, statistics and exit trace before and after in `docs/benchmarks.md`, YJIT's within decision 1's
      bound.
- [x] The kept steps' ZJIT traps recorded in `docs/architecture.md` § Hot paths.

## What was done

- **Step 1, kept:** the poll's `!interrupt_disable_seen?` became `IRQ_VECTOR unless …`, the renderer's `!occupied` an
  `&&`, the counters' `active?` `@count != 0`, `Mappers::Base::NEVER` an Integer; the audio filters flush an output
  below `Audio::SILENCE_FLOOR` (2**-128) to exactly 0.0 (TDD, with an allocation spec). Side exits over 660 frames from
  7.4 to 0.47 million; SMB3's frames +8.4% under ZJIT, +1.1% under YJIT (A/B, 6 rounds); `rake bench:frames` 71.5 →
  76.6 fps under ZJIT, 85% of YJIT's speed.
- **Dropped:** the poll at rest (-1.9% on frames, +8% on nestest), its 2b form keeping the rest through branches with
  the early poll tied to its step (+1.1% frames, +7-9% nestest), MMC3's reads by name instead of `super` (+2.3%); their
  patches were not kept, their numbers are in `docs/benchmarks.md`.
- **Analysis:** the `getivar` fallbacks and the sends without a profile come from ZJIT profiling at boot, not from
  polymorphic shapes; `--zjit-num-profiles=50` gives +13.2%.
- **Docs:** the ZJIT trap rule in `docs/architecture.md` § Hot paths and decision 148, flonum and side exit in the
  glossary, the Findings and Results in `docs/benchmarks.md` (three `rake bench:frames` tables, the second with step 1
  quoted). `SLOW=1 RUBYOPT=--yjit bundle exec rake`: 4022 examples, 0 failures.

## References

- `docs/benchmarks.md` (plan 48's Findings and Results; plan 10's verdicts on the variants)
- `docs/architecture.md` § Hot paths, decisions 13 (the interrupt poll out of `Cpu#step`) and 145-147 (MMC2 and
  MMC4's latches)
- Plans 10 (dispatch, variants), 22 (the interrupt poll's rules), 30 (YJIT traps on hot paths), 45 (the 2% budget),
  47 (MMC2 and MMC4), 48
- ZJIT's documentation in Ruby's repository: https://github.com/ruby/ruby/blob/master/doc/jit/zjit.md
- CPU interrupts (the poll's rules the fast path must keep): https://www.nesdev.org/wiki/CPU_interrupts
