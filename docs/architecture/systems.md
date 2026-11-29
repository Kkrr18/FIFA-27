# System contracts

Each system's responsibility, its public surface and what it must never do.
Written before the system is built, so the boundary is a decision rather than an
accident.

---

## Ship today

### `PitchSpec` (pure)
Source of truth for pitch geometry. Constants in metres, plus `is_inside_pitch`,
`goal_center`, `kickoff_offset`.
**Never:** contain rendering offsets, mesh sizes or camera positions.

### `BallPhysics` (pure)
Drag, Magnus, kick construction, landing time. Static functions only.
**Never:** know about `BallController`, the scene tree or input.

### `MotionModel` (pure)
One locomotion step: accelerate toward a wish direction, brake without input,
charge a speed penalty for turning.
**Never:** move a body. It returns a velocity; the caller applies it.

### `MatchClock` (pure)
Period, elapsed time, stoppage time, formatted display.
**Never:** advance itself. `MatchManager` advances it.

### `GoalLine` (pure)
`crossing(previous, current) -> NO_GOAL | AWAY_GOAL | HOME_GOAL`, tested on the
path the ball travelled, so a fast shot cannot tunnel through the line.
**Never:** depend on the ball's visual position or on a single sample.

### `BallController` (component)
The ball's body plus `kick(direction, power, loft, spin)` and `reset_at()`.
Emits `EventBus.ball_kicked`.
**Never:** decide when to be kicked.

### `PlayerMotor` (component)
Moves a capsule: `command_move(direction, sprint)`, `reset_to(position)`,
`forward()`, `get_planar_speed()`.
**Never:** read input, know the score, or hold a reference to the AI. It is
commanded; it does not decide.

### `PlayerController` (component)
Human input → motor commands + ball actions. Shot charge, pass.
**Never:** be the only way a player can act. `BallInteraction` holds the actions
precisely so an AI controller can use them too.

### `BallInteraction` (component)
Reach, `try_kick`, `try_pass`, and close control (dribbling) as continuous
touches rather than discrete kicks.
**Never:** be duplicated for the AI. Human and AI share this.

### `MatchManager` (coordinator)
State machine (`KICKOFF`, `PLAYING`, `GOAL`, `PAUSED`, `FULL_TIME`), score,
clock, squad spawning and reset, goal detection.
**Never:** implement rules, physics or AI inline. Those are their own modules.

### `BroadcastCamera` (presentation)
Follows a focus node with frame-rate-independent smoothing.
**Never:** be read by gameplay.

### `DebugOverlay` (presentation)
Reads state from groups, shows match state, clock, score, ball and player speed.
**Never:** mutate gameplay state.

### `DataRepository` (data)
JSON → typed Resources, collecting errors instead of crashing.
**Never:** be a singleton the gameplay reaches into. It is passed in.

### `DribbleModel` (pure)
Where the ball is aimed while carried, how hard a touch is and how often it may
happen: a capped spring on the ball's velocity toward a point in front of the
feet which moves further out the faster the player runs.
**Never:** move the ball, or know about a node.

### `ReceptionModel` (pure)
The first touch: how much of an arriving ball's speed survives it, and in which
direction the ball leaves, from its speed, its height and the player's control.
**Never:** decide whether a player *can* reach the ball. That is BallInteraction.

### `KickModel` (pure)
Power, loft, aim error and spin of a pass or a shot, from a charge in 0..1 and a
quality in 0..1. The aim error is a deterministic hash, so it is repeatable.
**Never:** touch the ball, or read input.

### `BallInteraction` (component)
Every ball action a player has: carry, receive, pass, shoot. Emits `touched`,
`passed`, `shot` and `received`. Reads no input, so the AI (stage 6) calls the
same methods with the same arguments.
**Never:** move the ball's position. Impulses and strikes only.

### `BallController` (body)
The ball as a rigid body: drag, Magnus and rolling resistance each step,
`kick()` for a strike, `impulse_to()` for a touch, `reset_at()` for a kickoff.
**Never:** decide who touched it or why.

### `HumanoidRig` (pure)
The bone table and the build step for a `Skeleton3D`: 22 bones, identity rest
rotations, absolute positions in metres. Also the rest/pose repair that makes the
character stand up regardless of how the engine composes the two.
**Never:** own meshes, materials or animation. It describes a skeleton.

### `HumanoidGait` (pure)
One movement style as data: speed, stride, cycle, swing amplitudes. Four of them
define idle, walk, run and sprint.
**Never:** reference a node or an animation player.

### `HumanoidAnimation` (pure)
Turns gaits into real `Animation` clips: one rotation track per bone, path
`Skeleton3D:<bone>` with the channel carried by the track type, plus one position
track on `root` for the bob. Sampling is a pure function, so the no-sliding
invariant is checkable without running the game.
**Never:** know which player it is animating.

### `AnimationController` (component)
Reads the body's real velocity, feeds a blend position into the locomotion blend
space inside an `AnimationTree` blend tree, leans the visual root with speed and
acceleration, and fires one-shot action clips on request (`play_action`).
**Never:** know the input, the AI or the match. It animates a
`CharacterBody3D`, whatever is driving it — and it is told to play an action by
the action itself, never by a controller.

### `HeadAnchor` (component)
A `BoneAttachment3D` on the `head` bone with two slots, head and hair. Replaces
either, frees the old piece, leaves the body alone.
**Never:** rebuild or reload the body. That is the whole point of its existence.

### `PlayerAppearance` (presentation)
Builds the skeleton and the mesh parts, owns the HeadAnchor, and recolours the
kit in place. The visual layer of one player.
**Never:** be read by gameplay. `PlayerMotor`, `PlayerController` and
`BallInteraction` do not know it exists.

### `CharacterPart` (pure)
One swappable piece: mesh, material, bone and offset, tagged BODY, KIT or HAIR.
**Never:** hold a node. It is a description that PlayerAppearance turns into one.

---

## Planned, with the contract already fixed

### `MatchRules` (stage 7)
Owns restarts, offside, fouls, cards, substitutions and added time. Consumes
ball and player positions; emits rule events. **MatchManager listens; it does
not decide.** Rules must be able to run with the AI completely replaced.

### `FootballAI` (stage 6)
Per-player decision layer: a state machine for the current action, plus utility
scoring to choose between options. Output is exactly what `PlayerController`
outputs today — `command_move` and a call into `BallInteraction`.

### `TeamAI` (stage 6)
Collective behaviour: pressing, dropping, building, occupying space, defensive
blocks. Output is a set of target positions and instructions, not direct
commands.

### `TacticsManager` (stage 6)
Formation, defensive line, pressing, attacking width, depth, build-up style,
counter-attack strategy. Read by `TeamAI`.

### `GoalkeeperAI` (stage 5)
Own positioning, angle coverage, rushing out, low and high saves, parries,
catching, crosses, penalties. **Not a player with a save animation.**

### `AnimationController` (stage 3)
Blends locomotion with the current action. Driven by the motor's actual
velocity, never the other way round: animation describes movement, it does not
produce it.
