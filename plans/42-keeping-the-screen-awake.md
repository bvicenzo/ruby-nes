# 42 — Keeping the screen awake

**Status:** done (2026-12-03)

**Depends on:** 41

## Goal

The screen stays awake while a game is played, even from a gamepad alone, without a rule in the compositor's config:
ruby-nes asks the system itself, the way SDL games do, and lets go when the game is paused, a menu is open or the
window closes.

## Context

- **Today.** Most desktops count only the keyboard and the mouse as activity, and raylib reads the pad from
  `/dev/input`, so the session never sees it. The README asks Hyprland users for a window rule (`idle_inhibit =
  "focus"`), and the user reports the screensaver still starts with it. Why is to be found with a probe before anything
  is built.
- **What the user's Omarchy listens to** (found while refining the plan, read-only):
  - There is no hypridle. Idle is the Omarchy shell's (`omarchy-shell`, Quickshell, its `omarchy.idle` service): an
    `IdleMonitor` with `respectInhibitors: true` on Hyprland's `ext-idle-notify` Wayland protocol (screensaver after
    150 s, lock after 300 s, `~/.config/omarchy/shell.json`). `omarchy-shell idle status` reports it as JSON (`idle`,
    `inIdleCycle`).
  - Nobody owns `org.freedesktop.ScreenSaver` on the session bus, and Hyprland 0.56.2 has no D-Bus ScreenSaver nor
    logind inhibit code: it knows the Wayland `zwp_idle_inhibit` protocol (a Wayland surface's), the window property
    `idle_inhibit` (a window rule, or set at run time) and the `force_idle` dispatcher. The desktop portal's Inhibit
    falls to the gtk backend, which has no GNOME session behind it here.
  - raylib-bindings' library is built with GLFW for X11 only, so the window runs through XWayland and the Wayland
    protocol is out of reach.
  - So on Hyprland the way to the idle monitor goes through the compositor: marking our window as inhibiting (what the
    rule tries) or resetting its idle timers. The probe below found that only the second holds when done at run time.
- **Other Linux desktops** answer `org.freedesktop.ScreenSaver.Inhibit(application, reason)` on the session bus, which
  returns a cookie for `UnInhibit(cookie)`; the inhibition lasts while the caller's connection lives, so it must come
  from the emulator's process. It is SDL's way (`SDL_dbus.c`, reason "Playing a game"); GNOME serves it through
  gnome-settings-daemon's screensaver proxy, which hands it to gnome-session (GNOME bug 721054, whose proxy does not
  answer when gnome-session's Inhibit fails); KDE implements it in its screensaver module (the spec's note on the
  name).
- **macOS:** `IOPMAssertionCreateWithName` (IOKit); **Windows:** `SetThreadExecutionState` (kernel32): a documented gap
  (decision 3).
- **The README's screensaver section** describes the rule as a stopgap until this plan.

## Probe findings

- **The window** (`hyprctl clients -j`): class and title `ruby-nes`, `xwayland: true`, its `pid` the emulator's.
- **Hyprland's command language** is the Lua config's: `hyprctl setprop` is an "unknown request" on 0.56.2; a
  dispatcher is sent as `dispatch <Lua expression>` to `$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock`,
  which answers `ok` (about 0.1 ms a round trip). `hl.dsp.window.set_prop({ prop = "idle_inhibit", value = 3, window =
  "pid:N" })` sets the property (`hyprctl getprop` reads 3, `inhibitingIdle` true); a mode's name is answered `ok` and
  ignored.
- **The property set at run time does not reach the idle monitor.** A game left alone with `idle_inhibit` at 3 and
  `inhibitingIdle` true had the Omarchy screensaver start at 150 s, as the user saw. Hyprland's source at the running
  commit (`efb50993`, v0.56.2) says why: `Actions::setProp` stores the property and redraws, while
  `CInputManager::recheckIdleInhibitorStatus`, which tells the idle-notify protocol whether anything inhibits, runs only
  when a window maps or unmaps, the focus moves to another window, fullscreen changes or a Wayland inhibitor comes or
  goes (`src/config/shared/actions/ConfigActions.cpp`, `src/desktop/state/FocusState.cpp`,
  `src/managers/input/IdleInhibitor.cpp`). `inhibitingIdle` is computed as `hyprctl` asks, so it showed true. The
  README's static rule holds only because the window maps with it; a property set and cleared at run time could also
  stay stale (cleared while paused, but still inhibiting until the next focus change).
