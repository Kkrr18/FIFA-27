extends TestCase
## Content pipeline: JSON in, typed Resources out.

func test_player_profile_from_dict() -> void:
	var data := {
		"id": "player_001",
		"name": "Test Player",
		"club_id": "club_001",
		"position": "ST",
		"overall": 89,
		"attributes": {
			"pace": 91, "shooting": 88, "passing": 82,
			"dribbling": 90, "defending": 40, "physical": 78,
		},
		"preferred_foot": "right",
	}
	var profile := PlayerProfile.from_dict(data)
	assert_eq(profile.id, "player_001")
	assert_eq(profile.display_name, "Test Player")
	assert_eq(profile.position, "ST")
	assert_eq(profile.overall, 89)
	assert_eq(profile.attributes.pace, 91)
	assert_eq(profile.preferred_foot, PlayerProfile.Foot.RIGHT)


func test_left_foot_is_parsed() -> void:
	var profile := PlayerProfile.from_dict({"id": "x", "preferred_foot": "left"})
	assert_eq(profile.preferred_foot, PlayerProfile.Foot.LEFT)


func test_missing_data_falls_back_to_defaults() -> void:
	var profile := PlayerProfile.from_dict({"id": "x", "name": "y"})
	assert_eq(profile.attributes.pace, 50)
	assert_eq(profile.overall, 50)


func test_attributes_are_clamped() -> void:
	var profile := PlayerProfile.from_dict({"id": "x", "attributes": {"pace": 250, "shooting": -5}})
	assert_eq(profile.attributes.pace, 99)
	assert_eq(profile.attributes.shooting, 1)


func test_round_trip_preserves_the_player() -> void:
	var original := PlayerProfile.from_dict({
		"id": "player_009",
		"name": "Round Trip",
		"club_id": "club_002",
		"position": "CM",
		"preferred_foot": "left",
		"attributes": {"pace": 70, "shooting": 71, "passing": 72, "dribbling": 73, "defending": 74, "physical": 75},
	})
	var restored := PlayerProfile.from_dict(original.to_dict())
	assert_eq(restored.id, original.id)
	assert_eq(restored.display_name, original.display_name)
	assert_eq(restored.preferred_foot, original.preferred_foot)
	assert_eq(restored.attributes.dribbling, original.attributes.dribbling)
	assert_eq(restored.overall, original.overall)


func test_club_colours_are_parsed() -> void:
	var club := ClubProfile.from_dict({
		"id": "club_001",
		"name": "Test Club",
		"primary_color": "#1b2f6b",
	})
	# 0x1b = 27, 27 / 255 = 0.10588
	assert_almost_eq(club.primary_color.r, 0.1059, 0.01)
	assert_eq(club.id, "club_001")


func test_repository_loads_the_shipped_content_without_errors() -> void:
	var repository := DataRepository.new()
	var errors := repository.load_all()
	assert_eq(errors.size(), 0, str(errors))
	assert_true(repository.clubs.size() >= 2, "expected at least two clubs")
	assert_true(
		repository.players.size() >= 6,
		"expected a seed squad, got %d players and %d clubs. errors: %s trace: %s" % [
			repository.players.size(), repository.clubs.size(), str(errors), str(repository.trace)
		]
	)


func test_repository_links_players_to_their_club() -> void:
	var repository := DataRepository.new()
	repository.load_all()
	var squad := repository.players_of_club("club_001")
	assert_true(squad.size() >= 3, "club_001 has %d players" % squad.size())
	for player in squad:
		assert_eq(player.club_id, "club_001")


func test_every_content_script_compiles() -> void:
	# A script that does not compile makes every call on its class fail with
	# "Nonexistent function ... in base 'GDScript'", which reads like a missing
	# method. `can_instantiate()` says whether it compiled, so a broken content
	# script reports itself instead of blaming the caller.
	for path in [
		"res://scripts/data/player_attributes.gd",
		"res://scripts/data/player_profile.gd",
		"res://scripts/data/club_profile.gd",
		"res://scripts/data/data_repository.gd",
	]:
		var script := load(path) as GDScript
		assert_true(script != null, "%s did not load" % path)
		if script != null:
			assert_true(script.can_instantiate(), "%s did not compile" % path)


# --- Content pipeline diagnostics -------------------------------------------
#
# These exist because the repository once loaded no players and reported no
# errors, which is indistinguishable from success. Each step of the pipeline gets
# its own check so a failure names the broken link instead of the whole chain.

func test_player_directory_lists_its_files() -> void:
	var dir := DirAccess.open("res://data/players")
	assert_true(dir != null, "cannot open res://data/players")
	if dir == null:
		return
	var count := 0
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if entry.ends_with(".json"):
			count += 1
		entry = dir.get_next()
	dir.list_dir_end()
	assert_true(count >= 6, "found %d json files in res://data/players" % count)


func test_a_shipped_player_file_parses_into_a_profile() -> void:
	var path := "res://data/players/player_001.json"
	assert_true(FileAccess.file_exists(path), "%s does not exist" % path)
	var file := FileAccess.open(path, FileAccess.READ)
	assert_true(file != null, "cannot open %s" % path)
	if file == null:
		return
	var text := file.get_as_text()
	file.close()
	var parsed = JSON.parse_string(text)
	assert_true(parsed is Dictionary, "%s did not parse to a dictionary" % path)
	if not parsed is Dictionary:
		return
	var profile := PlayerProfile.from_dict(parsed)
	assert_eq(profile.id, "player_001")
	assert_eq(profile.attributes.pace, 52)


func test_a_profile_script_can_be_loaded_and_filled_by_path() -> void:
	# Exactly what DataRepository does: load the script by path, build an
	# instance, fill it from decoded JSON.
	var script := load("res://scripts/data/player_profile.gd") as GDScript
	assert_true(script != null, "player_profile.gd did not load as a GDScript")
	if script == null:
		return
	var instance = script.new()
	assert_true(instance != null, "could not instantiate a PlayerProfile")
	if instance == null:
		return
	instance.apply_dict({"id": "probe", "attributes": {"pace": 80}})
	assert_eq(String(instance.id), "probe")
	assert_eq(int(instance.attributes.pace), 80)


func test_attributes_built_from_json_keep_their_resource_type() -> void:
	# A type mismatch here does not raise an error a caller can catch: it aborts
	# the calling function, which is how the repository once loaded zero players
	# and reported zero errors.
	var profile := PlayerProfile.new()
	profile.apply_dict({"id": "probe", "attributes": {"pace": 80}})
	assert_true(profile.attributes is PlayerAttributes, "attributes are not a PlayerAttributes resource")
	assert_true(profile.attributes is Resource, "attributes must be a Resource")
	# One attribute at 80, the other five at the 50 default: (80 + 250) / 6 = 55.
	assert_eq(profile.attributes.average_rating(), 55, "the other attributes fall back to 50")
