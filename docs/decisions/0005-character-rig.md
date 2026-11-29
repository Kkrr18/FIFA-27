# ADR 0005 — Character rig: bones with attached parts

**Status:** accepted · 2026
**Stage:** 3

## Context

Stage 3 replaces the capsule player with a real character: a Skeleton3D, a rig
ready for animation, and body, head, hair and kit as independent pieces.

The project has no 3D assets and no licence to any. Everything in the repository
so far is either text or generated from engine primitives, and that has to hold
until a real content pipeline exists (stage 8).

Two decisions had to be made together:

1. **How the character is modelled** — skinned mesh or rigid parts.
2. **How appearance is separated** — what can be swapped without rebuild.

## Decision

### Rigid parts hung on bones, not a skinned mesh

Each limb, the torso, the neck, the boots and the head are separate
`MeshInstance3D` nodes parented to a `BoneAttachment3D` on their bone.

The rig itself is a real `Skeleton3D` with 22 bones, real rest transforms and
real animation driving bone poses, defined in one table (`HumanoidRig.BONES`).

### Appearance split into three slots

* **Body** — skin parts (neck, forearms, hands).
* **Kit** — shirt, shorts, socks, boots, each with its own material.
* **Head and hair** — owned by a `HeadAnchor` on the `head` bone.

Swapping a head frees one scene and attaches another. The body, the kit and the
skeleton are not touched.

### Procedural meshes from engine primitives

Capsules, boxes and spheres from `HumanoidMeshFactory`. No binary asset, no
licence question, no import step.

## Why not a skinned mesh

A skinned humanoid needs a mesh with per-vertex bone weights and a matching bind
pose. Generating one procedurally is possible but the failure mode is terrible:
wrong weights or a wrong bind pose produce a character that looks broken in ways
that are hard to diagnose without looking at it, and stage 8 replaces it anyway
with a rigged glTF character.

Rigid parts give the same skeleton, the same animation pipeline and the same
swap points, with a failure mode that is visible in one glance (a limb in the
wrong place) rather than subtle.

## Why this satisfies "separate body, head, hair and kit"

A skinned mesh would have to be reauthored or reweighted to change a hairstyle.
With attached parts, changing hair is attaching a different scene to a socket on
the head bone — which is exactly what generated likenesses will need.

## Consequences

* **Draw calls.** ~20 mesh instances per player, so ~440 for 22 players. Fine on
  desktop; on mobile this is the first thing to fix — merge parts per limb, or
  swap to a lower-detail silhouette by LOD distance. Recorded as a stage-12 item
  rather than hidden.
* **Joints.** Limbs meet without smooth skinning, so elbows and knees look
  segmented rather than organic. Acceptable for a placeholder and gone in stage 8.
* **Replacement path.** A skinned glTF character attaches to the same
  `Skeleton3D` naming convention (`upperleg_l`, `head`, …), so the animation
  clips and the `HeadAnchor` keep working. The clips are named and blended by
  the controller, which does not care where they came from.

## Rest vs pose

Godot's skeleton can treat a bone pose either as the bone's local transform or as
an offset from rest. Which one it is decides whether an untouched rig stands up
or collapses to the origin, and it is not something to guess at in code that
cannot be run before committing.

`HumanoidRig.build()` therefore probes the engine: if the head bone's global
pose does not already equal its global rest, it copies rest into pose. The
result is identical under either convention and the behaviour is pinned by
`tests/unit/test_humanoid_rig.gd`.