- **`hl.dsp.force_idle(0)` resets the idle timers.** `Actions::forceIdle(seconds)` calls
  `CIdleNotifyProtocol::setTimers(seconds * 1000)`, and each idle notification restarts its full timeout when the
  elapsed time is below it (`src/protocols/IdleNotify.cpp`): with 0 it is the same as activity now. Sent every 30 s
  through the socket, with no input and no window, the Omarchy shell stayed out of its idle cycle for 5 minutes (it
  starts at 150 s without). SDL does the same on X11: `XResetScreenSaver` every 30 seconds while the screensaver is
  suspended (`src/video/x11/SDL_x11events.c`, SDL2).
- **Hyprland's answer** (`src/debug/HyprCtl.cpp`, v0.56.2): the socket takes one request, answers and closes the
  connection. Under a Lua config `dispatch <text>` is evaluated as `hl.dispatch(<text>)`; under a hyprlang config, and
  in every Hyprland older than the Lua config, `dispatch <name> <arguments>` looks the name up in a table and answers
  `Invalid dispatcher` to one it does not know, `forceidle <seconds>` calling the same `Actions::forceIdle`
  (`src/config/legacy/DispatcherTranslator.cpp`). So `dispatch hl.dsp.force_idle(0)` is tried first and `dispatch
  forceidle 0` after `Invalid dispatcher`, the one that worked kept (second review).
- **Focus**: raylib's `IsWindowFocused` follows the focus under XWayland (false while another window has it, true again
  when it comes back).
- **ruby-dbus 0.25.0** loads on Ruby 4.0.10; a method's answer is an Array (`[7]`); an Inhibit/UnInhibit round trip on
  a private bus takes 1-4 ms; a missing socket raises `Errno::ENOENT`, a bus gone `Errno::EPIPE`, a bus that drops the
  connection before the answer a `DBus::Error` named `org.freedesktop.DBus.Error.Failed` (`Connection#send_sync`
  turns the `EOFError` into it), and a name owned with no ScreenSaver interface at its path a `DBus::Error` too
  ("no such interface"). Addresses it cannot use fail in other ways: `disabled:`, `autolaunch:` or a path with no
  transport raise `NoMethodError`, and an unreachable `tcp:` address makes the gem call `exit` (first review). It waits
  for an answer with no time limit (`MessageQueue#pop`, an `IO.select` with no timeout), and some of its errors derive
  from `Exception` (`InvalidPacketException`, `TypeException`, …) (second review).
- **Not handled**: a ScreenSaver started on demand (D-Bus activation) is not owned until it runs, so `NameHasOwner`
  finds nobody; GNOME's and KDE's providers run with the session.

## Scope

