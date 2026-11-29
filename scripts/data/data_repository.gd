class_name DataRepository
extends RefCounted
## Loads clubs and players from JSON into typed Resources.
##
## JSON is the interchange format, Resources are what the game uses. That keeps
## the content files readable and diffable, and keeps gameplay free of string
## keys. Errors are collected instead of pushed, so a bad content file can be
## reported by the editor or by CI rather than crashing a match.
##
## Note for stage 12: exported builds need the JSON files listed as export
## resources. Until then the repository is only used from the editor and CI.

const CLUBS_DIR := "res://data/clubs"
const PLAYERS_DIR := "res://data/players"

## Loaded directly rather than through the global class names: this script is
## compiled early, and in that context `PlayerProfile.from_dict(...)` resolves to
## a plain GDScript object and fails at runtime. A preloaded script with an
## instance call is unambiguous.
const PlayerProfileScript := preload("res://scripts/data/player_profile.gd")
const ClubProfileScript := preload("res://scripts/data/club_profile.gd")

var clubs: Dictionary = {}
var players: Dictionary = {}
var errors: Array[String] = []


## Load every content file. Returns the list of problems found (empty = success).
func load_all() -> Array[String]:
	clubs.clear()
	players.clear()
	errors.clear()
	_load_clubs(CLUBS_DIR)
	_load_players(PLAYERS_DIR)
	return errors


func club(id: String) -> ClubProfile:
	return clubs.get(id) as ClubProfile


func player(id: String) -> PlayerProfile:
	return players.get(id) as PlayerProfile


## Every player whose club_id matches, ordered by position group then name so
## the result is stable for tests and for the team sheet screen.
func players_of_club(club_id: String) -> Array[PlayerProfile]:
	var squad: Array[PlayerProfile] = []
	for player in players.values():
		if player.club_id == club_id:
			squad.append(player)
	squad.sort_custom(func(a: PlayerProfile, b: PlayerProfile) -> bool:
		if a.position == b.position:
			return a.display_name < b.display_name
		return a.position < b.position
	)
	return squad


func _load_clubs(dir_path: String) -> void:
	for path in _json_files(dir_path):
		var data := _read_json(path)
		if data.is_empty():
			continue
		var club = ClubProfileScript.new()
		club.apply_dict(data)
		if String(club.id).is_empty():
			errors.append("%s: club has no id" % path)
			continue
		clubs[club.id] = club


func _load_players(dir_path: String) -> void:
	for path in _json_files(dir_path):
		var data := _read_json(path)
		if data.is_empty():
			continue
		var player = PlayerProfileScript.new()
		player.apply_dict(data)
		if String(player.id).is_empty():
			errors.append("%s: player has no id" % path)
			continue
		players[player.id] = player


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		errors.append("%s: file not found" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		errors.append("%s: cannot open (%s)" % [path, error_string(FileAccess.get_open_error())])
		return {}
	var text := file.get_as_text()
	file.close()

	var parsed = JSON.parse_string(text)
	if parsed == null:
		errors.append("%s: invalid JSON" % path)
		return {}
	if not parsed is Dictionary:
		errors.append("%s: expected a JSON object" % path)
		return {}
	return parsed


func _json_files(dir_path: String) -> Array[String]:
	var result: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		errors.append("%s: directory not found" % dir_path)
		return result
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if not dir.current_is_dir() and entry.ends_with(".json"):
			result.append(dir_path.path_join(entry))
		entry = dir.get_next()
	dir.list_dir_end()
	result.sort()
	return result
