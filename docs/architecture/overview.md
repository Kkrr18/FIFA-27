# Architecture overview

## Layers

```
                 GAME APPLICATION
        boot · menus · match flow · saves
                        |
   ┌────────────────────┴────────────────────┐
   │                   CORE                  │
   │   config · events · input · clock       │
   └────────────────────┬────────────────────┘
                        |
   ┌────────────────────┴────────────────────┐
   │                 GAMEPLAY                │
   │  MatchManager · PlayerMotor · Ball      │
   ├─────────────┬───────────────┬───────────┤
   │ FOOTBALL AI │    PHYSICS    │  RULES    │
   │ decisions   │ forces/motion │ referee   │
   ├─────────────┴───────────────┴───────────┤
   │              ANIMATION                  │
   ├─────────────────────────────────────────┤
   │              PRESENTATION               │
   │   camera · pitch · effects · audio      │
   ├─────────────────────────────────────────┤
   │                   UI                    │
   ├─────────────────────────────────────────┤
   │              PLATFORM LAYER             │
   │  Windows · Android · iOS · pad · touch  │
   └─────────────────────────────────────────┘
```

Dependencies point downwards. Presentation may read gameplay; gameplay may never
read presentation. That single rule is what allows the mobile profile to drop
shadows, particles and detail without changing a millisecond of simulation.

## The three kinds of code

Being strict about this is what keeps the project from turning into a pile of
scripts that only work in one scene:

**1. Pure modules** — no scene tree, no `_ready`, no node. Static functions or
plain `RefCounted` classes. Fully unit-tested headless.

- `PitchSpec` — every pitch dimension in metres
- `BallPhysics` — drag, Magnus, kick construction, landing time
- `MotionModel` — one step of player locomotion
- `MatchClock` — match time
- `GoalLine` — goal detection as segment/plane geometry
- `PlayerAttributes`, `PlayerProfile`, `ClubProfile`, `DataRepository`

**2. Components** — a node that does one job and is told what to do by someone
else.

- `PlayerMotor` — moves a body, never decides where to go
- `BallController` — the ball's body, never decides how it is struck
- `BallInteraction` — what a player can do to the ball, shared by human and AI
- `PlayerController` — translates input into motor commands
- `BroadcastCamera` — follows, never directs

**3. Coordinators** — know about several systems, own the state.

- `MatchManager` — state machine, score, clock, squad. It coordinates; it does
  not implement rules, AI or physics.

When a new behaviour is needed, the question is always *which layer does it
belong to*, and the answer is usually a pure module with the component calling
it. That is why `BallPhysics` and `MotionModel` exist as separate files instead
of twenty lines inside a node.

## Frame flow

Per physics tick (60 Hz):

```
InputManager  ──►  PlayerController  ──►  PlayerMotor.command_move()
                                              │
                                              ▼
                                        MotionModel.step()
                                              │
                                              ▼
                                        move_and_slide()

BallInteraction ──► BallController.kick()
                          │
                          ▼
              RigidBody3D integration
              _integrate_forces: BallPhysics.drag_force / magnus_force

MatchManager  ──►  MatchClock.advance()
              ──►  GoalLine.crossing(previous, current)
              ──►  EventBus.goal_scored
```

Nothing in that chain needs a camera, a mesh or a shader.

## Sizing

One Godot unit is one metre. The pitch is a regulation 105 × 68 m, the ball is a
size-5 ball (0.11 m radius, 0.43 kg), and a sprint is 8.2 m/s. Keeping the
simulation honest means every tuning value can be checked against reality
instead of against a scale factor nobody remembers.

## Deliberate trade-offs in V0.1

| Decision | Why | When it changes |
|---|---|---|
| Pitch generated in code, not modelled | No binary assets, and the lines are guaranteed to match the coordinates the rules use | Stage 8, when the stadium arrives as glTF |
| Ball is a `RigidBody3D` | The built-in solver handles posts, players and the ground for free | Only if the solver proves too coarse for shots; the seam is `BallPhysics` |
| Players are capsules | Movement quality is separable from visual quality | Stage 3 |
| Boundary walls instead of throw-ins | Keeping the ball in play beats losing it | Stage 7, rules module |
| Input actions registered at runtime | `project.godot` serialises input events into unreadable inline dictionaries that break the project when malformed | Never; see ADR 0003 |
