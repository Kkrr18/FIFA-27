class_name PitchSpec
extends RefCounted
## Single source of truth for football pitch geometry.
##
## Every system that needs a measurement — rendering, physics, rules, AI and
## camera framing — reads it from here. Nothing else in the project may hardcode
## a pitch dimension.
##
## Conventions
## -----------
## * Godot is Y-up, so the pitch lies on the XZ plane and Y is height.
## * X runs along the length of the pitch: -LENGTH/2 .. +LENGTH/2.
## * Z runs across the width: -WIDTH/2 .. +WIDTH/2.
## * The home team attacks towards +X, so the goal at +X is the AWAY goal.
## * One Godot unit is one metre. These are the real IFAB measurements, which
##   keeps ball physics and animation speeds honest from day one.
##
## If a decision ever needs a non-regulation pitch (small-sided modes, training
## drills), add a dedicated spec object instead of editing these constants.

## Touchline-to-touchline length in metres.
const LENGTH := 105.0
## Goal-line-to-goal-line width in metres.
const WIDTH := 68.0

const GOAL_WIDTH := 7.32
const GOAL_HEIGHT := 2.44
## Depth of the net structure behind the goal line.
const GOAL_DEPTH := 2.0
## Radius of posts and crossbar, in metres.
const POST_RADIUS := 0.06

## Penalty area: 16.5 m deep, 40.32 m wide.
const PENALTY_AREA_DEPTH := 16.5
const PENALTY_AREA_WIDTH := 40.32
## Goal area ("six-yard box"): 5.5 m deep, 18.32 m wide.
const GOAL_AREA_DEPTH := 5.5
const GOAL_AREA_WIDTH := 18.32
## Distance from the goal line to the penalty spot.
const PENALTY_SPOT := 11.0

const CENTER_CIRCLE_RADIUS := 9.15
const CORNER_ARC_RADIUS := 1.0
## Painted line width.
const LINE_WIDTH := 0.12

const HALF_LENGTH := LENGTH * 0.5
const HALF_WIDTH := WIDTH * 0.5
const HALF_GOAL_WIDTH := GOAL_WIDTH * 0.5

## Height at which painted markings sit, so they never z-fight with the grass.
const MARKING_HEIGHT := 0.02


## True when a world-space point is on the playing surface, optionally allowing
## a margin outside the touchlines (used by camera and ball-out checks).
static func is_inside_pitch(point: Vector3, margin := 0.0) -> bool:
	return absf(point.x) <= HALF_LENGTH + margin and absf(point.z) <= HALF_WIDTH + margin


## Centre of the goal mouth on `side` (+1 for the away goal at +X, -1 for the
## home goal at -X).
static func goal_center(side: float) -> Vector3:
	return Vector3(signf(side) * HALF_LENGTH, 0.0, 0.0)


## Kickoff position for a player given a normalised offset, where x and z are
## fractions of the half-length and half-width. `attacking` flips the X axis so
## both teams use one definition.
static func kickoff_offset(offset: Vector2, attacking: float) -> Vector3:
	return Vector3(offset.x * HALF_LENGTH * signf(attacking), 0.0, offset.y * HALF_WIDTH)
