# ruby-nes plans

The roadmap from an empty gem to Super Mario Bros. 3 running with sound, plus the performance experiments that are the
point of the study. Plans are executed in order; each one states what it depends on.

Conventions (see also `CLAUDE.md`):

- Plans are written in English; they are discussed with the user in Portuguese.
- Every unit is built test-first: `specify-behavior` produces the spec tree, `write-tests` fills it.
- Hardware behaviour asserted in specs must be backed by the plan's references, never by memory.
- A plan is **done** only when every acceptance criterion is checked. Update the status column here.
- Each plan has an **Open decisions** section: settle those with the user when the plan starts.

## Milestones

| Milestone | Reached after | What it proves |
|---|---|---|
| M1 — CPU correct | 09 | nestest.log matches line by line (blargg instruction tests follow in plan 12) |
| M2 — JIT baseline | 10 | interpreter vs YJIT vs ZJIT measured on a CPU-only workload |
| M3 — First picture | 13 | a test ROM's background renders headless to an image |
| M4 — First game | 18 | an NROM game is playable in a window |
| M5 — Super Mario Bros. 3 | 21 | SMB3 plays world 1-1 with a stable status bar |
| M6 — Sound | 24 | SMB3 plays with audio |
| M7 — Fast enough | 25 | full speed (60 fps) or a documented gap, per JIT |
| M8 — AOT experiment | 26 | Spinel findings documented |
| M9 — Progress kept | 35 | battery saves and save states survive closing the window |
| M10 — Console-like | 40 | ROM list, gamepad and on-screen settings: no terminal or YAML needed to play |

## Index

