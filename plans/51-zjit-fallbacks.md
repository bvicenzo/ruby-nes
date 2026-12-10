# 51 — ZJIT's fallbacks

**Status:** todo

**Depends on:** 48 (the measures, the ZJIT statistics and the Ruby built with both JITs)

## Goal

Remove, one by one, the places where ZJIT falls back to the interpreter's generic paths on the frame workload, and
measure each change under ZJIT and YJIT. It is a study of ZJIT: YJIT already runs Super Mario Bros. 3 at about 148% of
real time, so a change is kept only if it helps ZJIT without slowing YJIT, and the frame digests stay the same.

## Context

Plan 48 measured, on the user's Linux laptop with Ruby 4.0.10 built with both JITs, 88.7 fps under YJIT and 70.8
under ZJIT for SMB3's frames, and 15.64 against 6.54 emulated MHz on nestest. `ruby --zjit --zjit-stats bench/frame.rb
--warm-up-frames 600 --frames 60 --runs 1` counted, over 660 frames (docs/benchmarks.md, Findings, plan 48):

- 12.9 million `invokesuper` not optimized: `Mappers::Mmc3#ppu_read` (and `#ppu_write`) watch A12, then `super`, once
  per pattern fetch. MMC2 and MMC4 do the same (`value = super`, then their latch; plan 47, architecture decision
  145). Whether the `super` itself costs ZJIT time is a hypothesis: the self samples moved from `Base#ppu_read` to
  `Mmc3#ppu_read` (YJIT 9.3% + 1.6%, ZJIT 1.4% + 6.6%), but the pair is a smaller share under ZJIT (8.0% against
  10.9%), so the shift may be attribution (what each JIT inlines) more than cost.
- 63.0 million `getivar` fallbacks, `not_monomorphic`, and 7.0 million `setivar` ones: not located yet.
- 126.7 million dynamic sends whose call site had no profile (`send_without_block_no_profiles`):
  `--zjit-num-profiles=50` alone gives +13.5% (80.3 fps).
- The interrupt poll: `InterruptLines#pending` and `#acknowledge` are 4.9% of ZJIT's samples. `bench:variants`'s
  `interrupt_poll_inline` (plan 10's rules only) reads +16.1% under YJIT and +9.3% under ZJIT on nestest.
- 23.6 million `Integer#===` from the two-level `case` of `Cpu::Dispatch#execute`. Plan 10 settled that shape:
  a table of lambdas is +8.3% under ZJIT but -12.7% under YJIT.

## Scope

In: the `super` on the pattern reads (MMC3, and MMC2 and MMC4 if MMC3's step is kept); the polymorphic instance
variables, once located; a fast path in the interrupt poll when nothing can be pending, keeping every rule of plan 22;
a look at what the profiling depth shows (which call sites run after their method compiled). Each one is a step of its
own, prototyped, measured and kept or dropped.

Out: changing the default JIT or the CLI's ZJIT options; the opcode dispatch's shape (plan 10's decision stands unless a
step changes YJIT's verdict); `Array#[]=`, `Float#+` and `Integer#>>` as ZJIT's C calls, unless a step finds a way out
that YJIT does not pay for.

## Open decisions

1. **Acceptance per step.** Plan 48's YJIT frame pairs swung from -2.4% to +6.7% and the interpreter's by ±9%, so
   a bound of 1% cannot be decided in 4 rounds. Recommendation: at least 6 alternating rounds (as plan 46), judged by
   the median and by the pairs agreeing in sign; kept when ZJIT's frames gain 3% or more and YJIT's lose under 2%
   (plan 45's budget), the digests (`f0903fbc59bf` / `10369a5b40df`) and the slow suite unchanged.
2. **How to find the polymorphic `getivar`s.** Options: `--zjit-trace-exits` and `--zjit-log-compiled-iseqs`; a
   probe counting shapes per class (`ObjectSpace`, `RubyVM::Shape` if exposed); reading the hot classes for ivars set
   conditionally or outside `initialize`. Recommendation: the trace first, then reading.
3. **The `super` on the pattern reads.** Options: (a) MMC3 (and MMC2) read their CHR windows themselves, the base's
   two lines repeated or taken from a private base method called by name (`chr_read`), which is a plain send, not
   `invokesuper`; (b) a watcher the base calls on every read (tell, don't ask: a no-op watcher for most boards, A12's
   for MMC3, the latches for MMC2 and MMC4), which adds a call per pattern fetch to every board, NROM included, and
   redoes plan 47's choice that MMC2 and MMC4 watch their own `ppu_read` (architecture decision 145). Recommendation:
   (a), prototyped on MMC3 first; (b) only if (a) is not kept.
4. **The interrupt poll's fast path.** Architecture decision 13 keeps the poll out of `Cpu#step` (plan 10: inlining it
   measured 0% to +6% under YJIT, no clear winner); plan 48 measured `interrupt_poll_inline` again (docs/benchmarks.md,
   plan 48), on a workload no longer dominated by the APU, so the decision is revisited here. The variant also inlines
   the stall cycles' addition, so its gain is not the poll's alone. Recommendation: one query on `InterruptLines`
   (tell, don't ask: `Cpu#step` asks it one question, not its parts) answering whether `acknowledge` could do anything:
   an NMI pending in `NmiDetector`, the IRQ line asserted by any source, a held I (`@held_interrupt_disable` set), an
   early poll (`@early_poll_cycles` non-zero) or a skipped poll (`@skip_poll`); when it answers no, `acknowledge`
   would only reset what is already at rest. Plan 22's `cpu_interrupts_v2` and the slow suite prove no rule changed;
   decision 13 is amended if the step is kept.

## Tasks

- [ ] Baseline: `rake bench:frames` and `ruby --zjit --zjit-stats bench/frame.rb …` at the plan's start.
- [ ] Each step of the scope, A/B against the plan's base (alternating rounds, both JITs), kept or dropped by
      decision 1.
- [ ] The ZJIT statistics again at the end; the counters each kept step removed.
- [ ] Findings in `docs/benchmarks.md`; architecture decisions for the kept steps.

## Acceptance criteria

- [ ] Every step measured and its verdict recorded, kept or not.
- [ ] Digests unchanged; `SLOW=1 RUBYOPT=--yjit bundle exec rake` green.
- [ ] ZJIT's frames and statistics before and after in `docs/benchmarks.md`, YJIT's within decision 1's bound.

## References

- `docs/benchmarks.md` (plan 48's Findings and Results; plan 10's verdicts on the variants)
- `docs/architecture.md` decisions 13 (the interrupt poll out of `Cpu#step`) and 145-147 (MMC2 and MMC4's latches)
- Plans 10 (dispatch, variants), 22 (the interrupt poll's rules), 30 (YJIT traps on hot paths), 45 (the 2% budget),
  47 (MMC2 and MMC4), 48
- ZJIT's documentation in Ruby's repository: https://github.com/ruby/ruby/blob/master/doc/jit/zjit.md
