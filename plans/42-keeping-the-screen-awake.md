# 42 — Keeping the screen awake

**Status:** todo

**Depends on:** 41

## Goal

The screen stays awake while a game is played, even from a gamepad alone, without a rule in the compositor's config:
ruby-nes asks the system itself, the way SDL games do, and lets go when the game is paused, a menu is open or the
window closes.

## Context

- **Today.** Most desktops count only the keyboard and the mouse as activity, and raylib reads the pad from
  `/dev/input`, so the session never sees it. The README asks Hyprland users for a window rule (`idle_inhibit =
  "focus"`), and the user reports the screensaver still starts with it: the rule may not match the window (raylib's X11
  window class, through XWayland) or may not reach hypridle. To be found with a probe before anything is built.
- **The ways to ask, per system** (each to be confirmed with a probe on the user's machine):
  - Linux, session bus: `org.freedesktop.ScreenSaver.Inhibit(application, reason)` returns a cookie,
    `UnInhibit(cookie)` lets go; the inhibition lasts while the caller's connection lives, so it must come from the
    emulator's process (a gem such as `ruby-dbus`), not a short-lived `dbus-send`. The desktop portal
    (`org.freedesktop.portal.Inhibit`) is the sandbox-friendly equivalent.
  - Linux, logind: `systemd-inhibit --what=idle` holding a child process for the duration; hypridle honours logind
    inhibitors unless configured not to.
  - macOS: `IOPMAssertionCreateWithName` (IOKit); Windows: `SetThreadExecutionState` (kernel32), both reachable
    through FFI, which the project already uses.
- **The README's screensaver section** describes the rule as a stopgap until this plan.

## Scope

In: a probe (why the current rule does not hold; which of the Linux ways hypridle and GNOME/KDE honour); a small unit
that inhibits and releases (`Frontends::IdleInhibitor` or similar), with one strategy per system; the window holding
it while a game runs unpaced and unpaused, releasing it in menus, in the ROM list, while paused and on close; a
config switch to turn it off; README rewritten.

Out: preventing suspend (only the screensaver and screen blanking), anything for the headless run.

## Open decisions

1. **The Linux mechanism.** (a) D-Bus `org.freedesktop.ScreenSaver` from the process (`ruby-dbus`, a new optional
   gem in the `frontends` group); (b) `systemd-inhibit` as a child process; (c) both, D-Bus first. Recommendation: (a)
   if the probe shows hypridle honours it, else (b); decide after the probe.
2. **When to inhibit.** (a) While a game runs and is not paused nor under a menu; (b) whenever the window is open.
   Recommendation: (a): a paused game left alone should let the screen sleep.
3. **macOS and Windows.** (a) Implemented now, untested by the user; (b) left as a documented gap. Recommendation: (b)
   unless a machine is at hand: a strategy nobody can run is a guess.
4. **Config.** `video: keep_awake: true` by default, or no switch. Recommendation: a switch, on by default.

## Tasks

- [ ] Probe: the window's class as Hyprland sees it (`hyprctl clients`), whether the README rule matches; whether
      hypridle honours a D-Bus ScreenSaver inhibit and a logind idle inhibit.
- [ ] The inhibitor unit with its strategies and a no-op one, TDD (the bus or the process stubbed at the boundary).
- [ ] The window holding and releasing it as decision 2 says, TDD.
- [ ] The config switch, TDD; README and `docs/architecture.md`.

## Acceptance criteria

- [ ] On the user's Omarchy, with no window rule, a game played from the pad alone for longer than the idle timeout
      keeps the screen on; paused, the screen sleeps on time.
- [ ] Closing the window, however it closes, releases the inhibition (the screen sleeps on time afterwards).
- [ ] With the switch off nothing is asked; `SLOW=1 RUBYOPT=--yjit bundle exec rake` green, branch coverage of each new
      unit, rubocop clean.

## References

- freedesktop Idle Inhibition Service (org.freedesktop.ScreenSaver) —
  https://specifications.freedesktop.org/idle-inhibit-spec/latest/
- XDG Desktop Portal, Inhibit — https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.Inhibit.html
- systemd-inhibit — https://www.freedesktop.org/software/systemd/man/latest/systemd-inhibit.html
- hypridle (its `ignore_dbus_inhibit` and `ignore_systemd_inhibit` options) — https://wiki.hypr.land/Hypr-Ecosystem/hypridle/
- README, The screensaver; plan 36 (the pad read from `/dev/input`)
