# ADR 0007 — Player and ball interaction

**Status:** accepted · 2026
**Stage:** 4

## Context

Stage 1–3 gave a pitch, a ball with its own physics and a character that moves.
Stage 4 is where the two meet: carrying, receiving, passing and shooting, with
the body animating from what actually happened.

Two constraints shaped every decision here.

**The AI must get the same actions.** The master plan puts individual AI in
stage 6, and the failure mode to avoid is a second, subtly different set of
"kick" and "pass" rules written for the AI. If the AI can strike a ball from a
position, the human must be able to strike it from the same position, with the
same reach and the same accuracy.

**Nothing can be trusted that is not measured.** Physics cannot be stepped in a
headless run, so a system whose only test is "it looked right in the editor"
will regress silently. Whatever decides *how hard* and *in which direction* had
to be a pure function.

## Decision

### Actions live on one component, with plain arguments

`BallInteraction` keeps every ball action: `try_pass(charge, aim)` and
`try_kick(charge, aim)`, plus the automatic receive and carry touches. It reads
no input. Which controller calls it — the human one today, the AI later — is not
its concern, and swapping them changes nothing here.

### Three pure models, not one

| Model | Decides |
|---|---|
| `DribbleModel` | where the ball is aimed while carried, how hard it is touched, how often |
| `ReceptionModel` | how much of an arriving ball survives the first touch |
| `KickModel` | power, loft, aim error and spin of a strike |

Each is a RefCounted with static functions: no nodes, no physics server, no
autoloads. That is what lets the suite assert on the numbers that decide how the
game feels, and what lets the AI predict a shot without a ball present.

### The ball is never attached to the player

A carry touch corrects part of the way toward a point in front of the feet
(a capped spring, 60% of the velocity difference, at most 2.6 m/s of correction)
and then waits for a cadence before touching again. The ball therefore rolls
ahead, the player catches up, and the touch repeats.

The alternative — moving the ball to a position each frame — is the single most
common way a football game looks wrong: the ball is glued, every direction
change is instant, and the player never appears to actually kick it.

### Only two things may change the ball's motion

`BallController.impulse_to()` (an impulse) and `BallController.kick()` (a strike).
Nothing writes the ball's position except `reset_at()`, used by the kickoff. That
rule is what keeps "the ball teleported" from ever being a bug report.

### Animations are triggered by the action, not by the controller

`BallInteraction` emits `passed`, `shot` and `received`. `PlayerMotor` — which
owns both the interaction and the animation controller — connects them. So:

- the human controller does not know animations exist;
- the AI will get the animation for free;
- an action that fails (out of reach) fires nothing, so the body never plays a
  pass that did not happen.

### Action clips are one-shots layered over locomotion

The `AnimationTree` root became an `AnimationNodeBlendTree`: a locomotion blend
space at the bottom, then a chain of `AnimationNodeOneShot` nodes, one per action
(`pass`, `shoot`, `receive`, `balance`). A one-shot takes two inputs — the base
to blend with and the clip to play — and is fired with
`parameters/<node>/request`.

Chaining them, rather than a state machine with transitions, keeps the whole
thing buildable in code from a table: transitions and their conditions are the
part of an animation tree that is hardest to get right without an editor.

## Consequences

- **The pass has no receiver.** With one player there is nobody to aim at, so the
  pass is aimed by the held direction and travels there. Receiver selection is
  stage 6.
- **The spring is a model of dribbling, not foot contact.** It reads speed and
  cadence, not which foot is down. Foot-contact dribbling belongs to the
  animation work.
- **The aim error is a hash, not a random number.** Deterministic by design, so
  a session is reproducible and a test can assert on the spread. It is also
  why a shot is identical from the same place twice in a row — acceptable until
  the game has enough state to seed it from.
- **Four more clips are generated, not authored.** They are poses from a table,
  like the gaits: visible proof that the action pipeline reaches the skeleton,
  and replaceable by a licensed clip without touching any code above.
