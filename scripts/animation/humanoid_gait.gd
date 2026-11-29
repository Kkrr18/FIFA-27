class_name HumanoidGait
extends RefCounted
## A movement style: the parameters that turn into one animation clip.
##
## Four gaits define how a player moves — idle, walk, run, sprint — and the
## animation controller blends between them by real speed. Keeping them as data
## means a new style (a tired jog, a keeper's shuffle) is a new entry, not new
## code, and each value can be reasoned about on its own.
##
## Stride and cycle
## ----------------
## `stride` is the ground distance one full cycle covers and `cycle` its
## duration, so `stride / cycle == speed`. That identity is what stops the feet
## from skating: a clip playing at its authored cadence advances the character
## exactly its stride. `test_humanoid_animation` checks it, and checks that
## blending two neighbouring gaits stays within a few percent.

var id: StringName = &"idle"
## Ground speed this gait represents, and where it sits on the blend axis.
var speed := 0.0
## Metres covered per full cycle (two steps).
var stride := 0.0
## Seconds per full cycle.
var cycle := 1.0

## Leg swing amplitude, radians. Positive swings the leg forward.
var leg_swing := 0.0
## Peak knee flexion, radians.
var knee_bend := 0.0
## Arm swing amplitude, radians.
var arm_swing := 0.0
## Constant elbow flexion, radians.
var elbow_bend := 0.0
## Outward arm offset so the arms clear the torso, radians.
var arm_out := 0.08
## Shoulder counter-rotation, radians.
var torso_twist := 0.0
## Forward torso lean, radians (negative leans forward).
var torso_lean := 0.0
## Hip roll, radians.
var hip_roll := 0.0
## Vertical bob amplitude, metres.
var bob := 0.0


static func make(
	p_id: StringName,
	p_speed: float,
	p_stride: float,
	p_leg_swing: float,
	p_knee_bend: float,
	p_arm_swing: float,
	p_elbow_bend: float,
	p_torso_twist: float,
	p_torso_lean: float,
	p_bob: float,
	p_hip_roll := 0.0,
	p_arm_out := 0.08,
	p_cycle := 0.0
) -> HumanoidGait:
	var gait := HumanoidGait.new()
	gait.id = p_id
	gait.speed = p_speed
	gait.stride = p_stride
	if p_cycle > 0.0:
		gait.cycle = p_cycle
	elif p_speed > 0.001:
		gait.cycle = p_stride / p_speed
	else:
		gait.cycle = 1.0
	gait.leg_swing = p_leg_swing
	gait.knee_bend = p_knee_bend
	gait.arm_swing = p_arm_swing
	gait.elbow_bend = p_elbow_bend
	gait.arm_out = p_arm_out
	gait.torso_twist = p_torso_twist
	gait.torso_lean = p_torso_lean
	gait.hip_roll = p_hip_roll
	gait.bob = p_bob
	return gait


## The four locomotion gaits, ordered slowest first.
##
## Speeds are the player's own: the run gait sits exactly on PlayerMotor's
## jog_speed and the sprint gait on its sprint_speed, so a player at full tilt is
## on a blend point rather than between two.
static func default_gaits() -> Array[HumanoidGait]:
	var gaits: Array[HumanoidGait] = []

	# Idle: weight shifting and breathing. Slow cycle, no stride.
	gaits.append(make(&"idle", 0.0, 0.0, 0.0, 0.05, 0.02, 0.10, 0.01, -0.01, 0.004, 0.0, 0.06, 2.4))

	# Walk: 1.9 m/s over a 1.55 m cycle.
	gaits.append(make(&"walk", 1.9, 1.55, 0.42, 0.55, 0.30, 0.25, 0.06, -0.03, 0.018, 0.02, 0.07))

	# Run: matches PlayerMotor.jog_speed. 3.4 m per cycle, 0.63 s.
	gaits.append(make(&"run", 5.4, 3.4, 0.85, 1.25, 0.75, 0.95, 0.12, -0.12, 0.045, 0.03, 0.09))

	# Sprint: matches PlayerMotor.sprint_speed. 4.6 m per cycle, 0.56 s.
	gaits.append(make(&"sprint", 8.2, 4.6, 1.05, 1.50, 0.95, 1.20, 0.15, -0.20, 0.060, 0.035, 0.10))

	return gaits


func speed_for_stride(stride_metres: float) -> float:
	return stride_metres / maxf(cycle, 0.0001)
