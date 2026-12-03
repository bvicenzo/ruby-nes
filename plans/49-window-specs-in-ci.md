# 49 — The window's specs in CI

**Status:** todo

**Depends on:** 41 (the window's specs as they stand; plans 43 and 44 add more, so earlier is better)

## Goal

Run in CI the 58 examples tagged `frontend_library:` — the raylib window, its picture read back from the GPU, its input
and the command line's window — which CI skips today because it never installs the optional `frontends` Gemfile group.
A change that breaks the window then fails the build instead of waiting for someone to open a window by hand.

## Context

- **Why they are skipped.** `spec/support/frontend_libraries.rb` skips a group whose file cannot be loaded: the
  `raylib-bindings` gem is in the optional `frontends` group (plan 17), never installed in CI. Locally, with the group
  installed, they run. The other skips are by design: `local_rom:` (7 examples, the user's own dumps, never in the
  repository) and `test_rom:` (fetched in CI, so they run there).
- **What the window needs.** An X display (raylib's GLFW window; locally through XWayland), OpenGL 3.3 for the
  palette shader (plan 32: a GPU read-back spec checks what it draws), and an audio device it can do without: the
  window runs silent when none opens, and since plan 41 the specs that check the stream use a stand-in.
- **On a GitHub runner** there is no display and no GPU: a virtual X server (Xvfb, `xvfb-run`) and Mesa's software
  OpenGL (llvmpipe) are the usual answer. Whether raylib's GLFW opens a 3.3 context on them, and whether the read-back
  pixels come out exactly as on a GPU, is to be found with a probe in a CI run.
- **Cost.** The gem ships a prebuilt library per platform, so installing the group adds no build step; the window's
  specs take a few seconds locally.

## Scope

In: a CI job (or step) that installs the `frontends` group and runs the `frontend_library:` examples under a virtual
display; the packages it needs; the README's development section and `docs/architecture.md` (CI) updated; the skip
staying for machines without the group.

Out: running the windowed benchmark in CI (`bench:frontends`), gamepads, sound output, macOS or Windows runners.

## Open decisions

1. **Same job or a job of its own.** (a) The existing test job installs the group and runs everything under
   `xvfb-run`; (b) a separate job running only `--tag frontend_library`. Recommendation: (b): the main job's coverage
   and timing stay as they are, and a display problem fails one clearly named job.
2. **Coverage.** Whether the window job's coverage joins the badge. Recommendation: no, at first: the badge measures the
   main job as today; merging SimpleCov results is a follow-up if wanted.
3. **If the software renderer cannot run the shader.** (a) Mark the GPU read-back examples so they skip on a software
   renderer, running the rest; (b) give up the job. Recommendation: (a), with the reason in the skip message, the probe
   deciding.
4. **The bundler config in CI.** `BUNDLE_WITH: frontends` as the job's environment, so `ruby/setup-ruby`'s cache keys on
   it. Recommendation: as stated.

## Tasks

- [ ] Probe: a throwaway CI branch running `xvfb-run -a bundle exec rspec --tag frontend_library` with the group
      installed; record what opens, the GL version raylib reports and which examples pass.
- [ ] The job, as decisions 1 and 4 say, with the packages the probe needed (Xvfb, Mesa).
- [ ] The read-back examples on a software renderer, as decision 3 says, if the probe requires it.
- [ ] README (Development) and `docs/architecture.md` (CI).

## Acceptance criteria

- [ ] On a push, the window job runs the `frontend_library:` examples and reports none pending except those decision 3
      skips by name; the main job unchanged.
- [ ] Breaking `Frontends::Raylib` on purpose in a throwaway commit fails the window job.
- [ ] Locally, without the group, the examples still skip with the install hint.

## References

- `spec/support/frontend_libraries.rb`, `Gemfile` (the `frontends` group), `.github/workflows/ci.yml`
- raylib (GLFW backend, OpenGL 3.3) — https://www.raylib.com/
- Xvfb — https://www.x.org/releases/current/doc/man/man1/Xvfb.1.xhtml
- Mesa llvmpipe — https://docs.mesa3d.org/drivers/llvmpipe.html
- Plans 17 (the backend and its optional group), 32 (the picture on the GPU), 41 (the audio stream's stand-in)
