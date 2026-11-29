class_name ClubProfile
extends Resource
## A club: identity and kit colours. Squad and staff lists arrive in stage 10.

@export var id := ""
@export var display_name := ""
@export var short_name := ""
@export var primary_color := Color.WHITE
@export var secondary_color := Color.BLACK
@export var city := ""
@export var stadium_id := ""


static func from_dict(data: Dictionary) -> ClubProfile:
	var club := ClubProfile.new()
	club.apply_dict(data)
	return club


## Fill this club from a decoded JSON object.
func apply_dict(data: Dictionary) -> void:
	id = String(data.get("id", ""))
	display_name = String(data.get("name", ""))
	short_name = String(data.get("short_name", ""))
	primary_color = Color.from_string(String(data.get("primary_color", "#ffffff")), Color.WHITE)
	secondary_color = Color.from_string(String(data.get("secondary_color", "#000000")), Color.BLACK)
	city = String(data.get("city", ""))
	stadium_id = String(data.get("stadium_id", ""))


func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": display_name,
		"short_name": short_name,
		"primary_color": "#" + primary_color.to_html(false),
		"secondary_color": "#" + secondary_color.to_html(false),
		"city": city,
		"stadium_id": stadium_id,
	}
