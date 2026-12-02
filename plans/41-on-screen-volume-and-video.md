# 41 — On-screen volume and video

**Status:** done (2026-12-01)

**Depends on:** 40 (the controls screen, the menus' CONTROLS entry, writing the config file back)

## Goal

Turn the sound down, or off, without leaving the game: a volume the player sets in the window, from a menu screen and
from hotkeys, heard at once and kept in the config file. On the same screen, the window's video options that today
only the command line sets: scale, pixel aspect and the overscan crop. Volume comes first: it is the part people miss
(the window plays at the mixer's full level, with no way to lower it but the system's mixer).

## Context

- **Audio today.** The console mixes the APU's channels (`Apu::Mixer`, the [APU Mixer](https://www.nesdev.org/wiki/APU_Mixer)
  page's tables) and `Audio::OutputStage` scales the filtered level to signed 16-bit samples (`FULL_SCALE = 32_767`),
  queued by `Frontends::AudioPacing` into a raylib audio stream (`Frontends::RaylibAudioStream`, plan 24). There is no
  volume anywhere: only `--no-audio`. raylib has `SetAudioStreamVolume(stream, float)` and `SetMasterVolume(float)`,
  applied by its own mixer, so a volume costs the emulator nothing per sample.
- **Silence under the menus.** In the pause menu, the list and the controls screen the window queues silence
  (`Frontends::Base#queue_silence`, plan 37, decision 7), so a volume changed in a menu cannot be heard over the game:
  the screen needs a sound of its own to judge it by. While paused (P) the window queues its own silence in `present`,
  so a sound queued by a screen over a paused game would play beside a chunk of silence each frame (decision 9).
- **Video today.** `--scale N`, `--aspect square|8:7` and `--crop-overscan` (plan 18, decision 4) build a
  `Frontends::Viewport` once; `Frontends::Raylib#initialize` opens the window at its size and places the picture
  (`place_picture`: source and destination rectangles for `RaylibPicture#draw`), and the message's row depends on the
  height. Nothing changes them while the window runs. raylib has `SetWindowSize`, `GetCurrentMonitor`,
  `GetMonitorWidth` and `GetMonitorHeight`. On a tiling compositor (the user's Hyprland) the compositor may own the
  window's size: to be checked with a probe. `Options::PIXEL_ASPECTS` and `Raylib::DEFAULT_VIEWPORT` hold what the
  config's `video:` needs too.
- **The config file.** `Frontends::KeyConfig` reads `keys:`, `gamepad:`, `gamepad_mappings:` and `roms_directory:`,
  refuses any other section, and since plan 40 writes itself back (`#text`: a header, only what differs from the
  defaults) through `CommandLine::ConfigFile.write` (atomic, through links, a hand-written file kept as `.bak`).
  `CommandLine::Controls` both runs the controls screen and holds the window's config, writing it as its screen is
  left: the settings screen and the window's closing need the second part on its own.
- **The menus.** `Frontends::Screens` (font, `Canvas`, `Choices`, `ButtonPresses`), the pause menu (`Pause::Menu`,
  `CommandLine::Pause`) and the list's menu (`CommandLine::Browser`) with a CONTROLS entry that opens a screen and
  reopens the menu on it (plan 40), each with a condition on `:controls` alone. `Frontends::Settings` holds the
  controls screen's units (`Menu`, `Screen`, `Editor`, generic names); the settings screen's units join it under names
  of their own.
- **The controls screen is full.** Its 17 actions and DEFAULTS fill rows 5-22, the messages 24-25 and the hints 26-27
  (plan 40, decision 7). New hotkeys (volume) need it to scroll: `Screens::Choices` builds its `Screens::Cursor` with as
  many rows as entries; the cursor already keeps a focus in sight over a window of rows, as the ROM list does.

## Scope

In:

1. **Volume.** A level the window applies to its audio stream, from silent to the full level of today, in 11 steps
   (decisions 1 and 2), shown as a notice when it changes ("Volume 70%", "Muted"). The WAV file of a headless run is
   not affected.
2. **Volume hotkeys.** `volume_down`, `volume_up` and `mute` (decision 3), keyboard and pad alike, in the controls
   screen like every hotkey, which then scrolls.
3. **A settings screen** (decision 4), SETTINGS beside CONTROLS in the pause menu and the list's menu: VOLUME, SCALE,
   ASPECT, OVERSCAN, each changed with left and right and applied at once; a short tone each time the volume changes,
   so it can be judged over the silence of the menus (decision 5).
4. **Video while running.** The window resizes and places the picture again when scale, aspect or crop change; the
   screen offers no scale larger than the monitor fits (decision 12).
5. **Kept in the config file**, written as the screen is left when something on it changed (decision 11), and for a
   volume changed by hotkey as the window closes (decision 6); a command line option given wins over the file for that
   run (decision 7).
6. README (the settings screen, the volume keys, the new sections) and `docs/architecture.md` (Frontends, decisions).

Out: fullscreen, a per-channel mix (the NES has none to offer the player), equalisation, the headless run's WAV level,
shaders or filters (CRT and the like), clamping a scale from the file or the command line that the monitor does not fit.

## Decisions

1. **Where the volume is applied: raylib's `SetAudioStreamVolume` on the window's stream.** No work in Ruby per sample,
   the samples and the WAV file untouched. The level lives in a small unit of its own (`Frontends::Volume`: the steps,
   up, down, mute and back) whose specs need no window. Scaling the samples in `AudioPacing` would be a second gain
   stage in the signal path; `SetMasterVolume` would also scale anything else the device plays.
2. **11 levels shown as 0-100%, the gain on a perceptual curve: gain = (level / 10)².** Linear steps crowd the audible
   change into the low end. The default is 100% (today's level), so nothing changes for whoever never touches it.
3. **Keys: `minus` and `equal` (where + is on most layouts) for down and up, `m` for mute; nothing on the pad by
   default.** Mute toggles back to the level it left; down or up while muted unmute. A hotkey's change is a notice
   ("Volume 40%", "Muted").
4. **One SETTINGS screen: VOLUME, SCALE, ASPECT, OVERSCAN** (and a later plan's options). If the window probe finds that
   the compositor refuses resizing, video moves to a later plan and the screen ships with VOLUME alone.
5. **A short tone at each change of VOLUME on the screen: a square wave of the APU's pulse kind, about 100 ms (6
   frames).** At 480 Hz a period is 100 samples at 48 kHz, so a frame's 800 samples are 8 whole periods: one chunk,
   computed once, queued in place of silence for 6 frames. Its amplitude is one pulse channel at volume 15 as the game
   would carry it: `pulse_table[15] = 95.52 / (8128 / 15 + 100)` (the APU Mixer page's lookup table, as
   `Apu::Mixer::PULSE_TABLE` holds it, rather than the linear approximation's 95.88), half of it either side of zero
   (the output's high-pass centres a square wave), × `FULL_SCALE`: ±2438. The level just set applies to it as to
   everything else.
6. **A volume set by hotkey is written as the window closes**, when it changed since the file was last written, through
   the same writer as the screen's (`CommandLine::ConfigFile.write`); a failure goes to the error output.
7. **Command line over file:** `--scale`, `--aspect`, `--crop-overscan` given on the command line win over the file for
   that run. `Options` keeps them nil until given. The crop's option becomes `--[no-]crop-overscan`, so a file that
   crops can be overridden for a run too (added while implementing).
8. **The config's shape and name:** `KeyConfig` is renamed `Frontends::Config` and `KeyConfig::Section`
   `Config::Bindings`, beside `Config::Audio` (`audio:` → `volume: 70`) and `Config::Video` (`video:` → `scale`,
   `aspect`, `crop_overscan`), both declared as a `Config::Fields` of `Config::Field`s (a default, what it takes, a
   predicate), so the two sections share their checks; `aspect` must be quoted, as YAML reads a bare 8:7 as a number,
   which the error says (decided while implementing). The file is the program's settings, not its keys. The rename is
   mechanical and is done first, on its own commit, with the specs green before anything new.
9. **Silence: the window queues a chunk of silence for every frame presented with no audio queued since the last one**,
   instead of "while paused". A paused game queues no audio, so it gets silence as today, and a screen's tone over a
   paused game plays alone instead of beside a chunk of silence a frame.
10. **Mute is the session's:** the file keeps the level only, so the program never reopens silent without saying why.
    The volume hotkeys work on every screen (the menus too); on the settings screen, VOLUME shows and turns from the
    level a hotkey set. With `--no-audio` the level still changes and is kept,
    with nothing heard.
11. **What the screen writes:** it shows the window as it is (a command line option included) and, as it is left,
    writes the four values it shows only when the player changed one of them on it; a `--scale 2` does not reach the
    file because the screen was opened.
12. **A scale the monitor does not fit** is not offered on the screen; one from the file or the command line opens as
    today, and turning SCALE either way brings it to the largest that fits. A change of aspect or overscan that no
    longer fits lowers the scale; a row turned at its end changes nothing. A window resized is centred again on its
    monitor (`SetWindowPosition`): raylib keeps its top left corner, so it grew off the screen (found in the manual
    test).
13. **Names:** SETTINGS (`:settings`) follows CONTROLS in both menus; the screen's units are `Settings::Dial` (one
    row's values) and `Settings::Panel` (the screen's state), its picture `Settings::Screen`'s, the controls screen's,
    which now takes a title and optional tabs (no `PanelScreen`: the two screens draw alike); the window's config and
    its file are `CommandLine::SettingsFile`, out of `CommandLine::Controls`, and the screen's loop is
    `CommandLine::Panel`. `Frontends::Viewport` becomes a `Data` (scale, pixel aspect, crop) and holds `DEFAULT` and the
    pixel aspects' names.

## Tasks

- [x] Probe: `SetWindowSize` on the user's compositor, `GetMonitorWidth`/`GetMonitorHeight` under XWayland;
      `SetAudioStreamVolume` heard at once (decision 4). On Hyprland the window took each size asked (256 × 240 to
      1024 × 960), its picture drawn edge to edge, `GetScreenWidth`/`GetScreenHeight` following; the monitor was
      1920 × 1080 under XWayland at a compositor scale of 1 and of 1.25 alike (the physical pixels, not the scaled
      area). A stream volume of 0, and a master volume of 0, silenced a tone at once, 1 brought it back. Video stays.
- [x] Rename `KeyConfig` to `Config` and `KeyConfig::Section` to `Config::Bindings`, specs and docs along (decision 8).
- [x] `Frontends::Volume` (levels, curve, up, down, mute, the notice), TDD.
- [x] `Frontends::Viewport` as a `Data`, `DEFAULT`, the pixel aspects' names, the largest scale that fits, TDD.
- [x] `audio:` and `video:` in the config file (`Config::Audio`, `Config::Video`): read, refused when invalid, written
      back when they differ from the defaults, TDD.
- [x] Command line options over the file (decision 7), the window opened at the config's volume and viewport, TDD.
- [x] Volume hotkeys (`Frontends::Hotkeys`, `Config::DEFAULTS`, the controls screen's labels), TDD.
- [x] The controls screen scrolling over its longer list (`Screens::Choices` rows, `Settings::Screen`), TDD.
- [x] `Frontends::Tone` (decision 5), TDD.
- [x] The window: `volume`, `viewport` and the monitor's size in the frontend contract; the stream's volume
      (`Frontends::RaylibAudioStream#volume=`), a volume hotkey applied with its notice, the viewport changed while
      running (`SetWindowSize`, the picture and the notice placed again), the silence of decision 9, TDD with raylib
      stubbed where it decides nothing.
- [x] The settings screen (`Settings::Dial`, `Settings::Panel`, its picture through `Settings::Screen`), TDD.
- [x] `CommandLine::SettingsFile` out of `CommandLine::Controls`; the screen's loop (`CommandLine::Panel`); SETTINGS in
      the pause menu and the list's menu; a hotkey's volume written as the window closes, TDD.
- [x] README and `docs/architecture.md`.

## Acceptance criteria

- [x] In a game, the volume keys lower, raise and mute the sound at once, with a notice; the level survives reopening
      the program (mute does not).
- [x] On the settings screen, each step of VOLUME is heard as a tone at the new level, over a game paused with P too;
      leaving writes it to the file.
- [x] Scale, aspect and overscan change the window at once and are kept; a command line option overrides the file for
      its run and does not reach the file when the screen is not changed; a scale that would not fit the monitor is
      not offered.
- [x] The controls screen scrolls down to VOLUME DOWN, VOLUME UP and MUTE.
- [x] A headless run's WAV file is the same before and after (`--wav`, same digest).
- [x] `rake bench:frames` keeps its digests; `SLOW=1 RUBYOPT=--yjit bundle exec rake` green, branch coverage of each
      new unit, rubocop clean.

## What was done

- **Config file:** `KeyConfig` became `Frontends::Config` (its sections `Config::Bindings`), with `audio:` and `video:`
  read and written back through `Config::Fields` of `Config::Field`s (`Config::Audio`, `Config::Video`); a bare `8:7`
  is refused with a hint to quote it, `audio: false` is refused. `--scale`, `--aspect` and `--[no-]crop-overscan` are
  nil until given and win over the file for the run (`Options#viewport_over`).
- **Volume:** `Frontends::Volume` (11 levels, gain the level's fraction squared, mute for the session), applied with
  `SetAudioStreamVolume`; minus, equal and M step and mute it on every screen with a notice
  (`Hotkeys#volume_action`); the level is written as the window closes (`CommandLine::SettingsFile#close`).
- **Picture:** `Frontends::Viewport` is a `Data` (`DEFAULT`, `PIXEL_ASPECTS`, `largest_scale`, `fitted`); the window
  resizes (`viewport=`), centres itself on its monitor, places the picture and the notice again, and says the largest
  scale its monitor fits (`UNKNOWN_MONITOR_SCALE` when raylib does not know the size).
- **Silence:** `AudioPacing#close_frame` gives a frame with no audio of its own a chunk of silence, so the menus no
  longer ask for it (`Base#queue_silence` is gone) and the settings screen's `Frontends::Tone` plays alone.
- **The screen:** `Settings::Panel` (VOLUME, SCALE, ASPECT, OVERSCAN, turned with left and right through
  `Settings::Dial`, in step with the volume hotkeys) drawn by `Settings::Screen`, which now takes a title and optional
  tabs; the controls screen's list scrolls (`Screens::Choices#visible`). `CommandLine::Panel` runs it and
  `CommandLine::SettingsFile` (out of `Controls`) writes the file only when something changed; SETTINGS follows
  CONTROLS in the pause menu and the list's menu, opened from a `screens:` table.
- **Probe:** `SetWindowSize` and `SetAudioStreamVolume` work at once on Hyprland under XWayland.
- **Review:** two rounds; fixed a hotkey volume lost on the settings screen, scale and end-of-row turns that marked a
  change or shrank an oversized window, `audio: false`, a notice a frame short, an unknown monitor size, the
  redundant silence calls, specs that needed an audio device, and docs; the manual test found the resized window
  growing off the screen, now centred.

## How to test

1. `bundle exec exe/ruby-nes roms/smb3.nes`: in the game, `-` and `=` lower and raise the sound at once ("Volume 90%"),
   `m` mutes it ("Muted") and back.
2. Close and reopen: the level holds, unmuted; `config.yml` has `audio: volume:`.
3. Escape, SETTINGS: left and right on VOLUME beep at the new level, also over a game paused with P first; `-` on the
   screen moves the VOLUME row too.
4. SCALE, ASPECT and OVERSCAN change the window at once, centred on the monitor; the scale stops at the largest that
   fits.
5. B: "Settings saved", and `config.yml` has the `video:` section.
6. `bundle exec exe/ruby-nes roms/smb3.nes --scale 2`: the window opens at 2×; SETTINGS left without a change writes
   nothing.
7. CONTROLS: the list scrolls down to VOLUME DOWN, VOLUME UP, MUTE and DEFAULTS.

## Glossary

- **Gain:** the factor the audio stream scales the samples by, 0.0 to 1.0; here the volume's level fraction squared,
  so each step sounds like the same change.
- **Viewport:** the window's scale, pixel aspect and overscan crop, and the size they give it.
- **Overscan:** the top and bottom 8 lines a TV hid; cropping it shows lines 8 to 231.
- **Pixel aspect:** a pixel's width over its height: square, or 8:7 as a TV drew the NES's.
- **Tone:** the settings screen's beep, a 480 Hz square wave at one pulse channel's full level.
- **Probe:** a throwaway script run to see how the library and the desktop behave before code relies on it.

## References

- APU Mixer (the output level the volume scales; the tone's level, `pulse_out` for one pulse at volume 15) —
  https://www.nesdev.org/wiki/APU_Mixer
- APU Pulse (the tone's wave, a square of the pulse channel's kind) — https://www.nesdev.org/wiki/APU_Pulse
- Overscan (lines 8-231, the 8:7 pixel) — https://www.nesdev.org/wiki/Overscan
- raylib cheatsheet (`SetAudioStreamVolume`, `SetMasterVolume`, `SetWindowSize`, `GetMonitorWidth`) —
  https://www.raylib.com/cheatsheet/cheatsheet.html
- Plans 18 (window options, decision 4), 24 (audio output), 32 (window presentation), 37 (silence under the menus), 40
  (the controls screen, writing the config file)
