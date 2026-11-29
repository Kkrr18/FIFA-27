# Stage 4 — Player and ball

Dribbling, receiving, passing and shooting, with the body animating from the
action itself.

## Requirement → where

| Requirement | Where |
|---|---|
| Ball carried while moving, at the right distance | `DribbleModel.lead_distance`, `target_position` |
| Ball not glued to the player | touch cadence (`touch_interval`) and capped correction |
| Distance between feet and ball | `lead_distance`: 0.45 m at rest, 1.20 m at sprint |
| Direction changes while carrying | `target_position` follows the facing; `carry_velocity` pulls the ball onto the new line |
| Carrying at different speeds | lead distance and cadence both scale with speed |
| Control through acceleration and braking | the carry velocity uses the player's real velocity every step |
| Receiving a pass | `BallInteraction._try_receive` + `ReceptionModel` |
| Absorbing the ball | `ReceptionModel.absorb_factor` |
| Control after receiving | `ReceptionModel.controlled_velocity` |
| Different behaviour by speed and direction | absorb falls with ball speed; only an approaching ball is received |
| Recovering a ball that got away | capped spring in `DribbleModel.carry_velocity` |
| Ground pass, short and long | `try_pass` with a charge; `KickModel.pass_power` |
| Pass direction | aim from the held direction, or the body's facing |
| Speed and attributes influence | `KickModel` quality arguments, fed by `BallInteraction.set_qualities` |
| Normal and charged shot | `try_kick` with a charge; `KickModel.shot_power` |
| Shot direction and accuracy | `KickModel.aim_error`, bounded and deterministic |
| Trajectory | `BallPhysics.kick_velocity`, drag and Magnus in `BallController` |
| Windup and follow-through | `HumanoidAnimation` action clip `shoot` |
| Dribbling, receiving, passing, shooting, balance animations | action clips, played by `AnimationController.play_action` |
| Animations answer real actions | triggered by `BallInteraction` signals, not by the controller |
| Consistent collisions, friction, natural rolling | `BallPhysics.rolling_force` + the rigid body solver |
| No teleporting | touches use impulses; only `reset_at` moves the ball |
| Separation of the systems | see [ADR 0007](../decisions/0007-ball-interaction.md) |
| Ready for AI to use the same actions | every action is a method with plain arguments, no input reads |

## Acceptance criteria

**Status: not verified.** The code and the tests are written; the suite has not
run against this stage yet.

Automated (`godot --headless --path . --script res://tools/run_tests.gd`):

- [ ] A running player carries the ball, touching it more than once.
- [ ] The ball leaves the feet between touches and comes back.
- [ ] The ball never drifts more than 3.5 m away while carried.
- [ ] The carry point follows a direction change.
- [ ] A pass is absorbed: most of its speed is gone.
- [ ] A short pass is weaker than a long pass.
- [ ] A charged shot is harder than a long pass.
- [ ] A tap is weaker than a charged shot.
- [ ] Aim error is bounded and repeatable.
- [ ] A ball leaving the foot is not received as a pass.
- [ ] A ball too far away cannot be passed or shot.
- [ ] A pass plays the pass clip; a shot plays the shot clip; a reception plays the receive clip.
- [ ] Rolling resistance only acts on the ground, and always opposes the roll.
- [ ] Every stage-3 and earlier test still passes.

Interactive, in the browser or the editor:

- [ ] Running into the ball pushes it ahead and the player catches up with it.
- [ ] Turning while dribbling keeps the ball in front, not stuck behind.
- [ ] Tapping PASS plays a short pass; holding PASS plays a longer one.
- [ ] Holding SHOOT and releasing strikes the ball hard, with a visible windup.
- [ ] A ball rolled back at the player is trapped, not bounced off.
- [ ] The ball slows down on the grass and stops.

## Known limitations

- **Physics is not stepped headlessly.** The suite checks the models exactly and
  the scene wiring, but a rigid body only moves when the physics server runs.
  Everything about how the ball travels on screen is an interactive check.
- **No opponents yet**, so a pass has no receiver to be aimed at: it is aimed
  by the held direction or the body's facing, and the ball simply goes there.
  Selecting a receiver is stage 6 work.
- **Attributes are not connected to the save data.** `BallInteraction` takes
  qualities in 0..1 and `PlayerMotor.set_action_qualities` feeds them; mapping
  `PlayerAttributes` (0..99) onto them belongs to the squad screen in stage 10.
- **The carry is a spring, not foot contact.** The ball is corrected toward a
  point in front of the feet on a cadence; it does not check which foot is down.
  Foot-contact dribbling is part of the animation work in stage 8.
- **Balance is requested, not detected.** A hard stop asks for the balance clip;
  it is not measured from the body's actual loss of balance.
