extends SceneTree
## Headless test runner.
##
##   godot --headless --path . --script res://tools/run_tests.gd
##
## Discovers every script under tests/unit and tests/integration that extends
## TestCase, runs every method whose name starts with `test_`, and exits with a
## non-zero code if anything failed. No plugin, no addon, no editor required —
## which is what lets CI verify a change on every push.

const TEST_DIRS: Array[String] = [
	"res://tests/unit",
	"res://tests/integration",
]


func _initialize() -> void:
	var total := 0
	var failed := 0
	var recap: Array[String] = []

	print("")
	print("FIFA 27 — headless test run")
	print("")

	for dir_path in TEST_DIRS:
		for script_path in _collect_scripts(dir_path):
			var script := load(script_path) as GDScript
			if script == null:
				failed += 1
				var load_message := "%s :: could not be loaded" % script_path
				print("  LOAD      %s" % script_path)
				recap.append(load_message)
				continue

			# A script that fails to parse loads as a GDScript that cannot be
			# instantiated. Calling new() on it aborts this function, which ends
			# the run without ever reaching quit() — the job then waits for its
			# timeout instead of reporting a failure.
			if not script.can_instantiate():
				failed += 1
				var compile_message := "%s :: did not compile" % script_path
				print("  COMPILE   %s" % script_path)
				recap.append(compile_message)
				continue

			var instance: Object = script.new()
			if instance == null:
				failed += 1
				var create_message := "%s :: could not be instantiated" % script_path
				print("  CREATE    %s" % script_path)
				recap.append(create_message)
				continue

			for method in instance.get_method_list():
				var method_name: String = String(method.get("name", ""))
				if not method_name.begins_with("test_"):
					continue

				total += 1
				instance.call("begin", method_name)
				instance.call(method_name)

				var messages: Array = []
				messages.assign(instance.call("failure_messages"))

				if messages.is_empty():
					print("  ok        %s :: %s" % [script_path.get_file(), method_name])
				else:
					failed += 1
					for message in messages:
						print("  FAILED    %s :: %s" % [script_path.get_file(), message])
						recap.append("%s :: %s" % [script_path.get_file(), message])

	print("")
	print("%d test(s), %d failure(s)" % [total, failed])

	# Recapped at the end so the failures are always the last thing in the log,
	# whatever cut the CI output was taken from.
	if not recap.is_empty():
		print("")
		print("FAILURES")
		for line in recap:
			print("  - %s" % line)

	print("")
	quit(1 if failed > 0 else 0)


func _collect_scripts(dir_path: String) -> Array[String]:
	var result: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		print("  SKIP      %s (not found)" % dir_path)
		return result

	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if not dir.current_is_dir() and entry.ends_with(".gd"):
			result.append(dir_path.path_join(entry))
		entry = dir.get_next()
	dir.list_dir_end()

	result.sort()
	return result
