# ADR 0003 — Input actions registered at runtime

**Status:** accepted · 2026

## Context

Godot normally stores input actions in `project.godot` as serialised
`InputEvent` objects:

```
move_forward={
"deadzone": 0.5,
"events": [Object(InputEventKey,"resource_local_to_scene":false, ... ,"physical_keycode":87, ...)]
}
```

Three problems for this project:

1. A malformed entry makes the whole project file fail to load — one bad
   character loses the project.
2. It is unreviewable in a diff: nobody can see which key was added.
3. Touch and per-platform bindings need to be built in code anyway, so the
   actions would end up in two places.

## Decision

Register every action in `scripts/core/input_manager.gd` at runtime, in
`_enter_tree()`, and let gameplay ask `InputManager` rather than `Input` directly.

## Consequences

- Bindings are readable, diffable and testable, and a future settings screen can
  rebind them by calling the same code.
- The actions do not appear in the editor's Input Map panel. Recorded here so
  nobody goes looking for them.
- `InputManager` becomes the single seam for input, which is also the seam where
  touch controls (stage 9) will attach without touching gameplay.
