class_name PlayerAttributes
extends Resource
## The six numbers that define how a player plays.
##
## Stored as a Resource so the editor can show and edit it, and so a future
## database can swap JSON for another source without touching gameplay. Values
## are 1..99, matching the scale football games use.

@export_range(1, 99) var pace := 50
@export_range(1, 99) var shooting := 50
@export_range(1, 99) var passing := 50
@export_range(1, 99) var dribbling := 50
@export_range(1, 99) var defending := 50
@export_range(1, 99) var physical := 50


static func from_dict(data: Dictionary) -> PlayerAttributes:
	var attributes := PlayerAttributes.new()
	attributes.pace = _read(data, "pace")
	attributes.shooting = _read(data, "shooting")
	attributes.passing = _read(data, "passing")
	attributes.dribbling = _read(data, "dribbling")
	attributes.defending = _read(data, "defending")
	attributes.physical = _read(data, "physical")
	return attributes


func to_dict() -> Dictionary:
	return {
		"pace": pace,
		"shooting": shooting,
		"passing": passing,
		"dribbling": dribbling,
		"defending": defending,
		"physical": physical,
	}


func average_rating() -> int:
	var total := pace + shooting + passing + dribbling + defending + physical
	return int(round(float(total) / 6.0))


static func _read(data: Dictionary, key: String) -> int:
	return clampi(int(data.get(key, 50)), 1, 99)
