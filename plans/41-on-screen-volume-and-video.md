# 41 — On-screen volume and video

**Status:** todo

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
  the screen needs a sound of its own to judge it by.
- **Video today.** `--scale N`, `--aspect square|8:7` and `--crop-overscan` (plan 18, decision 4) build a
  `Frontends::Viewport` once; `Frontends::Raylib#initialize` opens the window at its size and places the picture
  (`place_picture`: source and destination rectangles for `RaylibPicture#draw`), and the message's row depends on the
  height. Nothing changes them while the window runs. raylib has `SetWindowSize`, `GetCurrentMonitor`,
  `GetMonitorWidth` and `GetMonitorHeight`. On a tiling compositor (the user's Hyprland) the compositor may own the
  window's size: to be checked with a probe.
- **The config file.** `Frontends::KeyConfig` reads `keys:`, `gamepad:`, `gamepad_mappings:` and `roms_directory:`,
  refuses any other section, and since plan 40 writes itself back (`#text`: a header, only what differs from the
  defaults) through `CommandLine::ConfigFile.write` (atomic, through links, a hand-written file kept as `.bak`).
  `CommandLine::Controls` holds the window's config and writes it as its screen is left. Its name now undersells it.
- **The menus.** `Frontends::Screens` (font, `Canvas`, `Choices`, `ButtonPresses`), the pause menu (`Pause::Menu`,
  `CommandLine::Pause`) and the list's menu (`CommandLine::Browser`) with a CONTROLS entry that opens a screen and
  reopens the menu on it (plan 40). `Frontends::Settings` holds the controls screen's units; its name was chosen with
  this plan in mind.
- **The controls screen is full.** Its 17 actions and DEFAULTS fill rows 5-22, the messages 24-25 and the hints 26-27
  (plan 40, decision 7). New hotkeys (volume) need it to scroll (`Screens::Cursor` already keeps a focus in sight over
  a window of rows, as the ROM list does).

## Scope

In:

1. **Volume.** A level the window applies to its audio stream, from silent to the full level of today, in steps
   (open decisions 1 and 2), shown as a notice when it changes ("Volume 70%"). The WAV file of a headless run is not
   affected.
2. **Volume hotkeys.** `volume_down`, `volume_up` and `mute` (open decision 3), keyboard and pad alike, in the
   controls screen like every hotkey, which then scrolls.
3. **A settings screen** (open decision 4), reachable from the pause menu and the list's menu as CONTROLS is: VOLUME,
   SCALE, ASPECT, OVERSCAN, each changed with left and right and applied at once; a short tone each time the volume
   changes, so it can be judged over the silence of the menus (open decision 5).
4. **Video while running.** The window resizes and places the picture again when scale, aspect or crop change; the
   scale stops at the largest that fits the monitor.
5. **Kept in the config file**, written as the screen is left, and for a volume changed by hotkey as the window closes
   (open decision 6); a command line option given wins over the file for that run (open decision 7).
6. README (the settings screen, the volume keys, the new sections) and `docs/architecture.md` (Frontends, decisions).

Out: fullscreen, a per-channel mix (the NES has none to offer the player), equalisation, the headless run's WAV level,
shaders or filters (CRT and the like).

## Open decisions

1. **Where the volume is applied.** (a) raylib's `SetAudioStreamVolume` on the window's stream: no work in Ruby, the
   samples and the WAV file untouched. (b) Scaling the samples in `Frontends::AudioPacing` before they are submitted:
   800 multiplications per frame, testable without raylib, but a second gain stage in the signal path. (c)
   `SetMasterVolume`: the whole device, tones included. Recommendation: (a), with the level kept in a small unit of
   its own (`Frontends::Volume`: the steps, up, down, mute and back) whose specs need no window.
2. **Steps and curve.** (a) 11 levels, 0% to 100% in steps of 10, the gain proportional to the level. (b) The same 11
   levels shown, the gain on a perceptual curve (the level squared, or a fixed number of decibels per step), so each
   step sounds like the same change; linear steps crowd the audible change into the low end. Recommendation: (b),
   gain = (level / 10)², levels shown as 0-100%; default 100% (today's level), so nothing changes for whoever never
   touches it.
3. **Volume keys.** (a) `-` and `=` (raylib's `minus` and `equal`, where + is on most layouts) for down and up, `m` for
   mute, nothing on the pad by default. (b) Page Down / Page Up. (c) No hotkeys, the screen only. Recommendation: (a);
   mute toggles back to the level it left; a hotkey's change is a notice ("Volume 40%", "Muted").
4. **One screen or two.** (a) One SETTINGS screen with VOLUME and the video options (and a later plan's). (b) An AUDIO
   and a VIDEO screen. (c) Volume only now, video in a plan of its own. Recommendation: (a), labelled `SETTINGS` in the
   menus beside CONTROLS; it is four rows. If the window probe (scope 4) finds that the compositor refuses resizing,
   video moves to a later plan and the screen ships with VOLUME alone.
5. **What the volume sounds like on the screen.** (a) A short beep, a pulse wave of the APU's own kind (generated in
   Ruby, a few frames of samples queued in place of silence) at each change. (b) The game's last second of audio
   replayed. (c) Nothing: the hotkeys in game are the way to judge it. Recommendation: (a), about 100 ms at a mid
   pitch, the level just set applied to it as to everything else.
6. **When a volume set by hotkey is kept.** (a) Written as the window closes when it changed since the file was
   written. (b) Written at each press (debounced). (c) Never: hotkeys are for the session, the screen for keeps.
   Recommendation: (a), through the same writer as the screen's (`CommandLine::ConfigFile.write`).
7. **Command line against file.** `--scale`, `--aspect`, `--crop-overscan` (and `--no-audio`) given on the command line
   win over the file for that run; the screen still shows and writes what the player sets. Recommendation: as stated;
   `Options` needs to tell "given" from "default" (nil until given).
8. **The config's shape and name.** (a) `KeyConfig` gains `audio:` (`volume: 70`) and `video:` (`scale`, `aspect`,
   `crop_overscan`) and is renamed `Frontends::Config`, its sections read by small units of their own (`KeyConfig::Section`
   becomes `Config::Bindings`, beside `Config::Audio` and `Config::Video`). (b) Keep `KeyConfig` and add the sections
   to it. Recommendation: (a): the file is the program's settings, not its keys; the rename is mechanical and is done
   first, on its own commit, with the specs green before anything new.

## Tasks

- [ ] (If decision 8 (a)) Rename `KeyConfig` to `Config`; its sections in units of their own, TDD on the new ones.
- [ ] `audio:` and `video:` in the config file: read, refused when invalid, written back when they differ from the
      defaults, TDD.
- [ ] `Frontends::Volume` (levels, curve, up, down, mute), TDD.
- [ ] The window: the stream's volume (`Frontends::RaylibAudioStream#volume=`), the tone, the viewport changed while
      running (`SetWindowSize`, the picture placed again, the largest scale that fits), TDD with raylib stubbed where
      it decides nothing.
- [ ] Volume hotkeys (`Frontends::Hotkeys`, `KeyConfig::DEFAULTS`), the notices, and the controls screen scrolling over
      its longer list, TDD.
- [ ] The settings screen (`Frontends::Settings`: its menu, its picture), its loop (`CommandLine`), the SETTINGS entry
      in the pause menu and the list's menu, TDD.
- [ ] Writing what changed: as the settings screen is left, and a hotkey's volume as the window closes, TDD.
- [ ] Command line options over the file (decision 7), TDD.
- [ ] Probe: `SetWindowSize` on the user's compositor; `SetAudioStreamVolume` heard at once.
- [ ] README and `docs/architecture.md`.

## Acceptance criteria

- [ ] In a game, the volume keys lower, raise and mute the sound at once, with a notice; the level survives reopening
      the program.
- [ ] On the settings screen, each step of VOLUME is heard as a tone at the new level; leaving writes it to the file.
- [ ] Scale, aspect and overscan change the window at once and are kept; a command line option overrides the file for
      its run; a scale that would not fit the monitor is not offered.
- [ ] A headless run's WAV file is the same before and after (`--wav`, same digest).
- [ ] `rake bench:frames` keeps its digests; `SLOW=1 RUBYOPT=--yjit bundle exec rake` green, branch coverage of each
      new unit, rubocop clean.

## References

- APU Mixer (the output level the volume scales) — https://www.nesdev.org/wiki/APU_Mixer
- APU Pulse (the tone's wave, if decision 5 (a)) — https://www.nesdev.org/wiki/APU_Pulse
- Overscan (lines 8-231, the 8:7 pixel) — https://www.nesdev.org/wiki/Overscan
- raylib cheatsheet (`SetAudioStreamVolume`, `SetMasterVolume`, `SetWindowSize`, `GetMonitorWidth`) —
  https://www.raylib.com/cheatsheet/cheatsheet.html
- Plans 18 (window options, decision 4), 24 (audio output), 32 (window presentation), 37 (silence under the menus), 40
  (the controls screen, writing the config file)
