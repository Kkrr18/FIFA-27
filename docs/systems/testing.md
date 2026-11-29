# Testing

Four categories. Only the first two exist today, because they are the two that
can run without a graphics card and without a human playing.

| Type | Checks | Status |
|---|---|---|
| Unit | Calculations, attributes, rules | ✅ `tests/unit` |
| Integration | Player, ball and AI working together | ✅ `tests/integration` (scene contracts) |
| Gameplay | Whole matches | stage 5 |
| Performance | FPS, CPU, GPU, memory | stage 12 |

## Running

```bash
godot --headless --path . --script res://tools/run_tests.gd
```

Non-zero exit on failure. CI runs this on every push and pull request.

## How the runner works

`tools/run_tests.gd` is a `SceneTree` script, so it replaces the game loop
entirely — no window, no autoloads, no rendering. It scans `tests/unit` and
`tests/integration`, loads every `.gd` it finds, and calls every method whose
name starts with `test_`. Test classes extend `TestCase` (`tests/test_case.gd`),
which provides the assertions.

Because autoloads are **not** instantiated in this mode, tests must not touch
`GameConfig`, `EventBus` or `InputManager`. Where a test needs that behaviour it
loads the script and instantiates it directly — see
`tests/unit/test_game_config.gd`.

No plugin, no addon. GUT and gdUnit are good tools, but a 54-line runner with no
dependency is easier to keep working across engine upgrades.

## Required behaviours (from the project rules)

| Requirement | Where |
|---|---|
| The ball does not fall through the pitch | `test_scenes` (ball/world contract) + physics material review |
| A shot produces a coherent trajectory | `test_ball_physics` |
| The player cannot walk through another player | character body collision, verified in stage 3 |
| A goal changes the score correctly | `test_goal_line` |
| The match does not continue while paused | `MatchManager` state machine, stage 5 test |
| The AI does not get stuck in one behaviour | stage 6 |
| All 22 players keep updating their decisions | stage 6 |
| The game saves and loads settings and progress | `test_game_config` (settings) |
| No silent regressions | CI on every push |

## Traps worth knowing

Learned the hard way, in CI, both invisible to reading the code:

**`_ready` does not fire during `--script` initialisation.** Nodes added to the
scene root while a custom main loop is still initialising get no `_ready` call.
Anything a test needs built must be built by an explicit, idempotent public
method — `PlayerAppearance.build()`, `AnimationController.setup()` — which
`_ready` also calls. The test then exercises the same code path either way.

**A runtime script error does not fail a test.** If an assertion helper is never
reached because a null access — or a call on a class that failed to compile —
aborted the function, the test reports OK. This bit hard: six tests passed while
every call in them raised `Nonexistent function 'from_dict' in base 'GDScript'`.
Guard every nullable reference and call `fail()` explicitly, assert that a
dependency compiles (`script.can_instantiate()`) before using its class, and
never trust a green run that only proves the aborted functions never ran.

**A script that does not compile blames its caller.** Godot 4.4 treats
*inference on a Variant value* as an error by default:

```gdscript
var raw := data.get("key", {})   # inferred Variant: the script will not compile
var raw: Variant = data.get("key", {})   # fine
```

The symptom is not a compile error in the test output: it is every call on that
class failing at runtime, which reads like a missing method.

**Skeleton bone animation tracks take exactly one subname — the bone.** The
track *type* carries the channel. `bone:property` is not a bone track: the mixer
reads it as a resource property, fails, and drops the track silently.

## Two pipelines

| Workflow | Runs | Produces |
|---|---|---|
| `.github/workflows/tests.yml` | every push and pull request | a pass or fail verdict from the headless suite |
| `.github/workflows/web-build.yml` | pushes to `main` | the browser export, committed back as `index.html` |

The second one is test infrastructure, not a product: it exists so the game can
be played on a phone, where there is no editor ([ADR 0006](../decisions/0006-browser-build.md)).
It commits with `[skip ci]` so a build never starts another build, and it fails
if the export produces an empty `index.html`, `index.wasm` or `index.pck` — a
silent export that leaves the previous build in place must not look green.

**A rigid body's transform is not readable outside a physics step.** In a
headless `--script` run the physics server never advances, so a `RigidBody3D`
reports a transform of origin and a velocity that is not the one just written.
Any test that moves a body and reads it back is measuring the physics server,
not the code. That is why every geometric decision (reach, reception, carry)
lives in a pure model with its own test, and the scene tests only check the
wiring.

## Rules for new tests

- One behaviour per test, named after the behaviour, not after the function.
- Test the pure module, not the node. If something can only be tested by
  running the game, the module boundary is probably wrong.
- Assert on values, not on strings of the whole object.
- Never use GDScript's `assert()`: it is stripped from release builds and aborts
  the process instead of reporting.
