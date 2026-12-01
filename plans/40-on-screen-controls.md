# 40 — On-screen controls

**Status:** done (2026-12-01)

**Depends on:** 38 (the pause menu, its screens and the list's menu)

## Goal

Change the keyboard and gamepad controls inside the window, without editing YAML: pick an action, press the key or
button for it, done. Split off from plan 38 (its decision 1), which built the menus this screen is reached from.

## Context

- Controls live in `~/.config/ruby-nes/config.yml` (`keys:` since plan 18, `gamepad:` since plan 36), read once by
  `Frontends::KeyConfig`. Its rules (`KeyConfig::Section`): an action takes a list of inputs, `[]` leaves it without
  one, and an input the file gives to another action leaves its default action. `Frontends::KeyBindings` refuses an
  input bound to two actions, and already splits each section into controller buttons and hotkeys.
- Writing that file back from the program is new. Today it is only read, and people may have written comments in it.
  The default file may not exist at all.
- Plan 38 brings `Frontends::Screens` (the pixel font, `Canvas`, `Choices`, `ButtonPresses`, `Colours`, `Layout`,
  `Shade`), the pause menu (`CommandLine::Pause`) and the list's menu; this plan adds a CONTROLS entry to both. Plan 38
  also made Escape the `menu` hotkey and L + R on gamepad 0 the pad's fixed way into the menus (plan 38, decisions 2
  and 3).
- Plan 36 left hotkeys on the pad to plan 38, which passed them here (plan 38, decision 1): `gamepad:` binds
  controller buttons only, and `Frontends::Hotkeys` reads the keyboard only.
- The window builds its `Frontends::Players` and `Frontends::Hotkeys` from the config when it opens
  (`Frontends::Raylib#initialize`); new bindings need to reach them while it runs.
- `CommandLine::MenuLoop` closes a menu when the window asks for the menu (Escape, L + R). The controls screen needs a
  loop of its own: there Escape cancels a capture, or goes back to the menu the screen was opened from.
- The screen is 32 columns of 8 pixels: a key name such as `LEFT_CONTROL` (13) beside a gamepad name such as
  `RIGHT_FACE_RIGHT` does not fit, hence one page per device and short names for the pad's buttons.

## Scope

In:

1. A controls screen, reachable from the list's menu and from the pause menu (decision 8): every controller button
   and hotkey with its keys or gamepad buttons, one page per device (decision 7). Choose one, then press the new key or
   button (Escape, L + R or a timeout cancel). An input already bound elsewhere moves to the new action, as the config
   file's rule does, and the screen says so.
2. Leaving the screen writes the config file when something changed (decisions 1 and 6), and the running window uses
   each change at once.
3. Restoring the defaults, for one action or for all the actions of a page.
4. Hotkeys on the pad: `gamepad:` takes hotkeys too, fired as the button is let go (decisions 3 and 5), and the
   controls screen edits them.
5. README: the controls screen, the config file as written by the program, its backup, and hotkeys on the pad.

Out: video and audio settings on screen (scale, aspect, overscan, volume), which could be a later plan.

## Decisions

Settled with the user on 2026-12-01:

1. **Writing the config file:** the whole `keys:`/`gamepad:` sections, listing only the actions that differ from their
   defaults (`KeyConfig::Section`'s rule reads them back the same, since `KeyBindings` keeps every input on one
   action), with `gamepad_mappings:` and `roms_directory:` kept as read; atomically (`Saves::AtomicFile`), to the file
   `--config` names or the default one, its folder created when missing. Comments in the file are lost, which the
   README says. The written file starts with a fixed header comment; the current file is copied to `config.yml.bak`
   only when it does not start with that header, so the backup holds the last hand-written version.
   Why: a YAML round-trip keeping comments is not in the standard library; a second file overriding the first would
   leave two places to look.
2. **A new input replaces the action's inputs** of that page's device. Lists stay possible in the file and come back
   with the defaults. Why: console emulators do so, and one input per action is what the screen can show.
3. **Hotkeys on the pad:** `gamepad:` takes every hotkey, none bound by default; `Frontends::Hotkeys` reads gamepad 0
   too. Why: so L or R alone can save and load a state.
