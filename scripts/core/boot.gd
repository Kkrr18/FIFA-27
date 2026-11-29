extends Node
## Startup scene (main scene of the project).
##
## Its only job is to log the build and hand control to the match. Menus will be
## inserted here in stage 9; nothing else should ever grow in this file.

const MATCH_SCENE := "res://scenes/match/match.tscn"


func _ready() -> void:
	var engine_version: String = String(Engine.get_version_info().get("string", "unknown"))
	var project_version: Variant = ProjectSettings.get_setting("application/config/version", "0.0.0")
	print("[boot] FIFA 27 v%s — Godot %s" % [str(project_version), engine_version])
	print("[boot] loading %s" % MATCH_SCENE)
	get_tree().change_scene_to_file.call_deferred(MATCH_SCENE)
