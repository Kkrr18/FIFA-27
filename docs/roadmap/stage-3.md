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