4. **Capturing an input:** keys through raylib's key queue (`GetKeyPressed`), drained every frame; gamepad 0's buttons
   as taps (decision 5). Escape (the `menu` action's keys), L + R, or about five seconds without an input cancel. To be
   confirmed by a probe in the window.
5. **Pad hotkeys and pad captures fire as the button is let go**, unless L and R were held together while it was held.
   One rule for every pad button. Why: with `save_state` on L, pressing L + R for the menu would save on L before R
   arrives; firing on release lets the combination win. The button that starts a capture is no tap: the taps start over
   when a capture begins.
6. **Saving on leaving the screen:** B or Escape go back to the menu it was opened from; if anything changed, the file
   is written once and the window says so; a write that fails is a message in the window and a warning on the error
   output. Each change reaches the running window at once. Why: no SAVE entry nor a discard to remember.
7. **Layout:** one page per device, `KEYBOARD` and `GAMEPAD` at the top (the current one in brackets), left and right
   switch pages. Each row is an action and its inputs on that page (names joined by `, `, cut to fit). A capture
   listens to the page's device only. Select on a row restores that action's defaults; a DEFAULTS entry restores the
   page's. The `menu` row is shown (ESCAPE, L+R) but grey and not editable: it is the way out that cannot be lost. Pad
   buttons are shown by their place on a SNES pad (A, B, X, Y, L, R, SELECT, START, the D-pad's directions, and L2,
   R2, L3, R3, GUIDE). The bottom row shows the hint, or the capture's prompt, or what the last change moved.
8. **A CONTROLS entry** in the pause menu (between RESET and BACK TO LIST) and in the list's menu (RESUME, CONTROLS,
   QUIT); leaving the screen returns to the menu it was opened from.

## Tasks

- [x] `KeyConfig`: `gamepad:` takes hotkeys (decision 3); `Section#changes` and `KeyConfig#text` (decision 1), TDD.
- [x] `CommandLine::ConfigFile.write`: the backup of a hand-written file, atomic (decision 1), TDD.
- [x] `Frontends::ButtonTaps` (decision 5) and `Frontends::Hotkeys` on the pad, rebound while running, TDD.
- [x] `Frontends::Base` and `Frontends::Raylib`: the inputs pressed in a frame, rebinding (`Players`, `Hotkeys`), TDD.
- [x] `Frontends::Settings`: the bindings being edited (choose, move, defaults), the capture, the inputs' names, the
      screen and its menu, TDD.
- [x] `CommandLine::Controls` (the screen's loop, rebinding, writing), and the CONTROLS entry in the pause menu and
      the list's menu, TDD.
- [x] README and `docs/architecture.md` (Frontends, decisions log).

Refined while building:

- **The screen split in six.** One menu that navigated, captured and edited would have made a tree of about twenty
  leaves with capturing and navigating multiplied; it became `Settings::Bindings` (the inputs being edited),
  `Settings::Menu` (moving about: focus, page, what is asked), `Settings::Editor` (doing it, the capture and the
  message, the rows), `Settings::Capture` (the first input, or nothing after 300 frames), `Settings::InputNames` (the
  names shown) and `Settings::Screen` (the picture).
- **The capture is told the page's inputs only.** Its device was an axis that only picked a list (keys pressed or
  buttons tapped), doubling its tree; the editor picks the list.
- **The window's contract grew** `keys_pressed`, `buttons_tapped` and `rebind(keys:, gamepad_buttons:)`
  (`Frontends::Base`, nothing by default); `RaylibInput.keys_pressed` drains raylib's key queue every frame.
- **The window's input starts over after a capture begins and after a change** (`Frontends::Base#resume`): otherwise
  the A that began a capture on the pad would be captured as it is let go, and a key just bound to A would be pressed
  again on the next frame, beginning another capture.
- **`controls:` is required** by `CommandLine::Game`, `CommandLine::Pause` and `CommandLine::Browser`: the window always
  has a controls screen. The pause menu runs again after it (`Pause#open` loops), the list's menu too.
