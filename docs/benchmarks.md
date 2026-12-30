# Benchmarks

Speed of the emulator under the interpreter, YJIT and ZJIT. `rake bench:cpu` and `rake bench:variants` (plan 10) and
`rake bench:frames` (plan 25) append dated sections at the end of this file; the conclusions drawn from them are written
by hand in [Findings](#findings). `rake bench:profile` prints vernier's top methods for the frame workload.

How to read the tables:

- **Emulated MHz** — the median of the measured runs, in millions of emulated CPU cycles per second.
- **% of real time** — that speed relative to the NTSC CPU's 1.789773 MHz
  ([Cycle reference chart](https://www.nesdev.org/wiki/Cycle_reference_chart)); 100% keeps pace with a real console.
  The CPU is only part of a frame (the PPU runs three dots per CPU cycle), so this is an upper bound.
- **Spread** — the largest distance of one run from the median, as a percentage of the median.
- **Change from baseline** — a variant's speed relative to the unmodified core, measured under the same configuration
  in the same session. The variants sessions of 2026-11-18 ran the three baselines first and the variants after them,
  so the last variants were compared with a baseline several minutes older; `rake bench:variants` now runs each
  configuration's variants right after its baseline.

The workload is nestest in automation mode: one pass is its 8991 instructions (26 553 cycles) from a freshly
powered-up console, repeated until 10 million cycles. Before measuring, the trace is compared with the whole of
nestest.log, and each pass checks nestest's result bytes, so a variant that breaks the CPU aborts instead of being
measured (the result bytes alone are not enough: a variant that missed every branch target by one byte kept them at
zero). Each configuration and variant runs in a process of its own.

## Findings

### Plan 54: Spinel revisited (2026-12-28)

Same laptop and Ruby as plans 52 and 53. Spinel 2026.12.22.1 and plan 26's 2026.10.25; "seeds" is `--rbs spinel/sig
--int-overflow=wrap`. Medians of 6 alternating rounds with nothing else running; every digest is CRuby's.

| Configuration | nestest (MHz) | Frames, SMB3 (fps) | Frames, vs ZJIT |
|---|---|---|---|
| yjit | 19.41 | 147.9 | 0.68× |
| zjit | 23.03 | 218.4 | 1× |
| spinel 2026.10.25 | 10.45 | 125.8 | 0.58× |
| spinel 2026.10.25, seeds | 36.61 | 350.1 | 1.60× |
| spinel 2026.12.22.1 | 15.41 | 105.3 | 0.48× |
| spinel 2026.12.22.1, seeds | 28.17 | 318.5 | 1.46× |

- **Spinel beats ZJIT only with type seeds.** Without them it is behind both JITs.
- **The seeds had to change.** With plan 26's kind (signatures only) the newer release made 111.9 fps against the older
  one's 174.5. About a quarter of the loss is a rule of 2026.12.22, which drops an `Integer` signature that a boxed value
  may reach; the rest came before 2026.11.29, for a cause not found. Typing the instance variables too won it back, and
  more, on both releases.
- **The machine was noisy:** ZJIT's rounds went from 194 to 242 fps. `--jobs=1`, which can't change the older release's
  binary, read +4.1% there: differences under about 5% mean nothing here.

The causes, what was ruled out and the bugs are in [`docs/spinel.md`](spinel.md).

### Plan 53: ZJIT across boards (2026-12-27)

Same laptop and Ruby as plan 52. Each run is a process of its own: the earlier games, if any, played untimed
(`--before`), then 400 warm-up frames and 3 runs of 60 of the measured one, with SMB3's input script. Medians of 6
alternating rounds (3 for the tree before the plan under ZJIT), in ms per frame. The digests were the same in every run
of a game.

| Game | ZJIT, alone | ZJIT, after one game | ZJIT, after 6 games | ZJIT before the plan, alone | ZJIT before the plan, after 6 games |
|---|---|---|---|---|---|
| Super Mario Bros. 3 | 4.47 | 4.58 | 4.41 | 4.83 | 5.02 |
| Zelda | 3.86 | 3.85 | 3.77 | 3.96 | 4.28 |
| Castlevania | 5.12 | 4.37 | 4.62 | 4.53 | 5.46 |
| Punch-Out!! | 4.65 | 4.23 | 4.34 | 4.56 | 5.91 |

"One game" is 700 frames of SMB3 (of Zelda before SMB3), "6 games" 120 frames of each of SMB3, Zelda, Castlevania,
Punch-Out!!, Bomberman II and Mario Bros. The machine was noisy: single runs went up to 8.93 ms alone.

| Game | YJIT, alone | YJIT, after 6 games | YJIT before the plan, alone | Change, alone |
|---|---|---|---|---|
| Super Mario Bros. 3 | 6.19 | 6.21 | 6.21 | -0.3% |
| Zelda | 5.38 | 5.55 | 5.33 | +0.9% |
| Castlevania | 6.17 | 6.10 | 5.94 | +3.9% |
| Punch-Out!! | 6.05 | 6.21 | 6.10 | -0.8% |

**A game played after others is now as fast as alone under ZJIT:** at most 2.5% slower. The two causes were call sites
whose receiver was the board, of another class in each game:

- **`@mapper.cpu_read` in `CpuBus#read`:** `--zjit-trace-exits` shows the guard on `Mappers::Mmc3`'s class failing there
  at every read of Zelda's program after 700 frames of SMB3, 9.07 ms a frame against 3.57 alone. After 300 frames of
  SMB3 it did not happen. With the read in `Mappers::PrgMemory`, 3.64 ms. A copy of `cpu_read` in each board: 8.82.
- **`@mapper.ppu_read` in `PpuBus#read`:** no exits, but once ZJIT had seen boards of four classes it made the call
  generic, 20 282 more `send_polymorphic_fallback` a frame, the PPU's 20 160 pattern reads. Punch-Out!! after the 6
  games took 5.06 and 8.20 ms; with the read in `Mappers::ChrMemory`, 4.23. Its `watcher` is of two classes (MMC3's,
  MMC2's), which did not matter: after 1500 frames of the other board, at most 6% over alone (one run each).

**In the window the gain holds.** The real ROM browser and window (hidden, volume 0), driven by a script: the previews
of 6 games, then 700 frames each of SMB3, Zelda and Castlevania, back to the list in between. Median ms of work per
frame, the present left out, over each game's last 400 frames; one run each, one at a time:

| Tree | JIT | SMB3 | Zelda | Castlevania | Frames over 16.6 ms in the games |
|---|---|---|---|---|---|
| after the plan | ZJIT | 4.53 | 3.61 | 3.61 | 1 of 2100 |
| after the plan | YJIT | 5.20 | 4.34 | 4.83 | 1 of 2100 |
| before the plan | ZJIT | 7.53 | 3.71 | 7.66 | 5 of 2100 |
| before the plan | YJIT | 5.75 | 4.84 | 5.30 | 1 of 2100 |

**Castlevania loses a few percent under YJIT:** +3.9%, +8.0% (12 rounds), +3.9% and +2.4% in four sessions, over the 2%
budget; the other games stay within 1%. The cause was not found: the sends, exits and compiled blocks are the same and
the compiled instructions 1% more; `ChrMemory` alone costs nothing (5.63 ms against 5.68), so it seems to come with
`PrgMemory`; the order of the instance variables does not change it. The single window runs above do not show the loss.

**Start-up stays much the same** (SMB3 from power-on, the JIT enabled at runtime, 1200 frames, 3 runs each): 6 late
frames under ZJIT and 7 under YJIT; the worst accumulated delay 68-108 ms under ZJIT and 40-68 under YJIT.

**The slow test suite is slower under ZJIT**, so it stays under YJIT: its three longest files took 4 min 39 s against 2
min 7 s (one run of each, side by side), and one example, blargg's `all_instrs`, 46.1 s against 17.4. The cause was not
found: the exit trace of that example is empty, and the same program run by a plain script, with or without RSpec
loaded, takes about 4.5 ms a frame under ZJIT and 4.9 under YJIT.

**ZJIT is the default JIT since this plan**, the user's decision on these numbers.

### Plan 52: Ruby 4.1.0 (2026-12-26)

Same laptop as plans 48 and 51 (mains power, `performance` profile), the same tree on both Rubies, each run a process
of its own, YJIT and ZJIT alternating. Medians; every SMB3 run of `bench/frame.rb` gave `f0903fbc59bf` / `10369a5b40df`.

| Workload | JIT | 4.0.10 | 4.1.0 | Change |
|---|---|---|---|---|
| Frames (fps) | interpreter | 24.5 | 24.6 | 0% (one run each) |
| Frames (fps) | yjit | 86.9 (3 runs) | 152.3 (10 runs) | +75% |
| Frames (fps) | zjit | 67.5 (3 runs) | 212.3 (14 runs) | +215% |
| nestest (MHz) | interpreter | 2.7 | 2.6 | -4% (one run each) |
| nestest (MHz) | yjit | 15.6 (3 runs) | 20.9 (3 runs) | +34% |
| nestest (MHz) | zjit | 6.0 (3 runs) | 24.0 (3 runs) | +298% |

**ZJIT is the faster JIT on one game,** by about 39% on SMB3's frames and 15% on nestest. One ZJIT run read 61 fps with
a 65% spread and the YJIT run after it 114: a disturbance of the machine, kept in the medians and not seen again in the
later runs. The rest fall in two groups (about 200 and 225 fps, YJIT's 144 and 165), which move both JITs together.
`--zjit-num-profiles=50`, +13% on 4.0.10, reads 229 fps against 207 (3 alternating runs).

**Start-up is much the same.** From power-on, with the JIT enabled at runtime as the command line does, 6 frames of
1800 took longer than 16.6 ms under ZJIT and 7-8 under YJIT. The worst accumulated delay was 73-80 ms under ZJIT and
36-46 under YJIT; peak memory 58 and 64 MB.

**ZJIT loses its lead when one process runs several boards.** Median ms per frame, all under the 16.6 ms of 60 fps:

| Case | YJIT | ZJIT |
|---|---|---|
| SMB3 alone | 6.71 | 4.51 |
| SMB3 after 120 frames of each of 6 games | 6.70 | 6.94 |
| Zelda alone | 6.01 | 4.38 |
| Zelda after the 6 games | 6.20 | 6.30 |
| Castlevania alone | 6.40 | 5.01 |
| Castlevania after the 6 games | 6.96 | 6.12 |
| Zelda after 700 frames of SMB3 | 5.79 | 9.98 |
| Castlevania after those two | 6.47 | 10.23 |

The 6 games stand for the ROM browser, whose previews run a console each; it was simulated, not measured in the window.
In Zelda after SMB3, ZJIT's statistics count 27 289 `guard_type_failure` side exits a frame, each asking for a
recompilation, exactly the calls of `Mappers::Base#cpu_read`; Zelda alone has none at that scale. The code compiled for
the first board seems not to be compiled again for the second; which guard fails was not traced. The slow suite shows
the same: its longest test ROM examples took 15 and 17 s under YJIT, 65 and 75 s under ZJIT.

**The variants** (Results, below) had spreads up to 32% and a slow YJIT baseline (15.85 MHz against 20.9 above), so no
earlier verdict is changed by them. The dispatch table of lambdas, once better under ZJIT, now reads worse there too.

### Plan 51: ZJIT's side exits (2026-12-10)

Same laptop, Ruby and conditions as plan 48. Each step was measured against the tree with the steps kept before it,
6 alternating rounds of `bench/frame.rb` under `--yjit` and `--zjit` (nestest too for the poll), and kept when ZJIT's
frames gained 3% or more with YJIT's losing under 2% and the digests unchanged (plan 51, decision 1). The A/B tables
and the counters are in the Results section "Plan 51: the steps' A/B and ZJIT's counters".

| Step | ZJIT frames | YJIT frames | nestest, ZJIT / YJIT | Verdict |
|---|---|---|---|---|
| 1. The side exits: the poll's `!`, the filters' tiny Floats, the counters' `!zero?`, the renderer's `!`, `NEVER` an Integer | +8.4% | +1.1% | -1.9% / -0.2% | kept |
| 2. The poll at rest, every event ending it | -1.9% | -1.1% | +7.5% / +8.1% | dropped |
| 2b. The poll at rest, a taken branch keeping it (the early poll tied to its step) | +1.1% | +1.0% | +7.0% / +9.2% | dropped |
| 3. MMC3's pattern reads by name (`chr_read`) instead of `super` | +2.3% | -0.5% | — | dropped |

**The side exits were the cost plan 48 missed.** Plan 48 read 7.4 million side exits as rare against 2.5 billion type
guards (0.3%), but they were almost one per CPU instruction: `ruby --zjit --zjit-trace-exits
--zjit-trace-exits-sample-rate=100` put 82% of them on the `opt_not` of `!interrupt_disable_seen?` in
`Cpu::InterruptLines#pending`. ZJIT compiles a method from its first profiled calls, at boot, and specializes `!` on
the class it saw there: `true`, the I flag being set at reset. SMB3 then runs with I clear, so on almost every step the
guard failed and the rest of the poll ran in the interpreter. The next ones: the audio filters (11%), whose state decays
under a held level into Floats below the flonum range (about 1e-77), each an allocated object that ZJIT's Float guard
refuses (`Audio::SILENCE_FLOOR` now settles them at exactly 0.0); `LengthCounter#active?` (2%); the renderer's
`!@occupied_tiles[...]` (1%). Step 1 took the exits from 7.4 million to 0.47 million over 660 frames and ZJIT's frames
from 71.5 to 76.6 fps (+7.1%, rake tables, below), 85% of YJIT's speed (80% in plan 48). Under YJIT it gained 1.1%: YJIT
versions a block per class it meets, so the `!` cost it little. The rule is now in `docs/architecture.md` § Hot paths
(decision 148).

**What is left of the exits** (0.47 million): `[event_cycle, irq_cycle].min` in `Ppu#next_sync_cycle` (52%), which
ZJIT 4.0 does not compile whatever the classes (`unhandled_newarray_send_min`, 245 676 before and after
`Mappers::Base::NEVER` became an Integer, a change kept for consistency with `Apu::NEVER`); the
`!@length_counter.active?` of `Apu::Pulse#output` and `#quiet_ticks` (28%, about 130 000), where
`LengthCounter#active?`'s own exits (about 148 000 at the base) most likely moved when it became `@count != 0`;
`!@sources.zero?` in `Cpu::IrqLine#asserted_at?` (7%);
`Apu::Timer#skip` (7%). None is worth 1% at this count.

**The poll at rest pays only where branches do not end it.** A flag on `InterruptLines` that every event cleared and
`acknowledge` set when nothing could be seen let `Cpu#step` skip the poll: +7.5% to +8.1% on nestest, but -1.9% on
SMB3's frames, where a probe found 43% of the steps still polling, 98% of them because a taken branch had asked for an
early poll. Keeping the rest through a branch is exact only if the early poll stays tied to the step after the branch
(an IRQ asserted later in the same instruction must still be seen one cycle early: blargg's `5-branch_delays_irq`
failed with the first try); with it, 99% of SMB3's steps ran at rest, for +1.1% on frames under ZJIT and +1.0% under
YJIT. With the `!` gone, the poll costs ZJIT little on this workload. Architecture decision 13 stands.

**`super` costs ZJIT about 2%.** Calling the base's read by name took `invokesuper` from 12.9 million to 240 and gave
+2.3% under ZJIT (pairs -4.2% to +7.1%), -0.5% under YJIT: under the bar, and MMC2 and MMC4 were not changed.

**The profiling depth is the next gap, and it is ZJIT's.** Under `--zjit-num-profiles=50` the tree runs at 86.9 fps
against 76.8 (+13.2%, medians of 3 alternating rounds), and the `getivar` fallbacks drop from 63.0 to 7.1 million,
the sends without a profile from 126.9 to 54.5 million. They are not polymorphic shapes: ZJIT compiles a method
after 30 calls from 5 profiled ones, at boot, and does not recompile it, so a branch that had not run then (most
opcodes of `Cpu::Dispatch#execute`'s `case`, what runs only once rendering is on) has no profile and its instance
variable reads and sends go generic. The code cannot fix that short of reshaping the dispatch, which plan 10 settled
for YJIT; the CLI's ZJIT options stay out of scope (plan 51).

### Plan 48: remeasured after plans 42-47 (2026-12-10)

On the user's Linux laptop (i7-1185G7), Ruby 4.0.10 rebuilt from source with both JITs; the conditions, the build
and the A/B are in the Results section "Plan 48: the machine, the build and the A/B since plan 41". The earlier
interpreter, ZJIT and nestest tables come from the Mac (i5-8257U, Ruby 4.0.9), so they compare as ratios only.

| Workload | interpreter | yjit | zjit | ZJIT / YJIT | Mac, plan 26 (2026-11-24): ZJIT / YJIT |
|---|---|---|---|---|---|
| nestest (MHz) | 3.15 | 15.64 | 6.54 | 0.42 | 0.52 (1.92 / 10.99 / 5.67) |
| Frames, SMB3 world 1-1 (fps) | 26.9 | 88.7 | 70.8 | 0.80 | 0.66 (18.0 / 65.0 / 42.7) |
| Window, nestest unpaced (fps) | 34.5 | 133.1 | 62.4 | 0.47 | — |

**Plans 42-47: at most 1-2% under YJIT, nothing measurable otherwise.** Against `f9273dc`, with unchanged digests,
the frames moved -1.6% without a JIT (inside its ±9% pairs) and +0.1% under ZJIT. Under YJIT, 6 rounds: the mean
-0.6%, the median -1.6%, and 5 of the 6 pairs between -1.0% and -3.5%; the sixth (+6.7%) came from one low base run.
Plan 45's PPU pass, the only one on the frame's path, had measured 0.6% under YJIT; plan 46's boards nothing; plans
44 and 47 leave the core's path alone. Two runs on the precompiled Ruby cannot separate the builds at this noise
(Results). YJIT stays at about 148% of real time on this machine (89-96 fps since 2026-11-25).

**ZJIT closed part of the gap on frames, not on the CPU alone.** On frames it runs at 80% of YJIT's speed (66% on the
Mac with 4.0.9); on nestest at 42%. Its statistics over 660 frames (`ruby --zjit --zjit-stats bench/frame.rb
--warm-up-frames 600 --frames 60 --runs 1`, a shorter workload than the tables', so its digests differ) show where it
falls back to the interpreter's generic paths:

| Counter | Count | Where |
|---|---|---|
| Dynamic sends, call site without a profile (`send_without_block_no_profiles`) | 126.7 million (90% of dynamic sends) | methods compiled after 5 profiled calls, some of whose call sites had not run yet; `--zjit-num-profiles=50` gives +13.5% (Results) |
| `getivar` fallbacks, `not_monomorphic` | 63.0 million | not located yet |
| `invokesuper`, not optimized | 12.9 million | `Mappers::Mmc3#ppu_read` (and `#ppu_write`), which watch A12 and call `super`: one per pattern fetch |
| `Integer#===` not inlined | 23.6 million | the two-level `case` of `Cpu::Dispatch#execute` (plan 10) |
| `Array#[]=`, `Float#+`, `Integer#>>` not inlined | 42.6, 20.0 and 9.0 million | the frame buffer and the PPU's arrays, the audio resampler, shifts by a varying amount |

Side exits are rare (7.4 million for 2.5 billion type guards, 0.3%). Without stats the same workload runs at about
71 fps.

**Where the time goes.** One vernier profile per JIT, 200 frames after the 1200 warm-up frames of `bench:frames`'s
workload (`rake bench:profile`'s, with every method's self samples grouped by namespace; decision 5 for ZJIT). The
groups and the method lists below come from the same profile; `rake bench:profile`'s own run agreed within a point.

| Component | yjit | zjit |
|---|---|---|
| PPU, its bus and the boards' pattern reads | 68.1% | 50.3% |
| CPU, CPU bus and the boards' PRG reads | 15.1% | 25.0% |
| Console (`Console#run_frame`, the loop between sync points) | 7.2% | 5.3% |
| APU and audio | 5.9% | 7.2% |
| Core methods (`Array#[]=`, `Integer#===`, `Float#+`, `Comparable#clamp`…) | 3.7% | 12.2% |

The hottest methods under YJIT: `Mappers::Base#ppu_read` 9.3%, `Ppu::Renderer#run_dots` 8.4%, `Renderer#run_tile`
8.2%, `PixelComposer#draw_background_tile` 7.6%, `Console#run_frame` 7.2%, `Renderer#fetch_tile` 6.9%,
`BackgroundFetcher#fetch_attribute` 3.3%, `Cpu#step` 2.4%, `CpuBus#read` 2.3%, `Base#cpu_read` 1.8%, `PpuBus#read`
1.6%, `Audio::Resampler#add_level` 1.5%, `Mmc3#ppu_read` 1.5%, `PpuBus::Nametables#read` 1.3%,
`Nametables#vram_index` 1.3%, `SpriteEvaluation#select_sprites` 1.3%, `Renderer#background_window` 1.2%,
`Cpu::Dispatch#execute` 1.2%, `BackgroundFetcher#fetch_pattern_low` 1.1%, `BackgroundFetcher#fetch_pattern_high`
1.0%: the background pipeline of plan 30, as before.

Under ZJIT: `Renderer#run_dots` 7.4%, `Mmc3#ppu_read` 6.7%, `Cpu#step` 5.4%, `Console#run_frame` 5.3%, `Array#[]=`
4.3%, `Renderer#run_tile` 3.8%, `PpuBus::Nametables#read` 3.7%, `Cpu::Dispatch#execute` 3.4%,
`InterruptLines#pending` 2.8%, `PixelComposer#draw_background_tile` 2.6%, `CpuBus#read` 2.6%,
`InterruptLines#acknowledge` 1.9%, `SpriteRenderer#run_slot` 1.9%, `Renderer#background_window` 1.8%,
`SpriteEvaluation#select_sprites` 1.8%, `PpuBus#read` 1.5%, `Integer#===` 1.5%, `Base#ppu_read` 1.4%,
`Renderer#fetch_tile` 1.3%, `Base#cpu_read` 1.3%. The CPU's dispatch weighs about three times what it does under YJIT
(3.4% against 1.2%), and the interrupt poll (`pending` and `acknowledge`, 4.7%) several times more: under YJIT neither
method reaches the top 25 (under 0.8% each). The self samples of the pattern read moved from `Base#ppu_read` to
`Mmc3#ppu_read`, but the pair is a smaller share under ZJIT (8.1% against 10.8%): that `super` costs ZJIT time is a
hypothesis, the shift may be only what each JIT inlines.

**The interrupt poll costs every instruction under YJIT too.** `bench:variants`'s `interrupt_poll_inline` reads
+16.1% under YJIT (its spread was 9.6%; 3 more alternating rounds against the baseline gave +14.6%, +16.1% and +14.2%,
spreads under 1%), +20.5% without a JIT and +9.3% under ZJIT. Plan 25 read +5.5% under YJIT on a nestest the APU
dominated then (4.3 MHz against 15.64 now, plans 29 and 33 having shortened the APU's catch-up). The variant still
carries plan 10's rules, without plan 22's exceptions (CLI/SEI/PLP, early branch poll, DMA, hijack, skipped poll),
and also inlines the stall cycles' addition, so it is not a candidate as it is: it bounds what the poll's calls cost
per step when nothing is pending, which architecture decision 13 (0% to +6% in plan 10) no longer describes. The
other variants keep their verdicts:
`dispatch_lambda_table` -12.7% under YJIT and +8.3% under ZJIT, the memory containers slower everywhere,
`bits_helpers` +2.2% under YJIT and -6.4% under ZJIT.

**Next step: plan 51, ZJIT's fallbacks** (plan 48, decision 6). YJIT needs nothing to keep real time; the study's
interest is in what ZJIT shows: the `super` on the pattern reads, the polymorphic instance variables, the interrupt
poll's calls when nothing is pending, and the profiling depth, each measured under both JITs with unchanged digests.

### Plan 31: the sprites and the horizontal blank (2026-11-23)

The same frame workload, with the same digests in every configuration and run: f0903fbc59bf (frame), 10369a5b40df
(audio).

| Configuration | Plan 30's final | Plan 31's final | Change |
|---|---|---|---|
| interpreter | 14.5 fps (68.8 ms) | 17.2 fps (58.3 ms) | -15% per frame |
| yjit | 46.6 fps (21.4 ms) | 61.5 fps (16.3 ms) | -24% per frame |
| zjit | 39.5 fps (25.3 ms) | 44.5 fps (22.5 ms) | -11% per frame |

**YJIT runs Super Mario Bros. 3 at 102% of real time.** Whether the window's audio is free of crackles at that margin
is checked by playing it (plan 31, acceptance criteria).

**Measured.** Prototypes over 8061014, A/B interleaved against a worktree of it: whole frames (median of 5 runs of 60
after the 1200 warm-up frames) and `Renderer#run_dots` over a visible line's dots 1-340, or only the dots a step
touches (a throwaway script). The machine drifted by a few percent between rounds, so each step took 3-8 rounds.

| Step (cumulative) | Frame | Visible line 1-340 | Kept |
|---|---|---|---|
| Base (8061014) | ~21.5 ms | ~64 µs | — |
| Sprite-free whole tiles (`SpriteLine#occupied_tiles`) | ~-2% | ~-3% | yes |
| + whole sprite slots, the first dot through `run_dot` | ~17.5 ms | ~49 µs | yes |
| + a slot's first dot skipped when it only resets OAMADDR (all but 257) | ~-3% | ~-3% | yes |
| + the next line's two tiles whole (dots 321-340: 3.1 → 1.6 µs) | ~-2% | — | yes |
| Lines with no step returning at once (3 µs → 0.05 µs a line, about 20 lines a frame) | ~-0.3% | — | no |
| Built test first, the plan's final tree | 16.3-16.5 ms (-24%) | ~43 µs (-33%) | — |

**Findings.**

- `SpriteRenderer#run_steps` was about 11% of a frame on its own: it ran on every dot 257-320, 64 times a line, only
  because OAMADDR is reset on each. A whole slot calls the sprite renderer once and resets OAMADDR once; it is now
  about 1%.
- A sprite-free tile saves the sprite line's read and comparison per pixel: small (about 2%), since a call per pixel
  was already gone (plan 30).
- The lines with no step cost about 3 µs each to walk dot by dot, about 0.06 ms a frame: not worth a branch.

**The rest, under YJIT**, from vernier's top methods (200 frames, self time):

| Component | Share |
|---|---|
| Background fetches (`Mappers::Base#ppu_read`, `Renderer#fetch_tile`, the fetcher, `PpuBus`, `Mmc3#ppu_read`, nametables) | ~27% |
| Pixel (`Renderer#run_tile`, `PixelComposer#draw_background_tile` and `#draw_tile`, the window, the per-dot pixels) | ~18% |
| The loops (`Renderer#run_dots`, `#run_dot`, `#run_whole_sequence`, `Console#run_frame`) | ~16% |
| CPU and CPU bus | ~9% |
| Sprites (the evaluation, `run_steps`, `run_slot`, `SpriteLine#place`) | ~4% |
| APU and audio | ~3% |

### Plan 30: the background pipeline per tile (2026-11-23)

The same frame workload, with the same digests in every configuration and run: f0903fbc59bf (frame), 10369a5b40df
(audio).

| Configuration | Plan 29's final | Plan 30's final | Change |
|---|---|---|---|
| interpreter | 10.2 fps (97.7 ms) | 14.5 fps (68.8 ms) | -30% per frame |
| yjit | 34.1 fps (29.3 ms) | 46.6 fps (21.4 ms) | -27% per frame |
| zjit | 30.3 fps (33.0 ms) | 39.5 fps (25.3 ms) | -23% per frame |

**Measured on a visible line.** Whole frames A/B on this machine drifted by up to 8% between rounds, so each step was
also timed as `Renderer#run_dots` over dots 1-256 of a visible line, after the 1200 warm-up frames (a throwaway script,
A/B interleaved against a worktree of 65e1705, ±2%).

| Step (cumulative) | µs per visible line | Kept |
|---|---|---|
| Base (65e1705) | ~68-77 | — |
| Prototype: colours precomputed, the renderer storing into the drawn frame, the window, a `compose` call per pixel | ~71 | partly |
| Prototype: + the 8 pixels composed inline in one method | ~53 | yes |
| Prototype: + the window computed inline in `run_tile` | ~54-57 | no |
| Prototype: + the fetcher reading the nametables and the board without `PpuBus#read` | ~53 | no |
| Prototype: + mirroring kept by the nametables (upper bound of pushing it) | ~50.5 | yes, pushed |
| Prototype: + the attribute address and quadrant by tables | ~43.5 | yes |
| Prototype: + one spread table per bit plane | ~40.5 | yes |
| Prototype: `Mappers::Base#ppu_read` without its local | ~40.5 | no |
| Prototype: mirroring cached by an identity check instead of pushed | ~41-43 | no |
| Built: colours, the composer, the window (frame index computed inside `draw_tile`) | ~57 | no: see below |
| Built: the same, the frame index handed in | ~45 | yes |
| Built: + the attribute tables and the mirroring pushed (the plan's final tree) | ~35 (-50%) | — |

Whole frames, A/B interleaved, three rounds: 28.4 ms became 20.7 ms (-27%).

**YJIT findings.**

- A shift by a varying amount (`>> (15 - fine_x)`, `attribute >> quadrant`) is a call to `Integer#>>`: YJIT inlines a
  shift only for an amount it has seen. A multiplication by a power of two from a table, then a constant shift, is
  inline (architecture, Hot paths).
- The calls per pixel cost more than their arithmetic: composing a tile's 8 pixels inline in one method took a visible
  line from ~71 to ~53 µs.
- An unrolled method that computed its own frame index, `(y × WIDTH) + x`, into a local ran the line at 57 µs; with
  the index handed in by the caller, 44-45 µs. The literal 256 in its place was as fast. Named mask constants against
  literals measured no difference (44.6 against 44.1 µs). The cause inside YJIT was not investigated.
- Microbenchmarks of these effects were unreliable: a measuring loop entered once is never compiled, and constant cache
  fills invalidate compiled code, moving a probe by 4×. Only the line benchmark on the real renderer was trusted.

**The gap: 20.7 ms per frame under YJIT against 16.6 ms**, about 4.1 ms. Per component, from vernier's top methods
(200 frames, self time):

| Component | Share |
|---|---|
| Pixel (`Renderer#run_tile`, `PixelComposer#draw_tile`, the window, the per-dot pixels) | ~23% |
| The loops (`Renderer#run_dots` and `#run_dot`, `Console#run_frame`, `Ppu#run_range`) | ~22% |
| Background fetches (`Mappers::Base#ppu_read`, `Mmc3#ppu_read`, the fetcher, `PpuBus`, nametables) | ~16% |
| Sprite steps (`SpriteRenderer#run_steps`, the evaluation, `SpriteLine#place`) | ~14% |
| CPU and CPU bus | ~8% |
| APU and audio | ~2% |

Plan 31 (the sprites and dots 257-340) is next.

### Plan 29: the APU's sync deadline and runs (2026-11-23)

The same frame workload, with the same digests in every configuration and run: f0903fbc59bf (frame), 10369a5b40df
(audio).

| Configuration | Plan 28's final | Plan 29's final | Change |
|---|---|---|---|
| interpreter | 7.0 fps (142.3 ms) | 10.2 fps (97.7 ms) | -31% per frame |
| yjit | 27.9 fps (35.8 ms) | 34.1 fps (29.3 ms) | -18% per frame |
| zjit | 19.4 fps (51.6 ms) | 30.3 fps (33.0 ms) | -36% per frame |

**Before starting** (throwaway instrumentation, 200 frames after the warm-up, YJIT): the APU and audio were about 20%
of the frame, and about half of it was the mix computed every cycle (`Pulse#output`, `Apu#output`, `Mixer.mix`,
`Sweep#muting?`, ...). The mix changed about 247 times a frame. Runs ending at every sequencer clock would have been
2-3 cycles long: the noise played at its fastest period (a clock every 4 CPU cycles) and ended about 3 370 runs a
frame, the DMC about 550, yet the noise could sound on 4.3% of the cycles and the DMC had a sample on 31%.

**Steps**, interleaved under YJIT against a worktree of 3c41340 (plan 28's tree, about 35-36 ms in these sessions),
every variant with identical digests:

| Variant | ms per frame | Kept |
|---|---|---|
| Sync deadline, the catch-up loop holding the cycle's body | ~37.7 (+3%) | no: see below |
| Sync deadline, the cycle's body in `Apu#run_cycle` | ~36.4 (neutral) | yes, as the base of the runs |
| + runs that end at every clock (prototype) | ~31.5 | yes |
| + muted channels do not end runs (prototype) | ~28.4 | yes |
| The plan's final tree | ~28.6 (-19%) | — |

**A YJIT finding.** The deadline alone took catch-ups from about 9 900 a frame to about 31, yet the frame got slower.
A microbenchmark of `Apu#catch_up` over the same 29 780 cycles, without audio, took 2.2 ms in catch-ups of 3 cycles and
4.2 ms in catch-ups of 3 000; the interpreter took about 16-17 ms either way. With the cycle's body moved into a method
the loop calls, both took about 2.3-2.5 ms. The emulator's catch-up loops call a method per step since (architecture
decision 82). The cause inside YJIT was not investigated.

**Not kept:** an integer `Apu::NEVER` was tried first as the cause of the slowdown above (an Integer compared with
`Float::INFINITY` on every step); it was not, but the runs need it anyway (decision 81). An integer accumulator in the
resampler was not tried: it changes the float sum's rounding, so it belongs to the fast mode (decision 77).

**The gap: 29.3 ms per frame under YJIT against 16.6 ms**, about 12.7 ms. Per component, from vernier's top methods
(200 frames, self time):

| Component | Share |
|---|---|
| Pixel composition (`Renderer#run_tile` and `#draw`, `Picture#draw`, the shifts, palette RAM) | ~36% |
| Background fetches (fetcher, `PpuBus`, nametables, mapper, MMC3) | ~22% |
| The loops (`Renderer#run_dots` and `#run_dot`, `Console#run_frame`, `Ppu#catch_up`) | ~15% |
| Sprite steps (`SpriteRenderer#run_steps`, evaluation) | ~10% |
| CPU and CPU bus | ~7% |
| APU and audio (the resampler's per-cycle additions, the runs) | ~2% |

The APU is out of the way; plans 30 and 31 (the background pipeline, the sprites and dots 257-340) hold the rest.

### Plan 28: ranges of dots (2026-11-22)

The same frame workload as plan 25, with the same digests in every configuration and run: f0903fbc59bf (frame),
10369a5b40df (audio).

| Configuration | Plan 25's final (370614b) | Plan 28's final | Change |
|---|---|---|---|
| interpreter | 5.2 fps (192.1 ms) | 7.0 fps (142.3 ms) | -26% per frame |
| yjit | 23.4 fps (42.7 ms) | 27.9 fps (35.8 ms) | -16% per frame |
| zjit | 15.4 fps (65.1 ms) | 19.4 fps (51.6 ms) | -21% per frame |

Measured against the previous final in another session. Interleaved in one session against a worktree of 370614b,
YJIT reads 44.5 against 35.9 ms (-19%).

**Why ranges alone did not pay.** `Console#step` caught the PPU up after every instruction, so each `catch_up` covered
6-21 dots. A prototype running those as ranges gained nothing, and a whole tile was rarely inside one.

**What was kept.** Throwaway prototypes, A/B interleaved, each kept step with identical digests:

1. The sync deadline (architecture decision 74): `run_frame` catches the PPU up only from its sync cycle on, three
   times a frame with rendering disabled. About -7%.
2. Ranges within a scanline (decision 75), with the dot clock the renderer moves for the board's A12 watch. About
   -7%.
3. Whole tiles unrolled (decision 76). About -15%.

**Not kept:** a whole tile as a `while` loop with the pixel inline and a `case` for the fetches. It measured about 48
ms against 40 for the per-dot path it replaced, though it calls fewer methods: YJIT runs the straight-line sequence
of calls faster.

**YJIT stays the default** (27.9 against 19.4 fps under ZJIT).

**The gap: 35.8 ms per frame under YJIT against 16.6 ms**, about 19 ms. Per component, from vernier (200 frames,
every method grouped by a pattern on its name):

| Component | Share | ms per frame |
|---|---|---|
| Pixel composition (`Renderer#run_tile` and `#draw`, the shift registers, `Picture#draw`, palette RAM, the multiplexer) | ~29% | ~10 |
| APU and audio (catch-up per cycle, channel outputs, mixer, resampler) | ~21% | ~7.5 |
| Background fetches and v updates (fetcher, `PpuBus`, nametables, mapper, MMC3's A12 watch) | ~17% | ~6 |
| The loops (`Console#run_frame`, `Ppu#catch_up`, `Renderer#run_dots` and `#run_dot`, the frame timing) | ~13% | ~4.5 |
| Sprite steps (`SpriteRenderer#run_steps` on dots 257-320, evaluation) | ~9% | ~3.5 |
| CPU and CPU bus | ~8% | ~3 |

The loops went from about 11 to about 4.5 ms. No single component closes the rest. The pixel is the largest: one
`draw` and one `Picture#draw` per pixel, 61 440 a frame. The APU's catch-up after every step is next: it runs every
CPU cycle with the channels' timers, and deferring it needs deadlines of its own for the DMC's stolen cycles and the
frame IRQ.

### Plan 25: whole frames (2026-11-22)

The frame workload (`rake bench:frames`, `bench/frame.rb`): Super Mario Bros. 3 from power-up, played by the console
spec's input script (`spec/fixtures/smb3_world_1_1.yml`) into world 1-1 with audio at 48 kHz drained every frame, 1200
warm-up frames, then 5 runs of 60 frames; frames per second is the median run. Each run prints the SHA-256 of the last
frame and of the audio, the same for every configuration and for every optimisation kept (plan 25, decisions 3 and 4).

| Configuration | Baseline (818529a) | Final | Change |
|---|---|---|---|
| interpreter | 4.3 fps (230.5 ms) | 5.2 fps (192.1 ms) | -17% per frame |
| yjit | 14.2 fps (70.3 ms) | 23.4 fps (42.7 ms) | -39% per frame |
| zjit | 12.7 fps (78.9 ms) | 15.4 fps (65.1 ms) | -17% per frame |

**Kept:** step 1, flag tests inline on hot paths (architecture decision 72, -23% under YJIT); step 2, the renderer as a
per-dot pipeline (decision 73, a further -19%). **Not kept:** grouping `run_dot`'s flag tests by stage (no gain in a
prototype). **Not done** (plan 25, decision 9): the APU, OAM DMA, CPU and frontend items of the list, each a few percent
of the frame at most, and running ranges of dots per call, which is plan 28.

**Default JIT: YJIT stays.** With whole frames it leads ZJIT by 52% (23.4 against 15.4 fps).

**The gap: 42.7 ms per frame under YJIT against 16.6 ms**, about 26 ms. Per component, from `rake bench:profile`
(vernier, 200 frames; the top 40 methods, about 90% of the samples, grouped by hand):

| Component | Share | ms per frame |
|---|---|---|
| The loop around each dot (`Ppu#catch_up`, `FrameTiming#advance`, `RenderSchedule#steps`, `Renderer#run_dot`) | ~26% | ~11 |
| Background fetches and v updates (fetcher, `PpuBus`, nametables, mapper, MMC3's A12 watch) | ~19% | ~8 |
| Pixel composition (`Renderer#draw`, the shift registers, `Picture#draw`, palette RAM) | ~17% | ~7 |
| APU and audio (catch-up per cycle, channel outputs, mixer, resampler) | ~14% | ~6 |
| CPU, CPU bus and the console loop | ~9% | ~4 |
| Sprite steps (`SpriteRenderer#run_steps` on dots 257-320, evaluation) | ~7% | ~3 |

The frontend is not in this workload (headless, no RGB conversion): in the window it adds the RGB conversion plan 16
measured at about 2.8 ms per frame, and the present.

The loop around each dot alone is about two thirds of the budget: no change inside a dot reaches 60 fps, which is why
the next step, plan 28, runs ranges of dots per call between the sync points (see above).

**`rake bench:cpu` no longer measures the CPU alone.** It reads 4.3 MHz under YJIT on 818529a and on plan 25's tree
alike, against 16.4 at the end of plan 10: since plan 22, nestest's writes to `$4015` and `$4017` catch the APU up,
and vernier puts about 60% of the workload in `Apu#catch_up` and the channels' timers. The variants' relative changes
still compare like with like (the same session, the same workload); `interrupt_poll_inline` now measures +5.5% under
YJIT and +10.7% under ZJIT, and `bits_helpers` +0.5% under YJIT, both on a workload the APU dominates.

### Plan 10: the CPU alone

Plan 10, 2026-11-18, on the machine of the tables below (Intel Core i5-8257U, macOS, Ruby 4.0.9). The benchmark needs
a Ruby built with both YJIT and ZJIT. Unless a line says otherwise, the numbers come from the sections measured with
the clock around the instructions only (after the note in Results).

**Default JIT: YJIT.** It is the fastest configuration with every variant measured. The core as plan 10 leaves it
(two-level dispatch and one ivar per status flag: the last baseline section of 2026-11-18) runs nestest at 16.4 emulated MHz under YJIT (915% of real time), 9.0 under ZJIT (503%) and 3.7 without a JIT (208%).
Plan 18's CLI enables YJIT by default; plan 25 re-evaluates with whole frames.

**Opcode dispatch (decisions 9 and 18): two-level `case`, applied.** One `case` of 256 `when`s compiles to
`opt_case_dispatch`, but ZJIT does not use its jump table and tests the `when`s one by one:
`ruby --zjit --zjit-stats bench/cpu.rb --cycles 2000000 --warm-up-runs 1 --runs 1` counted 187 million
`Integer#===` calls for 4 million emulated cycles, about 138 per instruction, and ZJIT ran slower than the
interpreter (2.2 MHz). With a `case` on the high nibble whose `when`s each hold a `case` of 16 opcodes, the same
command without the warm-up run counts 3.7 million calls for 2 million cycles, about 5 per instruction. Measured in
the first verified variants session (console building still timed, the same for every variant): the two-level `case`
+21% under YJIT, +261% under ZJIT, −6% without a JIT; a table of 256 lambdas +6%, +367% and −6%. The two-level `case`
won under the default JIT and keeps the no-`Proc#call` rule, so `Cpu::Dispatch#execute` has that shape. Against it,
the lambda table now measures −16% under YJIT, +29% under ZJIT and +3% without a JIT.

**Status register (decision 6): one boolean ivar per flag, applied at the edge of the criterion.** The variants
session measured +6.5% under YJIT, +7.1% without a JIT and +5.1% under ZJIT. Three more YJIT runs, each variant run
right after the baseline, gave +4.8% to +5.1%, at the criterion's threshold (plan 10, decision 6), so applying it was the
user's choice:

| Round | baseline | `status_flag_ivars` | `interrupt_poll_inline` |
|---|---|---|---|
| 1 | 15.72 | 16.51 (+5.0%) | 16.18 (+2.9%) |
| 2 | 15.74 | 16.54 (+5.1%) | 16.10 (+2.3%) |
| 3 | 15.75 | 16.50 (+4.8%) | 15.64 (−0.7%) |

(YJIT, emulated MHz, `ruby --yjit bench/cpu.rb --variant NAME` with the default workload; spreads under 4%.) The
baseline measured after the change, in a later session, read 16.38 MHz under YJIT against 16.06-16.09 before it,
about +2%: sessions drift by that much, so the gain is real in every same-session comparison but small.

**Memory container (decision 2): `Array` stays.** A binary `String` (`getbyte`/`setbyte`) measured −3.6% under YJIT,
−7.0% without a JIT and +1.3% under ZJIT; `IO::Buffer` (`get_value(:U8, …)`, still experimental on 4.0.9) −24%, −13%
and −14%. The first variants session, which timed the console building, had shown −27% and −36% under YJIT: the
memory variants converted 26 KiB per pass while building it.

**`Bits` helpers vs inline operators (decision 3): inline stays, for now.** Helpers on the per-instruction path (the
fetch, the addressing mode resolvers, `CpuBus#read`/`#write`) measured +3.1% under YJIT and −4.7% under ZJIT, within
the noise, and −14% without a JIT. That path is a lower bound of a full conversion; plan 25 measures the whole of it
before the hot-path exception is narrowed.

**Interrupt poll (decision 13): `InterruptLines#acknowledge` stays.** Inlining it in `Cpu#step` measured +6.2% under
YJIT in the variants session, where it ran last and furthest from its baseline, but the three rounds above gave
between −1% and +3%: the method call per step costs little.

**Board window table (architecture decision 46): kept.** Plan 19 reads PRG ROM through `Mappers::Base`'s window
offsets instead of NROM's single mask. Alternating runs in one session put its cost at about 3% under YJIT and the
interpreter and under 1% under ZJIT, below the 6% the base commit itself moved between rounds (2026-11-20 section).

**JIT statistics** of the core as plan 10 leaves it, 2 million cycles in one run
(`ruby --yjit --yjit-stats bench/cpu.rb --cycles 2000000 --warm-up-runs 0 --runs 1`, and the same with `--zjit`):

| | YJIT | ZJIT |
|---|---|---|
| Compiled methods (iseqs) | 212 | 204 (none failed) |
| Side exits | 2 | 196 |
| Other | 4 480 compiled blocks, 92 invalidations | 2.7 million dynamic sends (7% of 38.5 million), 971 thousand getivar and 237 thousand setivar fallbacks (not monomorphic), 3.7 million `Integer#===` |

**Reproducibility.** Two `rake bench:cpu` invocations in a row agreed within 1.7% (no JIT), 0.1% (YJIT) and 1.3%
(ZJIT). Sessions further apart drift more (the interpreter's baseline read 3.47 and 3.96 MHz in sessions half an hour
apart, likely thermal and turbo state), which is why each variant is compared with a baseline from its own session.
The spread within a session stayed under 4% except an interpreter baseline at 5.1% and a ZJIT baseline at 9.8%.

## Results

The first four sections below timed each pass's console building along with its instructions: measured apart in the
plan 10 review, building a console took about 66 µs of a 1.8 ms pass for the baseline under YJIT (4%), and about
850 µs for the memory variants, which converted 26 KiB per pass (up to 31%). The plan 10
review moved the clock around the instructions only; the sections after the note below are measured that way, and
the Findings use them. The earlier ones are kept as the record of the one-`case` dispatch.

### 2026-11-18 — CPU baseline (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 3.48 | 195% | 1.0% | — |
| yjit | baseline | 11.94 | 667% | 0.5% | — |
| zjit | baseline | 2.21 | 124% | 2.0% | — |

One `case` of 256 `when`s (first invocation).

### 2026-11-18 — CPU baseline (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 3.47 | 194% | 2.1% | — |
| yjit | baseline | 11.71 | 654% | 3.9% | — |
| zjit | baseline | 2.22 | 124% | 9.8% | — |

One `case` of 256 `when`s (second invocation, for the variance).

### 2026-11-18 — CPU variants (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 3.96 | 221% | 5.1% | — |
| yjit | baseline | 12.86 | 718% | 2.9% | — |
| zjit | baseline | 2.50 | 140% | 0.7% | — |
| interpreter | dispatch_lambda_table | 3.74 | 209% | 0.8% | -5.7% |
| yjit | dispatch_lambda_table | 13.67 | 764% | 2.0% | +6.4% |
| zjit | dispatch_lambda_table | 11.68 | 653% | 2.7% | +367.4% |
| interpreter | dispatch_two_level_case | 3.72 | 208% | 0.6% | -6.2% |
| yjit | dispatch_two_level_case | 15.61 | 872% | 2.2% | +21.4% |
| zjit | dispatch_two_level_case | 9.02 | 504% | 1.5% | +261.0% |
| interpreter | memory_string | 3.44 | 192% | 0.8% | -13.3% |
| yjit | memory_string | 9.43 | 527% | 2.9% | -26.7% |
| zjit | memory_string | 2.38 | 133% | 0.5% | -4.7% |
| interpreter | memory_io_buffer | 3.28 | 183% | 0.8% | -17.2% |
| yjit | memory_io_buffer | 8.21 | 459% | 3.3% | -36.1% |
| zjit | memory_io_buffer | 2.30 | 128% | 0.6% | -8.2% |
| interpreter | status_flag_ivars | 4.29 | 240% | 0.8% | +8.4% |
| yjit | status_flag_ivars | 12.87 | 719% | 1.0% | +0.1% |
| zjit | status_flag_ivars | 2.57 | 144% | 3.8% | +2.8% |
| interpreter | bits_helpers | 3.42 | 191% | 0.6% | -13.7% |
| yjit | bits_helpers | 12.89 | 720% | 1.1% | +0.3% |
| zjit | bits_helpers | 2.49 | 139% | 2.0% | -0.4% |
| interpreter | interrupt_poll_inline | 4.15 | 232% | 1.4% | +4.7% |
| yjit | interrupt_poll_inline | 13.06 | 730% | 1.6% | +1.6% |
| zjit | interrupt_poll_inline | 2.56 | 143% | 0.6% | +2.3% |

Every variant's trace was compared with nestest.log before it was measured. `dispatch_two_level_case` became the
core's dispatch afterwards, so its variant file was removed.

### 2026-11-18 — CPU baseline (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 3.35 | 187% | 2.4% | — |
| yjit | baseline | 14.68 | 820% | 3.0% | — |
| zjit | baseline | 8.48 | 474% | 2.7% | — |

The core after the two-level dispatch was applied.

---

Measured with the clock around each pass's instructions only (plan 10 review).

### 2026-11-18 — CPU baseline (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 3.57 | 200% | 3.6% | — |
| yjit | baseline | 16.08 | 898% | 0.9% | — |
| zjit | baseline | 8.98 | 502% | 1.2% | — |

### 2026-11-18 — CPU baseline (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 3.63 | 203% | 1.3% | — |
| yjit | baseline | 16.09 | 899% | 0.8% | — |
| zjit | baseline | 8.86 | 495% | 1.8% | — |

### 2026-11-18 — CPU variants (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 3.63 | 203% | 0.5% | — |
| yjit | baseline | 16.06 | 897% | 1.1% | — |
| zjit | baseline | 9.00 | 503% | 0.7% | — |
| interpreter | dispatch_lambda_table | 3.73 | 208% | 0.4% | +2.6% |
| yjit | dispatch_lambda_table | 13.54 | 757% | 2.7% | -15.7% |
| zjit | dispatch_lambda_table | 11.64 | 650% | 1.0% | +29.2% |
| interpreter | memory_string | 3.37 | 189% | 2.1% | -7.0% |
| yjit | memory_string | 15.48 | 865% | 0.5% | -3.6% |
| zjit | memory_string | 9.12 | 510% | 1.4% | +1.3% |
| interpreter | memory_io_buffer | 3.15 | 176% | 1.6% | -13.3% |
| yjit | memory_io_buffer | 12.21 | 682% | 0.7% | -23.9% |
| zjit | memory_io_buffer | 7.74 | 432% | 0.3% | -14.1% |
| interpreter | status_flag_ivars | 3.89 | 217% | 2.0% | +7.1% |
| yjit | status_flag_ivars | 17.11 | 956% | 1.2% | +6.5% |
| zjit | status_flag_ivars | 9.46 | 529% | 0.6% | +5.1% |
| interpreter | bits_helpers | 3.12 | 174% | 3.8% | -14.1% |
| yjit | bits_helpers | 16.56 | 925% | 3.1% | +3.1% |
| zjit | bits_helpers | 8.58 | 479% | 1.1% | -4.7% |
| interpreter | interrupt_poll_inline | 3.75 | 209% | 0.6% | +3.2% |
| yjit | interrupt_poll_inline | 17.06 | 953% | 1.3% | +6.2% |
| zjit | interrupt_poll_inline | 9.32 | 521% | 1.4% | +3.5% |

Measured on the two-level dispatch with the Integer status register; `status_flag_ivars` became the core's status
afterwards, so its variant file was removed.

### 2026-11-18 — CPU baseline (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 3.72 | 208% | 0.5% | — |
| yjit | baseline | 16.38 | 915% | 0.5% | — |
| zjit | baseline | 9.00 | 503% | 0.4% | — |

### 2026-11-19 — Plan 12: indexed dummy reads (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

Three `rake bench:cpu` runs in one session, merged by hand: the base commit of plan 12 (8977021), plan 12's CPU without
the dummy reads (base cycles charged before `execute`, the NMI polling point), and with them (plan 12, decision 4).
The change column compares each row with the base commit under the same configuration.

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | base commit | 3.39 | 190% | 0.8% | — |
| yjit | base commit | 14.86 | 830% | 1.2% | — |
| zjit | base commit | 7.59 | 424% | 7.0% | — |
| interpreter | without dummy reads | 3.36 | 188% | 1.4% | -0.9% |
| yjit | without dummy reads | 15.22 | 850% | 0.1% | +2.4% |
| zjit | without dummy reads | 8.52 | 476% | 1.8% | +12.3% |
| interpreter | with dummy reads | 3.37 | 188% | 0.7% | -0.6% |
| yjit | with dummy reads | 14.90 | 833% | 2.3% | +0.3% |
| zjit | with dummy reads | 8.54 | 477% | 1.8% | +12.5% |

The polling point and the earlier charge of the base cycles cost nothing measurable; the dummy reads cost about 2%
under YJIT (15.22 → 14.90) and nothing measurable under the interpreter or ZJIT. The base commit's ZJIT run has a 7%
spread, so its +12% is noise rather than a gain. The whole machine ran about 9% slower than on 2026-11-18.

### 2026-11-20 — Plan 19: the board's window table (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

Four `rake bench:cpu` runs in one session, merged by hand, alternating the base commit of plan 19 (361443a, NROM's
single mask `@prg_rom[address & @prg_rom_mirror_mask]`) and plan 19 (`Mappers::Base`'s window table,
`@prg_rom[@prg_window_offsets[window] + (address & PRG_WINDOW_OFFSET_MASK)]`, architecture decision 46). The change
column compares each plan 19 row with the base commit run just before it, under the same configuration.

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | base commit, round 1 | 2.89 | 162% | 8.0% | — |
| yjit | base commit, round 1 | 14.23 | 795% | 3.3% | — |
| zjit | base commit, round 1 | 7.99 | 447% | 2.1% | — |
| interpreter | window table, round 1 | 2.91 | 162% | 1.1% | +0.7% |
| yjit | window table, round 1 | 14.47 | 808% | 0.9% | +1.7% |
| zjit | window table, round 1 | 8.12 | 454% | 0.3% | +1.6% |
| interpreter | base commit, round 2 | 3.20 | 179% | 0.5% | — |
| yjit | base commit, round 2 | 15.09 | 843% | 0.7% | — |
| zjit | base commit, round 2 | 8.36 | 467% | 0.9% | — |
| interpreter | window table, round 2 | 2.95 | 165% | 2.5% | -7.8% |
| yjit | window table, round 2 | 13.95 | 779% | 0.2% | -7.6% |
| zjit | window table, round 2 | 8.11 | 453% | 0.2% | -3.0% |

The two rounds disagree in sign: the base commit alone moved 6% between them (YJIT 14.23 → 15.09), as much as the
effect measured. Averaged, the window table costs about 3% under YJIT (14.66 → 14.21) and the interpreter (3.05 →
2.93) and under 1% under ZJIT (8.18 → 8.12); two earlier runs of the same day, before and after the change, read 14.07
and 13.12 under YJIT. The cost stays under the machine's run-to-run variation; plan 25 measures whole frames, where
the PPU dominates.

### 2026-11-20 — Plan 20: two 4 KiB CHR windows (headless frames, `sprite_hit_tests_2005.10.05/01.basics.nes`)

`rake bench:cpu` runs nestest on the CPU alone and never reads CHR, so the cost of the CHR window table (architecture
decision 50, `@chr[@chr_window_offsets[window] + (address & CHR_WINDOW_OFFSET_MASK)]` instead of
`@chr[@chr_bank_offset + address]`) was measured on whole frames: a script in the session's scratch directory built a
console headless, ran 60 warm-up frames, then timed 200 frames, best and median of 3 runs per configuration. The base
commit of plan 20 (d5266f2) ran from a separate worktree, alternated with plan 20's tree in two rounds. Plan 20's tree
also carries the read-modify-write double write (decision 48), which this ROM's frames barely execute.

| Configuration | Variant | Best fps | Median fps | Change in the median |
|---|---|---|---|---|
| yjit | base commit, round 1 | 14.0 | 13.7 | — |
| yjit | plan 20, round 1 | 13.5 | 13.0 | -5.1% |
| zjit | base commit, round 1 | 14.5 | 13.9 | — |
| zjit | plan 20, round 1 | 14.5 | 13.8 | -0.7% |
| yjit | base commit, round 2 | 13.7 | 13.6 | — |
| yjit | plan 20, round 2 | 13.1 | 12.7 | -6.6% |
| zjit | base commit, round 2 | 14.2 | 13.4 | — |
| zjit | plan 20, round 2 | 14.7 | 13.7 | +2.2% |

Both rounds agree: about 5% under YJIT, nothing measurable under ZJIT. An earlier pair of runs in the same session,
with the machine less loaded, read 20.2 → 19.0 fps (median, YJIT) and 4.2 → 4.4 fps without a JIT. Dropping the
`& CHR_WINDOW_SELECT_MASK` (the PPU bus only hands `$0000-$1FFF`) moved YJIT within noise (19.1 → 19.35), so the
bit-field form stays, alike on the PRG and CHR paths. Plan 21 refines the windows to 1 KiB and plan 25 measures the
whole frame.

### 2026-11-21 — Plan 21: 8 KiB / 1 KiB windows and MMC3's A12 watch (headless frames)

A script in the session's scratch directory built a console headless, ran 60 warm-up frames, then timed 200 frames,
best and median of 3 runs per configuration (as plan 20). The windows (architecture decision 52) were measured with
`sprite_hit_tests_2005.10.05/01.basics.nes` (NROM), the base commit of plan 21 (a53eb27) from a separate worktree
alternated with plan 21's tree in two rounds; plan 21's tree also carries the register sync before mapper writes and v
shown on the PPU bus after PPUADDR and PPUDATA, which this ROM's frames barely reach.

| Configuration | Variant | Best fps | Median fps | Change in the median |
|---|---|---|---|---|
| yjit | base commit, round 1 | 18.6 | 18.6 | — |
| yjit | plan 21, round 1 | 18.1 | 18.1 | -2.7% |
| zjit | base commit, round 1 | 20.5 | 18.8 | — |
| zjit | plan 21, round 1 | 19.8 | 18.4 | -2.1% |
| yjit | base commit, round 2 | 19.0 | 19.0 | — |
| yjit | plan 21, round 2 | 18.3 | 18.3 | -3.7% |
| zjit | base commit, round 2 | 20.9 | 19.1 | — |
| zjit | plan 21, round 2 | 19.7 | 18.3 | -4.2% |

The A12 watch (decision 54, `Mmc3#ppu_read` handing every pattern fetch to `Mmc3::A12Watcher`) was measured on Super
Mario Bros. 3's title screen, plan 21's tree against the same tree with `Mmc3#ppu_read` removed in the benchmark
process (the base's read, no watch).

| Configuration | Variant | Best fps | Median fps | Change in the median |
|---|---|---|---|---|
| yjit | A12 watch, round 1 | 16.6 | 16.5 | -1.2% |
| yjit | no watch, round 1 | 16.8 | 16.7 | — |
| zjit | A12 watch, round 1 | 18.4 | 17.4 | -3.3% |
| zjit | no watch, round 1 | 19.1 | 18.0 | — |
| yjit | A12 watch, round 2 | 16.4 | 16.3 | +0.6% |
| yjit | no watch, round 2 | 16.2 | 16.2 | — |
| zjit | A12 watch, round 2 | 18.1 | 17.0 | -5.0% |
| zjit | no watch, round 2 | 19.2 | 17.9 | — |

The finer windows cost about 3% under both JITs, within the run-to-run variation plans 19 and 20 saw; the A12 watch is
within noise under YJIT and costs 3-5% under ZJIT. Neither calls for the dot-260 shortcut; plan 25 measures the whole
frame.

### 2026-11-22 — Baseline (base commit 818529a) — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Frames per second | ms per frame | % of real time | Spread | Frame digest | Audio digest |
|---|---|---|---|---|---|---|
| interpreter | 4.3 | 230.5 | 7% | 2.2% | f0903fbc59bf | 10369a5b40df |
| yjit | 14.2 | 70.3 | 24% | 2.8% | f0903fbc59bf | 10369a5b40df |
| zjit | 12.7 | 78.9 | 21% | 2.2% | f0903fbc59bf | 10369a5b40df |

### 2026-11-22 — Plan 25, step 1: inline flag tests on hot paths (A/B against 818529a)

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

`bench/frame.rb` with its defaults (Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60),
the base commit from a git worktree with the same benchmark copied in, alternated with the working tree in two rounds.
Every `anybits?`/`nobits?`/`allbits?` on the hot paths became `(value & FLAG) != 0` (architecture decision 72). Every
run's digests were f0903fbc59bf (frame) and 10369a5b40df (audio), the baseline's.

| Configuration | Variant | Frames per second | ms per frame | Spread | Change in ms per frame |
|---|---|---|---|---|---|
| yjit | base commit, round 1 | 14.1 | 70.9 | 1.5% | — |
| yjit | inline flag tests, round 1 | 18.3 | 54.5 | 3.8% | -23.1% |
| zjit | base commit, round 1 | 12.8 | 78.1 | 1.7% | — |
| zjit | inline flag tests, round 1 | 14.5 | 68.8 | 2.2% | -11.9% |
| yjit | base commit, round 2 | 14.1 | 70.8 | 1.0% | — |
| yjit | inline flag tests, round 2 | 18.3 | 54.7 | 1.2% | -22.7% |
| zjit | base commit, round 2 | 12.1 | 82.7 | 29.9% | — |
| zjit | inline flag tests, round 2 | 12.0 | 83.6 | 5.4% | +1.1% |

Kept: about -23% of the frame's time under YJIT, more than the renderer alone measured in the plan's review (-15%),
since the CPU's status flags, the APU and the mappers are converted too. ZJIT's second round is noise (a 30% spread in
the base run).

### 2026-11-22 — Plan 25, step 2: the renderer as a per-dot pipeline (A/B against 818529a)

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

The same procedure as step 1, the working tree carrying both steps (architecture decisions 72 and 73): the renderer
owns the background shift registers, composes each pixel in one method from the sprite line's entries, asks the
priority multiplexer only where both layers are opaque, and the picture reads palette RAM directly. Every run's digests
were the baseline's.

| Configuration | Variant | Frames per second | ms per frame | Spread | Change in ms per frame |
|---|---|---|---|---|---|
| yjit | base commit, round 1 | 13.9 | 71.9 | 1.6% | — |
| yjit | steps 1 and 2, round 1 | 22.5 | 44.3 | 0.5% | -38.4% |
| zjit | base commit, round 1 | 12.7 | 78.8 | 2.7% | — |
| zjit | steps 1 and 2, round 1 | 15.5 | 64.5 | 0.7% | -18.1% |
| yjit | base commit, round 2 | 14.6 | 68.7 | 0.6% | — |
| yjit | steps 1 and 2, round 2 | 22.8 | 43.9 | 1.9% | -36.1% |
| zjit | base commit, round 2 | 12.7 | 79.0 | 0.9% | — |
| zjit | steps 1 and 2, round 2 | 15.8 | 63.3 | 0.9% | -19.9% |

Kept: step 2 alone takes the frame from about 54.5 ms (step 1) to 44.1 ms under YJIT, -19%. A first version that kept
one private method per stage (the background pixel, the layer choice) measured only -8% (50.0 ms); folding them into
one `draw` gave the rest. A throwaway prototype that also grouped the flag tests of `run_dot` by stage showed no gain
from the grouping alone (52.2 → 55.4 ms, noise), so it was not kept.

### 2026-11-22 — Final (plan 25) — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Frames per second | ms per frame | % of real time | Spread | Frame digest | Audio digest |
|---|---|---|---|---|---|---|
| interpreter | 5.2 | 192.1 | 9% | 1.6% | f0903fbc59bf | 10369a5b40df |
| yjit | 23.4 | 42.7 | 39% | 0.7% | f0903fbc59bf | 10369a5b40df |
| zjit | 15.4 | 65.1 | 26% | 7.5% | f0903fbc59bf | 10369a5b40df |

### 2026-11-22 — CPU baseline (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 1.00 | 56% | 4.8% | — |
| yjit | baseline | 4.25 | 237% | 3.6% | — |
| zjit | baseline | 2.89 | 162% | 0.6% | — |

### 2026-11-22 — CPU variants (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 1.05 | 59% | 0.0% | — |
| interpreter | dispatch_lambda_table | 1.08 | 61% | 0.1% | +2.8% |
| interpreter | memory_string | 1.09 | 61% | 0.2% | +3.0% |
| interpreter | memory_io_buffer | 1.04 | 58% | 0.3% | -0.9% |
| interpreter | bits_helpers | 1.04 | 58% | 4.8% | -1.2% |
| interpreter | interrupt_poll_inline | 1.21 | 67% | 0.1% | +14.4% |
| yjit | baseline | 4.51 | 252% | 0.3% | — |
| yjit | dispatch_lambda_table | 4.30 | 240% | 0.2% | -4.7% |
| yjit | memory_string | 4.42 | 247% | 0.2% | -2.2% |
| yjit | memory_io_buffer | 4.11 | 230% | 0.3% | -8.9% |
| yjit | bits_helpers | 4.54 | 253% | 0.3% | +0.5% |
| yjit | interrupt_poll_inline | 4.76 | 266% | 0.2% | +5.5% |
| zjit | baseline | 2.96 | 166% | 0.2% | — |
| zjit | dispatch_lambda_table | 3.22 | 180% | 0.3% | +8.7% |
| zjit | memory_string | 2.98 | 166% | 0.2% | +0.4% |
| zjit | memory_io_buffer | 2.81 | 157% | 0.2% | -5.2% |
| zjit | bits_helpers | 2.86 | 160% | 0.1% | -3.5% |
| zjit | interrupt_poll_inline | 3.28 | 183% | 0.2% | +10.7% |

### 2026-11-22 — Plan 28: the sync deadline, ranges of dots and whole tiles (A/B against 370614b)

Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60, YJIT, `bench/frame.rb` run in turn
on a worktree of 370614b and on the working tree, three rounds:

| Round | 370614b | Plan 28 |
|---|---|---|
| 1 | 42.5 ms | 36.1 ms |
| 2 | 44.6 ms | 35.9 ms |
| 3 | 44.5 ms | 35.7 ms |

Every run's digests were f0903fbc59bf (frame) and 10369a5b40df (audio). The prototypes that chose the design
(monkeypatches over 370614b, one session, YJIT, about 46 ms for the base) measured:

- sync deadline: ~43 ms;
- + ranges: ~40 ms;
- + whole tiles unrolled: ~34 ms;
- whole tiles as an inline loop instead: ~48 ms.

### 2026-11-22 — Final (plan 28) — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Frames per second | ms per frame | % of real time | Spread | Frame digest | Audio digest |
|---|---|---|---|---|---|---|
| interpreter | 7.0 | 142.3 | 12% | 2.4% | f0903fbc59bf | 10369a5b40df |
| yjit | 27.9 | 35.8 | 46% | 1.7% | f0903fbc59bf | 10369a5b40df |
| zjit | 19.4 | 51.6 | 32% | 1.1% | f0903fbc59bf | 10369a5b40df |

### 2026-11-23 — Final (plan 29) — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Frames per second | ms per frame | % of real time | Spread | Frame digest | Audio digest |
|---|---|---|---|---|---|---|
| interpreter | 10.2 | 97.7 | 17% | 1.4% | f0903fbc59bf | 10369a5b40df |
| yjit | 34.1 | 29.3 | 57% | 2.6% | f0903fbc59bf | 10369a5b40df |
| zjit | 30.3 | 33.0 | 50% | 1.7% | f0903fbc59bf | 10369a5b40df |

### 2026-11-23 — Final (plan 30) — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Frames per second | ms per frame | % of real time | Spread | Frame digest | Audio digest |
|---|---|---|---|---|---|---|
| interpreter | 14.5 | 68.8 | 24% | 2.0% | f0903fbc59bf | 10369a5b40df |
| yjit | 46.6 | 21.4 | 78% | 2.0% | f0903fbc59bf | 10369a5b40df |
| zjit | 39.5 | 25.3 | 66% | 2.0% | f0903fbc59bf | 10369a5b40df |

### 2026-11-23 — Final (plan 31) — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Frames per second | ms per frame | % of real time | Spread | Frame digest | Audio digest |
|---|---|---|---|---|---|---|
| interpreter | 17.2 | 58.3 | 29% | 3.3% | f0903fbc59bf | 10369a5b40df |
| yjit | 61.5 | 16.3 | 102% | 2.4% | f0903fbc59bf | 10369a5b40df |
| zjit | 44.5 | 22.5 | 74% | 2.9% | f0903fbc59bf | 10369a5b40df |

### 2026-11-23 — Plan 32: the window's presentation

After plan 31 the emulation ran at 61.5 fps under YJIT but the window showed 50-52 fps. The window's frame was timed by
part in a hidden raylib window (YJIT, Super Mario Bros. 3 world 1-1 from its input script, 600 warm-up frames then 1200
timed, no pacing, no audio device), two runs each; the emulation's own spread between runs (15.7-18.3 ms) is the
machine's, not the window's.

| Part of the window's frame | RGB on the CPU (before) | Palette shader (prototype) | Built (`Frontends::RaylibPicture`) |
|---|---|---|---|
| Emulation (`Console#run_frame`) | 15.9-18.0 ms | 15.7-16.1 ms | 15.8-18.3 ms |
| `present` | 3.05-3.43 ms | 0.76-0.82 ms | 0.79-0.88 ms |
| `queue_audio` | ~0 | ~0 | ~0 |
| GC | 0.17-0.19 ms a frame, 31 runs | 0.00 ms, 2 runs | 0.00-0.02 ms, 2 runs |
| Whole frame | 19.0-21.4 ms (47-53 fps) | 16.5-16.9 ms (59-61 fps) | 16.6-19.2 ms (52-60 fps) |

The pieces of `present`, each alone (YJIT, 300 calls on a frame of varied pixels):

| Piece | ms |
|---|---|
| `Frontends::Palette.rgb` (`COLOURS.values_at(*frame_buffer).join`) | 2.86 |
| `FFI::Pointer#put_bytes` of its result | 0.006 |
| `frame_buffer.pack('S<*')` | 2.24 |
| `FFI::Pointer#put_array_of_uint16(0, frame_buffer)` | 0.35 |
| Best CPU lookup: an Integer RGBA table, `values_at`, `put_array_of_uint32` | 1.34 |
| `UpdateTexture`, drawing and `EndDrawing` | ~0.4-0.5 |

**The palette lookup on the GPU: kept** (architecture decision 92). `present` falls from about 3.2 ms to 0.8 ms, and
with nothing frame-sized allocated the window's GC runs fall from 31 to 2 per 1200 frames. `pack('S<*')`, which the
plan proposed for the upload, costs as much as the lookup; FFI's `put_array_of_uint16` copies the array in C. The CPU
path was not built: its best form would still leave about 1.8 ms. What remains of `present` is the upload (0.35 ms)
and raylib's drawing.

`rake bench:frontends` (nestest, 600 frames, medians), before and after:

| JIT | Present before (ms) | Present after (ms) | Frame before (ms) | Frame after (ms) |
|---|---|---|---|---|
| interpreter | 3.01 | 0.84 | 49.47 | 47.77 |
| yjit | 2.88 | 0.73 | 12.53 | 10.35 |
| zjit | 2.92 | 0.76 | 25.85 | 23.85 |

The remaining gap, when the window falls short of 60 fps, is the emulation: about 15.5-16.3 ms a frame under YJIT in
`rake bench:frames` (below), 16.6 ms being a frame of real time, with the window's own part at about 0.8 ms.

**Played** (the user, the real window with audio): Super Mario Bros. 3 world 1-1 runs at about 60 fps with audio free
of crackles (M7 closes). Super Pitfall drops to 48-53 fps in play (about 60 on its black screens): headless, under
YJIT, 900 warm-up frames then 3 runs of 120 with Right held after Start, it took 23.2 ms a frame against 20.7 ms for
Super Mario Bros. 3 in the same conditions (1200 warm-up, 3 runs of 120, the machine slower in that session than in the
table below), about 12% heavier. Plan 33 takes that gap.

### 2026-11-23 — Final (plan 32) — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Frames per second | ms per frame | % of real time | Spread | Frame digest | Audio digest |
|---|---|---|---|---|---|---|
| interpreter | 17.8 | 56.1 | 30% | 2.0% | f0903fbc59bf | 10369a5b40df |
| yjit | 64.7 | 15.5 | 108% | 1.4% | f0903fbc59bf | 10369a5b40df |
| zjit | 46.6 | 21.5 | 77% | 2.7% | f0903fbc59bf | 10369a5b40df |

### 2026-11-23 — Plan 33: Super Pitfall's emulation cost

Super Pitfall (the user's dump, UxROM) played at 48-53 fps in the window where Super Mario Bros. 3 plays at 60. Work a
frame, counted under YJIT over 600 frames after 900 of warm-up (Super Pitfall from
`spec/fixtures/super_pitfall_first_screens.yml`: Start at 200, Right from 600):

| A frame | Super Mario Bros. 3 | Super Pitfall |
|---|---|---|
| CPU steps | 9 383 | 9 413 |
| Whole PPU tiles | 7 288 | 4 682 |
| Forced blank dots | 1 619 | 23 968 |
| APU cycles run one by one | 304 | 4 358 (29 780 at the peaks) |

Frame by frame, the black screens (whole frames in forced blank) took about 15.0 ms, less than play, so forced blank
was left alone. In play the median was 15-17 ms with peaks of 28-37 ms, each a frame whose 29 780 APU cycles all ran
one by one: the sound effects play the triangle at period 0 (a clock every cycle, the way games silence it) and the
noise at its shortest period (a clock every 4 cycles, 7 445 a frame), and each clock cut the APU's run. The CHR RAM
read path is the same code as CHR ROM's (`PpuBus#read` showed more in the profile only because YJIT inlines the
monomorphic mapper), and the CPU and PPU did no more work than in Super Mario Bros. 3.

Prototypes, frames 721-1080 of Super Pitfall in play (ms a frame; digests 0c8f391ad522 / 6759c1e3dbdd unchanged in
every one, and Super Mario Bros. 3's too):

| Version | Mean | Median | p90 | Max |
|---|---|---|---|---|
| Before | 17.8-18.0 | 15.6-15.8 | 26.8-27.2 | 31-37 |
| A: the triangle goes clock by clock between the other units' changes | 16.2-16.4 | 16.0 | 18.7-19.0 | 26-29 |
| A + a 32-level pattern in the resampler at period 0 | 15.7 | 15.4 | 17.6 | 27 |
| B: the triangle and the noise go clock by clock between the slow units' changes | 16.1 | 15.4 | 19.6 | 22.4 |

**B built** (`Apu::FastChannels`, architecture decisions 94-96), the same session as its baseline (the machine faster
than in the prototypes' session):

| Frames | Before | After |
|---|---|---|
| Super Pitfall 721-1080 (play), mean / median / p90 / max | 16.7 / 14.5 / 25.2 / 28.3-29.7 | 14.4 / 14.2 / 16.6 / 17.9 |
| Super Mario Bros. 3 1201-1500 (world 1-1), mean / max | 15.0 / 18.2 | 14.9 / 18.9 |

`ruby --yjit bench/frame.rb --rom "roms/Super Pitfall (USA).nes" --input spec/fixtures/super_pitfall_first_screens.yml
--warm-up-frames 720 --frames 360 --runs 1`: 17.7-18.0 ms before, 14.4 ms after, digests 0c8f391ad522 / 6759c1e3dbdd
both times. Super Pitfall's mean in play is now below Super Mario Bros. 3's, and its worst frame under 18 ms.

The window's frame by part, Super Pitfall frames 721-1080 in a hidden raylib window under YJIT (no pacing, no audio
device), the same session for both (the machine slower than in the headless runs above, its display just woken):

| Part | Before | After |
|---|---|---|
| Emulation (`Console#run_frame`) | 18.2-18.5 ms | 15.6-15.7 ms |
| `present` | 0.8-1.0 ms | 1.0 ms |
| Whole frame, mean / p90 / max | 19.2 / 28.0 / 34-40 ms (52 fps) | 16.6-16.7 / 18.8-19.0 / 28-30 ms (59.8-60.4 fps) |

The 52 fps before match the 48-53 fps seen in play. After, the window's mean frame stands at the 16.7 ms of real time:
what remains is the emulation's ordinary cost, the same as Super Mario Bros. 3's, and a few isolated frames of 28-30 ms
(10% of the frames are above 19 ms).

### 2026-11-23 — Final (plan 33) — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Frames per second | ms per frame | % of real time | Spread | Frame digest | Audio digest |
|---|---|---|---|---|---|---|
| interpreter | 18.5 | 54.0 | 31% | 3.3% | f0903fbc59bf | 10369a5b40df |
| yjit | 66.8 | 15.0 | 111% | 1.0% | f0903fbc59bf | 10369a5b40df |
| zjit | 48.4 | 20.6 | 81% | 3.0% | f0903fbc59bf | 10369a5b40df |

### 2026-11-24 — Plan 26: CPU on CRuby and Spinel (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 1.92 | 107% | 0.1% | — |
| yjit | baseline | 10.99 | 614% | 2.6% | — |
| zjit | baseline | 5.67 | 317% | 0.5% | — |
| spinel | baseline | 8.42 | 471% | 0.8% | — |
| spinel + RBS | baseline | 16.69 | 932% | 0.3% | — |
| spinel + RBS, wrap | baseline | 17.60 | 983% | 0.3% | — |

### 2026-11-24 — Plan 26: frames on CRuby and Spinel — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Frames per second | ms per frame | % of real time | Spread | Frame digest | Audio digest |
|---|---|---|---|---|---|---|
| interpreter | 18.0 | 55.4 | 30% | 3.5% | f0903fbc59bf | 10369a5b40df |
| yjit | 65.0 | 15.4 | 108% | 1.3% | f0903fbc59bf | 10369a5b40df |
| zjit | 42.7 | 23.4 | 71% | 9.0% | f0903fbc59bf | 10369a5b40df |
| spinel | 95.3 | 10.5 | 159% | 1.8% | f0903fbc59bf | 10369a5b40df |
| spinel + RBS | 160.9 | 6.2 | 268% | 3.1% | f0903fbc59bf | 10369a5b40df |
| spinel + RBS, wrap | 178.7 | 5.6 | 297% | 4.4% | f0903fbc59bf | 10369a5b40df |

The two tables below are a second run of `rake bench:spinel`, after the review's fixes, with `RUBYOPT=--yjit` in the
environment on purpose: the task now clears it, and the interpreter rows stay without a JIT. The machine was busy
during its frames (the interpreter's runs spread 64%, YJIT's frame rate fell from 65.0 to 57.7), so docs/spinel.md
quotes the run above; the ratios between Spinel's builds hold in both.

### 2026-11-24 — Plan 26: CPU on CRuby and Spinel (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +YJIT +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 1.96 | 109% | 1.3% | — |
| yjit | baseline | 10.73 | 599% | 2.4% | — |
| zjit | baseline | 5.62 | 314% | 5.2% | — |
| spinel | baseline | 8.39 | 469% | 3.3% | — |
| spinel + RBS | baseline | 16.22 | 906% | 9.0% | — |
| spinel + RBS, wrap | baseline | 16.69 | 933% | 1.1% | — |

### 2026-11-24 — Plan 26: frames on CRuby and Spinel — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.0.9 (2026-10-23 revision 3e93b23afc) +YJIT +PRISM [x86_64-darwin24]; Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz

| Configuration | Frames per second | ms per frame | % of real time | Spread | Frame digest | Audio digest |
|---|---|---|---|---|---|---|
| interpreter | 11.4 | 87.6 | 19% | 64.2% | f0903fbc59bf | 10369a5b40df |
| yjit | 57.7 | 17.3 | 96% | 3.7% | f0903fbc59bf | 10369a5b40df |
| zjit | 39.1 | 25.6 | 65% | 6.9% | f0903fbc59bf | 10369a5b40df |
| spinel | 94.0 | 10.6 | 156% | 6.2% | f0903fbc59bf | 10369a5b40df |
| spinel + RBS | 166.4 | 6.0 | 277% | 2.1% | f0903fbc59bf | 10369a5b40df |
| spinel + RBS, wrap | 174.0 | 5.7 | 289% | 3.9% | f0903fbc59bf | 10369a5b40df |

### 2026-11-25 — Plan 39: the audio device's period on Linux

ruby 4.0.10 (2026-11-19 revision a704b7cd95) +YJIT +PRISM [x86_64-linux]; 11th Gen Intel(R) Core(TM) i7-1185G7 @
3.00GHz; Hyprland, PipeWire 1.6.9 with its Pulse server, 48 kHz, graph quantum 256.

The user's Linux laptop showed about 53 fps in the window where the Mac plays at 60, although its emulation is faster:
`bench/frame.rb` (1200 warm-up frames, 5 runs of 60) took 10.2 ms a frame (98 fps, digests f0903fbc59bf /
10369a5b40df) against the Mac's 15.0 ms. The window's frame by part, Super Mario Bros. 3 world 1-1 from its input
script in a hidden raylib window under YJIT, 600 warm-up frames then 900 timed:

| Pacing | Emulation | Pacing's wait | Whole frame, mean / p50 / p90 |
|---|---|---|---|
| None | 9.9 ms | — | 10.1 / 10.1 / 11.0 ms (98.6 fps) |
| Timer (`Frontends::FramePacing`) | 9.9 ms | 6.3 ms | 16.6 / 16.6 / 16.7 ms (60.1 fps) |
| Audio, before | 9.7-12.4 ms | 5.9-8.6 ms | 18.7 / 20.5-21.0 / 21.7-21.9 ms (53.4 fps) |
| Audio, after (`PULSE_LATENCY_MSEC` 15) | 9.7-9.8 ms | 6.5 ms | 16.6 / 16.1 / 20.8-20.9 ms (60.1-60.2 fps) |

The audio stream alone, no emulator, a sub-buffer refilled as soon as raylib says it was played (6 s):

| Sub-buffer, latency asked | Chunks a second | Samples of ours a second | Gap between refills, p50 |
|---|---|---|---|
| 800, Pulse client default | 53.3 | 42 600 | 21.3 ms |
| 1600 / 2400 / 4096, default | 30.0 / 20.0 / 11.7 | 48 000 | 32.0 / 53.2 / 85.3 ms |
| 800, `PULSE_LATENCY_MSEC` 5 / 10 / 15 / 20 | 60.0 | 48 000 | 16.0 ms |
| 800, `PULSE_LATENCY_MSEC` 30 (a user's value, kept after the change) | 44.5 | 35 600 | 21.4 ms |
| 800, `PIPEWIRE_QUANTUM=256/48000` | 53.3 | 42 600 | 21.3 ms |

The window with audio pacing under `PULSE_LATENCY_MSEC` 10 / 20 / 25 / 30, before the change: 60.1 / 60.1 / 53.5 /
44.5 fps. The device asks for about 1024 samples at a time through the Pulse client; raylib serves a request only up to
the first sub-buffer already played and zero-fills the rest, so each chunk of 800 samples stood for about 898 of real
time and the pacing, which follows the device, ran at 48 000 / 898 ≈ 53.4 fps. A latency of 15 ms keeps the requests
within one sub-buffer.

### 2026-11-25 — Plan 35: save states

Same machine as plan 39. Each game ran 600 frames, pressing Right now and then, from its power-up under YJIT. Then
`Saves::ConsoleState#encode` saved it, and a new console of the same cartridge loaded the state. The probe is outside
the repository.

"First" is the first save or load of a game: it takes the console's shape (`Saves::Shape`, about 18 ms on SMB3) once.
The last two columns are a frame's time over 300 frames after 60 of warm-up, for the console that kept running and the
restored one, which run the same frames. Over three runs (the third beside the test suite) they differed in both
directions, within the noise.

| Game | Board | State | Picture | Save (first) | Load (first) | Frame running / restored |
|---|---|---|---|---|---|---|
| Bomberman II | MMC1 | 12,119 B | 259 B | 5.1 ms (20.2) | 4.2 ms (16.1) | 8.25 / 8.55 ms |
| Castlevania | UxROM | 14,311 B | 259 B | 4.0 ms (16.0) | 3.8 ms (14.9) | 9.60 / 10.79 ms |
| The Legend of Zelda | MMC1 | 17,977 B | 1,929 B | 5.6 ms (19.2) | 4.0 ms (17.3) | 10.23 / 8.76 ms |
| Mario Bros. | NROM | 9,335 B | 1,637 B | 4.0 ms (11.0) | 4.3 ms (10.6) | 8.65 / 8.76 ms |
| Super Mario Bros. 3 | MMC3 | 15,466 B | 5,604 B | 5.9 ms (32.9) | 3.8 ms (30.6) | 10.78 / 10.70 ms |
| Super Pitfall | UxROM | 11,712 B | 259 B | 4.4 ms (17.2) | 3.8 ms (16.5) | 9.04 / 8.60 ms |

The picture (`Frontends::Screenshot`) takes 1.7-3.0 ms. With the ROM inside, SMB3's uncompressed dump would be
1,265,209 bytes, 971 KB of it PRG and CHR ROM.

### 2026-11-25 — Frames — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.0.10 (2026-11-19 revision a704b7cd95) +YJIT +PRISM [x86_64-linux]; x86_64-pc-linux

| Configuration | Frames per second | ms per frame | % of real time | Spread | Frame digest | Audio digest |
|---|---|---|---|---|---|---|
| yjit | 95.8 | 10.4 | 159% | 1.9% | f0903fbc59bf | 10369a5b40df |
| yjit | 89.0 | 11.2 | 148% | 2.9% | f0903fbc59bf | 10369a5b40df |
| yjit | 91.9 | 10.9 | 153% | 2.7% | f0903fbc59bf | 10369a5b40df |

The frame digests are unchanged by plan 37, which leaves the core alone.

### 2026-12-09 — Plan 45: the PPU fidelity pass — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.0.10 +YJIT; `ruby --yjit bench/frame.rb`, alternating the base commit (d6db6f5) and the plan's tree, 4 rounds each.

| Configuration | Round 1 | Round 2 | Round 3 | Round 4 | Mean | Frame digest | Audio digest |
|---|---|---|---|---|---|---|---|
| base (d6db6f5) | 97.4 | 92.7 | 92.6 | 93.3 | 94.0 | f0903fbc59bf | 10369a5b40df |
| plan 45 | 97.2 | 91.6 | 92.3 | 92.8 | 93.5 | f0903fbc59bf | 10369a5b40df |

0.6% slower (each pair 0.2-1.2%), inside decision 6's 2%. A first `IoLatch` that checked all 8 bits' ages on every read
cost 2.6% over 6 rounds; keeping the oldest load's dot makes a read one comparison until a bit is due to decay. The
sprite evaluation moved from dot 257 to 65 costs one flag test per tile. The digests are unchanged: OAM cannot change
during rendering, so evaluating at 65 instead of 257 only differs when PPUCTRL changes the sprite height in between,
which SMB3 does not do in this run.

### 2026-11-25 — ROM browser (plan 37)

YJIT, on the same machine. Each of the six local games was left alone from power-up and watched by
`Frontends::Browser::MotionWatch`: the frame at which a second first shows 30 different pictures, where its preview
state is cached.

| Game | Moving from frame | What moves |
|---|---|---|
| Bomberman II | 180 | the opening scene |
| Castlevania | 840 | the demo, after the title |
| The Legend of Zelda | 120 | the title's waterfall |
| Mario Bros. | 960 | the demo, after the title |
| Super Mario Bros. 3 | 120 | the curtain and the opening |
| Super Pitfall | 1320 | the demo, after a title that blinks |

Building a console takes 1-3 ms, restoring a preview state about 4 ms, composing the menu's frame 0.56 ms and hashing
a frame buffer 0.43 ms. The browser's loop run headless over `roms/` takes 11-12 ms a menu frame with the preview
running live, within a frame's 16.7 ms.

### 2026-12-09 — Plan 46: the discrete-logic boards — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.0.10 +YJIT; `ruby --yjit bench/frame.rb`, alternating the base commit (1014ab6) and the plan's tree, 6 rounds each.

| Configuration | Round 1 | Round 2 | Round 3 | Round 4 | Round 5 | Round 6 | Mean | Frame digest | Audio digest |
|---|---|---|---|---|---|---|---|---|---|
| base (1014ab6) | 95.8 | 90.4 | 88.8 | 88.9 | 89.7 | 91.7 | 90.9 | f0903fbc59bf | 10369a5b40df |
| plan 46 | 83.4 | 91.3 | 91.9 | 94.0 | 91.6 | 87.5 | 90.0 | f0903fbc59bf | 10369a5b40df |

Noise: the mean is 1.0% lower, all of it the tree's first round, and the median 1.6% higher. Nothing NROM or MMC3 runs
changed (the new boards are files of their own; `Base` only gained the private `bus_conflict`, CNROM's), and the
digests are unchanged.

### 2026-12-10 — Plan 48: the machine, the build and the A/B since plan 41

The user's Linux laptop: 11th Gen Intel Core i7-1185G7 @ 3.00GHz, Linux 7.3.6, on mains power, `intel_pstate` with
the `powersave` governor and power-profiles-daemon's `performance` profile, nothing else running (an emulator left
open in another terminal had first cost about 20%: 70-72 fps instead of 89-95). The six tables after this section
were written by `rake bench:cpu`, `bench:variants` and `bench:frames`, which name the machine `x86_64-pc-linux` (they
read the CPU's name with macOS's `sysctl`). They were run twice, the first session's spreads reaching 7.4% (CPU,
interpreter) and 14.4% (frames, YJIT); the Findings quote the second. Its CPU and frame tables are within 3.4%; its
variants table has rows above 3% (YJIT's `interrupt_poll_inline` at 9.6%), which agree with the first session's
within a few points; that variant was measured again alone (Findings). The 3% rule of decision 3 applies to the
tables the Findings quote.

**The build.** Until this plan the laptop ran mise's precompiled Ruby 4.0.10 (`--enable-yjit` only: `--zjit` ran the
interpreter). It was rebuilt from source with `--enable-yjit --enable-zjit` (and ruby-build's `--enable-shared`),
same version and revision. Measured on the precompiled binary just before:

| Workload | interpreter | yjit |
|---|---|---|
| Frames (fps) | 26.6 | 95.2, 89.1 |
| nestest (MHz) | 2.95 | 15.87 |

The source build's tables read frames 24.4-26.9 and 88.7-89.4, nestest 2.93-3.15 and 15.45-15.64; YJIT's first
precompiled run (95.2) is above every source-build run, its second inside them. Two runs cannot separate the builds
at this noise. The one configure difference that could matter is `--enable-shared` (Ruby's code in `libruby.so`,
called through the PLT).

**The A/B.** A worktree at `f9273dc` (plan 41 done; the core as plan 33 left it, which the 2026-11-25 table measured)
against the plan's tree (`abf7895`, after plans 42-47), on the rebuilt Ruby, `ruby [--yjit | --zjit] bench/frame.rb`
and `bench/cpu.rb` in alternating processes: 4 rounds of frames, 3 of nestest, base first in each pair; after the
review, 2 more rounds of YJIT's frames.

| Workload | Configuration | f9273dc, each round | Mean | Plan 48's tree, each round | Mean | Change |
|---|---|---|---|---|---|---|
| Frames (fps) | interpreter | 27.2, 25.5, 27.2, 25.9 | 26.4 | 27.1, 27.2, 24.7, 25.0 | 26.0 | -1.6% |
| Frames (fps) | yjit | 92.2, 89.2, 91.9, 84.5, 98.4, 91.2 | 91.2 | 90.0, 88.3, 90.9, 90.2, 95.0, 89.6 | 90.7 | -0.6% |
| Frames (fps) | zjit | 71.7, 71.4, 71.1, 71.4 | 71.4 | 71.5, 70.9, 71.6, 71.6 | 71.4 | +0.1% |
| nestest (MHz) | interpreter | 2.91, 2.82, 2.86 | 2.87 | 2.78, 3.00, 2.79 | 2.86 | -0.3% |
| nestest (MHz) | yjit | 15.89, 16.06, 16.10 | 16.01 | 16.39, 16.69, 16.70 | 16.60 | +3.6% |
| nestest (MHz) | zjit | 6.59, 6.62, 6.48 | 6.56 | 6.56, 6.62, 6.56 | 6.58 | +0.2% |

Every frame run printed f0903fbc59bf / 10369a5b40df on both sides. The interpreter's pairs went from -9.0% to +6.8%
(spreads up to 9.7%). YJIT's frame pairs: -2.4, -1.0, -1.1, +6.7, -3.5 and -1.8%; the medians 91.6 and 90.1 fps
(-1.6%). YJIT's nestest gain held in each pair (+3.2% to +3.9%), although the tree's third run spread 32.1% within
its own 5 runs (its median is what the table shows), and no file on its path changed (`Mappers::Base` only gained
the private `bus_conflict`): code placement or drift, not a change of the CPU.

**`rake bench:frontends`** (it prints its table): `ruby 4.0.10 +PRISM [x86_64-linux]`, nestest in the raylib window
at 3×, unpaced, 600 frames, medians.

| Backend | JIT | Present (ms) | Frame (ms) | Frames per second |
|---|---|---|---|---|
| raylib | interpreter | 0.44 | 29.02 | 34.5 |
| raylib | yjit | 0.31 | 7.51 | 133.1 |
| raylib | zjit | 0.36 | 16.03 | 62.4 |

YJIT's 7.51 ms is inside the two states plan 44 saw on this machine (6.5 and 7.9 ms).

**ZJIT's options** (plan 48, decision 4: the tables use the defaults; this is a probe, not a recommendation of the
release notes). `bench/frame.rb` under `--zjit` and two values of `--zjit-num-profiles` (the profiled calls before a
method compiles, default 5), alternating, 3 rounds; digests unchanged in every run:

| Option | Round 1 | Round 2 | Round 3 | Mean | Change |
|---|---|---|---|---|---|
| defaults | 70.8 | 70.0 | 71.4 | 70.7 | — |
| `--zjit-num-profiles=20` | 77.7 | 78.6 | 78.5 | 78.3 | +10.7% |
| `--zjit-num-profiles=50` | 80.3 | 80.2 | 80.3 | 80.3 | +13.5% |

A first, single round with `--zjit-call-threshold=200` read 49.5 fps and with 1000 (and 50 profiles) 54.0: compiling
later costs more than it gains.

### 2026-12-10 — CPU baseline (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.0.10 (2026-11-19 revision a704b7cd95) +PRISM [x86_64-linux]; x86_64-pc-linux

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 2.93 | 164% | 7.4% | — |
| yjit | baseline | 15.45 | 863% | 2.2% | — |
| zjit | baseline | 6.52 | 364% | 0.8% | — |

### 2026-12-10 — CPU variants (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.0.10 (2026-11-19 revision a704b7cd95) +PRISM [x86_64-linux]; x86_64-pc-linux

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 2.96 | 165% | 0.2% | — |
| interpreter | dispatch_lambda_table | 2.90 | 162% | 2.4% | -1.9% |
| interpreter | memory_string | 2.85 | 159% | 0.9% | -3.5% |
| interpreter | memory_io_buffer | 2.76 | 154% | 0.9% | -6.6% |
| interpreter | bits_helpers | 2.79 | 156% | 0.1% | -5.6% |
| interpreter | interrupt_poll_inline | 3.65 | 204% | 0.5% | +23.4% |
| yjit | baseline | 15.95 | 891% | 0.5% | — |
| yjit | dispatch_lambda_table | 14.17 | 791% | 0.4% | -11.2% |
| yjit | memory_string | 15.24 | 852% | 3.6% | -4.4% |
| yjit | memory_io_buffer | 12.48 | 697% | 0.5% | -21.8% |
| yjit | bits_helpers | 16.32 | 912% | 0.8% | +2.3% |
| yjit | interrupt_poll_inline | 18.76 | 1048% | 0.3% | +17.6% |
| zjit | baseline | 5.95 | 333% | 3.6% | — |
| zjit | dispatch_lambda_table | 6.40 | 358% | 5.1% | +7.5% |
| zjit | memory_string | 5.96 | 333% | 4.2% | +0.1% |
| zjit | memory_io_buffer | 5.40 | 302% | 2.7% | -9.3% |
| zjit | bits_helpers | 5.62 | 314% | 6.3% | -5.7% |
| zjit | interrupt_poll_inline | 6.60 | 369% | 2.0% | +10.9% |

### 2026-12-10 — Frames — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.0.10 (2026-11-19 revision a704b7cd95) +PRISM [x86_64-linux]; x86_64-pc-linux

| Configuration | Frames per second | ms per frame | % of real time | Spread | Frame digest | Audio digest |
|---|---|---|---|---|---|---|
| interpreter | 24.4 | 41.0 | 41% | 4.4% | f0903fbc59bf | 10369a5b40df |
| yjit | 89.4 | 11.2 | 149% | 14.4% | f0903fbc59bf | 10369a5b40df |
| zjit | 70.9 | 14.1 | 118% | 3.3% | f0903fbc59bf | 10369a5b40df |

### 2026-12-10 — CPU baseline (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.0.10 (2026-11-19 revision a704b7cd95) +PRISM [x86_64-linux]; x86_64-pc-linux

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 3.15 | 176% | 3.4% | — |
| yjit | baseline | 15.64 | 874% | 2.6% | — |
| zjit | baseline | 6.54 | 366% | 0.4% | — |

### 2026-12-10 — CPU variants (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.0.10 (2026-11-19 revision a704b7cd95) +PRISM [x86_64-linux]; x86_64-pc-linux

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 3.00 | 168% | 1.4% | — |
| interpreter | dispatch_lambda_table | 3.05 | 170% | 3.9% | +1.6% |
| interpreter | memory_string | 2.90 | 162% | 2.5% | -3.5% |
| interpreter | memory_io_buffer | 2.84 | 159% | 0.6% | -5.4% |
| interpreter | bits_helpers | 2.72 | 152% | 1.0% | -9.3% |
| interpreter | interrupt_poll_inline | 3.62 | 202% | 5.3% | +20.5% |
| yjit | baseline | 15.92 | 889% | 1.0% | — |
| yjit | dispatch_lambda_table | 13.91 | 777% | 0.6% | -12.7% |
| yjit | memory_string | 15.17 | 847% | 1.1% | -4.7% |
| yjit | memory_io_buffer | 12.53 | 700% | 0.2% | -21.3% |
| yjit | bits_helpers | 16.27 | 909% | 0.8% | +2.2% |
| yjit | interrupt_poll_inline | 18.49 | 1033% | 9.6% | +16.1% |
| zjit | baseline | 6.47 | 361% | 0.6% | — |
| zjit | dispatch_lambda_table | 7.00 | 391% | 0.7% | +8.3% |
| zjit | memory_string | 6.30 | 352% | 2.9% | -2.7% |
| zjit | memory_io_buffer | 5.85 | 327% | 3.9% | -9.6% |
| zjit | bits_helpers | 6.05 | 338% | 2.7% | -6.4% |
| zjit | interrupt_poll_inline | 7.07 | 395% | 4.1% | +9.3% |

### 2026-12-10 — Frames — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.0.10 (2026-11-19 revision a704b7cd95) +PRISM [x86_64-linux]; x86_64-pc-linux

| Configuration | Frames per second | ms per frame | % of real time | Spread | Frame digest | Audio digest |
|---|---|---|---|---|---|---|
| interpreter | 26.9 | 37.1 | 45% | 2.8% | f0903fbc59bf | 10369a5b40df |
| yjit | 88.7 | 11.3 | 148% | 1.1% | f0903fbc59bf | 10369a5b40df |
| zjit | 70.8 | 14.1 | 118% | 3.2% | f0903fbc59bf | 10369a5b40df |

### 2026-12-10 — Plan 51: the steps' A/B and ZJIT's counters

Same machine and conditions as plan 48 (mains power, `powersave` governor, `performance` profile, nothing else
running). Each step against a worktree at `ea8aca9` holding the steps kept before it, alternating rounds, each run a
process of its own; `bench/frame.rb` with its defaults (1200 warm-up frames, 5 runs of 60), `bench/cpu.rb` with its
own. Medians in frames per second or emulated MHz; the pairs are each round's change. Every frame run gave
`f0903fbc59bf` / `10369a5b40df`.

| Step | Workload | JIT | Before | Step | Median | Pairs |
|---|---|---|---|---|---|---|
| 1 | frames | yjit | 90.28 | 91.31 | +1.1% | +2.5 +0.7 +1.2 +1.5 +1.6 +2.0 |
| 1 | frames | zjit | 70.87 | 76.81 | +8.4% | +6.2 +9.3 +7.0 +11.4 +8.3 +8.9 |
| 1 | nestest | yjit | 16.38 | 16.35 | -0.2% | -3.0 +6.8 +9.8 -1.8 +0.2 -0.6 |
| 1 | nestest | zjit | 6.57 | 6.44 | -1.9% | -13.5 -0.5 -1.3 -1.6 -2.8 -1.1 |
| 2 | frames | yjit | 91.57 | 90.59 | -1.1% | -5.9 -1.5 -1.4 -0.2 -1.3 -0.7 |
| 2 | frames | zjit | 76.73 | 75.24 | -1.9% | -2.1 -1.4 -2.2 -1.8 -2.6 -1.2 |
| 2 | nestest | yjit | 16.47 | 17.80 | +8.1% | -0.3 +7.4 +9.0 +8.0 +8.3 +8.0 |
| 2 | nestest | zjit | 6.50 | 6.99 | +7.5% | +8.3 +7.6 +7.6 +10.3 +7.1 +5.7 |
| 2b | frames | yjit | 91.78 | 92.67 | +1.0% | -0.4 -0.4 +1.7 +2.4 +1.5 +0.2 |
| 2b | frames | zjit | 76.81 | 77.66 | +1.1% | +0.7 +5.2 +2.9 +1.4 +0.4 +0.9 |
| 2b | nestest | yjit | 16.53 | 18.05 | +9.2% | +10.4 +9.7 +9.9 +8.5 +10.4 +7.5 |
| 2b | nestest | zjit | 6.54 | 7.00 | +7.0% | +8.2 +6.6 +7.9 +6.5 +7.9 +10.0 |
| 3 | frames | yjit | 90.55 | 90.12 | -0.5% | -6.2 -1.6 +2.4 -0.5 +0.6 +1.1 |
| 3 | frames | zjit | 76.33 | 78.08 | +2.3% | -4.2 +1.7 +7.1 +2.5 +1.8 +3.7 |

ZJIT's counters over 660 frames (`ruby --zjit --zjit-stats bench/frame.rb --warm-up-frames 600 --frames 60 --runs 1`),
at the plan's base and with step 1, and the same under `--zjit-num-profiles=50`:

| Counter | Base | Step 1 | Base, 50 profiles | Step 1, 50 profiles |
|---|---|---|---|---|
| Side exits | 7 415 917 | 470 545 | 7 413 918 | 468 546 |
| of which `guard_type_failure` | 7 170 122 | 224 747 | 7 168 100 | 222 725 |
| of which `unhandled_newarray_send_min` | 245 676 | 245 676 | 245 704 | 245 704 |
| `invokesuper` | 12 857 800 | 12 857 800 | 12 857 800 | 12 857 800 |
| `getivar` fallbacks | 62 958 519 | 63 030 361 | 6 979 861 | 7 051 703 |
| `setivar` fallbacks | 6 990 874 | 6 990 874 | 3 977 896 | 3 977 896 |
| Sends without a profile | 126 658 397 | 126 859 143 | 54 348 287 | 54 549 033 |

The exit traces (`--zjit-trace-exits --zjit-trace-exits-sample-rate=100`, summed by instruction and method) put, at the
base, 82.3% of the sampled exits on `InterruptLines#pending`'s `opt_not`, 5.4% each on the filters' `opt_minus` and
`opt_plus`, 3.1% on `Ppu#next_sync_cycle`'s `opt_newarray_send`, 2.0% on `LengthCounter#active?`, 0.8% on
`Renderer#run_tile`; with step 1, 51.7% on `Ppu#next_sync_cycle`, 27.6% on `Apu::Pulse#output` and `#quiet_ticks`,
6.8% on `IrqLine#asserted_at?`, 6.7% on `Apu::Timer#skip`.

`--zjit-num-profiles=50` with step 1, alternating with the default: 76.8 / 87.1, 77.6 / 86.9, 76.5 / 86.4 fps.

The two tables below are `rake bench:frames` at the plan's start and with step 1; the first table with step 1 had
spreads of 5.8% and 3.7%, so it was run again and the second session is the one quoted.

### 2026-12-10 — Plan 51 baseline — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.0.10 (2026-11-19 revision a704b7cd95) +PRISM [x86_64-linux]; x86_64-pc-linux

| Configuration | Frames per second | ms per frame | % of real time | Spread | Frame digest | Audio digest |
|---|---|---|---|---|---|---|
| interpreter | 26.8 | 37.3 | 45% | 3.1% | f0903fbc59bf | 10369a5b40df |
| yjit | 84.0 | 11.9 | 140% | 1.6% | f0903fbc59bf | 10369a5b40df |
| zjit | 71.5 | 14.0 | 119% | 2.9% | f0903fbc59bf | 10369a5b40df |

### 2026-12-10 — Plan 51 done: the side exits removed — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.0.10 (2026-11-19 revision a704b7cd95) +PRISM [x86_64-linux]; x86_64-pc-linux

| Configuration | Frames per second | ms per frame | % of real time | Spread | Frame digest | Audio digest |
|---|---|---|---|---|---|---|
| interpreter | 27.3 | 36.7 | 45% | 5.8% | f0903fbc59bf | 10369a5b40df |
| yjit | 91.9 | 10.9 | 153% | 1.7% | f0903fbc59bf | 10369a5b40df |
| zjit | 76.7 | 13.0 | 128% | 3.7% | f0903fbc59bf | 10369a5b40df |

### 2026-12-10 — Plan 51 done: the side exits removed (second session) — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.0.10 (2026-11-19 revision a704b7cd95) +PRISM [x86_64-linux]; x86_64-pc-linux

| Configuration | Frames per second | ms per frame | % of real time | Spread | Frame digest | Audio digest |
|---|---|---|---|---|---|---|
| interpreter | 27.3 | 36.7 | 45% | 2.6% | f0903fbc59bf | 10369a5b40df |
| yjit | 89.7 | 11.2 | 149% | 2.0% | f0903fbc59bf | 10369a5b40df |
| zjit | 76.6 | 13.1 | 127% | 2.9% | f0903fbc59bf | 10369a5b40df |

### 2026-12-26 — Ruby 4.1.0 — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.1.0 (2026-12-25 revision 149c31e378) +PRISM [x86_64-linux]; x86_64-pc-linux

| Configuration | Frames per second | ms per frame | % of real time | Spread | Frame digest | Audio digest |
|---|---|---|---|---|---|---|
| interpreter | 21.5 | 46.6 | 36% | 2.5% | f0903fbc59bf | 10369a5b40df |
| yjit | 141.5 | 7.1 | 236% | 3.8% | f0903fbc59bf | 10369a5b40df |
| zjit | 194.9 | 5.1 | 324% | 5.4% | f0903fbc59bf | 10369a5b40df |

### 2026-12-26 — CPU baseline (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.1.0 (2026-12-25 revision 149c31e378) +PRISM [x86_64-linux]; x86_64-pc-linux

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 2.31 | 129% | 1.7% | — |
| yjit | baseline | 16.83 | 940% | 7.3% | — |
| zjit | baseline | 18.24 | 1019% | 2.0% | — |

### 2026-12-26 — CPU variants (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.1.0 (2026-12-25 revision 149c31e378) +PRISM [x86_64-linux]; x86_64-pc-linux

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 2.33 | 130% | 1.3% | — |
| interpreter | dispatch_lambda_table | 2.38 | 133% | 14.3% | +2.3% |
| interpreter | memory_string | 2.27 | 127% | 2.2% | -2.5% |
| interpreter | memory_io_buffer | 2.20 | 123% | 1.2% | -5.4% |
| interpreter | bits_helpers | 2.19 | 122% | 3.2% | -6.0% |
| interpreter | interrupt_poll_inline | 3.23 | 180% | 31.9% | +38.7% |
| yjit | baseline | 15.85 | 886% | 2.6% | — |
| yjit | dispatch_lambda_table | 12.33 | 689% | 1.1% | -22.2% |
| yjit | memory_string | 15.51 | 867% | 2.1% | -2.2% |
| yjit | memory_io_buffer | 12.56 | 702% | 1.0% | -20.8% |
| yjit | bits_helpers | 18.58 | 1038% | 1.5% | +17.2% |
| yjit | interrupt_poll_inline | 21.43 | 1197% | 1.8% | +35.2% |
| zjit | baseline | 23.38 | 1306% | 2.5% | — |
| zjit | dispatch_lambda_table | 19.79 | 1106% | 23.4% | -15.3% |
| zjit | memory_string | 15.37 | 859% | 1.2% | -34.2% |
| zjit | memory_io_buffer | 19.79 | 1106% | 0.2% | -15.4% |
| zjit | bits_helpers | 21.82 | 1219% | 1.7% | -6.6% |
| zjit | interrupt_poll_inline | 24.44 | 1366% | 0.3% | +4.6% |

### 2026-12-26 — Ruby 4.1.0: the window (`rake bench:frontends`)

ruby 4.1.0 (2026-12-25 revision 149c31e378) +PRISM [x86_64-linux], nestest in the raylib window, unpaced, 600 frames,
medians.

| Backend | JIT | Present (ms) | Frame (ms) | Frames per second |
|---|---|---|---|---|
| raylib | interpreter | 0.41 | 35.14 | 28.5 |
| raylib | yjit | 0.28 | 5.36 | 186.7 |
| raylib | zjit | 0.28 | 4.30 | 232.7 |

### 2026-12-28 — CPU on CRuby and Spinel (nestest, 10 M cycles, 2 warm-up and 5 measured runs)

ruby 4.1.0 (2026-12-25 revision 149c31e378) +PRISM [x86_64-linux]; 11th Gen Intel(R) Core(TM) i7-1185G7 @ 3.00GHz

| Configuration | Variant | Emulated MHz | % of real time | Spread | Change from baseline |
|---|---|---|---|---|---|
| interpreter | baseline | 2.73 | 153% | 2.3% | — |
| yjit | baseline | 21.13 | 1180% | 2.8% | — |
| zjit | baseline | 23.89 | 1335% | 0.2% | — |
| spinel 2026.10.25 | baseline | 10.28 | 574% | 39.5% | — |
| spinel 2026.10.25 + RBS | baseline | 31.33 | 1750% | 12.2% | — |
| spinel 2026.10.25 + RBS, wrap | baseline | 33.42 | 1867% | 5.4% | — |
| spinel 2026.12.22.1 | baseline | 14.74 | 824% | 7.3% | — |
| spinel 2026.12.22.1 + RBS | baseline | 29.99 | 1676% | 5.8% | — |
| spinel 2026.12.22.1 + RBS, wrap | baseline | 29.61 | 1655% | 0.3% | — |

### 2026-12-28 — Frames on CRuby and Spinel — Super Mario Bros. 3, world 1-1 with audio, 1200 warm-up frames and 5 runs of 60

ruby 4.1.0 (2026-12-25 revision 149c31e378) +PRISM [x86_64-linux]; 11th Gen Intel(R) Core(TM) i7-1185G7 @ 3.00GHz

| Configuration | Frames per second | ms per frame | % of real time | Spread | Frame digest | Audio digest |
|---|---|---|---|---|---|---|
| interpreter | 26.5 | 37.8 | 44% | 2.5% | f0903fbc59bf | 10369a5b40df |
| yjit | 160.5 | 6.2 | 267% | 3.2% | f0903fbc59bf | 10369a5b40df |
| zjit | 219.7 | 4.6 | 366% | 11.7% | f0903fbc59bf | 10369a5b40df |
| spinel 2026.10.25 | 140.0 | 7.1 | 233% | 5.1% | f0903fbc59bf | 10369a5b40df |
| spinel 2026.10.25 + RBS | 347.5 | 2.9 | 578% | 5.4% | f0903fbc59bf | 10369a5b40df |
| spinel 2026.10.25 + RBS, wrap | 364.7 | 2.7 | 607% | 5.1% | f0903fbc59bf | 10369a5b40df |
| spinel 2026.12.22.1 | 111.2 | 9.0 | 185% | 4.3% | f0903fbc59bf | 10369a5b40df |
| spinel 2026.12.22.1 + RBS | 322.1 | 3.1 | 536% | 1.9% | f0903fbc59bf | 10369a5b40df |
| spinel 2026.12.22.1 + RBS, wrap | 336.5 | 3.0 | 560% | 3.0% | f0903fbc59bf | 10369a5b40df |
