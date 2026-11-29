extends TestCase
## Saving and loading settings, the requirement "the game can persist and restore
## its configuration". Uses the script directly so it works without autoloads.

const TEST_PATH := "user://test_settings.cfg"


func test_settings_round_trip() -> void:
	var script := load("res://scripts/core/game_config.gd") as GDScript
	assert_true(script != null, "game_config.gd did not load")
	if script == null:
		return

	var config: Object = script.new()
	config.set("half_length_minutes", 30.0)
	config.set("show_debug_overlay", false)
	config.set("graphics_profile", 2)

	var save_error: int = int(config.call("save_settings", TEST_PATH))
	assert_eq(save_error, OK, "saving settings failed")

	var reloaded: Object = script.new()
	var load_error: int = int(reloaded.call("load_settings", TEST_PATH))
	assert_eq(load_error, OK, "loading settings failed")
	assert_almost_eq(float(reloaded.get("half_length_minutes")), 30.0)
	assert_false(bool(reloaded.get("show_debug_overlay")))
	assert_eq(int(reloaded.get("graphics_profile")), 2)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	config.free()
	reloaded.free()


func test_missing_settings_file_is_reported_not_crashing() -> void:
	var script := load("res://scripts/core/game_config.gd") as GDScript
	var config: Object = script.new()
	var error: int = int(config.call("load_settings", "user://definitely_missing.cfg"))
	assert_true(error != OK, "a missing file must return an error instead of succeeding")
	config.free()