In: a probe (why the current rule does not hold; Hyprland's command syntax; ruby-dbus under Ruby 4.0); a small unit
that tells the inhibitor as play starts, goes on and stops (`Frontends::ScreenAwake`), with one strategy per system
(Hyprland, D-Bus ScreenSaver, none) and a guard that keeps a failing one from stopping the game; the window holding it
while frames of the game run with the window in focus, releasing it while paused, in menus, in the ROM list, on the
controls and settings screens, out of focus and on close; a config switch to turn it off; README rewritten.

Out: preventing suspend (only the screensaver and screen blanking), anything for the headless run, the desktop portal
(only Flatpak or Snap need it), macOS and Windows.

## Decisions

1. **The Linux mechanism: Hyprland's idle timers, else D-Bus ScreenSaver, else nothing.** In that order:
   - **Hyprland** (`HYPRLAND_INSTANCE_SIGNATURE` in the environment and its IPC socket there): the idle timers reset
     with `force_idle(0)` (in the Lua config's syntax, or hyprlang's when Hyprland refuses it) as play starts and every
     30 s while it goes on, as SDL resets X11's screensaver (see
     Probe findings: the window's `idle_inhibit` set at run time never reaches the idle monitor). It reaches the
     Omarchy shell and hypridle alike, as both listen to Hyprland's idle-notify protocol, and leaves nothing behind:
     when play stops, the timers run on from the last reset. *Revised after the manual test; it was the window's
     `idle_inhibit` property.* A variable whose socket is gone (a shell kept from an earlier session) falls through to
     D-Bus.
   - **D-Bus `org.freedesktop.ScreenSaver`** when the session bus has a `unix:` address and the name has an owner on it
     (the gem cannot be trusted with other transports, see Probe findings): `Inhibit("ruby-nes",
     "Playing a game")`, its cookie kept for `UnInhibit`. GNOME, KDE, Xfce, Cinnamon, MATE. Through the `ruby-dbus` gem
     (pure Ruby, required as `dbus`) in the optional `frontends` Gemfile group, loaded only by the window.
   - **Nothing** otherwise, and nothing said: a desktop without the service is no error.
   - The user asked for the widely used desktops, GNOME first, though none is at hand: the D-Bus strategy is specified
     against a private bus (`dbus-daemon --session --print-address`, started by the spec) with a fake ScreenSaver served
     by ruby-dbus, a real boundary, skipped when there is no `dbus-daemon`; the manual test runs the same fake service on
     the session bus with `dbus-monitor`. The README says so unless a real GNOME or KDE is tried.
2. **When to inhibit: while frames of the game run.** The driver tells the frontend `frame_ran` after each frame it
   runs (a new item of the `Base` contract, nothing by default); the window passes it on to its `ScreenAwake`, which,
   at each `present`, inhibits as play starts, renews while it goes on and uninhibits as it stops. Paused, a menu, the ROM list, the controls and settings screens run no frame of the
   game, so they let go without being told. `queue_audio` is no such signal: the settings screen queues its tone through
   it. A game left unpaused (a title screen) keeps the screen awake, as SDL does.
3. **macOS and Windows: a documented gap.** A strategy nobody can run is a guess.
4. **Config: `video: keep_awake: true|false`, true by default, in the file only** (no row on the settings screen, no
   command line option). The first field of `video:` that is not the viewport's (plans 43 and 44 add `fullscreen` and
   `filter`); `Config#with` carries it, so the settings screen's rewrite keeps it.
5. **Only while the window has the focus**: a game running behind another window lets the screen sleep. *Revised*: the
   window property's `focus` mode gave it for free; with the timers' reset, play counts only when a frame of the game
   ran and raylib's `IsWindowFocused` is true, for both strategies.
6. **Hyprland's transport: its IPC socket** (`$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock`) through
   `UNIXSocket`, rather than spawning `hyprctl`: holding happens as the game resumes, where a process spawn could cost
   an audio hiccup. Confirmed by the probe: `dispatch hl.dsp.force_idle(0)`, answered `ok` in about 0.1 ms. The answer
   is waited for at most a second, so a wedged compositor cannot freeze the game.
7. **A failure** (no socket, a reply other than `ok`, none in time or a connection closed with none, a D-Bus error,
   the bus gone) is said once on the
   error output (`ruby-nes: cannot keep the screen awake: …`) and the inhibitor stops trying for the session
   (`IdleInhibitors::Guarded`); the game goes on. A session bus that cannot be used at all is no way, and nothing is
   said.
8. **D-Bus calls are synchronous**: they happen only on transitions and take milliseconds (1-4 ms measured by the
   probe). GNOME's proxy can leave a call unanswered when gnome-session fails (bug 721054), and ruby-dbus waits with no
   limit, so each call, the connection included, is given a second at most (`Timeout`): a bus that does not answer at
   connection is no way, a call that does not answer makes the way unavailable (decision 7). A thread for them would be
   a plan of its own. *Revised after the second review; it relied on a D-Bus timeout the gem does not have.*

