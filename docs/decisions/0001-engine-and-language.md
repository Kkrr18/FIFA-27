# ADR 0001 — Engine and language

**Status:** accepted · 2026
**Deciders:** project owner, architect agent

## Context

The project needs 3D rendering, character animation, physics, a scene system and
exports to Windows, Android and iOS — developed almost entirely by AI agents,
which makes a small, well-documented engine surface worth more than the largest
feature set.

## Decision

- **Godot 4.4.x**, standard build (not .NET).
- **Typed GDScript** for all gameplay. Every exported and hot-path property and
  every function parameter and return value is typed.
- The engine version is **pinned per development cycle** and bumped only in a
  dedicated commit, never in the middle of a feature.

## Rationale

- Scripting is a first-class citizen, so the whole codebase is readable text that
  diffs cleanly and can be reviewed line by line — which matters when several
  agents touch the repository.
- Headless mode plus `--script` gives dependency-free automated tests, and
  therefore real CI, without an editor.
- Forward+ and Mobile renderers share one project, which is exactly the
  two-profile requirement (desktop and phone from one gameplay base).
- glTF 2.0 import covers the Blender → Godot pipeline natively.

## Consequences

- Mobile performance must be measured on real devices early; the Mobile renderer
  is more limited than Forward+.
- C# is not on the table, so any future native-speed work goes through GDExtension.
- Pinning the engine means security and driver fixes arrive on our schedule, not
  the moment a new version ships.
