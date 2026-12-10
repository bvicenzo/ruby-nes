# Test ROMs

The community test ROMs the suite runs, fetched by `bundle exec rake test_roms:fetch` from pinned commits of two
collections and checked by SHA-256 (`spec/fixtures/test_roms.yml`, plans 02 and 46). They are never committed.

- [christopherpow/nes-test-roms](https://github.com/christopherpow/nes-test-roms), with the user's public fork
  `bvicenzo/nes-test-roms` as a fallback source: nestest and blargg's suites.
- Holy Mapperel by Damian Yerrick ([pinobatch/holy-mapperel](https://github.com/pinobatch/holy-mapperel), zlib License),
  a mapper test. Its repository holds only the source and its ROMs are a 7-Zip release asset, so they come from the
  user's fork [bvicenzo/holy-mapperel](https://github.com/bvicenzo/holy-mapperel), whose `release-0.02/` folder is
  `holy-mapperel-bin-0.02.7z` extracted unmodified, with a note on its origin (plan 46, decision 4).

## How they run

- **nestest** (`other/nestest.nes`) runs in automation mode against `other/nestest.log`, compared line by line with
  the PPU column (plans 08 and 12): `rake nestest:diff`.
- **blargg's suites** report through PRG RAM ("Output at $6000" in each readme): status at `$6000`, `$DE $B0 $61` at
  `$6001-$6003`, text from `$6004`. `Blargg::Runner` (`spec/support/blargg/`) runs a console frame by frame, presses
  reset 7 frames (116 ms) after a `$81` request, and stops at a result or after 3600 frames.
  `rake 'blargg:run[<path>]'` prints one ROM's outcome.
- **blargg's 2005 suites** (`sprite_hit_tests_2005.10.05`, `sprite_overflow_tests`) report "on screen and by beeping";
  their source keeps the result at `$F8` (1 passed, otherwise the failing test's number) and ends in `exit: jmp exit`.
  `Blargg::LegacyReport` reads it once the CPU sits on that loop (plan 14); `rake blargg:run` picks it for those
  suites.
- **blargg's older shell** (`cpu_dummy_reads`) writes nothing at `$6000`: its text console draws on nametable 0 with
  ASCII tiles and ends with a line `Passed`, `Failed` or `Error <code>`. `Blargg::ScreenReport` reads that line through
  the console's PPU bus (plan 19); `rake blargg:run` picks it for that ROM.
- **Holy Mapperel** finds the board it runs on, checks that every PRG and CHR bank is reachable, the RAMs and the
  mirroring, and draws the result on nametable 0 over a few frames, in a font with the letters A-Z at tiles `$01-$1A`
  and the rest at ASCII codes: the board it detected ("066 MHROM"), the sizes, and "DETAILED TEST RESULT:" with "4
  digits: WRAM, PRG ROM, IRQ, and CHR ROM/RAM. Zero is normal" (its README), printed in hexadecimal (`src/main.s`'s
  `puthex`; "C0DE" when a test never writes its byte). `HolyMapperel::Report` (`spec/support/holy_mapperel/`) reads
  the four digits, which mean the lines above are drawn too; `Blargg::Runner` runs it like the others, and
  `rake blargg:run` picks it for `release-0.02/`.
- The ROMs that must pass are examples of `spec/blargg/runner_spec.rb`, tagged `slow: true`: they run with `SLOW=1`
  and always in CI's `test-roms` job, under YJIT (plan 12, decision 6). The others are recorded here.

The single-test builds run here are NROM boards, `cpu_dummy_reads.nes` a CNROM one (plan 19), the multi-test builds
(`all_instrs.nes`, `official_only.nes`, `ppu_vbl_nmi.nes`, `cpu_interrupts.nes`) MMC1 ones (plan 20) and
`mmc3_test_2`'s singles MMC3 ones (plan 21). The collection
has no multi-mapper ROM such as Holy Mapperel at the pinned commit (plan 19, decision 9); plan 46 takes it from its
own collection. Two more MMC1 ROMs are in the
collection and not run: `MMC1_A12/mmc1_a12.nes` is interactive (it reads the joypad and reports nothing automatically)
and `instr_timing.nes`, the multi-test build of the two `instr_timing` singles run since plan 22.

## Results

Plan 12, 2026-11-19, after the review's fixes. Frames are emulated frames until the result; times are under YJIT on the machine of
[benchmarks](benchmarks.md).

| ROM | Result | Frames | Notes |
|---|---|---|---|
| `other/nestest.nes` | Passed | — | All 8991 lines of nestest.log match, PPU column included; `$0002` and `$0003` are `$00`. |
| `instr_test-v5/rom_singles/01-basics.nes` | Passed | 20 | |
| `instr_test-v5/rom_singles/02-implied.nes` | Passed | 98 | |
| `instr_test-v5/rom_singles/03-immediate.nes` | Passed | 88 | Needs `LAX #imm` with $FF (architecture decision 29); with $EE it fails "AB ATX #n". |
| `instr_test-v5/rom_singles/04-zero_page.nes` | Passed | 118 | |
| `instr_test-v5/rom_singles/05-zp_xy.nes` | Passed | 263 | |
| `instr_test-v5/rom_singles/06-absolute.nes` | Passed | 111 | |
| `instr_test-v5/rom_singles/07-abs_xy.nes` | Passed | 367 | Includes `SHX` and `SHY`. |
| `instr_test-v5/rom_singles/08-ind_x.nes` | Passed | 148 | |
| `instr_test-v5/rom_singles/09-ind_y.nes` | Passed | 138 | |
| `instr_test-v5/rom_singles/10-branches.nes` | Passed | 42 | |
| `instr_test-v5/rom_singles/11-stack.nes` | Passed | 166 | |
| `instr_test-v5/rom_singles/12-jmp_jsr.nes` | Passed | 18 | |
| `instr_test-v5/rom_singles/13-rts.nes` | Passed | 16 | |
| `instr_test-v5/rom_singles/14-rti.nes` | Passed | 15 | |
| `instr_test-v5/rom_singles/15-brk.nes` | Passed | 26 | |
| `instr_test-v5/rom_singles/16-special.nes` | Passed | 15 | |
| `ppu_vbl_nmi/rom_singles/01-vbl_basics.nes` | Passed | 143 | |
| `ppu_vbl_nmi/rom_singles/02-vbl_set_time.nes` | Passed | 172 | |
| `ppu_vbl_nmi/rom_singles/03-vbl_clear_time.nes` | Passed | 172 | |
| `ppu_vbl_nmi/rom_singles/04-nmi_control.nes` | Passed | 38 | Needs the register-access sync and the NMI polling point (architecture decisions 23 and 24). |
| `ppu_vbl_nmi/rom_singles/05-nmi_timing.nes` | Passed | 222 | Needs the φ2 sampling of the NMI line: a change on a CPU cycle's last dot is seen in the next cycle (architecture decision 24). |
| `ppu_vbl_nmi/rom_singles/06-suppression.nes` | Passed | 225 | A `$2002` read on the dot VBlank starts or the next one releases /NMI before the CPU's φ2 sample, so no edge is seen (decision 24); the read on the dot before cancels the flag itself (decision 5 of plan 12). |
| `ppu_vbl_nmi/rom_singles/07-nmi_on_timing.nes` | Passed | 200 | Enabling NMI right before the flag clears asserts and releases /NMI before the φ2 sample (decision 24). |
| `ppu_vbl_nmi/rom_singles/08-nmi_off_timing.nes` | Passed | 224 | Disabling NMI right after VBlank starts releases /NMI before the φ2 sample (decision 24). |
| `ppu_vbl_nmi/rom_singles/09-even_odd_frames.nes` | Passed | 71 | |
| `ppu_vbl_nmi/rom_singles/10-even_odd_timing.nes` | Failed (3) | 82 | "Clock is skipped too late, relative to enabling BG": rendering takes effect at once, not 3-4 dots later (Known gaps: rendering toggle delay). |
| `instr_misc/rom_singles/01-abs_x_wrap.nes` | Passed | 12 | |
| `instr_misc/rom_singles/02-branch_wrap.nes` | Passed | 11 | |
| `instr_misc/rom_singles/03-dummy_reads.nes` | Passed | 57 | Needs the indexed dummy reads (architecture decision 26). |
| `cpu_interrupts_v2/rom_singles/1-cli_latency.nes` | Failed (3) | 19 | "APU should generate IRQ when $4017 = $00": needs the APU frame IRQ (plan 22). |
| `cpu_interrupts_v2/rom_singles/2-nmi_and_brk.nes` | Failed (1) | 124 | An NMI during `BRK`: probably the hijacking, not modelled (plan 22). |
| `cpu_interrupts_v2/rom_singles/3-nmi_and_irq.nes` | Failed (1) | 139 | Needs the APU frame IRQ (plan 22). |
| `cpu_interrupts_v2/rom_singles/4-irq_and_dma.nes` | Failed (1) | 70 | Needs the APU frame IRQ (plan 22). |
| `cpu_interrupts_v2/rom_singles/5-branch_delays_irq.nes` | Timed out | 3600 | Stays at "test_jmp" waiting for an IRQ: needs the APU frame IRQ (plan 22). |
| `ppu_open_bus/ppu_open_bus.nes` | Failed (3) | 73 | "Decay value should become zero by one second": the I/O latch does not decay (plan 12, decision 9). |

Plan 14, 2026-11-19, sprite suites (code `$01` is passed). Frames until the result; times under YJIT, one ROM at a
time, on the machine of [benchmarks](benchmarks.md) (about 1.5 s each).

| ROM | Result | Frames | Notes |
|---|---|---|---|
| `sprite_hit_tests_2005.10.05/01.basics.nes` | Passed | 46 | |
| `sprite_hit_tests_2005.10.05/02.alignment.nes` | Passed | 44 | |
| `sprite_hit_tests_2005.10.05/03.corners.nes` | Passed | 34 | |
| `sprite_hit_tests_2005.10.05/04.flip.nes` | Passed | 32 | |
| `sprite_hit_tests_2005.10.05/05.left_clip.nes` | Passed | 42 | |
| `sprite_hit_tests_2005.10.05/06.right_edge.nes` | Passed | 36 | |
| `sprite_hit_tests_2005.10.05/07.screen_bottom.nes` | Passed | 38 | |
| `sprite_hit_tests_2005.10.05/08.double_height.nes` | Passed | 34 | |
| `sprite_hit_tests_2005.10.05/09.timing_basics.nes` | Passed | 83 | Timing to "within 12 or so PPU clocks"; passes with the hit set on dot x + 1 (plan 14, decision 9). |
| `sprite_hit_tests_2005.10.05/10.timing_order.nes` | Passed | 79 | |
| `sprite_hit_tests_2005.10.05/11.edge_timing.nes` | Passed | 59 | |
| `sprite_overflow_tests/1.Basics.nes` | Passed | 29 | |
| `sprite_overflow_tests/2.Details.nes` | Passed | 37 | |
| `sprite_overflow_tests/3.Timing.nes` | Failed (5) | 116 | "Set too late for first scanline": the evaluation runs whole at dot 257 (Known gaps: sprite overflow timing). |
| `sprite_overflow_tests/4.Obscure.nes` | Passed | 36 | Needs the diagonal scan of the overflow search. |
| `sprite_overflow_tests/5.Emulator.nes` | Passed | 27 | |

Plan 19, 2026-11-20, the first ROM on a board other than NROM.

| ROM | Result | Frames | Notes |
|---|---|---|---|
| `cpu_dummy_reads/cpu_dummy_reads.nes` | Passed | 45 | CNROM (mapper 3), read through `Blargg::ScreenReport`. Checks the dummy reads of `LDA`/`STA` absolute,X and (indirect),Y through `$2002` and `$2004`, and their absence in (indirect,X) (architecture decision 26). |

Plan 20, 2026-11-20, the multi-test builds on MMC1 (mapper 1). Times are under `rake blargg:run` without a JIT.

| ROM | Result | Frames | Notes |
|---|---|---|---|
| `instr_test-v5/all_instrs.nes` | Passed | 2397 | All 16 tests; 313 s without a JIT. |
| `instr_test-v5/official_only.nes` | Passed | 1872 | All 16 tests; 239 s without a JIT. |
| `ppu_vbl_nmi/ppu_vbl_nmi.nes` | Failed (3) | 1545 | Tests 1-9 pass; test 10, "Clock is skipped too late, relative to enabling BG", as its single build (Known gaps: rendering toggle delay). |
| `cpu_interrupts_v2/cpu_interrupts.nes` | Failed (3) | 26 | Test 1, "APU should generate IRQ when $4017 = $00", as its single build (plan 22). Its 80 KiB of PRG ROM is not a power of two: MMC1's mode 3 fixes the file's last bank (bank 4) at `$C000`, where bank 15 would wrap to bank 0 (plan 20, decision 9). |

Plan 21, 2026-11-21, `mmc3_test_2`'s singles on MMC3 (mapper 4). They clock the IRQ counter by writing `$2006` (and,
in `3-A12_clocking`, by a PPUDATA access taking v from `$0FFF` to `$1000`); `2-details` test 8 counts the clocks of a
rendered frame. Frames and times under `rake blargg:run` without a JIT.

| ROM | Result | Frames | Notes |
|---|---|---|---|
| `mmc3_test_2/rom_singles/1-clocking.nes` | Passed | 27 | |
| `mmc3_test_2/rom_singles/2-details.nes` | Passed | 29 | Including "Counter should be clocked 241 times in PPU frame". |
| `mmc3_test_2/rom_singles/3-A12_clocking.nes` | Passed | 27 | A12 rises through PPUADDR writes and PPUDATA reads and writes. |
| `mmc3_test_2/rom_singles/4-scanline_timing.nes` | Failed (2) | 60 | "Scanline 0 IRQ should occur later when $2000=$08": the IRQ comes early (Known gaps: MMC3 IRQ timing, the IRQ polling point; plan 22). |
| `mmc3_test_2/rom_singles/5-MMC3.nes` | Passed | 26 | The Sharp MMC3B/C "new" behaviour the board follows (plan 21, decision 3). |
| `mmc3_test_2/rom_singles/6-MMC3_alt.nes` | Failed (2) | 31 | "IRQ shouldn't be set when reloading to 0 due to counter naturally reaching 0 previously": the old behaviour (MMC3A, NEC), expected to fail. |

Plan 22, 2026-11-21, with the APU's frame counter and length counters and the CPU's interrupt timing. Frames and times
under `rake blargg:run` without a JIT. Plan 12's `cpu_interrupts_v2` failures above are superseded by these rows.

| ROM | Result | Frames | Notes |
|---|---|---|---|
| `apu_test/rom_singles/1-len_ctr.nes` | Passed | 21 | Needs the four main channels' length counters (plan 22, decision 8). |
| `apu_test/rom_singles/2-len_table.nes` | Passed | 16 | |
| `apu_test/rom_singles/3-irq_flag.nes` | Passed | 21 | |
| `apu_test/rom_singles/4-jitter.nes` | Passed | 20 | |
| `apu_test/rom_singles/5-len_timing.nes` | Passed | 114 | |
| `apu_test/rom_singles/6-irq_flag_timing.nes` | Passed | 22 | Needs a `$4015` read on the cycle of the last set to clear the flag (decision 7). |
| `cpu_interrupts_v2/rom_singles/1-cli_latency.nes` | Passed | 17 | The `CLI`/`SEI`/`PLP` delay. |
| `cpu_interrupts_v2/rom_singles/2-nmi_and_brk.nes` | Passed | 108 | Hijacking, and the handler's first instruction before the next interrupt. |
| `cpu_interrupts_v2/rom_singles/3-nmi_and_irq.nes` | Passed | 128 | |
| `cpu_interrupts_v2/rom_singles/4-irq_and_dma.nes` | Passed | 69 | No poll during the DMA stall, and the `$4017` delay's parity against OAM DMA's (decisions 5 and 9). |
| `cpu_interrupts_v2/rom_singles/5-branch_delays_irq.nes` | Passed | 381 | Taken branches without a page cross poll one cycle early. |
| `cpu_interrupts_v2/cpu_interrupts.nes` | Passed | — | All 5 tests, on MMC1. |
| `instr_misc/rom_singles/04-dummy_reads_apu.nes` | Passed | 140 | The indexed dummy reads through `$4015`. |
| `instr_timing/rom_singles/1-instr_timing.nes` | Passed | — | Every instruction's cycles, timed with the length counter. |
| `instr_timing/rom_singles/2-branch_timing.nes` | Passed | 141 | |
| `apu_reset/4015_cleared.nes` | Passed | 33 | Presses reset; `$4015` cleared at power and reset. |
| `apu_reset/4017_timing.nes` | Passed | 51 | Prints "Delay after effective $4017 write: 7" (the console gives 9-12; Known gaps). |
| `apu_reset/4017_written.nes` | Passed | 58 | Reset writes `$4017`'s last value again (decision 4). |
| `apu_reset/irq_flag_cleared.nes` | Passed | 33 | Reset clears the frame interrupt flag (decision 4). |
| `apu_reset/len_ctrs_enabled.nes` | Passed | 35 | |
| `apu_reset/works_immediately.nes` | Failed (2) | 22 | "At power, writes should work immediately": it plays the DMC and the triangle's linear counter (plan 23). |
| `mmc3_test_2/rom_singles/4-scanline_timing.nes` | Failed (2) | 60 | Still "Scanline 0 IRQ should occur later when $2000=$08" with the IRQ polled at its cycle (Known gaps: MMC3 IRQ timing). |

Plan 23, 2026-11-21, with the triangle, the noise, the DMC and its DMA, and the mixer. Frames under `rake blargg:run`
without a JIT. Plan 22's `works_immediately` failure above is superseded by its row here.

| ROM | Result | Frames | Notes |
|---|---|---|---|
| `apu_test/rom_singles/7-dmc_basics.nes` | Passed | 25 | Restart only after the sample ended, `$4013` read on restart, the IRQ flag (not cleared by a `$4015` read), loops, the one-byte buffer filled at once (plan 23, decision 3). |
| `apu_test/rom_singles/8-dmc_rates.nes` | Passed | 29 | The 16 rates; the timer reloads half the CPU-cycle rate minus 1, and a fetch halts the CPU 3 or 4 cycles (decision 2). |
| `apu_reset/works_immediately.nes` | Passed | 37 | Presses reset; `$4015` reads the DMC's bytes remaining and its IRQ flag at power and after reset. |

Plan 45, 2026-12-09, the PPU fidelity pass: the I/O latch decays, the odd-frame skip follows the rendering written up
to dot 337 of the pre-render scanline, and the sprite overflow flag is set on the dot the ninth sprite is read. Frames
under YJIT. The failures of plans 12, 14 and 20 above for these ROMs are superseded by their rows here.

| ROM | Result | Frames | Notes |
|---|---|---|---|
| `ppu_open_bus/ppu_open_bus.nes` | Passed | 250 | Each bit decays 30 ms after it was last loaded; `$2002` refreshes bits 7-5, `$2004` and `$2007` all 8, a palette read bits 5-0 (plan 45, decision 2). |
| `ppu_vbl_nmi/rom_singles/10-even_odd_timing.nes` | Passed | 145 | The skip decided at dot 337 of the pre-render scanline; 336 and 338 fail (decision 3). |
| `ppu_vbl_nmi/ppu_vbl_nmi.nes` | Passed | 1609 | All ten tests, on MMC1. |
| `sprite_overflow_tests/3.Timing.nes` | Passed | 126 | The evaluation at dot 65, 2 dots per OAM read and 8 per sprite copied (decision 5). |
| `sprite_overflow_tests/5.Emulator.nes` | Passed | 27 | Still passes: the earliest pending overflow dot is kept across scanlines. |

Super Mario Bros. 3 (the user's dump, `roms/smb3.nes`, never committed) reaches the title screen, its menu, the world
map and world 1-1 headless; a slow `local_rom:` example of `Console#run_frame` plays into 1-1 with a scripted input and
checks that the status bar stays still (pixel for pixel, the timer's ones digit aside) through 100 frames of scrolling.

Plan 46, 2026-12-09, the discrete-logic boards, with Holy Mapperel (`release-0.02/testroms/`): every build for a
board the emulator has. All have NES 2.0 headers, which the emulator reads as iNES 1.0, so builds that differ only in
NES 2.0 fields (CHR RAM and PRG RAM sizes) run the same; the slow suite runs one passing build per iNES 1.0 header
("In the suite"), and `rake blargg:run` runs any of them. Frames under YJIT, until the result line. MMC1's SNROM and
MMC3 fail the WRAM digit (Known gaps: PRG RAM protection).

| ROM | Result | Frames | Notes |
|---|---|---|---|
| `M0_P32K_C8K_V.nes` | 0000, "000 NROM" | 79 | In the suite. |
| `M0_P32K_CR8K_V.nes` | 0000, "000 NROM" | 150 | In the suite (CHR RAM). |
| `M0_P32K_CR32K_V.nes` | 0000, "000 NROM" | 150 | Asks for 32 KiB of CHR RAM in NES 2.0 fields; read as the 8 KiB of `CR8K`. |
| `M1_P128K_C32K.nes` | 0000, "001 SJROM (MMC1)" | 80 | In the suite. |
| `M1_P128K_C32K_S8K.nes` | 0000, "001 SJROM (MMC1)" | 80 | In the suite (battery). |
| `M1_P128K_C32K_W8K.nes` | 0000, "001 SJROM (MMC1)" | 80 | The iNES 1.0 header of `C32K`; PRG RAM in NES 2.0 fields. |
| `M1_P128K_C128K.nes` | 0000, "001 SKROM (MMC1)" | 80 | In the suite. |
| `M1_P128K_C128K_S8K.nes` | 0000, "001 SKROM (MMC1)" | 80 | In the suite (battery). |
| `M1_P128K_C128K_W8K.nes` | 0000, "001 SKROM (MMC1)" | 80 | The iNES 1.0 header of `C128K`. |
| `M1_P128K.nes` | 4000, "001 SNROM (MMC1)" | 151 | SNROM's PRG RAM disable through the CHR bank registers' bit 4 is not emulated (Known gaps: PRG RAM protection). |
| `M1_P128K_CR8K.nes` | 4000, "001 SNROM (MMC1)" | 151 | The same. |
| `M1_P512K_S8K.nes` | 0000, "001 SUROM (MMC1)" | 154 | In the suite: the 512 KiB outer bank. |
| `M1_P512K_S32K.nes` | 0000, "001 SUROM (MMC1)" | 154 | Asks for 32 KiB of PRG RAM in NES 2.0 fields; the emulator has 8. |
| `M1_P512K_CR8K_S8K.nes` | 0000, "001 SUROM (MMC1)" | 154 | The iNES 1.0 header of `S8K`. |
| `M1_P512K_CR8K_S32K.nes` | 0000, "001 SUROM (MMC1)" | 154 | The iNES 1.0 header of `S8K`. |
| `M2_P128K_V.nes` | 0000, "002 UNROM" | 75 | In the suite. |
| `M2_P128K_CR8K_V.nes` | 0000, "002 UNROM" | 75 | The iNES 1.0 header of `M2_P128K_V`. |
| `M3_P32K_C32K_H.nes` | 0000, "003 CNROM" | 4 | In the suite. |
| `M4_P128K.nes` | 2000, "004 TNROM (MMC3)" | 152 | `$A001`, PRG RAM protect, is ignored (plan 21, decision 4). |
| `M4_P128K_CR8K.nes` | 2000, "004 TNROM (MMC3)" | 152 | The same. |
| `M4_P128K_CR32K.nes` | 2000, "004 TNROM (MMC3)" | 152 | The same. |
| `M4_P256K_C256K.nes` | 2000, "004 TSROM (MMC3)" | 87 | The same. |
| `M7_P128K.nes` | 0000, "007 ANROM" | 75 | In the suite. |
| `M7_P128K_CR8K.nes` | 0000, "007 ANROM" | 75 | The iNES 1.0 header of `M7_P128K`. |
| `M11_P64K_C64K_V.nes` | 0000, "011 COLOR DREAMS" | 4 | In the suite; no bus conflicts (plan 46, decision 2). |
| `M11_P64K_CR32K_V.nes` | 0000, "034 BNROM" | 75 | Detected as BNROM, not Color Dreams: it asks for 32 KiB of CHR RAM in NES 2.0 fields, which the emulator does not read (it gives 8 KiB). Out of scope (decision 3). |
| `M34_P128K_H.nes` | 0000, "034 BNROM" | 75 | In the suite; CHR RAM, so BNROM (decision 3). Holy Mapperel has no NINA-001 build. |
| `M34_P128K_CR8K_H.nes` | 0000, "034 BNROM" | 75 | The iNES 1.0 header of `M34_P128K_H`. |
| `M66_P64K_C16K_V.nes` | 0000, "066 MHROM" | 4 | In the suite. |

Bee 52 (the user's dump, mapper 71, never committed) runs on `Mappers::Camerica`; Holy Mapperel has no mapper 71
build. Its dump declares horizontal mirroring, which drew the title's credits over the Camerica logo and cut sky into
the trees in play; the game needs vertical, and the loader corrects it by the data's CRC32 (decision 144, plan 50).

Plan 47, 2026-12-10, MMC2 and MMC4, with Holy Mapperel's builds for them (`release-0.02/testroms/`), all in the suite.
Frames under YJIT, until the result line. With `ChrLatch#watch` turned off, both boards report `0003` (the CHR digit), so
the test reaches its CHR banks through the latches.

| ROM | Result | Frames | Notes |
|---|---|---|---|
| `M9_P128K_C64K.nes` | 0000, "009 PNROM (MMC2)" | 5 | In the suite; "PRG RAM MISSING", as the board has none. |
| `M10_P128K_C64K_W8K.nes` | 0000, "010 F*ROM (MMC4)" | 80 | In the suite; PRG RAM without a battery. |
| `M10_P128K_C64K_S8K.nes` | 0000, "010 F*ROM (MMC4)" | 80 | In the suite; the battery flag set. |

The user's Mike Tyson's Punch-Out!! (MMC2, never committed) reaches its attract mode and title screen, and a fan
translation of Famicom Wars (MMC4) its title, menu, world map and battle map; a battle saved through the game's menu
loads back after the window is closed and reopened (the battery save).
