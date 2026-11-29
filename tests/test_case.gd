class_name TestCase
extends RefCounted
## Minimal assertion base class for the headless test runner.
##
## A dependency-free alternative to GUT/gdUnit: the runner in
## tools/run_tests.gd discovers scripts that extend this class and calls every
## method starting with `test_`. Nothing here depends on autoloads or on the
## scene tree, so the whole suite runs with `--headless --script`.
##
## Assertions never use GDScript's `assert()`, which is stripped from release
## builds and aborts the process instead of reporting.

var failures: Array[String] = []

var _test_name := ""


## Called by the runner before each test method.
func begin(test_name: String) -> void:
	_test_name = test_name
	failures.clear()


func failure_messages() -> Array[String]:
	return failures


func fail(message: String) -> void:
	failures.append("%s: %s" % [_test_name, message])


func assert_true(value: bool, message := "") -> void:
	if not value:
		fail("expected true. %s" % message)


func assert_false(value: bool, message := "") -> void:
	if value:
		fail("expected false. %s" % message)


func assert_eq(actual, expected, message := "") -> void:
	if actual != expected:
		fail("expected %s, got %s. %s" % [str(expected), str(actual), message])


func assert_almost_eq(actual: float, expected: float, tolerance := 0.001, message := "") -> void:
	if absf(actual - expected) > tolerance:
		fail("expected %.4f +/- %.4f, got %.4f. %s" % [expected, tolerance, actual, message])


func assert_vector_almost_eq(actual: Vector3, expected: Vector3, tolerance := 0.001, message := "") -> void:
	if actual.distance_to(expected) > tolerance:
		fail("expected %s, got %s. %s" % [str(expected), str(actual), message])
