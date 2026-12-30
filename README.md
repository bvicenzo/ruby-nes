<h1 align="center"><img src="docs/logo.svg" alt="ruby-nes" width="700"></h1>

<p align="center">
  <a href="../../actions/workflows/ci.yml"><img src="../../actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="../../actions/workflows/ci.yml"><img src="../../raw/badges/coverage.svg" alt="Branch coverage"></a>
  <img src="https://img.shields.io/badge/ruby-4.1.0-CC342D?logo=ruby&logoColor=white" alt="Ruby 4.1.0">
  <img src="https://img.shields.io/badge/license-GPL--3.0--or--later-blue" alt="License: GPL-3.0-or-later">
</p>

A Nintendo Entertainment System emulator written in pure Ruby: no C extension in the emulation, only Ruby code, from
the 6502 CPU to the picture and the sound. It plays Super Mario Bros. 3 at full speed, with sound, in a window.

It is a study project. It explores two things at once: how the NES works, and how far modern Ruby can go on one of the
tightest loops there is.

## Contents

- [The question](#the-question)
- [What is emulated](#what-is-emulated)
- [Installation](#installation)
- [Playing](#playing)
- [Running without a window](#running-without-a-window)
- [Development](#development)
- [Documentation](#documentation)
- [Legal](#legal)

## The question

**Can an emulator written in Ruby run NES games at full speed?**

An emulator is about the worst workload you can hand an interpreter. The NES's CPU runs about 1.79 million cycles a
second, and its picture processor draws three dots per CPU cycle: 89,342 dots and 29,780 CPU cycles per frame, sixty
times a second. Each of those steps is a handful of integer operations, table lookups and branches, with no I/O to hide
behind and no library doing the heavy lifting in C. Every cycle has to happen in Ruby, millions of times a second.

Not long ago the honest answer was "no". Ruby got here through a series of changes:

- **The interpreter.** Ruby 1.9 (2007) replaced the tree-walking interpreter with YARV, a bytecode virtual machine,
  which is still the interpreter today. Ruby 3.0's "Ruby 3x3" goal was a Ruby three times as fast as Ruby 2.0.
- **YJIT.** Developed at Shopify, it arrived in Ruby 3.1 (2021) as an experimental just-in-time compiler. It was
  rewritten in Rust and became production-ready in Ruby 3.2 (2022). It compiles basic blocks lazily, specialising them
  for the types it actually sees, which suits an emulator's integer loops well.
- **ZJIT.** The same team's next-generation, method-based JIT, shipped in Ruby 4.0 (December 2025) as an experiment and
  declared ready for production in Ruby 4.1 (December 2026).
- **Spinel.** Matz's ahead-of-time compiler: it infers the types of a whole Ruby program and turns it into C, then
  into a native executable.

This project was built to put those numbers on a real workload. Every frame of Super Mario Bros. 3 is measured the
same way: world 1-1 with sound, a scripted controller, 1200 warm-up frames, then 5 runs of 60 frames. The frame and
audio digests prove that every optimisation left the emulation exactly as it was. Measured on a 2019 Intel laptop
(Core i5-8257U, 1.4 GHz); the NES draws 60.1 frames per second:

| Step | Interpreter | YJIT | ZJIT |
|---|---:|---:|---:|
| Everything emulated, picture and sound (plans 00-24) | 4.3 | 14.2 | 12.7 |
| Performance pass: inline flag tests, the renderer as a pipeline (plan 25) | 5.2 | 23.4 | 15.4 |
| Ranges of dots instead of dot by dot (plan 28) | 7.0 | 27.9 | 19.4 |
| The APU synced at deadlines, in runs of cycles (plan 29) | 10.2 | 34.1 | 30.3 |
| The background, a tile at a time (plan 30) | 14.5 | 46.6 | 39.5 |
| Sprites and the horizontal blank (plan 31) | 17.2 | **61.5** | 44.5 |
| The palette lookup moved to the GPU (plan 32) | 17.8 | 64.7 | 46.6 |
| Triangle and noise clocked exactly within runs (plan 33) | 18.5 | **66.8** | 48.4 |

Frames per second, emulation only; the window keeps the game at the NES's 60.1.

What that shows:

- **YJIT made it possible.** It runs the emulation about 3.6 times as fast as the interpreter, and it crossed 60
  frames per second in plan 31. The window plays the game at full speed with crackle-free sound.
- **ZJIT is a strong second.** On the CPU alone it started out slower than the interpreter. It now runs the whole
  emulator at 48 frames per second, and it is the likely successor once it matures.
- **The interpreter got 4 times faster too,** from the same changes. They were algorithmic, not JIT tricks, and kept
  the emulation exact: the digests never changed.
- **Ruby 4.1 turned the order around.** The table is from Ruby 4.0. On a newer Linux laptop (Core i7-1185G7), Ruby
  4.1.0 took YJIT from 87 to 152 frames per second and ZJIT from 68 to 212. ZJIT used to lose that lead when one
  session ran games of different boards; plan 53 fixed that, and ZJIT is now the default. `--jit yjit` is still there.
- **Spinel goes further, without a window.** It compiles the emulation core unchanged. On that same Linux laptop it runs
  the game at 318 frames per second against ZJIT's 218, but only with a file of type signatures: without it, at 105.
  The window doesn't compile, because of bugs in Spinel itself, so CRuby and its JITs remain the way to play. See
  [`docs/spinel.md`](docs/spinel.md).

Every measurement, with the profiles that led to each change, is in [`docs/benchmarks.md`](docs/benchmarks.md).

## What is emulated

- **CPU:** the Ricoh 2A03's 6502 core, with every official and unofficial opcode, cycle by cycle, including the
  dummy reads and the interrupt timing. It matches nestest's log line by line.
- **PPU:** registers, VRAM and mirroring, background and sprites, sprite 0 hit and overflow, VBlank and NMI timing.
- **APU:** two pulse channels, triangle, noise and DMC, the frame counter and the mixer, played at 48 kHz.
- **Mappers:** NROM (0), MMC1 (1), UxROM (2), CNROM (3), MMC3 (4) with its scanline IRQ, AxROM (7), MMC2 (9) and MMC4
  (10) with their CHR latches, Color Dreams (11), BNROM and NINA-001 (34), GxROM (66) and Camerica/Codemasters (71).
  iNES files.
- **Controllers:** both controllers, from the keyboard and USB gamepads, with configurable keys and buttons.
- **Frontends:** a window with sound (raylib) and a ROM browser in it, save states, and a headless mode that writes
  screenshots and WAV audio.

Not emulated (yet): PAL consoles, and other mappers. The test ROMs the suite runs are listed in
[`docs/test-roms.md`](docs/test-roms.md).

## Installation

Tested on macOS (Intel). Linux should work too: the raylib library ships prebuilt for both, and CI runs the test suite
on Ubuntu, the window's specs included, under a virtual display. On Linux, the raylib library also needs
`libOpenGL.so.0` (the `libopengl0` package on Debian and Ubuntu, part of libglvnd); without it, the window says the
library could not be opened.

### 1. A Rust compiler, so Ruby is built with its JITs

Ruby builds YJIT and ZJIT only if a Rust compiler is installed **when Ruby itself is compiled**. ZJIT needs Rust 1.85
or newer. Without one, Ruby still builds and runs, but without its JITs, and the emulator falls to a third of its
speed. Install Rust before Ruby:

```bash
brew install rust                                                # macOS, with Homebrew
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh  # or anywhere, with rustup
rustc --version                                                  # 1.85 or newer
```

### 2. Ruby 4.1.0

The version is pinned in `mise.toml`. With [mise](https://mise.jdx.dev):

```bash
mise install    # builds Ruby 4.1.0
```

Any other Ruby version manager works too, as long as it builds 4.1.0. Then check that the JITs are there:

```bash
ruby --yjit -v   # the description must include +YJIT
ruby --zjit -v   # and this one +ZJIT
```

If a JIT is missing, Ruby was built before Rust was installed: install Rust, then build Ruby again
(`mise uninstall ruby@4.1.0 && mise install`).

### 3. The gems, including the window's

```bash
git clone https://github.com/bvicenzo/ruby-nes.git
cd ruby-nes
bundle config set --local with frontends   # the window's gem lives in an optional group
bundle install
```

The window's gems, raylib-bindings and ruby-dbus (which keeps the screen awake on Linux desktops other than Hyprland,
see The screensaver), are in an **optional** Gemfile group named `frontends`. The emulation core never needs them, and
the test suite runs without them. A plain `bundle install` skips it, and the emulator then stops with a
message asking for this group. `bundle config set --local with frontends` writes the choice into `.bundle/config`, so
every later `bundle install` in this checkout installs it.

raylib-bindings ships the raylib library prebuilt for macOS (Intel and Apple Silicon), Linux (x86-64 and ARM64) and
Windows, so there is nothing to compile.

- **Graphics:** the picture goes through an OpenGL 3.3 shader.
- **Linux:** the window needs a desktop session with X11 or XWayland, OpenGL drivers (Mesa or your GPU's), and ALSA
  or PulseAudio for the sound. A desktop install has them all. A minimal one may lack the X11 libraries (libX11,
  libXrandr, libXinerama, libXcursor, libXi), libGL or libasound. With PulseAudio or PipeWire the emulator asks for
  15 ms of audio latency (`PULSE_LATENCY_MSEC=15`), so the sound keeps the window at 60 fps; a value you export
  yourself is kept, and from 25 ms the window slows down.

### 4. A ROM

ROM images are copyrighted and not distributed with this project: use dumps of cartridges you own. Put them under
`roms/`, which git ignores. Some benchmarks and specs look for `roms/smb3.nes`. Without it they are skipped, or say
where to put it.

## Playing

```bash
bundle exec exe/ruby-nes roms/smb3.nes
```

The window opens at 3× scale and runs under ZJIT, with sound, unless the settings screen (see below) set it otherwise.

| Option | Default | What it does |
|---|---|---|
| `--jit none\|yjit\|zjit` | `zjit` | The JIT the emulator runs under, enabled at startup. Without `--jit`, a JIT Ruby was already started with (`RUBYOPT=--yjit`) stays, and a Ruby built without ZJIT runs under YJIT, with a warning. |
| `--scale N` | the config's, else `3` | Window scale. |
| `--aspect square\|8:7` | the config's, else `square` | Square pixels, or the 8:7 pixel aspect of a TV. |
| `--[no-]crop-overscan` | the config's, else off | Shows lines 8 to 231 only, as TVs did (or all 240). |
| `--config PATH` | `~/.config/ruby-nes/config.yml` | The configuration file: keys, gamepad, volume and video. |
| `--no-audio` | off | No sound; the timer paces the frames. |

`bundle exec exe/ruby-nes --help` lists every option. `--scale`, `--aspect` and `--crop-overscan` win over the config
file for the run they are given in, and are not written to it.

### The ROM browser

```bash
bundle exec exe/ruby-nes            # the ROMs of roms/
bundle exec exe/ruby-nes ~/games    # the ROMs of a folder
```

Without a ROM, the window opens on a list of the `.nes` files of a folder: the one named on the command line, else the
one `roms_directory:` names in the config file, else `roms/` under the current directory.

```yaml
roms_directory: ~/games/nes
```

- **Moving.** Up and down move through the list, left and right a page at a time, from the keyboard or the first
  gamepad. A or Start starts the game. Escape, or L + R on the gamepad, opens the list's menu: RESUME, CONTROLS (see
  The controls screen), SETTINGS (see The settings screen) or QUIT.
- **Back to the list.** BACK TO LIST in a game's pause menu goes back to it, writing the game's battery save first.
- **Names and marks.** A game shows under its file name, without the tags in brackets, such as `(USA)`, which show
  under the preview. ♥ marks a game with a battery save, ★ one with save states. A ROM ruby-nes cannot run, such as
  one with a mapper it does not support, is listed in grey with the reason in the preview's place, and does not
  start.
- **Previews.** Rest on a game for half a second and it plays itself in the preview, as it would on a TV left alone:
  its title screen, then the demo. The first time, the preview waits for the picture to start moving (a few seconds
  for most games, about 20 for some), and keeps that moment as a save state in
  `~/.local/share/ruby-nes/previews/`, named after the ROM's SHA-256. From then on that moment shows at once, and the
  demo goes on from there. The preview is silent and never touches the game's saves.

### The pause menu

Escape in a game, or L and R held together on the gamepad, pauses it under a menu, its picture dimmed:

- **RESUME** goes back to the game, as B, Escape or L + R again do.
- **SAVE STATE** and **LOAD STATE** open the ten save state slots, each with the picture of its moment; ★ marks a slot
  that holds a state. Up and down pick one, A or Start save or load there, and it becomes the current slot (see Save
  states). B goes back to the menu.
- **RESET** presses the console's reset button.
- **CONTROLS** opens the controls screen (see below); leaving it comes back to this menu.
- **SETTINGS** opens the settings screen (see below), the same way.
- **BACK TO LIST** returns to the ROM browser, in a game started from it.
- **QUIT** closes ruby-nes, writing the game's battery save first.

The menu is moved with the D-pad or the arrow keys, from the keyboard or the first gamepad, so a game can be left,
and ruby-nes closed, from the pad alone. Buttons still held as the menu closes reach the game only once let go. P still
pauses without a menu.

### The controls screen

CONTROLS, in the pause menu or in the list's menu, lists every NES button and emulator action with its keys, on the
KEYBOARD page, or its gamepad buttons, on the GAMEPAD page; left and right turn the page. The list scrolls as the focus
moves past its last row.

- **Changing.** Move to an action and press A (or Start), then press the new key, or press and let go the new gamepad
  button. It replaces the action's keys or buttons and works at once. A key or button another action had leaves that
  action, and the screen says so ("Z TAKEN FROM B"). The menu's keys (Escape), L + R, or five seconds without an input
  cancel; the screen names them.
- **Defaults.** Select on an action brings back its defaults; DEFAULTS, at the bottom, brings back those of the whole
  page. MENU cannot be changed on screen: Escape and L + R always lead back.
- **Saving.** Leaving the screen, with B or Escape, writes the changes to the config file (`~/.config/ruby-nes/config.yml`,
  or the file `--config` names) and says "Controls saved". The program writes the file whole, with only what differs
  from the defaults, under a header line of its own; comments are not kept. A file written by hand is first kept beside
  it as `config.yml.bak`, so the backup is always the last version written by hand.

The emulator's keys keep working on the screen: capturing F, for instance, also turns the frame rate overlay on or off.

Gamepad buttons are named by their place on a SNES-style pad: A, B, X, Y, L, R, SELECT, START and the D-pad; L2, R2,
L3, R3 and GUIDE for the buttons such a pad lacks.

### The settings screen

SETTINGS, in the pause menu or in the list's menu, sets the sound and the picture. Up and down pick a setting, left and
right change it, and the change applies at once:

- **VOLUME**, from 0% to 100% in steps of 10, each step a short beep at the new level, so it can be judged over the
  menu's silence (a muted window says MUTED until a step unmutes it). The steps follow the ear: each one sounds like
  the same change.
- **SCALE**, the window's size, up to the largest the monitor fits.
- **ASPECT**, SQUARE pixels or 8:7, the pixel aspect of a TV.
- **OVERSCAN**, SHOWN (all 240 lines) or CROPPED (lines 8 to 231, as TVs did). A change of aspect or overscan that no
  longer fits the monitor lowers the scale to the largest that does.
- **FULLSCREEN**, OFF or ON: the window fills its monitor, borderless, the mouse cursor hidden, and the picture sits
  in the middle as FIT says, black around it. The screen decides the scale then: SCALE shows the one in use, grey
  ("4.5X"). Back to OFF, the window returns to its size and place (or to a new size, centred, when ASPECT or OVERSCAN
  changed meanwhile).
- **FIT**, how the picture fills the monitor in fullscreen: ASPECT scales it to the monitor's height (or its width, if
  that is narrower), its pixel aspect kept; INTEGER keeps the largest whole scale that fits, every NES pixel the same
  size (on a 1920 × 1080 monitor, 4×, a smaller picture); STRETCH fills the whole screen, wider than a TV's 4:3. At a
  scale that is not whole, as ASPECT's 4.5× on 1080 lines, NES pixels are drawn 4 and 5 screen pixels wide by turns,
  which a slow scroll can show; INTEGER avoids it. A window is always the picture's own size, so FIT is grey there,
  and kept for fullscreen.
- **FILTER**, how the picture looks: NONE, SCANLINES (a dark band at the bottom of each NES line, as between a TV's
  lines) or CRT (the scanlines, the red, green and blue stripes of a TV's mask, and a slight glow of each pixel into
  its neighbours). Scanlines need at least 2 screen pixels per NES line and CRT 3: below that the picture is drawn
  unfiltered and FILTER is grey, the choice kept for when the scale grows. The filter is drawn by the GPU, menus
  included, and does not change the frame rate.

| NONE | SCANLINES | CRT |
|---|---|---|
| ![The settings screen, unfiltered](docs/images/filter-none.png) | ![The settings screen with scanlines](docs/images/filter-scanlines.png) | ![The settings screen with the CRT filter](docs/images/filter-crt.png) |

Leaving the screen, with B or Escape, writes what it shows to the config file and says "Settings saved", unless nothing
was changed; a scale, aspect or crop given on the command line is written only when the screen changed something.

Minus and equal (where + is on most layouts) lower and raise the volume anywhere, a game or a menu, and M mutes it and
back, each with a message ("Volume 60%", "Muted"). A config file that already gives M, minus or equal to another action
keeps them there, the file winning as always, and the volume action left without a key is named on the error output as
ruby-nes starts ("no key for mute"); give it another key on the controls screen. The level a key leaves is written to
the config file as the window closes (muting lasts for the session only), so a hand-written file is rewritten then, its
comments dropped, as the controls screen does: the file written by hand is kept beside it as `config.yml.bak`.

F11 switches fullscreen on and off anywhere, a game or a menu, with no message; the window opens again the way it was
left, as the config file keeps it. Like the volume, a fullscreen the key changed is written to the config file as the
window closes, rewriting a hand-written file then (the file written by hand is kept as `config.yml.bak`). A config file
that already gives F11 to another action keeps it there, and `fullscreen` left without a key is named on the error
output as ruby-nes starts ("no key for fullscreen"); give it another key on the controls screen.

### Keys

| NES controller | Key | | Emulator | Key |
|---|---|---|---|---|
| A | X | | Pause | P |
| B | Z | | Reset | R |
| Select | Right Shift | | Frame rate overlay | F |
| Start | Enter | | Menu (pause menu in a game) | Escape |
| D-pad | Arrow keys | | Save state | F5 |
| | | | Load state | F7 |
| | | | Previous / next state slot | F6 / F8 |
| | | | Volume down / up | - / = |
| | | | Mute | M |
| | | | Fullscreen | F11 |
| | | | Quit at once | none |

Keys are set on the controls screen, or in `~/.config/ruby-nes/config.yml`, or in the file given with `--config`. Each action takes a key name or
a list of them, and `[]` leaves an action without a key. Actions the file doesn't mention keep their default keys:

```yaml
keys:
  a: x
  b: [z, left_control]
  pause: space
```

Quitting is in the menu, so `quit` has no key unless the file gives it one; `quit: escape` brings back Escape as it was
before the menu (in a game started from the list it returns to the list, elsewhere it quits), and leaves the menu to
L + R on the gamepad.

The settings screen's values are two sections of the same file, each setting left out keeping its default. The
`video:` section also holds `keep_awake`, which only the file sets (see The screensaver):

```yaml
audio:
  volume: 70            # 0 to 100, in steps of 10 (100)
video:
  scale: 4              # 1 and up (3)
  aspect: '8:7'         # square or '8:7', quoted: YAML reads a bare 8:7 as a number (square)
  crop_overscan: true   # true or false (false)
  keep_awake: false     # true or false (true)
  fullscreen: true      # true or false (false)
  fit: integer          # aspect, integer or stretch (aspect)
  filter: scanlines     # none, scanlines or crt (none)
```

### Gamepads

A USB gamepad plays too: the first one is player 1, beside the keyboard, and a second one is player 2. They can be
plugged in or pulled out while the game runs. Players follow the order raylib numbers the pads in: with two pads in,
pulling out the first leaves the second as player 2. The buttons are named by their place on a standard pad, as raylib names
them, so on a SNES-style pad the letters match:

| NES controller | Gamepad button | SNES-style pad |
|---|---|---|
| A | `right_face_right`, `right_face_up` | A, X |
| B | `right_face_down`, `right_face_left` | B, Y |
| Select | `middle_left` | Select |
| Start | `middle_right` | Start |
| D-pad | `left_face_up`, `left_face_down`, `left_face_left`, `left_face_right` | D-pad |

The left analog stick, on pads that have one, moves too once pushed past half way. The other buttons are
`left_trigger_1`, `right_trigger_1` (L and R), `left_trigger_2`, `right_trigger_2`, `middle`, `left_thumb` and
`right_thumb`. The `gamepad:` section of the config file sets them with the rules of `keys:`, the emulator's actions
included, which have no gamepad button by default. L and R held together open the menus (see The pause menu), so an
action on a gamepad button happens as the button is let go, and not at all when L and R were held together meanwhile:
L alone can save a state while L + R still opens the menu.

```yaml
gamepad:
  a: right_face_down
  b: right_face_left
  save_state: left_trigger_1
  load_state: right_trigger_1
```

raylib recognises a pad from the SDL GameControllerDB mappings it carries, which tell it where each physical button
is. A pad it does not know answers to nothing; one that matches the wrong mapping shows buttons that answer as other
buttons, or Select and Start that move the D-pad. Give it its own line from
[SDL_GameControllerDB](https://github.com/mdqinc/SDL_GameControllerDB) (or one written for it by a tool such as SDL's
`controllermap`), under `gamepad_mappings:`. raylib skips a line it cannot read without saying so, so test the pad
after adding one:

```yaml
gamepad_mappings: |
  03000000790000001100000010010000,Retrolink SNES Controller,a:b2,b:b1,back:b8,dpdown:+a1,dpleft:-a0,dpright:+a0,dpup:-a1,leftshoulder:b4,rightshoulder:b5,start:b9,x:b3,y:b0,platform:Linux,
```

On Linux, raylib reads the pad from `/dev/input`, which desktop sessions open to the logged-in user. A cheap USB SNES
pad (DragonRise chip, `0079:0011`) is known to raylib on Linux and macOS as it is.

### The screensaver

Most systems count only the keyboard and the mouse as activity, and the window reads the gamepads on its own, so a game
played on a pad alone would be taken over by the screensaver or the lock screen after a few minutes. So, while a game
runs in the window and the window has the focus, it asks the system to keep the screen awake, the way SDL games do,
and lets go as soon as no game runs: paused, in a menu, in the ROM list, on the controls or settings screen, behind
another window, and when the window closes, however it closes. A game paused and left alone lets the screen sleep on
time.

- **Hyprland** (Omarchy included): the window resets Hyprland's idle timers through its IPC socket as play starts
  and every 30 seconds while it goes on (`hl.dsp.force_idle(0)`, as if there were activity), as SDL does on X11. The
  Omarchy shell's idle monitor and hypridle both count from there, and nothing is left behind when play stops or the
  emulator dies. No window rule is needed: an `idle_inhibit` rule for the window holds only while nothing changes the
  focus, and can be removed. It works with a Lua config (`hl.dsp.force_idle(0)`) and with a hyprlang one
  (`forceidle 0`).
- **Other Linux desktops** (GNOME, KDE Plasma, Xfce, Cinnamon, MATE): the window asks
  `org.freedesktop.ScreenSaver` on the session bus, through the ruby-dbus gem of the `frontends` group. This was
  checked against the freedesktop specification with a stand-in service, not on a real GNOME or KDE yet.
- **macOS and Windows**: not yet (`IOPMAssertionCreateWithName`, `SetThreadExecutionState`). Neither is the desktop
  portal that Flatpak and Snap sandboxes need.

When the way the system offers fails (no socket, a refusal), one line on the error output says so
(`ruby-nes: cannot keep the screen awake: …`) and the game goes on. To keep the system's own timing, turn it off in the
config file:

```yaml
video:
  keep_awake: false
```

### Saves

Games that keep their progress on the cartridge's battery (The Legend of Zelda, Final Fantasy, Kirby's Adventure…)
keep it here too. The window loads the game's save when it starts, writes it every few seconds while the game changes
it, and once more when the window closes. Saves live in `~/.local/share/ruby-nes/saves/` (or
`$XDG_DATA_HOME/ruby-nes/saves/`), named after the ROM file: `Legend of Zelda, The (USA) (Rev 1).nes` saves to
`Legend of Zelda, The (USA) (Rev 1).sav`. They are the raw 8 KiB of the cartridge's RAM, as other emulators keep
theirs, so a `.sav` copied from one of them, renamed after the ROM, just works. A game without a battery saves
nothing, and `--headless` never reads or writes saves.

### Save states

A save state keeps the whole machine at one moment, so any game can be left and taken up again exactly there, even
one with no save of its own:

- **Save and load.** F5 saves to the current slot, replacing what was there, and F7 loads it; the pause menu does both
  on the slot picked by its picture. The sound starts over from that moment.
- **Slots.** There are 10 slots, 0 to 9, picked with F6 and F8, and a game opens on the slot it saved last. A message
  at the bottom of the window says what happened: "State 3 saved", "Slot 4", "State 3 is empty".
- **Files.** A state lives in `~/.local/share/ruby-nes/states/<ROM name>/` (or under `$XDG_DATA_HOME`), as
  `<slot>.state` with a picture of the moment, `<slot>.png`. A state is about 10-20 KB: the game itself is not inside.
- **The game's own save.** A state also holds the cartridge's battery RAM, so after loading one the battery save
  follows it, as in other emulators.
- **Refused states.** A state saved from another ROM, or by a version of ruby-nes whose machine is built differently,
  is refused with a message, and the game goes on. So is a state saved with `--no-audio` loaded with the sound on, or
  the other way round.

A state is written with Ruby's Marshal, which can build any object when it is loaded: **load only states ruby-nes
saved on your own machine**, never ones from someone else.

## Running without a window

`--headless` runs the emulator with no window and no sound device, as fast as it can. It is how the specs and the
benchmarks drive it, and it makes repeatable captures:

```bash
bundle exec exe/ruby-nes roms/smb3.nes --headless --frames 600 \
  --input spec/fixtures/smb3_world_1_1.yml \
  --screenshot 300:tmp/title.png --screenshot 600:tmp/world.png \
  --wav tmp/audio.wav
```

| Option | What it does |
|---|---|
| `--frames COUNT` | Frames to run. |
| `--screenshot FRAME:PATH` | Writes that frame as a PNG image. It can be given more than once. |
| `--input SCRIPT` | A YAML script of the buttons held on the first controller, by frame number. |
| `--wav PATH` | Writes the audio as a WAV file. |

An input script maps frame numbers to the buttons held from that frame on; `[]` releases them all:

```yaml
60: [start]    # Start during frame 60 only
61: []
120: [a, right]  # A and Right from frame 120 on
```

## Development

```bash
bundle exec rake                    # tests and lint, as CI runs them
bundle exec rspec                   # tests
COVERAGE=1 bundle exec rspec        # tests with branch coverage (report in coverage/)
bundle exec rubocop                 # lint
```

### Test ROMs

The suite checks the emulator against the community's test ROMs (nestest, blargg's suites), downloaded from a pinned
commit and verified by checksum. Without them, their specs are skipped:

```bash
bundle exec rake test_roms:fetch            # into spec/fixtures/test_roms, which git ignores
bundle exec rake nestest:diff               # the first line where the CPU leaves nestest's log, if any
bundle exec rake 'blargg:run[<rom path>]'   # one blargg ROM's result
```

blargg's ROMs run for seconds each, so they are tagged `slow` and skipped unless `SLOW=1`. Run them under YJIT, as
CI does: with it, the suite takes about 10 minutes, and without a JIT, over an hour.

```bash
SLOW=1 RUBYOPT=--yjit bundle exec rake
```

### The window's specs

The specs that open the window, read its picture back from the GPU or talk to D-Bus are tagged `frontend_library:`
and skipped, with a hint, unless the optional `frontends` group is installed (`bundle config set --local with
frontends`); the idle inhibition's also need `dbus-daemon`. CI runs them in a job of their own, which fails when any of
them is left pending. Without a display, run them as it does, under a virtual X server:

```bash
bundle exec rspec --tag frontend_library                           # with a display
xvfb-run --auto-servernum bundle exec rspec --tag frontend_library   # without one (the xvfb package)
```

### Benchmarks

Each task appends a dated table to [`docs/benchmarks.md`](docs/benchmarks.md):

```bash
bundle exec rake bench:cpu       # the CPU alone on nestest, under no JIT, YJIT and ZJIT
bundle exec rake bench:frames    # Super Mario Bros. 3 (roms/smb3.nes), under no JIT, YJIT and ZJIT
bundle exec rake bench:profile   # where the time goes, sampled with vernier under YJIT
bundle exec rake spinel:fetch    # downloads and builds Spinel into tmp/spinel (2 to 15 minutes)
bundle exec rake bench:spinel    # nestest and Super Mario Bros. 3 on CRuby and compiled by Spinel
```

### How it is built

- **Planned.** The work follows the plans in [`plans/`](plans/README.md), from an empty gem to Super Mario Bros. 3
  with sound, then the performance experiments. Each plan has its goal, decisions, tasks and acceptance criteria.
- **Test-first.** Every unit is specified before it is written, one example per cause. Hardware behaviour asserted
  in a spec is backed by the [NESdev Wiki](https://www.nesdev.org/wiki/Nesdev_Wiki), never by memory.
- **Readable.** No abbreviations beyond the hardware's own names, which are explained in the glossary. Bit operations
  are named, and the hot paths follow rules of their own.

## Documentation

| Document | What is in it |
|---|---|
| [`docs/architecture.md`](docs/architecture.md) | Components, buses, the clock model, hot paths, conventions, and the decisions log. |
| [`docs/benchmarks.md`](docs/benchmarks.md) | Every measurement, with the findings behind each optimisation. |
| [`docs/spinel.md`](docs/spinel.md) | The ahead-of-time compilation experiment with Spinel. |
| [`docs/backend-comparison.md`](docs/backend-comparison.md) | Why the window uses raylib rather than SDL3. |
| [`docs/test-roms.md`](docs/test-roms.md) | The test ROMs the suite runs, and how each reports. |
| [`docs/GLOSSARY.md`](docs/GLOSSARY.md) | Hardware acronyms and bit-operation names. |
| [`plans/`](plans/README.md) | The roadmap, plan by plan, and the backlog. |

## Legal

ruby-nes is not affiliated with, endorsed or sponsored by Nintendo. "Nintendo Entertainment System", "NES" and the
games mentioned here are trademarks of their owners. No ROM image is distributed with this project.

GPL-3.0-or-later. See [LICENSE](LICENSE).
