# 49 — The window's specs in CI

**Status:** done (2026-12-11)

**Depends on:** 41 (the window's specs as they stand; plans 43 and 44 add more, so earlier is better)

## Goal

Run in CI the examples tagged `frontend_library:` — the raylib window, its picture read back from the GPU, its input,
the command line's window, the windowed benchmark's command line and the idle inhibition over D-Bus — which CI skips
today because it never installs the optional `frontends` Gemfile group. A change that breaks the window then fails the
build instead of waiting for someone to open a window by hand.

## Context

- **Why they are skipped.** `spec/support/frontend_libraries.rb` skips a group whose file cannot be loaded: the
  `raylib-bindings` and `ruby-dbus` gems are in the optional `frontends` group (plans 17 and 42), never installed in
  CI. Locally, with the group installed, they run: 113 examples when the plan started (`raylib_spec` 64,
  `raylib_picture_spec` 15, `raylib_input_spec` 6, `command_line/raylib_window_spec` 2, `idle_inhibitors_spec` 5,
  `idle_inhibitors/screen_saver_spec` 19, `frontend_benchmark/command_line_spec` 2), in about 8 seconds. The other
  skips are by design: `local_rom:` (the user's own dumps, never in the repository) and `test_rom:` (fetched in CI, so
  they run there).
- **What else they need.** The 24 idle inhibition examples are also tagged `:session_bus` and skip without a
  `dbus-daemon` on the PATH (plan 42). The windowed benchmark's two examples are also tagged `test_rom:` (nestest), so
  the job fetches the test ROMs as the other jobs do.
- **What the window needs.** An X display (raylib's GLFW window; locally through XWayland), OpenGL 3.3 for the
  palette shader (plan 32: a GPU read-back spec checks what it draws), and an audio device it can do without: the
  window runs silent when none opens, and since plan 41 the specs that check the stream use a stand-in.
- **On a GitHub runner** there is no display and no GPU: a virtual X server (Xvfb, `xvfb-run`) and Mesa's software
  OpenGL (llvmpipe) are the usual answer. Whether raylib's GLFW opens a 3.3 context on them, and whether the read-back
  pixels come out exactly as on a GPU, is found with a probe in a CI run.
- **Cost.** The gem ships a prebuilt library per platform (`Gemfile.lock` already lists `x86_64-linux`), so installing
  the group adds no build step.
- **A silent skip.** rspec does not fail on pending examples: with the group, the daemon or the ROMs missing, the job
  would pass with everything skipped. The job checks the count itself (decision 5).

## Scope

In: a CI job that installs the `frontends` group and runs the `frontend_library:` examples under a virtual display,
failing when any of them is left pending; the packages it needs; the README (Installation, Development) and
`docs/architecture.md` (§ Frontends, decisions log) updated; the skip staying for machines without the group.

Out: running the windowed benchmark in CI (`bench:frontends`), gamepads, sound output, macOS or Windows runners.

## Decisions

1. **A job of its own**, `window`, running only `--tag frontend_library`: the main job's coverage and timing stay as
   they are, and a display problem fails one clearly named job.
2. **Coverage stays out of the badge**: the window job does not set `COVERAGE`; the badge measures the main job as
   today. Merging SimpleCov results is a follow-up if wanted.
3. **If the software renderer cannot run the shader** or its read-back differs from a GPU's, the read-back examples
   skip on a software renderer, by name and with the reason in the skip message; the rest run. The probe decides
   whether it is needed.
4. **`BUNDLE_WITH: frontends`** in the job's environment, so `ruby/setup-ruby`'s cache keys on it.
5. **No pending example passes unnoticed.** The job's rspec also writes its JSON report, and a step after it fails when
   any example is pending, or when none ran. Decision 3 was not needed, so the step allows no exception; adopting it
   later means adding the skipped examples' names to that step. It covers every cause of a skip at once (the gem,
   `dbus-daemon`, the ROMs) without changing the spec support. Discarded: an environment variable turning each skip
   into a failure, which would touch three supports.
6. **The probe runs on a throwaway branch**, `probe/window-specs-ci`, whose workflow also triggers on pushes to it;
   the deliberate breakages of the acceptance criteria run there too, and the branch is deleted afterwards. The work
   itself lands on `master` as usual.
7. **A raylib library that cannot be opened is a LoadError.** The probe found that raylib-bindings' `Raylib.load_lib`
   rescues the `LoadError` of a library that does not open (on the runner, `libOpenGL.so.0` was missing) and only
   warns, so `Frontends::Raylib.load_library` took it as attached and the first call failed later with a
   `NoMethodError`. `Frontends::RaylibLibrary.attach` now raises `RaylibLibrary::OpenError` (a `LoadError`) naming
   the library and what may be missing when the bindings define no function after loading it, as it already raised
   a `LoadError` for a missing file. `CommandLine::RaylibWindow` passes an `OpenError` on without the install hint,
   which would send the user to the wrong fix (the group is installed); the gem's warning names the missing library.
8. **The ALSA noise stays.** Every example that opens the audio prints ALSA's errors (the runner has no sound card);
   the window runs silent, as planned. A null ALSA device would hide them but make the audio open, which the specs do
   not exercise.

## Probe

On `ubuntu-latest` (December 2026): the image already has Xvfb, Mesa and `dbus-daemon`, but not `libOpenGL.so.0`
(package `libopengl0`), which the gem's `libraylib.x86_64.so` links against. With it, raylib's GLFW opens an X11
window on Xvfb with Mesa's llvmpipe (LLVM 21), OpenGL 4.5 compatibility profile, GLSL 4.50; no audio device opens. All
113 `frontend_library:` examples pass, the GPU read-back ones included, so decision 3 was not needed; they take about
9 seconds.

## What was done

- CI's `window` job (`.github/workflows/ci.yml`): the `frontends` group, the test ROMs and `libopengl0`, rspec on the
  `frontend_library:` examples under `xvfb-run` on Mesa's llvmpipe, a step failing on any pending example or none run,
  a 10-minute timeout. Probed on a throwaway branch, since deleted.
- `Frontends::RaylibLibrary.attach` and `RaylibLibrary::OpenError`: a raylib library that does not open is an error
  before any call, which `CommandLine::RaylibWindow` reports without the install hint; `FakeRaylibBindings` stands in
  for the gem in the specs.
- README (Installation: `libopengl0`; Development: the window's specs), `docs/architecture.md` (§ Frontends,
  decisions 149 and 150).

## Tasks

- [x] Probe: on the throwaway branch, `xvfb-run -a bundle exec rspec --tag frontend_library` with the group installed
      and the test ROMs fetched; record what opens, the GL version and renderer raylib reports, the packages missing
      (Xvfb, Mesa, `dbus-daemon`) and which examples pass.
- [x] The `window` job, as decisions 1, 2, 4 and 5 say, with the packages the probe needed.
- [x] The read-back examples on a software renderer, as decision 3 says, if the probe requires it: it did not.
- [x] `Frontends::RaylibLibrary.attach` and its `OpenError`, as decision 7 says, used by
      `Frontends::Raylib.load_library`, and `CommandLine::RaylibWindow` without the install hint for it; the specs'
      `FakeRaylibBindings` stands in for the gem.
- [x] README (Installation, Development), `docs/architecture.md` (§ Frontends, decisions log) and the comments that say
      CI never installs the group.

## Acceptance criteria

- [x] On a push, the window job runs the `frontend_library:` examples and leaves none pending, which the job's check
      enforces; the main job and the test ROM job unchanged (run 48818853552 on master: 115 examples, 0 failures,
      none pending).
- [x] Breaking `Frontends::Raylib` on purpose in a throwaway commit fails the window job (run 48784114606: 65
      failures).
- [x] Leaving the `frontends` group out in a throwaway commit fails the window job through its pending check (run
      48784140098: "113 of 113 window specs pending").
- [x] Locally, without the group, the examples still skip with the install hint (113 pending, each with it).
- [x] `bundle exec rake` green (3930 examples, no offenses).

## References

- `spec/support/frontend_libraries.rb`, `spec/support/private_session_bus.rb`, `Gemfile` (the `frontends` group),
  `.github/workflows/ci.yml`
- raylib (GLFW backend, OpenGL 3.3) — https://www.raylib.com/
- Xvfb — https://www.x.org/releases/current/doc/man/man1/Xvfb.1.xhtml
- Mesa llvmpipe — https://docs.mesa3d.org/drivers/llvmpipe.html
- RSpec's JSON formatter (`--format json --out`) — https://rspec.info/features/3-13/rspec-core/formatters/json-formatter/
- Plans 17 (the backend and its optional group), 32 (the picture on the GPU), 41 (the audio stream's stand-in),
  42 (the idle inhibition and its private session bus)
