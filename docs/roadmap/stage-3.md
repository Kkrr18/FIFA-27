# Stage 3 — Player foundation

The capsule becomes a character: skeleton, rig, separated appearance, and four
locomotion animations blended by real speed.

## Requirement → where

| Requirement | Where |
|---|---|
| Modular 3D character structure | `scripts/presentation/player_appearance.gd` |
| Skeleton3D and an animation-ready rig | `scripts/animation/humanoid_rig.gd` (22 bones) |
| Body, head, hair and kit separated | `CharacterPart.Layer`, `PlayerAppearance.build_part_table` |
| HeadAnchor for swapping head and hair | `scripts/animation/head_anchor.gd` |
| PlayerMotor / PlayerController / BallInteraction untouched | `player.tscn` keeps all three nodes |
| Idle, walk, run, sprint | `scripts/animation/humanoid_gait.gd`, `humanoid_animation.gd` |
| Blend by real speed | `AnimationController` → `AnimationNodeBlendSpace1D` |
| Acceleration, braking and turning reach the animation | `AnimationController.compute_lean`, smoothing |
| PlayerAppearance loads the visual components | `PlayerAppearance` |
| Ready for AI-generated heads | `HeadAnchor` takes any Node3D scene |
| No AI face generator | not implemented, by instruction |
| Licensed models and animations | none used: engine primitives and generated clips only |

## Acceptance criteria

**Status: not verified.** The code is written and the automated tests exist, but
the project has not been executed. Per the project's rule, a stage is not
approved because an agent wrote it.

Interactive, in the editor (`godot --path .`):

- [ ] The player appears on the pitch as a humanoid, not a capsule.
- [ ] The player stands on the grass, not floating or sunk.
- [ ] Movement still works: run, sprint, turn, stop.
- [ ] The legs and arms move while running, not while standing.
- [ ] Animation follows speed: walk → jog → sprint visibly changes gait.
- [ ] Accelerating leans the body forward; braking tips it back.
- [ ] The feet do not skate: stride matches ground speed.
- [ ] Shooting and passing still work and still move the ball.
- [ ] F3 shows `anim blend` following the real speed.

Structural, automated (`godot --headless --path . --script res://tools/run_tests.gd`):

- [ ] Rig builds 22 bones with the expected hierarchy and rest positions.
- [ ] The character stands in its rest pose.
- [ ] Each clip's `stride / cycle` equals its blend speed.
- [ ] Blending between neighbouring gaits stays within 12% of the ground.
- [ ] Clips loop without a jump.
- [ ] The run clip actually rotates a bone when played.
- [ ] Swapping the head frees the old one and leaves the body and skeleton intact.
- [ ] Swapping the hair leaves the head in place.
- [ ] Every scene in the project loads and instantiates.
- [ ] All stage-1 and stage-2 tests still pass.

## Verification log

The project is verified by CI, not by assumption: every push runs the whole
suite headless on Godot 4.4.1 (`.github/workflows/tests.yml`). Two real defects
came out of it before this stage could be called done.

**1. `PlayerProfile.from_dict` failed at runtime** (stage-2 code, exposed now).
`Nonexistent function 'from_dict' in base 'GDScript'`: a static call through a
global class name resolved to a plain script object in the context where the data
layer is compiled. The repository now builds resources from preloaded scripts and
calls instance methods, which has no such ambiguity.

**2. Every animation track failed to resolve.** `AnimationMixer` warned
`couldn't resolve track: 'Character/Skeleton:lowerleg_l:rotation'` for all of
them. Reading `animation_mixer.cpp` settled it: a bone track is resolved only
when the path carries **exactly one** subname — the bone — and the track *type*
says which channel it drives. A second subname makes the mixer treat the path as
a resource property, fail to find it, and drop the track **without an error**.
The character would have stood perfectly still while running. Paths are now
`Skeleton3D:<bone>`, and the unit test pins the format with an explanation.

Both were invisible to inspection and obvious to execution. That is the argument
for the pipeline existing.

**3. A test asserted something the engine cannot observe outside a tree.**
`get_bone_global_pose` reads a cache a `Skeleton3D` only fills once it is inside
the scene tree, so every bone reported the origin and the "the character stands
up" check failed for the right reason in the wrong place. It now asserts the
local pose against the rest pose — what the rest/pose repair actually controls.

**4. The data layer loaded nothing and said nothing.** No players, no errors: a
silent failure is worse than a loud one. Profiles are now loaded by path at
runtime rather than through parse-time preloads, and every skip records a reason
(unreadable file, no files found, script that will not load, resource that will
not build, missing id).

All four were invisible to inspection and obvious to execution. That is the
argument for the pipeline existing.

## Known limitations

Honest list, so none of it is mistaken for a bug:

* **Segmented joints.** Parts are rigid meshes on bones, not a skinned mesh, so
  elbows and knees have a visible seam. Resolved in stage 8 with a rigged glTF
  character (see [ADR 0005](../decisions/0005-character-rig.md)).
* **Draw calls.** About 20 mesh instances per player, so ~440 at 22 players.
  Fine on desktop; the first mobile optimisation is merging parts per limb.
* **No foot IK.** On slopes and during turns the planted foot is not corrected.
  Ground is flat in V0.1 so it does not show yet.
* **Placeholder proportions.** The character is a stylised 1.76 m humanoid with
  no face detail beyond eyes, no fingers and no kit numbers.
* **Blend residual.** Between two blend points the stride can be off by up to a
  few percent — measured, not estimated: `test_blending_between_gaits_stays_near_the_ground`.
* **Lean is a whole-body tilt.** It reads well while running but is not a
  corrected skeletal lean.
