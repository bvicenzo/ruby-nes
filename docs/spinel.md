# Spinel: ruby-nes compiled ahead of time

[Spinel](https://github.com/matz/spinel) is matz's ahead-of-time compiler: it parses the whole program with Prism,
infers its types, writes C and builds a native executable with the system's `cc`. Plan 26 asked how much of ruby-nes it
compiles, what that costs in code changes, and how fast the result runs next to CRuby. Plan 54 asked again a month
later, with Ruby 4.1.0, ZJIT as the default JIT, the emulator's code of plans 27-53 and three newer Spinel releases.

**In short (plan 54):** the core still compiles with no change and gives CRuby's results. With type seeds, Spinel is
1.5 times as fast as ZJIT; without them it is about half as fast. The window still doesn't compile.

Measured on 2026-12-28: Spinel 2026.12.22.1 (revision 955e161b4b, the pinned release) and 2026.10.25 (2814693f6, plan
26's), both built with gcc 16.2.1; CRuby 4.1.0 (2026-12-25 revision 149c31e378); an Intel Core i7-1185G7 laptop, Linux.
Bugs were also tried on `master` at `f54cc291`. [Plan 26's results](#plan-26-2026-11-24) are kept at the end: another
machine, Ruby and code, so only the ratios inside each table compare.

## How to reproduce

```sh
rake test_roms:fetch            # nestest, for the CPU workload
rake spinel:fetch               # downloads the pinned release into tmp/spinel/2026.12.22.1 and builds it
rake 'spinel:fetch[2026.10.25]' # another release, beside it (optional)
rake bench:spinel               # compiles spinel/cpu.rb and spinel/frames.rb with every release built, measures them
                                # and CRuby, and appends the tables to docs/benchmarks.md (9 minutes with two releases)
```

The frame workload also needs a dump of your own Super Mario Bros. 3 cartridge at `roms/smb3.nes`, as `rake
bench:frames` does. `rake bench:spinel` runs every program with no JIT inherited from the environment (`RUBYOPT`,
`RUBY_YJIT_ENABLE`, `RUBY_ZJIT_ENABLE`), checks that each one reports the configuration it was meant to run under
(`CpuBenchmark::Configuration.current`, which names Spinel's binaries `spinel`), compiles everything before measuring,
and writes the tables only once both programs have run.

The programs in `spinel/` are plain Ruby that CRuby runs too, so every row of a table comes from the same source:

- `spinel/cpu.rb` checks the trace against the whole of `nestest.log`, then measures plan 10's CPU workload.
- `spinel/frames.rb` plays plan 25's Super Mario Bros. 3 workload and prints the frame and audio digests.

They reuse the benchmarks' workloads, sessions and measurements (`bench/`), without `OptionParser`, the JIT variants or
the test ROM manifest, which plan 26 found Spinel couldn't compile there: `rake bench:spinel` passes the paths and the
workload's size as arguments.

## Building Spinel

The release archive builds with `make` alone (`make deps` isn't needed: it carries libprism). On this laptop (8
threads) the two releases took 16 minutes together, one after the other, and 70 of processor time; a release took plan
26's Mac about 2 minutes. One trap: built inside another git work tree (here `tmp/spinel`, inside this repository), the
Makefile asks git for the revision before reading the archive's `.spinel-dist`, and `spinel --version` reports the
enclosing repository's commit. `rake spinel:fetch` sets `GIT_CEILING_DIRECTORIES` so git stops at `tmp/spinel`.

Compiling one of our programs with 2026.12.22.1 takes about half a minute (34 s for the frames, 161 s of processor time)
and gives a binary of 4-5 MB; 2026.10.25's are half that size.

## Correctness

- **The CPU alone:** every build of `spinel/cpu.rb` matches all 8991 lines of `nestest.log`; the program aborts
  otherwise.
- **The whole core, headless:** every build of `spinel/frames.rb` plays 1500 frames of Super Mario Bros. 3 with audio
  and gives CRuby's digests: frame `f0903fbc59bf`, audio `10369a5b40df`.
- **Other boards:** 600 frames of each of 10 local games (mappers 0, 1, 2, 4, 9, 10 and 71), compiled by each release
  with the seeds, give CRuby's digests too.

## Speed

Medians of 6 rounds, with the lowest and the highest, on the binaries `rake bench:spinel` had built and with nothing
else running. Each round runs every configuration once, in a process of its own, with the rake task's arguments; the
order rotates from round to round, and every other round is reversed (a throwaway script: the rake task makes one pass).
"Seeds" is `--rbs spinel/sig --int-overflow=wrap`. The interpreter's row comes from the rake's table.

| Configuration | CPU, nestest (emulated MHz) | vs ZJIT | Super Mario Bros. 3 (frames per second) | vs ZJIT |
|---|---|---|---|---|
| interpreter | 2.73 | 0.12× | 26.5 | 0.12× |
| YJIT | 19.41 (16.4-21.1) | 0.84× | 147.9 (138-171) | 0.68× |
| ZJIT | 23.03 (15.8-24.3) | 1× | 218.4 (194-242) | 1× |
| Spinel 2026.10.25 | 10.45 (8.0-11.4) | 0.45× | 125.8 (117-136) | 0.58× |
| Spinel 2026.10.25, seeds | 36.61 (23.5-38.3) | 1.59× | 350.1 (296-393) | 1.60× |
| Spinel 2026.12.22.1 | 15.41 (13.7-15.8) | 0.67× | 105.3 (94-107) | 0.48× |
| Spinel 2026.12.22.1, seeds | 28.17 (27.8-29.7) | 1.22× | 318.5 (291-327) | 1.46× |

The machine was noisy, so a difference of a few percent means nothing. The rake's own table, one pass, puts the two
releases closer on nestest with seeds (33.42 against 29.61 MHz).

**Without seeds Spinel now loses to both JITs.** In plan 26 it ran the game 1.5 times as fast as YJIT; since then the
JITs and our hot paths moved more than it did. **With seeds it wins clearly**, but only since the seeds were revised.

### Why the newer release was slower, and the seeds

With plan 26's kind of seeds, 2026.12.22.1 ran the game 36% slower than 2026.10.25 on the same source and flags. The
speed was lost in two steps. Medians of 6 alternating rounds, frames per second:

| Build | 2026.10.25 | 2026.11.29 | 2026.12.22.1 | 2026.12.22.1, the rule below switched off |
|---|---|---|---|---|
| no seeds | 140.9 | 121.7 | 111.7 | — |
| the old seeds, wrapping integers | 176.0 | 134.7 | 114.7 | 132.4 (117.1 with it, in the same rounds) |

2026.11.29 emulates this game wrongly (bug 13), so its column is only an indication.

**The second step is a new rule about seeds.** 2026.12.22 brought `seed_int_box_gives_way` (`src/analyze_rbs.c`; absent
from 2026.11.29, present in `master`): an `Integer` seed of a parameter or a return value gives way when a boxed value
may reach it, because the box may hold an integer past 64 bits. That is deliberate, and documented in its
`docs/inline-rbs.md` (matz/spinel#16912, #16914): the seeds asked for something unsafe in general. It says nothing by
default; `--strict-rbs` turns each contradicted seed into an error, which is how to list them: 51 with the old seeds,
naming every bus, device and board signature. A copy of the release with only that rule switched off gets back to
2026.11.29's speed, and no further.

**The first step is unexplained.** It came between 2026.10.25 and 2026.11.29, with and without seeds. `--warn-widen`
counts more untyped slots in `lib/` without seeds (844 in 2026.12.22.1 against 672), which fits but proves nothing. The
way to find it is to bisect Spinel's commits between the two tags, which wasn't done.

**The way back is to seed the state.** An `Integer`, boolean or object seed of an *instance variable* holds in both
releases, and with the state typed far fewer boxes reach the signatures. `spinel/sig/nes.rbs` now types 177 instance
variables of the console, the CPU, the PPU, their buses and the cartridge's memories, where it typed 4, besides the same
24 signatures. It took the game from 112 to 318 frames per second on the newer release, and from 174 to 350 on the older
one. Both kinds are needed: in one round each, the instance variables alone gave 223 and object references alone 163.
Seeding the APU and the boards too gained nothing measurable on the newer release.

**Not everything can be typed.** An `Array` seed gives way to a box even on an instance variable. The arrays read on
every fetch from the cartridge, `PrgMemory@rom` and `ChrMemory@bytes`, and `Nametables@physical_pages` stay boxed in
both releases, seeded or not (the generated C is the same), so they carry no seed. On 2026.12.22.1 `--strict-rbs` still
reports 12 errors, and `PpuBus#read` returns a box.

**What is left between the releases** with the new seeds, 9% on the game and 23% on nestest, is unexplained too. It
isn't the rule: switched off, `PpuBus#read` returns an integer again and the game runs no faster (322 frames per second
against 338, in the same rounds).

**Seeds can lie.** Spinel refuses a seed that a value it can see contradicts, trusts it about the rest, and ignores one
that names a variable that no longer exists. Two checks:

- `spec/spinel/type_seeds_spec.rb` holds every seeded instance variable against a console playing nestest, on CRuby. It
  found a false seed on its first run (`Console@audio_sample_rate`, nil without audio).
- `--cc="cc -DSP_RBS_CHECK"` makes the binary check, as it runs, the boxed values that enter a seeded slot. The 10 games
  above ran with it on both releases, without a complaint.

**Tried, and not the cause:**

- **`--jobs=1`.** The newer release writes twice as much C and splits it into 8 units, across which the C compiler
  doesn't inline; the older one never splits these programs. With the old seeds `--jobs=1` gave +2%. With the new ones,
  +5.6% on the game (ahead in the 6 rounds) and +4.9% on nestest (ahead in 3 of 6), while the older release, which it
  can't change, read +4.1% and -3.4%. A small gain at best, so it isn't a build of `rake bench:spinel`.
- **`--no-bigint`** on top of the seeds: slower (one round).

## The window, and the bugs

`exe/ruby-nes`, compiled with `-I <raylib-bindings>/lib --rbs spinel/sig`, still gives no executable:

- **2026.12.22.1** refuses 4 statements, all of them bug 1 (3 in its own `optparse` package, 1 in `CommandLine::Jit`).
  With `--defer-refusals`, which plan 26 needed, the compiler itself crashes (bug 8).
- **`master` at `f54cc291`** has bug 1 fixed and gets further: with `--defer-refusals` it analyses the whole program,
  then writes C that `cc` rejects (bug 10).

So no build reaches the point where plan 26 stopped, and nothing was worked around (plan 54, decision 2).

| # | What | 2026.12.22.1 | `master` (`f54cc291`) |
|---|---|---|---|
| 1 | `hash.fetch(key) { ... }` with a block that reads a local of the method: "unsupported proc referencing an uncaptured outer variable". It takes a class of the program with a `fetch` of its own | **still there**; now in 5 lines (below) | fixed (matz/spinel#18898) |
| 2 | `RubyVM.const_get` in `CommandLine::Jit` gave C that doesn't compile | **changed**: the file compiles, and raises `NameError` when it loads, since a binary has no `RubyVM`. `p defined?(RubyVM)` shows it | the same |
| 3 | `OptionParser#on('--jit NAME', %w[...])` raises `argument type given twice` | **still there, and it is bug 1**: it happens when bug 1's refusals inside `optparse` are deferred. Now in 7 lines (below) | fixed with bug 1 |
| 4 | `require` of a constant built by `File.expand_path` | **still there**: `LoadError` when it runs, or refused inside a method | the same |
| 5 | `Kernel.method(:sleep)` | **still refused**, a documented limitation: `sleeper = Kernel.method(:sleep)` is enough | the same |
| 6 | `Gem::Specification` | **changed**: the constant exists, but knows no gems: `Gem::Specification.find_by_name('raylib-bindings')` raises `Gem::MissingSpecError` | the same |
| 7 | `@source.width` in `Frontends::Viewport`: "undefined method 'width' for a Class" | **not seen**: `Viewport` compiled on its own gives CRuby's answers. `Viewport` no longer has a `@source`, and the window isn't reached | the same |
| 8 | The compiler crashes (segmentation fault) on `exe/ruby-nes --defer-refusals`, after repeating bug 1's refusal 18 749 times | **new**; not reduced | not seen |
| 9 | `latch.load` in `Ppu::DataPort#read` is refused ("unsupported call") in `exe/ruby-nes --defer-refusals` | **new**; not reduced: `spinel/frames.rb` compiles the same line | not seen |
| 10 | `Frontends::Pause::Screen#slots` gives C that doesn't compile: a `sp_Proc *` assigned to an integer | not reached | **new**; not reduced: the same shape compiles in a small program |
| 11 | `find` on a Hash (`Settings::Bindings`) and on an Array (`CommandLine::Options`) taken for a class method and refused | not reached | **new**; not reduced: both compile in small programs |
| 12 | `spinel/frames.rb` compiles but stops at the first frame: `comparison of String with 1 failed (ArgumentError)`, in the `find` of `Frontends::InputScript#buttons_at`, whose keys are integers | not seen | **new**; with and without seeds; not reduced: the input script alone runs right. `spinel/cpu.rb` runs right |
| 13 | 2026.11.29 only: `spinel/frames.rb` compiles and runs, but gives other frame and audio digests (`17467ff83fbd` / `1e095b5b95b3`), with and without seeds | right | not tried; not reduced |

One more, on 2026.10.25 only: a first version of the new seeds, which left out the CPU bus's slots, gave C that doesn't
compile (`'_o2' undeclared`, `Cpu::Dispatch#execute`). The seeds in the repository compile with both releases.

### Drafts for the Spinel issue tracker

Not filed: filing them is the user's decision. Bugs 1 and 3 need no report, being fixed on `master`. 8 to 12 reproduce
only with this repository, so they would need reducing first; `master` moves by the hour, and may have fixed them.

**A constant built by `File.expand_path` doesn't resolve a `require`** (bug 4; 2026.12.22.1 and `f54cc291`):

```ruby
# helper.rb
module Helper
  def self.answer = 42
end

# main.rb
LIBRARY = File.expand_path('helper', __dir__)
require LIBRARY
puts Helper.answer
```

CRuby prints `42`. Spinel warns that `Helper` is defined nowhere, and the binary stops with `cannot load such file --
.../helper (LoadError)`. With the `require` inside a method, it refuses the program instead. #5700 (closed) covers paths
computed from literals.

**An `Integer` seed dropped without a word costs the program its speed** (2026.12.22.1 and `f54cc291`). A suggestion,
not a bug: a default warning, or a way to say "this never exceeds 64 bits".

```ruby
# main.rb
class Memory
  def initialize = @bytes = Array.new(256) { |index| index }
  def read(address) = @bytes[address & 255]
end

class Echo
  def read(address) = address
end

class Bus
  def initialize(device) = @device = device
  def read(address) = @device.read(address)
end

devices = [Memory.new, Echo.new, nil]
bus = Bus.new(devices[ARGV.size])
value = 0
200_000_000.times { value = (value + bus.read(value + 1)) & 0xffff }
p value

# sig/main.rbs
class Memory
  def read: (Integer address) -> Integer
end
class Echo
  def read: (Integer address) -> Integer
end
class Bus
  def read: (Integer address) -> Integer
end
```

`spinel main.rb --rbs sig --int-overflow=wrap`, then the binary: 0.8 s with 2026.10.25, 3.6 s with 2026.12.22.1, 3.1 s
with `f54cc291` (medians of 3). `--strict-rbs` names five dropped seeds.

### Reproductions of what `master` fixed

```ruby
# Bug 1: refused by 2026.12.22.1.
class Store
  def fetch(key) = key
end
def pick(source) = source.fetch(:a) { source.fetch(:b) }
p pick([{ a: 1 }, Store.new][ARGV.size])
```

```ruby
# Bug 3: with --defer-refusals, 2026.12.22.1 compiles it and it raises `argument type given twice: ["a", "b"]`.
require 'optparse'
class Store
  def fetch(key) = key
end
options = {}
OptionParser.new { |parser| parser.on('--jit NAME', %w[a b]) { |name| options[:jit] = name } }.parse!(ARGV)
p options, Store.new.fetch(1)
```

## Conclusion

**Is Spinel still worth it next to ZJIT? For speed alone, yes, but only with seeds; for playing, no.**

- **Speed.** ZJIT closed most of the gap. Out of the box Spinel is now half as fast as ZJIT on the game. With 201 seeds
  it is 1.5 times as fast (318 frames per second against 218), and 1.2 times on the CPU alone. The game needs 60.
- **The price went up.** Plan 26 needed 24 seeds, 4 of them instance variables. Now it takes 201, 177 of them instance
  variables, in a file CRuby never reads, and a Spinel release can silently change what a seed is worth.
- **The window.** Further away than in plan 26 on the pinned release, where the compiler crashes. `master` fixes the
  bug in the way and shows others. It is worth another look at the next release.

CRuby under ZJIT stays the emulator's runtime: it needs no build step and no seeds, plays at more than three times full
speed, and runs the window. Spinel stays the fastest way to run the same emulation without one.

The core's design rules (explicit requires, no metaprogramming, integers and preallocated arrays on hot paths) are what
makes it compile. The slots that hold several classes (mappers, bus devices) are what costs Spinel its speed.

## Plan 26 (2026-11-24)

Spinel 2026.10.25 (revision 2814693f6) on Apple clang 17.0.0; CRuby 4.0.9 (2026-10-23 revision 3e93b23afc); an Intel
Core i5-8257U Mac, macOS 15 (Darwin 24.6.0). These sections are as plan 26 wrote them: "now" and "yet" are its own.

### The supported subset, as found

Everything the emulator's core uses compiled with no change: classes and modules nested three deep,
`require_relative` over more than a hundred files, `Data.define` (with and without a block), `Struct`, the `it` block
parameter, endless methods, keyword arguments, the two-level `case` of the CPU's dispatch, frozen constant tables built
with `Array.new(n) { }`, `Array#pack`, `String#byteslice`/`bytes`, `File.binread`, `format`, `Process.clock_gettime`,
`Integer#anybits?`, and the standard library's `digest` (SHA-256), `yaml` (`YAML.safe_load` of the input script) and
`json`. Under Spinel, `RUBY_ENGINE` is `"spinel"` and `RUBY_DESCRIPTION` is
`spinel 4.0.7 (2026.10.25 revision 2814693f6) [x86_64-darwin]`.

### Code changes

None in `lib/`. The benchmarks' tooling changed so the programs of `spinel/` could reuse it without loading what Spinel
can't compile:

- `CpuBenchmark::Configuration.current` names an engine other than CRuby after itself (`spinel`), instead of calling it
  `interpreter`.
- The hash each benchmark prints moved out of its command line into `CpuBenchmark::Measurement` and
  `FrameBenchmark::Measurement`, so `bench/cpu.rb`, `bench/frame.rb` and `spinel/` print the same line.
- `CpuBenchmark::Error` and `::BrokenVariant` moved to `bench/cpu_benchmark/errors.rb`, so the workload loads without
  the test ROM harness and its HTTP downloader.

### Speed

From `rake bench:spinel` (docs/benchmarks.md, 2026-11-24):

| Configuration | CPU, nestest (emulated MHz) | Super Mario Bros. 3 (frames per second) | vs YJIT (frames) |
|---|---|---|---|
| interpreter | 1.92 | 18.0 | 0.28× |
| YJIT | 10.99 | 65.0 | 1× |
| ZJIT | 5.67 | 42.7 | 0.66× |
| Spinel | 8.42 | 95.3 | 1.47× |
| Spinel + RBS seeds | 16.69 | 160.9 | 2.48× |
| Spinel + RBS seeds, `--int-overflow=wrap` | 17.60 | 178.7 | 2.75× |

Out of the box, Spinel is faster than YJIT on the whole game but slower on the CPU alone. A sampling profile of the
compiled CPU benchmark (`spinel --profile`, macOS `sample`) explains it: about 45% of the samples were in `sp_poly_*`,
Spinel's boxed operations on values whose type it couldn't settle (`sp_poly_bitop`, `sp_poly_add`, `sp_poly_lt`...),
and `CpuBus#read` led the rest. `--warn-widen` and `--emit-rbs` show where the types widen:

- **The mapper hierarchy.** Six mappers meet in one slot of the CPU bus and of the PPU bus, so `Mappers::Base#cpu_read`
  takes untyped arguments and returns an untyped value. MMC1's `@registers` comes out as `Array[untyped]`.
- **The buses.** From there, the bus's `address`, `value` and `@data_bus` widen, and with them the CPU's registers
  (`@accumulator`, `@index_x`, `@index_y`) and the addressing modes: the whole instruction path takes the slow path.
- **Not the null object.** `CpuBus::Disconnected`, the default device of each bus slot, wasn't the cause: making the
  slots required keywords moved the CPU from 8.32 to 8.56 MHz (an earlier session than the table's, both builds
measured back to back).

**The fix is a file of type seeds, not a change to the code.** `spinel/sig/nes.rbs` held 24 RBS seeds (20
signatures and 4 instance variables) when this was measured:

- the integer signatures of the devices' `cpu_read`/`cpu_write`;
- `CpuBus#read`/`write` and `PpuBus#read`/`write` with their nametables and palette RAM;
- the CPU registers and the data bus.

`spinel --rbs spinel/sig` pins those slots before inference. CRuby never reads the file, and Spinel refuses to compile
when a value it can see contradicts a seed. Three rounds of profiling took the game from 95 to 161 frames per second.

A fourth round seeded MMC3's own `ppu_read`/`ppu_write` and its A12 watcher: MMC3 overrides `Base`'s, so the `Base`
seeds don't hold for Super Mario Bros. 3's board, and `--warn-widen` still reports widened slots there. It measured no
change (166.5 frames per second against 166.5 and 165.2, interleaved, both with `--int-overflow=wrap`) and was left out.

The integers already wrap where the hardware does (every hot-path value is masked), so `--int-overflow=wrap` changes no
output and takes away the overflow checks: another 5-11%.

### Stage C: the window

`exe/ruby-nes` itself, with the raylib-bindings gem, compiles: Spinel bundles a package that implements the `ffi` gem's
API over libffi (`extend FFI::Library`, `attach_function` under names computed at run time, `FFI::Struct`), so the gem
needs no change. It took `-I <raylib-bindings>/lib` and `--defer-refusals` (below), and the window didn't open yet.
What stood in the way, in order:

| # | What | Where | Kind | Workaround |
|---|---|---|---|---|
| 1 | `hash.fetch(key) { ... }` with a block that reads a local of the method: "unsupported proc referencing an uncaptured outer variable (later slice)" | `CommandLine::Jit#enable`, and Spinel's own `optparse` package (`Switch#summarize`) | Spinel: refused in the whole program, but compiles in a 4-line program | `--defer-refusals`, so the statement raises `NotImplementedError` only when reached |
| 2 | `RubyVM` doesn't exist, and the `RubyVM.const_get` values `CommandLine::Jit::COMPILERS` stores in a Hash produce C that doesn't compile (`passing 'sp_RbVal' to parameter of incompatible type 'sp_int'`) | `CommandLine::Jit` | Spinel: miscompile; not reproduced in a small program | An empty `module RubyVM; end` in the entry point: the table comes out empty |
| 3 | `OptionParser#on('--jit NAME', %w[none yjit zjit])` raises `argument type given twice` | `CommandLine::Options` | Spinel's `optparse` package diverges from CRuby in the whole program; a small program parses it right | Build `CommandLine::Options` (a `Data`) directly in the entry point, with no `OptionParser` |
| 4 | `require library`, with `library` a constant built by `File.expand_path`, isn't resolved at compile time and raises `LoadError` when it runs | `CommandLine::RaylibWindow` | Spinel: reproduced in 3 lines (below) | `require_relative` the frontend in the entry point first |
| 5 | `Kernel.method(:sleep)` is refused: "a Method object of a builtin module or class function has no compiled function to bind" | `Frontends::FramePacing`, `Frontends::AudioPacing` | Documented limitation | `->(seconds) { sleep(seconds) }`, a change to `lib/` |
| 6 | `Gem::Specification` doesn't exist in a binary | `Frontends::Raylib.load_library` | Expected: there are no gems at run time | Let the entry point pass the library's path, a change to `lib/` |
| 7 | `@source.width` in `Frontends::Viewport`: "undefined method 'width' for a Class", `@source` being a `Viewport::Rectangle` (a `Data`) | `Frontends::Viewport` | Spinel: inference; neither a small program nor a name clash with `Raylib::Rectangle` reproduces it, and an RBS seed for `@source` didn't help | None yet |

Plan 26 closes with stages A and B, and no `bin/ruby-nes`: the window waits for Spinel to mature. What was left to
find out after 7, besides the changes to `lib/` (5 and 6): FFI structs passed by value (`Texture2D`, `Shader`,
`AudioStream`), the palette shader, and the audio stream.

### Other findings

- **`bench/frame.rb` compiles but fails when it starts.** Through `bench/cpu_benchmark.rb` it loads the test ROM
  downloader, whose `TRANSFER_FAILURES` list names `Net::HTTPBadResponse` and `Net::HTTPHeaderSyntaxError`, which
  Spinel's `net/http` package doesn't define: the constant raises `NameError` when the file loads. Spinel also warned
  that "type inference did not converge in 128 rounds" on that program. That is why `spinel/` has entry points of its
  own.
- **Spinel can build CRuby extensions too** (`--ext cruby`, `--ext-entry`): an AOT-compiled core loaded by CRuby, the
  window staying on CRuby. Not tried.
- **Compile-time warnings name every constant defined nowhere** (`RubyVM::YJIT`, `RubyVM::ZJIT`). That is useful for
  spotting code a binary would reach and fail on.
