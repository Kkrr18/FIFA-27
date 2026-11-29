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

## Loaded by path at runtime rather than through the global class names: this
## script is compiled early, and in that context a static call through a class
## name resolves to a bare GDScript object and fails at runtime. Loading the
## script and calling an instance method has no such ambiguity.
const PLAYER_PROFILE_PATH := "res://scripts/data/player_profile.gd"
const CLUB_PROFILE_PATH := "res://scripts/data/club_profile.gd"

var clubs: Dictionary = {}
var players: Dictionary = {}
var errors: Array[String] = []
## Every step the last load took, in order. A loader that aborts says where it
## stopped, which is what a silent empty result otherwise hides.
var trace: Array[String] = []


## Load every content file. Returns the list of problems found (empty = success).
func load_all() -> Array[String]:
	clubs.clear()
	players.clear()
	errors.clear()
	trace.clear()
	_load_directory(CLUBS_DIR, CLUB_PROFILE_PATH, clubs)
	_load_directory(PLAYERS_DIR, PLAYER_PROFILE_PATH, players)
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


## Load every JSON file in `dir_path` into `target`, keyed by the resource's id.
##
## Clubs and players go through the same function on purpose: two near-identical
## loaders is how they drifted apart in the first place, and one of them quietly
## loading nothing while reporting no errors is exactly the defect this replaced.
func _load_directory(dir_path: String, script_path: String, target: Dictionary) -> void:
	var script := _profile_script(script_path)
	if script == null:
		return
	var files := _json_files(dir_path)
	trace.append("%s: %d file(s)" % [dir_path, files.size()])
	if files.is_empty():
		errors.append("%s: no content files found" % dir_path)
		return
	for path in files:
		# Traced step by step: a runtime error aborts only the current function,
		# so the caller keeps going with an empty result that looks like success.
		# These markers survive the abort and say exactly where it happened.
		trace.append("  reading %s" % path.get_file())
		var data := _read_json(path)
		if data.is_empty():
			errors.append("%s: empty or unreadable content" % path)
			continue
		trace.append("  building %s" % path.get_file())
		var profile = script.new()
		if profile == null:
			errors.append("%s: could not build a resource" % path)
			continue
		trace.append("  filling %s" % path.get_file())
		profile.apply_dict(data)
		var profile_id := String(profile.id)
		if profile_id.is_empty():
			errors.append("%s: missing id" % path)
			continue
		target[profile_id] = profile
		trace.append("  %s -> %s" % [path.get_file(), profile_id])


## Load a profile script by path, recording a readable error if it fails, so a
## broken content pipeline reports itself instead of silently loading nothing.
func _profile_script(path: String) -> GDScript:
	var script := load(path) as GDScript
	if script == null:
		errors.append("%s: could not be loaded" % path)
	return script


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
