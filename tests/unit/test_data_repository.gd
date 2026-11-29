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
	assert_true(repository.players.size() >= 6, "expected a seed squad")


func test_repository_links_players_to_their_club() -> void:
	var repository := DataRepository.new()
	repository.load_all()
	var squad := repository.players_of_club("club_001")
	assert_true(squad.size() >= 3)
	for player in squad:
		assert_eq(player.club_id, "club_001")
