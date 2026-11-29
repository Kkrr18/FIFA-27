# Master plan

Twelve stages, in order. Each one has an acceptance criterion that can be
checked by running the game — not by reading the code.

The philosophy, in the order it has to happen:

1. **Make football work.**
2. **Make football look like FIFA.**
3. **Build the ecosystem around it.**

Progress is measured in systems that function, never in lines of code.

---

## The twelve stages

| # | Stage | Delivered | Done when |
|---|---|---|---|
| 1 | Foundation | Project, structure, engine pinned, tests, CI | Project opens, compiles, tests pass |
| 2 | Pitch and ball | Grass, markings, posts, ball, physics, camera | The ball moves and bounces correctly |
| 3 | First player | Model, locomotion, acceleration, animation | The player moves fluently |
| 4 | Ball interaction | Control, pass, shot, dribble, collisions | The player can pass and shoot |
| 5 | Basic match | Controlled player, keeper, opponents, goals | A basic match can be played |
| 6 | Artificial intelligence | Team-mates, opponents, positioning, decisions | The AI attacks and defends |
| 7 | Complete football | 11 v 11, rules, referee, substitutions, formations | 22 players run at once |
| 8 | Realistic visuals | Detailed players, kits, stadium, crowd, lighting | Visual quality approved |
| 9 | Broadcast presentation | Menus, line-ups, camera, replays, scoreboard | Interface and presentation complete |
| 10 | Clubs and competitions | Database, teams, leagues, tables, statistics | Clubs and competitions functional |
| 11 | Career mode | Transfers, contracts, seasons, progression | Career is playable |
| 12 | Private release | Optimisation, devices, saves, builds | Stable PC and mobile builds |

**Stage 1 and 2 are complete.** V0.1 ships both.

---

## Version path

| Version | Meaning |
|---|---|
| **V0.1** | Prototype — pitch, ball, controllable player |
| V0.2 | First football — passing, shooting, keeper, short matches |
| V0.3 | Collective simulation — 11 v 11, tactics, team AI |
| V0.4 | The FIFA experience — stadium, detailed players, kits, presentation |
| V1.0 | Complete game — career, competitions, line-ups, statistics, settings |

---

## Frozen technical decisions

These are settled. Reopening one requires an ADR in `docs/decisions/` and a
reason that beats the cost of the rewrite.

| Area | Decision |
|---|---|
| Language | Typed GDScript |
| Engine | Godot 4.4+, version pinned per development cycle |
| 3D format | glTF 2.0 |
| Simulation | Fixed-step physics |
| Tick rate | 60 Hz |
| Players | Independent entities |
| Intelligence | State machines + utility AI |
| Data | JSON as interchange, Resources in memory |
| Saves | Local files |
| Input | Keyboard, gamepad, touchscreen |
| Multiplayer | Out of scope for now |
| Desktop renderer | Forward+ |
| Mobile renderer | Mobile |

The two renderers share one gameplay base. Reducing visual detail on a phone
must never change the rules, the AI or the physics — which is why the
simulation is separated from the presentation (see
[ADR 0002](decisions/0002-simulation-and-presentation.md)).

---

## Working rules for the agents

Applied to every stage, no exceptions:

- No agent edits another module without coordination.
- Every implementation has a defined scope.
- Every delivery lists the files it changed.
- Every system has acceptance criteria before it is written.
- No stage is approved without actually running.
- Commits and versions are preserved.
- No placeholder code: no fake functions, no empty bodies, no systems that only
  look like they work.
- Technical decisions that are settled are frozen; changing one requires an ADR.

---

## Where the risk is

Honest ranking, so effort goes where it matters:

1. **Collective AI (stage 6).** 22 players that look like football rather than
   a swarm. The hardest problem in the project by a wide margin.
2. **Animation (stages 3 and 8).** Importing clips is easy; blending
   locomotion with turning, deceleration and contact is not.
3. **Mobile performance (stages 2 and 12).** Mobile must be measured on real
   devices from the first prototype, never at the end.
4. **Referee correctness (stage 7).** Offside in particular needs the whole
   simulation tick to be deterministic.

Everything else is ordinary engineering done carefully.
