extends Node
## Global runtime configuration (autoload: `GameConfig`).
##
## Everything a player can change about how the game behaves lives here, is
## serialised to `user://settings.cfg` and is read by systems at startup. Keeping
## it in one place means the save file format and the settings UI (stage 9) can
## never drift apart.

const SAVE_PATH := "user://settings.cfg"
## Bumped whenever the meaning of a saved key changes, so old files can be
## migrated instead of silently misread.
const CONFIG_VERSION := 1

enum GraphicsProfile { AUTO, DESKTOP, MOBILE }

## Graphics profile requested by the player. The actual renderer is chosen by
## the export preset; this only drives quality options inside the game.
var graphics_profile: int = GraphicsProfile.AUTO

## Show the in-game debug overlay on start.
var show_debug_overlay := true

## Speedup applied to the match clock. 1.0 = a real minute per in-match minute.
var time_scale := 1.0

## Length of one half, in minutes.
var half_length_minutes := 45.0


func _ready() -> void:
	var error := load_settings()
	if error != OK:
		# A first run has no settings file; that is not a problem.
		print("[config] no settings loaded (%s), using defaults" % error_string(error))


func to_dict() -> Dictionary:
	return {
		"version": CONFIG_VERSION,
		"graphics_profile": graphics_profile,
		"show_debug_overlay": show_debug_overlay,
		"time_scale": time_scale,
		"half_length_minutes": half_length_minutes,
	}


func apply_dict(data: Dictionary) -> void:
	graphics_profile = int(data.get("graphics_profile", graphics_profile))
	show_debug_overlay = bool(data.get("show_debug_overlay", show_debug_overlay))
	time_scale = float(data.get("time_scale", time_scale))
	half_length_minutes = float(data.get("half_length_minutes", half_length_minutes))


func save_settings(path := SAVE_PATH) -> Error:
	var config := ConfigFile.new()
	var data := to_dict()
	for key in data:
		config.set_value("settings", key, data[key])
	return config.save(path)


func load_settings(path := SAVE_PATH) -> Error:
	var config := ConfigFile.new()
	var error := config.load(path)
	if error != OK:
		return error
	var data := {}
	for key in config.get_section_keys("settings"):
		data[key] = config.get_value("settings", key)
	apply_dict(data)
	return OK


func graphics_profile_name() -> String:
	return String(GraphicsProfile.keys()[graphics_profile])