## Tasks

- [x] Probe: the window as Hyprland sees it (`hyprctl clients -j`); the window's `idle_inhibit` set through the
      socket, and the screensaver starting all the same at 150 s, explained by Hyprland's source; `force_idle(0)` every
      30 s through the socket keeping `omarchy-shell idle status` out of its idle cycle past 150 s with no input;
      raylib's `IsWindowFocused` under XWayland; `require 'dbus'` (ruby-dbus) under Ruby 4.0 and an Inhibit/UnInhibit
      round trip on a private bus, timed (see Probe findings).
- [x] `Frontends::Driver` tells the frontend `frame_ran`; `Base#frame_ran`, TDD.
- [x] `Frontends::ScreenAwake` (play starting, going on and stopping; release), TDD.
- [x] `IdleInhibitors::Guarded` (a failure said once, then nothing asked), TDD.
- [x] `IdleInhibitors::Hyprland` (the timers' reset at most every 30 s, a `UNIXServer` in a temporary directory at the
      boundary), TDD.
- [x] `IdleInhibitors::ScreenSaver` (a private bus with a fake ScreenSaver at the boundary), TDD.
- [x] `Frontends::IdleInhibitors.for` (the precedence of decision 1), TDD.
- [x] `video: keep_awake:` read, refused when invalid, written back when not the default, kept by `Config#with`, TDD.
- [x] The window holding and releasing it (`Frontends::Raylib`, `CommandLine::Window`, `CommandLine::RaylibWindow`),
      TDD.
- [x] Gemfile (`ruby-dbus`), README, `docs/architecture.md`, the backlog in `plans/README.md`.

## Acceptance criteria

- [x] On the user's Omarchy, with no window rule, a game played from the pad alone for longer than the idle timeout
      keeps the screen on (`omarchy-shell idle status` not idle); paused, or with another window in focus, the screen
      sleeps on time.
- [x] Closing the window, however it closes, releases the inhibition (the screen sleeps on time afterwards).
- [x] Off Hyprland, with an `org.freedesktop.ScreenSaver` on the session bus, the window calls `Inhibit` as a game
      plays and `UnInhibit` as it pauses, opens a menu or closes (specs on a private bus; manual with `dbus-monitor`).
- [x] With the switch off nothing is asked; with neither Hyprland nor a ScreenSaver on the bus nothing is asked nor
      said; `SLOW=1 RUBYOPT=--yjit bundle exec rake` green, branch coverage of each new unit, rubocop clean.

## What was done

- **Signal:** the driver tells the frontend `frame_ran` after each frame of the game, between its audio and its
  present (`Base#frame_ran`, nothing by default); the window passes it to `Frontends::ScreenAwake` and tells it, at
  each present, whether it has the focus (`IsWindowFocused`). `ScreenAwake` asks its inhibitor to `inhibit` as play
  starts, `renew` while it goes on and `uninhibit` as it stops and as the window closes (in an `ensure`).
- **Hyprland:** `IdleInhibitors::Hyprland` resets the idle timers with `force_idle(0)` through the IPC socket as play
  starts and every 30 s, in the Lua syntax or hyprlang's after `Invalid dispatcher`, waiting a second at most;
  `Hyprland.connect` picks it only when the socket is there.
- **Other desktops:** `IdleInhibitors::ScreenSaver` calls `Inhibit`/`UnInhibit` on `org.freedesktop.ScreenSaver`
  through ruby-dbus (`frontends` group), over a `unix:` address only, each call given a second at most, the gem's
  failures caught at the boundary.
- **Choice and failure:** `IdleInhibitors.for` (switch off, Hyprland, ScreenSaver, `NoInhibitor`) wraps the way found
  in `IdleInhibitors::Guarded`, which says a failure once on the error output and stops asking.
