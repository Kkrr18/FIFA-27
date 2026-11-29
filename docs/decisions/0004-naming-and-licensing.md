# ADR 0004 — Naming and licensing

**Status:** open · revisit before any distribution

## Context

"FIFA" is a registered trademark of Fédération Internationale de Football
Association, and the name is licensed exclusively to Electronic Arts. Club
crests, competition names and marks, kits, sponsors and player likenesses are
separate rights, usually held by the clubs, the competitions and the players
themselves.

"FIFA 27" is fine as a **private working title** for a project that is never
distributed. It becomes a legal problem the moment a build is published,
shared or sold.

## Decision (for now)

- Keep **FIFA 27** as the working title inside the repository.
- Ship **no real club names, real player names, real crests, real kits or real
  competition marks** in the repository. The seed data uses invented clubs and
  invented players on purpose.
- Treat the naming question as a blocker for stage 12, not for stage 1.

## Before any distribution

1. Choose an original title and check the trademark registers in the target
   markets.
2. Either license the content, or use invented clubs, players and kits — which
   is what the data model already assumes, since identity lives in JSON and 3D
   assets are separate.
3. Audit assets for provenance: every model, texture and audio file needs a
   recorded source and licence.
4. Keep the trademark notice on the README until the title changes.

## Consequences

- Content files use fictional names from the start, so nothing has to be
  renamed under pressure later.
- The game architecture already separates identity (data) from appearance
  (assets), which makes a "generic" mode a content swap rather than a rewrite.
