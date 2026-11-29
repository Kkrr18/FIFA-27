extends Node
## Central signal bus (autoload: `EventBus`).
##
## Systems that should not know about each other — rules, presentation, audio,
## statistics, UI — communicate through these signals. The MatchManager emits,
## the rest listens. Nothing here stores state: it is a channel, not a model.

## Emitted once when a match is set up and ready to kick off.
signal match_started()

## Emitted on every match state transition. `state` is a MatchManager.State.
signal match_state_changed(state: int)

## Emitted when the ball fully crosses a goal line.
## `goal_side` is a GoalLine constant; the scores are the values *after* the goal.
signal goal_scored(goal_side: int, home_score: int, away_score: int)

## Emitted when a player strikes the ball.
signal ball_kicked(velocity: Vector3, spin: Vector3)

## Emitted when a half ends, carrying the period that just finished.
signal period_ended(period: int)

## Emitted at the final whistle.
signal match_ended(home_score: int, away_score: int)

## Emitted when the debug overlay is shown or hidden.
signal debug_toggled(enabled: bool)
