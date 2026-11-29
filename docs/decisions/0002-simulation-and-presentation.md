# ADR 0002 — Simulation separated from presentation

**Status:** accepted · 2026

## Context

The game targets desktop and mobile. On a phone the renderer will drop shadows,
particles and detail. If graphics settings could change the physics or the AI,
the game would be a different game on every device — and the harder problem is
that any AI tuned on a desktop would silently misbehave on a phone.

## Decision

1. **Fixed-step simulation at 60 Hz.** Physics ticks are the only clock gameplay
   uses. Nothing gameplay-facing reads `_process`.
2. **Pure modules own the maths.** Forces, motion, clock and goal detection are
   static functions or plain classes with no scene-tree dependency.
3. **Presentation is a consumer.** Camera, meshes, shaders and effects read
   gameplay state. Gameplay never reads a node's visual position, a mesh or a
   material.
4. **Animation describes, never produces.** The animation controller is driven by
   the motor's actual velocity, not the reverse.

## Consequences

- Reducing graphical detail cannot change the rules, the AI or the physics, which
  is the requirement stated in the project's frozen decisions.
- Every measurable behaviour can be unit-tested headless, so CI can catch a
  regression that a human would only notice by playing.
- `_process`-driven shortcuts are forbidden, which costs convenience in exchange
  for reproducibility. This is the right trade.