- **From the independent review:**
  - the message of an input taken from another action could run past the 32 columns ("RIGHT CONTROL TAKEN FROM
    PREVIOUS SLOT"): messages are two rows, the input on the first;
  - a write that failed left the screen reopening from the file's controls while the window used the new ones: the
    screen reopens from the window's, and the write is tried again on the next leaving;
  - restoring an action's defaults could take the menu action's only input (a file's `menu: p`, then Select on PAUSE):
    the menu action keeps its inputs (`Settings::Bindings::FIXED`);
  - a config file that is a link (a dotfiles folder) is written through the link;
  - the header names the backup as "its name followed by .bak", right under `--config`;
  - the capture's hint names the menu action's inputs, not a fixed ESCAPE;
  - leaving CONTROLS reopens the menu with the focus on CONTROLS; the list's menu loops as the pause menu does;
  - known limit, documented: the hotkeys stay live on the screen, so capturing F also toggles the overlay.
- **A pre-existing order-dependent failure** of the window's spec was fixed: `SetGamepadMappings` was spied on before
  the library defined it when the file ran on its own (the same as plan 38's `#notify`).

## Acceptance criteria

- [x] A key and a gamepad button are rebound on screen, work at once, and are still bound after reopening the
      program. Specified (`Settings::Editor`, `CommandLine::Controls`, the window's `#rebind`,
      `KeyConfig#text`); the manual steps (How to test, which also confirm decision 4's probe) were run by the user, who
      approved the code on 2026-12-01.
- [x] An input taken from another action leaves that action, and the screen shows it (`Settings::Bindings`,
      `Settings::Editor`: "Z TAKEN FROM B").
- [x] The defaults come back for one action and for all the actions of a page (`Settings::Bindings`, `Settings::Menu`,
      `Settings::Editor`).
- [x] A hotkey on L (or R) alone fires as it is let go, and L + R opens the menu without firing it (`ButtonTaps`,
      `Hotkeys`, the window's `#rebind`).
- [x] The file written reads back as the same bindings; a hand-written file is kept as `config.yml.bak` (`KeyConfig#text`,
      `ConfigFile.write`, `Controls`).
- [x] `SLOW=1 RUBYOPT=--yjit bundle exec rake` green (3431 examples, 0 failures; 511 files, no offenses), branch
      coverage of each new unit, rubocop clean.

## What was done

- **Config file:** `gamepad:` binds hotkeys too; `KeyConfig::Section#changes` and `KeyConfig#text` write the file back
  (a header, only what differs from the defaults, the text sections as read); `CommandLine::ConfigFile.write` writes it
  atomically, through a link, keeping a hand-written file as `.bak`.
- **Input:** `Frontends::ButtonTaps` reads the first pad's buttons as taps, lost when L + R are held together;
  `Frontends::Hotkeys` takes them beside the keys and rebinds while running; the window says which keys were pressed and
  which buttons tapped (`keys_pressed`, `buttons_tapped`, raylib's key queue) and rebinds its players and hotkeys
  (`rebind`).
- **The screen:** `Frontends::Settings` — `Bindings` (assign, restore, the menu action kept), `Menu` (focus, pages,
  what is asked), `Capture` (the first input, five seconds), `InputNames` (SNES names for the pad), `Screen` and
  `Editor` (doing it, the messages, the cancel hint).
- **The loop:** `CommandLine::Controls` runs the screen in the window, resumes and rebinds it on each change, writes the
  file on leaving and retries after a failure; CONTROLS in the pause menu and in the list's menu, which reopen with the
  focus on it.
- **Review:** one round; fixed a message running past the screen, the screen out of step with the window after a
  failed write, the menu action losing its only input on a restore, links replaced by the write, the backup's name in
  the header, a fixed cancel hint, the focus after CONTROLS and the list's menu recursion. Milestone M10 reached.

## How to test

1. `bundle exec exe/ruby-nes`, Escape in the list, CONTROLS: the KEYBOARD page, MENU grey, DEFAULTS last.
2. A, Enter, then C: the prompt and "CANCEL: ESCAPE, L+R" with the seconds left; the A row shows C.
3. Escape: "Controls saved", the list's menu with the focus on CONTROLS; in Super Mario Bros. 3, C jumps.
4. From the pause menu, CONTROLS, B, then X: "X" / "TAKEN FROM A", A left without a key; a press clears it.
5. Select on A restores its defaults; DEFAULTS restores the page's.
6. Right to the GAMEPAD page: SNES names, MENU on L+R; SAVE STATE with the pad's A, let go, then tap L: L is shown.
7. In the game, L alone saves a state as it is let go; L + R opens the pause menu without saving.
8. A capture is cancelled by Escape, by L + R and after five seconds, changing nothing.
9. Reopen ruby-nes: the changes hold; `config.yml` starts with the header; a hand-written one is `config.yml.bak`.

## Glossary

- **Tap:** a pad button counted as it is let go, so L + R win over a hotkey on L.
- **Capture:** waiting for an action's new key or button.
- **Page:** the controls of one device, KEYBOARD or GAMEPAD.
- **Hotkey:** an emulator action (pause, save state), not an NES button.

## References

- Plan 18 (key config, decision 7), plans 36, 37 and 38
- Cycle reference chart (60.0988 frames per second, rounded to 60 for the capture's timeout) —
  https://www.nesdev.org/wiki/Cycle_reference_chart
- Overscan (the screen within lines 8-231) — https://www.nesdev.org/wiki/Overscan
- raylib cheatsheet (key and gamepad input: `GetKeyPressed`, `IsGamepadButtonDown`) —
  https://www.raylib.com/cheatsheet/cheatsheet.html
