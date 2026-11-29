# ADR 0006 — Browser build for testing

**Status:** accepted · 2026
**Stage:** 3 (test infrastructure, not gameplay)

## Context

The character and the ball can only be judged by playing, and the person making
this project works from an iPhone. A Godot desktop build is out of reach there,
and so is running the editor.

The app the project lives in can show a repository as a game preview: it serves
the repository's files as they are, with no build step and no server, and
`index.html` at the top level is the entry.

## Decision

The browser export is built in CI and committed back to the repository.

* `export_presets.cfg` holds one Web preset, exporting to `index.html` at the
  root.
* `.github/workflows/web-build.yml` installs the pinned engine and its export
  templates, exports, checks the three output files are non-empty, and commits
  them with `[skip ci]` so the build does not start itself again.
* **Thread support is off.** Threaded WebAssembly needs `Cross-Origin-Opener-Policy`
  and `Cross-Origin-Embedder-Policy` headers, which static hosting cannot send.
  A single-threaded build is slower and runs anywhere.
* **`renderer/rendering_method.web` is `gl_compatibility`** (WebGL2). It is the
  path iOS Safari handles best, and gameplay never depended on the renderer in
  the first place — that was ADR 0002's whole point.
* **Touch controls** (`TouchControls`) write into the actions keyboard and
  gamepad already use, so no gameplay system knows the difference. Their sizes
  are a fraction of the canvas, not of the window: on a phone the canvas is a
  device-pixel surface about three times the size in points, so sizing from the
  window in pixels made every control *smaller* than the one before it.

## Why the build lives in the repository

Committing build output is normally wrong, and this is the exception that the
platform forces: the preview serves files as they are. The alternative — a
hosting service with a build step — would put the build somewhere nobody can
inspect and tie the project to a vendor for the sake of stage 3.

The artifacts are kept small by excluding `tests/`, `tools/` and `docs/` from
the package, and they are only committed when they change.

## Consequences

* **~35 MB of WebAssembly in git.** Every meaningful export commits a new
  binary. Acceptable in a private repository; it would have to move to releases
  before the project went public.
* **First load on a phone is slow**, and the page must stay open. This build is
  for looking at the game, not for judging performance — the mobile performance
  targets in the master plan are about the native build.
* **Not the shipping target.** It is a window into the game for the person
  making it. Mobile and desktop native builds stay the delivery targets.
