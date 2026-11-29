# FIFA 27

Football simulation project — private work in progress.

Godot 4.4 · GDScript (typed) · desktop and mobile from a single gameplay base.

> **Name:** "FIFA" is a registered trademark of FIFA. Club crests, kits,
> competition marks and player likenesses may require licensing before any
> distribution. *FIFA 27* is a working title. See
> [docs/decisions/0004-naming-and-licensing.md](docs/decisions/0004-naming-and-licensing.md).

---

## Status: stage 3 — player foundation

**103 headless tests passing on Godot 4.4.1** in CI (GitHub Actions). The
visual criteria — how the character looks on screen — have not been verified
yet, because nothing here renders; see
[stage 3](docs/roadmap/stage-3.md).

| Built | |
|---|---|
| Godot project, folder structure, pinned engine version | ✅ |
| 3D pitch, markings, goals, boundary | ✅ |
| Ball with gravity, drag, bounce, roll and curve | ✅ |
| Controllable player with acceleration, braking and turning | ✅ |
| Shot charging, passing, close control (dribbling) | ✅ |
| Match state machine, clock, score, goal detection | ✅ |
| In-game debug overlay (F3) | ✅ |
| 22-bone humanoid rig with separate body, kit, head and hair | ✅ |
| Idle / walk / run / sprint clips blended by real speed | ✅ |
| Head and hair swappable without touching the body | ✅ |
| Headless test suite + GitHub Actions CI | ✅ |

Not yet in the build: opponents, goalkeeper, referee, AI, stadium, menus,
career. Those are stages 5–12 in the
[master plan](docs/roadmap/master-plan.md).

The project is deliberately built so none of it has to be thrown away when
22 players arrive: the pitch is defined by data (`PitchSpec`), the ball's
physics lives in a pure module (`BallPhysics`), player movement is a pure model
(`MotionModel`), and every player's *decisions* are a separate node from the
player's *movement* — so an AI controller can be dropped in where the human one
sits today.

---

## Play in the browser

**Tap Run** in this project to open the preview, signed in:
[`fifa-27--preview.freemilk.app`](https://fifa-27--preview.freemilk.app) — the
preview is private, so the link only opens from inside the app.

CI builds the Web export and commits it to this repository, so the game runs with
nothing installed — including on a phone:

- **Move:** left thumb anywhere on the left half of the screen
- **Shoot (hold to charge), Pass, Sprint:** the three buttons on the right

On a computer, the keyboard and gamepad controls below work too.

The first load pulls 42 MB of WebAssembly and is slow over mobile data; after
that the browser caches it. This build is for seeing and feeling the game:
performance is judged on the native build. Why it lives in the repository, and
what it costs, is in [ADR 0006](docs/decisions/0006-browser-build.md).

---

## Running it natively

Requires **Godot 4.4.x** (standard build, not .NET).

```bash
# Editor
godot --path .

# Direct to a match, skipping the editor
godot --path . --scene res://scenes/match/match.tscn
```

Press **Play** in the editor. The boot scene loads the match immediately.

### Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Move | `W A S D` / arrows | left stick |
| Sprint | `Shift` | RB |
| Shoot (hold to charge) | `Space` | A |
| Pass | `E` | B |
| Switch player (reserved) | `Q` | X |
| Pause / resume | `Esc` | Start |
| Debug overlay | `F3` | Back |

Shots: hold `Space` to build power, release to strike. Running across the ball
at the moment of contact adds sidespin, so the shot curves.

---

## Tests

Headless, no editor, no addons:

```bash
godot --headless --path . --script res://tools/run_tests.gd
```

Exits non-zero on failure. CI runs exactly this on every push and pull request
(`.github/workflows/tests.yml`).

---

## Layout

```
assets/         3D models, textures, audio, animation (empty until stage 3)
data/           content as JSON: clubs, players, soon formations and tactics
docs/           architecture, decisions (ADRs), roadmap
resources/      shared .tres resources
scenes/         Godot scenes, grouped by system
scripts/
  core/         config, events, input, clock, pitch spec
  gameplay/     match, player, ball, interaction
  football_ai/  (stage 6)
  physics/      pure force and motion models
  animation/    rig, gait data, generated clips, animation controller
  camera/       broadcast camera
  match_rules/  goal line, soon offside/fouls/restarts
  data/         resource classes and the JSON loader
  presentation/ pitch builder, debug overlay
  ui/           debug overlay, touch controls
shaders/        grass
tests/          unit + integration, run headless
tools/          developer scripts (test runner)
```

**Rules of the house**

- One system per file. No "manager that does everything".
- Gameplay never depends on rendering, and neither depends on scene order.
- Anything measurable (forces, motion, clock, goal detection) is a pure module
  with unit tests, not a side effect of a node.
- Nothing counts as done until it runs in Godot and passes the tests.

---

## Documentation

- [Master plan](docs/roadmap/master-plan.md) — the 12 stages and their acceptance criteria
- [Stage 3 — player foundation](docs/roadmap/stage-3.md)
- [V0.1 acceptance](docs/roadmap/v0.1.md)
- [Architecture overview](docs/architecture/overview.md)
- [System contracts](docs/architecture/systems.md)
- [Decisions](docs/decisions/) — engine, simulation model, input, naming, character rig, browser build
- [Testing](docs/systems/testing.md)

## Licence

Source code: MIT (see [LICENSE](LICENSE)). Third-party assets are not covered
and must be licensed individually before distribution.
