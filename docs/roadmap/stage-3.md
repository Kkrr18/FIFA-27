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

**Status: structural criteria verified in CI; visual criteria not verified.**

The rig, the animation pipeline, the appearance system and the head socket are
covered by 103 passing headless tests. What no headless run can prove is how the
character *looks* on screen, so the interactive list below is still open: it
needs one run in the Godot editor with a rendered window.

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

**Verified**: 103 tests, 0 failures, no script errors — GitHub Actions run
46290810685, Godot 4.4.1, commit 547969a.

- [x] Rig builds 22 bones with the expected hierarchy and rest positions.
- [x] The character stands in its rest pose.
- [x] Each clip's `stride / cycle` equals its blend speed.
- [x] Blending between neighbouring gaits stays within 12% of the ground.
- [x] Clips loop without a jump.
- [x] The run clip actually rotates a bone when played.
- [x] Swapping the head frees the old one and leaves the body and skeleton intact.
- [x] Swapping the hair leaves the head in place.
- [x] Every scene in the project loads and instantiates.
- [x] All stage-1 and stage-2 tests still pass.

## Verification log

The project is verified by CI, not by assumption: every push runs the whole
suite headless on Godot 4.4.1 (`.github/workflows/tests.yml`). Current state:
**103 tests, 0 failures**.

The failures worth keeping in the record, because each one is a trap:

**1. `--script` runs do not fire `_ready` during main-loop initialisation.**
The integration tests were asserting against a player that never built, and two
of them reported "ok" because a null access aborted the function before any
assertion ran. Fixed by an explicit idempotent `build()` / `setup()` and null
guards that call `fail()`.

**2. Every animation track failed to resolve.** `AnimationMixer` warned
`couldn't resolve track: 'Character/Skeleton:lowerleg_l:rotation'` for all of
them. Reading `animation_mixer.cpp` settled it: a bone track is resolved only
when the path carries **exactly one** subname — the bone — and the track *type*
says which channel it drives. A second subname makes the mixer treat the path as
a resource property, fail to find it, and drop the track **without an error**.
The character would have stood perfectly still while running. Paths are now
`Skeleton3D:<bone>`, and the unit test pins the format with an explanation.

**3. A test asserted something the engine cannot observe outside a tree.**
`get_bone_global_pose` reads a cache a `Skeleton3D` only fills once it is inside
the scene tree, so every bone reported the origin and the "the character stands
up" check failed for the right reason in the wrong place. It now asserts the
local pose against the rest pose — what the rest/pose repair actually controls.

**4. The real root cause behind six failed "fixes".** `player_profile.gd` never
compiled:

```gdscript
var raw_attributes := data.get("attributes", {})   # inferred Variant
```

Godot 4.4 treats *inference on a Variant value* as an error by default. The
symptom was not a compile message in the test output but every call on the class
failing at runtime with `Nonexistent function 'from_dict' in base 'GDScript'`,
which reads like a missing method. It sent the investigation through resource
type mismatch, preload resolution, compile order and injected factories — all
wrong, and all reverted. The line is now annotated `Variant`, a test asserts
every content script `can_instantiate()`s, and the loader records each step it
takes so an abort cannot pass for an empty result.

The lesson is in [testing](../systems/testing.md): a green suite is not proof
while a test can abort and still be counted as a pass.

## Rig and part layout

Bones from `HumanoidRig.BONES`, and the mesh part attached to each. Bones without
a part are structural: the head is a swappable scene, not a mesh here.

```
                              head        ── HeadAnchor: head + hair scenes
                            ╱
                        neck            ── neck (skin)
                     ╱        ╲
                 chest          shoulder_l/r
                   │              │
                 spine          upperarm_l/r ── sleeve (kit)
                   │              │
                 hips          lowerarm_l/r ── forearm (skin)
                ╱    ╲            │
    upperleg_l/r    (pelvis)      hand_l/r ── hand (skin)
        │           ── pelvis (kit)
    lowerleg_l/r    ── thigh (kit)
        │
     foot_l/r       ── sock (kit)
        │
      toe_l/r       ── boot (kit)
```

Sixteen parts: four on the torso, six per arm and leg pair. Each is a mesh on a
`BoneAttachment3D`, so moving a bone moves its part and the kit can be recoloured
without touching geometry.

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