| # | Plan | Depends on | Status |
|---|---|---|---|
| 00 | [Project setup](00-project-setup.md) | — | done |
| 01 | [Architecture and conventions](01-architecture-and-conventions.md) | 00 | done |
| 02 | [Test ROM harness](02-test-rom-harness.md) | 00 | done |
| 03 | [iNES cartridge loader](03-ines-cartridge-loader.md) | 01 | done |
| 04 | [CPU bus, mapper interface and NROM](04-cpu-bus-mapper-interface-nrom.md) | 03 | done |
| 05 | [CPU registers and addressing modes](05-cpu-registers-and-addressing-modes.md) | 04 | done |
| 06 | [CPU official instructions](06-cpu-official-instructions.md) | 05 | done |
| 07 | [CPU interrupts and power-up](07-cpu-interrupts-and-power-up.md) | 06 | done |
| 08 | [nestest trace (official opcodes)](08-nestest-trace-official.md) | 02, 07 | done |
| 09 | [CPU unofficial opcodes](09-cpu-unofficial-opcodes.md) | 08 | done |
| 10 | [JIT benchmark: interpreter vs YJIT vs ZJIT](10-jit-benchmark.md) | 09 | done |
| 11 | [PPU registers and VRAM](11-ppu-registers-and-vram.md) | 04 | done |
| 12 | [PPU timing, VBlank/NMI and the console loop](12-ppu-timing-vblank-nmi.md) | 07, 11 | done |
| 13 | [PPU background rendering](13-ppu-background-rendering.md) | 12 | done |
| 14 | [PPU sprites](14-ppu-sprites.md) | 13 | done |
| 15 | [Controllers](15-controllers.md) | 04 | done |
| 16 | [Frontend interface and headless backend](16-frontend-interface-headless.md) | 13 | done |
| 17 | [Backend comparison: raylib vs SDL3](17-backend-comparison-raylib-sdl3.md) | 14, 15, 16 | done |
| 18 | [Interactive frontend and CLI](18-interactive-frontend-cli.md) | 17 | done |
| 19 | [Simple mappers: UxROM, CNROM, AxROM](19-simple-mappers-uxrom-cnrom-axrom.md) | 04 | done |
| 20 | [Mapper MMC1](20-mapper-mmc1.md) | 19 | done |
| 21 | [Mapper MMC3 and Super Mario Bros. 3](21-mapper-mmc3-smb3.md) | 14, 18, 20 | done |
| 22 | [APU: pulse channels and frame counter](22-apu-pulse-frame-counter.md) | 12 | done |
| 23 | [APU: triangle, noise, DMC and mixer](23-apu-triangle-noise-dmc-mixer.md) | 22 | done |
| 24 | [Audio output and synchronisation](24-audio-output-sync.md) | 18, 23 | done |
| 25 | [Performance pass](25-performance-pass.md) | 21, 24 | done |
| 26 | [Spinel AOT experiment](26-spinel-experiment.md) | 10 (minimum), 25 (full) | done |
| 27 | ~~[Horizontal edge crop](27-horizontal-edge-crop.md)~~ | 18 | won't do |
| 28 | [PPU dot ranges](28-ppu-dot-ranges.md) | 25 | done |
| 29 | [APU sync deadline and runs of cycles](29-apu-sync-deadline-and-runs.md) | 28 | done |
| 30 | [Background pipeline per tile](30-background-pipeline-per-tile.md) | 28 | done |
| 31 | [Sprites and the horizontal blank](31-sprites-and-horizontal-blank.md) | 30 | done |
| 32 | [Window presentation](32-window-presentation.md) | 31 | done |
| 33 | [Super Pitfall's emulation cost](33-super-pitfall-emulation-cost.md) | 32 | done |
| 34 | [Battery-backed saves](34-battery-backed-saves.md) | 20, 21 | done |
| 35 | [Save states](35-save-states.md) | 34 | done |
| 36 | [Gamepad input](36-gamepad-input.md) | 18 | done |
| 37 | [ROM browser](37-rom-browser.md) | 35, 36 | done |
| 38 | [Pause menu](38-pause-menu.md) | 36, 37 | done |
| 39 | [The audio device's period on Linux](39-audio-device-period.md) | 24, 32 | done |
| 40 | [On-screen controls](40-on-screen-controls.md) | 38 | done |
| 41 | [On-screen volume and video](41-on-screen-volume-and-video.md) | 40 | done |
| 42 | [Keeping the screen awake](42-keeping-the-screen-awake.md) | 41 | done |
| 43 | [Fullscreen](43-fullscreen.md) | 41 | done |
| 44 | [The picture in fullscreen, scanlines and a CRT filter](44-crt-filter.md) | 43 | done |
| 45 | [A PPU fidelity pass](45-ppu-fidelity-pass.md) | 41 | done |
| 46 | [More boards: the discrete-logic mappers](46-discrete-mappers.md) | 41 | done |
| 47 | [MMC2 and MMC4](47-mmc2-and-mmc4.md) | 46 | done |
| 48 | [Benchmarks remeasured](48-benchmarks-remeasured.md) | 47 | done |
| 49 | [The window's specs in CI](49-window-specs-in-ci.md) | 41 | done |
| 50 | [Bee 52's mirroring](50-bee-52-mirroring.md) | 46 | done |
| 51 | [ZJIT's fallbacks](51-zjit-fallbacks.md) | 48 | done |
| 52 | [Ruby 4.1](52-ruby-4-1.md) | 51 | done |
| 53 | [ZJIT across boards](53-zjit-across-boards.md) | 52 | done |
| 54 | [Spinel revisited](54-spinel-revisited.md) | 26, 52, 53 | done |

Plans 11, 15 and 19 only depend on the bus, so they can be pulled forward if the CPU work gets tiring.

Plans 29-31 go after the gap M7 left (27.9 fps under YJIT after plan 28), each exact: the `rake bench:frames` digests
stay unchanged. They grouped plan 28's per-component profile by what changes together: the APU, the background's
pixel, fetch and loop, the sprites and dots 257-340. Each starts by profiling again, and the series stops at the plan
that reaches 60 fps with crackle-free audio. Accuracy shortcuts enter only as an optional fast mode, with the exact
model as the default (architecture decision 77).

Plan 31 brought the emulation to 61.5 fps under YJIT; the window still showed 50-52 fps, its presentation (turning a
frame into RGB, about 2.6 ms) being the gap. Plan 32 moved the palette lookup to the GPU (about 0.8 ms a frame), and
Super Mario Bros. 3 plays at about 60 fps with crackle-free audio: M7 closed. Super Pitfall (UxROM, CHR RAM) still
dropped to 48-53 fps in play: its sound effects play the triangle at period 0 and the noise every 4 cycles, which cut
the APU's runs to every cycle. Plan 33 lets the triangle and the noise go clock by clock within the runs the slow units
bound, exactly, and Super Pitfall's window reaches about 60 fps.

Plan 26 (M8) compiled the emulation core with Spinel, unchanged: the binaries match CRuby's trace and digests and play
Super Mario Bros. 3 headless at 95 fps out of the box, 179 fps with RBS type seeds and wrapping integers (2.75× YJIT).
The window does not run under Spinel yet (bugs in Spinel), so there is no playable `bin/ruby-nes`; YJIT stays the
runtime (`docs/spinel.md`).

Plan 54 measured it again on Linux, with Ruby 4.1 and Spinel 2026.12.22.1: 318 fps against ZJIT's 218, but only with
type seeds that now cover the core's instance variables; without seeds, 105. The window still does not compile, and
ZJIT stays the runtime.

Plans 34-38 and 40 turn the emulator into something to play with, as a console is. First the progress is kept: battery
saves (34), then save states (35), which Marshal can write whole (a probe restored SMB3's console to the same digests).
Then the couch: the USB gamepad (36, which only needs plan 18 and can be pulled forward), a ROM list with previews (37),
a pause menu that opens from the pad too (38), and the controls on screen (40, split off from 38). Each plan's open
decisions carry a recommendation and are settled when it starts.

Plan 39 is a fix found in play: on a Linux laptop with PipeWire the window ran at 53 fps with audio, although the
emulation there is faster than on the Mac. The Pulse client asks for about 1024 samples at a time, more than raylib's
two sub-buffers of 800 can serve, so raylib fills the rest with silence and the audio pacing slows down. Asking for a
shorter latency (`PULSE_LATENCY_MSEC`) before the device opens brings it to 60 fps. It depends only on plans 24 and 32
and can go before 35.

## Backlog (not planned)

- A playable `bin/ruby-nes` compiled by Spinel: the window, once Spinel's bugs listed in `docs/spinel.md` are fixed
  (plan 26, decision 8; plan 54 tried 2026.12.22.1 and `master`, and neither gives an executable).
- A TV-like border in the backdrop colour around the picture (plan 27, decision 3; plan 27 itself won't be done),
  which needs the backdrop colour of every frame from the PPU.
- Artwork for the ROM list downloaded from libretro-thumbnails (plan 37, open decision 2, option (c)).
- Video and audio settings on screen: scale, aspect, overscan, volume (plans 38 and 40, out of scope).
- Rewind (plan 35, out of scope).
- Keys for controller 2 on the keyboard: since plan 36 a second gamepad drives controller 2, but one person with one pad
  and the keyboard has no controller 2. The Legend of Zelda saves with Up + A on controller 2 (plan 34, manual test), so
  without a second pad only a Game Over's SAVE reaches its save.
- The screen kept awake on macOS (`IOPMAssertionCreateWithName`) and Windows (`SetThreadExecutionState`), and through
  the desktop portal for Flatpak and Snap (plan 42, decision 3).
- MMC5, NES 2.0 extended fields beyond detection.
- PAL timing.
- Ractors — discarded: CPU, PPU and APU are coupled at cycle granularity, so message passing would cost more than it
  saves. Revisit only if profiling finds a separable stage (e.g. audio presentation).

## General references

- NESdev Wiki — https://www.nesdev.org/wiki/Nesdev_Wiki
- NES reference guide (index of hardware pages) — https://www.nesdev.org/wiki/NES_reference_guide
- Emulator tests (test ROM catalogue) — https://www.nesdev.org/wiki/Emulator_tests
- Test ROM collection — https://github.com/christopherpow/nes-test-roms
- Mesen source (accurate, readable reference emulator) — https://github.com/SourMesen/Mesen2