- **Config:** `video: keep_awake:` (true by default, file only), kept by `Config#with`.
- **Probe:** the window's `idle_inhibit` set at run time never reaches Hyprland's idle monitor (the user's screensaver
  at 150 s; Hyprland's source), while `force_idle(0)` every 30 s held 5 minutes with no input. The README rule is no
  longer needed.
- **Review:** two rounds. The first brought ruby-dbus's failures on odd addresses, the socket check before choosing
  Hyprland, the null object's name and the release after teardown; the second brought the D-Bus time limit, the
  gem's `Exception` errors, the hyprlang syntax, the symmetric `connect` and the plan's text. The manual test found
  the window property did not hold, which turned the Hyprland strategy into the timers' reset.

## How to test

1. Remove (or comment out) any `idle_inhibit` rule for `ruby-nes` in `~/.config/hypr/hyprland.lua`.
2. `bundle exec exe/ruby-nes roms/smb3.nes` and play on the pad alone past the idle timeout (150 s on Omarchy): no
   screensaver; `omarchy-shell idle status` stays out of its idle cycle.
3. Pause (P, or L + R for the menu) and leave it: the screensaver starts within the timeout.
4. Play again, then close the window: the screensaver starts within the timeout.
5. Play, then click another window and leave it: the screensaver starts within the timeout.
6. `video:\n  keep_awake: false` in `~/.config/ruby-nes/config.yml`: playing on the pad alone lets the screen sleep.
7. Off Hyprland: serve a fake `org.freedesktop.ScreenSaver` on the session bus, run with `env -u
   HYPRLAND_INSTANCE_SIGNATURE` and watch `dbus-monitor "interface='org.freedesktop.ScreenSaver'"`: `Inhibit` as the
   game plays, `UnInhibit` as it pauses or closes.

## Glossary

- **Idle inhibition:** asking the system not to count the session as idle, so no screensaver or lock starts.
- **Idle timers:** the countdowns Hyprland keeps for each idle listener (the Omarchy shell, hypridle); input, or
  `force_idle(0)`, restarts them.
- **IPC socket:** the Unix socket `hyprctl` talks to Hyprland through; the window writes its requests there directly.
- **Lua and hyprlang configs:** Hyprland's two config languages; each takes a different dispatcher syntax.
- **D-Bus session bus:** the desktop's message bus; a service owns a name (`org.freedesktop.ScreenSaver`) and others
  call its methods.
- **Cookie:** the number `Inhibit` returns and `UnInhibit` takes back.
- **XWayland:** the X11 server inside a Wayland compositor that runs raylib's X11 window.

## References

- freedesktop Idle Inhibition Service (org.freedesktop.ScreenSaver) —
  https://specifications.freedesktop.org/idle-inhibit-spec/latest/
- XDG Desktop Portal, Inhibit — https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.Inhibit.html
- SDL's D-Bus screensaver inhibition — https://hg.libsdl.org/SDL/file/8e0e18edb270/src/core/linux/SDL_dbus.c
- GNOME's screensaver proxy and gnome-session's Inhibit — https://bugzilla.gnome.org/show_bug.cgi?id=721054
- ruby-dbus reference — https://sources.debian.org/src/ruby-dbus/0.25.0-1/doc/Reference.md
- Hyprland window rules (`idle_inhibit`) and the IPC socket — https://wiki.hypr.land/Configuring/
- Hyprland's source at v0.56.2 (`efb50993`): `src/config/shared/actions/ConfigActions.cpp` (`setProp`, `forceIdle`),
  `src/protocols/IdleNotify.cpp` (`setTimers`, `update`), `src/managers/input/IdleInhibitor.cpp`
  (`recheckIdleInhibitorStatus`), `src/desktop/state/FocusState.cpp` — https://github.com/hyprwm/Hyprland/tree/v0.56.2
- SDL2's X11 screensaver reset every 30 s —
  https://github.com/libsdl-org/SDL/blob/SDL2/src/video/x11/SDL_x11events.c
- hypridle (its `ignore_dbus_inhibit` and `ignore_systemd_inhibit` options) — https://wiki.hypr.land/Hypr-Ecosystem/hypridle/
- Omarchy shell idle service — `/usr/share/omarchy/shell/plugins/services/idle/Service.qml` (local)
- README, The screensaver; plan 36 (the pad read from `/dev/input`)
