class_name MatchClock
extends RefCounted
## Match time, independent of rendering and of the scene tree.
##
## The clock is a pure model: it is advanced explicitly by the MatchManager, so
## paused, replayed or simulated-at-high-speed matches all behave predictably
## and the class stays unit-testable without a physics server.

const SECONDS_PER_MINUTE := 60.0

## Current period: 1 = first half, 2 = second half, 3+ = extra time.
var period := 1
## Length of one period in in-match seconds.
var period_length := 45.0 * SECONDS_PER_MINUTE
## Speedup applied to real time (1.0 = real minute per minute).
var time_scale := 1.0
## Whether the clock is currently counting.
var running := false
## In-match seconds played in the current period.
var period_seconds := 0.0
## Stoppage time added by the referee at the end of the current period.
var added_seconds := 0.0


func advance(delta: float) -> void:
	if not running:
		return
	period_seconds += maxf(delta, 0.0) * time_scale


## Total in-match seconds since kickoff, across periods.
func elapsed() -> float:
	return float(period - 1) * period_length + period_seconds


## In-match seconds shown on the scoreboard, including stoppage time.
func display_seconds() -> float:
	return period_seconds + added_seconds


## Scoreboard clock as "MM:SS".
func display() -> String:
	var total := display_seconds()
	var minutes := int(total / SECONDS_PER_MINUTE)
	var seconds := int(total - float(minutes) * SECONDS_PER_MINUTE)
	return "%02d:%02d" % [minutes, seconds]


func is_period_over() -> bool:
	return period_seconds >= period_length


## Move to the next period, resetting the period clock and stoppage time.
func next_period() -> void:
	period += 1
	period_seconds = 0.0
	added_seconds = 0.0
	running = false


func reset() -> void:
	period = 1
	period_seconds = 0.0
	added_seconds = 0.0
	running = false
