extends TestCase
## Match clock: running state, formatting, periods.

func test_clock_does_not_run_when_stopped() -> void:
	var clock := MatchClock.new()
	clock.advance(10.0)
	assert_almost_eq(clock.period_seconds, 0.0)


func test_clock_advances_when_running() -> void:
	var clock := MatchClock.new()
	clock.running = true
	clock.advance(5.0)
	assert_almost_eq(clock.period_seconds, 5.0)


func test_negative_delta_is_ignored() -> void:
	var clock := MatchClock.new()
	clock.running = true
	clock.advance(-5.0)
	assert_almost_eq(clock.period_seconds, 0.0)


func test_display_format() -> void:
	var clock := MatchClock.new()
	clock.running = true
	clock.advance(65.0)
	assert_eq(clock.display(), "01:05")


func test_display_includes_stoppage_time() -> void:
	var clock := MatchClock.new()
	clock.running = true
	clock.advance(30.0)
	clock.added_seconds = 45.0
	assert_eq(clock.display(), "01:15")


func test_time_scale_speeds_the_clock_up() -> void:
	var clock := MatchClock.new()
	clock.running = true
	clock.time_scale = 2.0
	clock.advance(10.0)
	assert_almost_eq(clock.period_seconds, 20.0)


func test_elapsed_spans_periods() -> void:
	var clock := MatchClock.new()
	clock.period_length = 2700.0
	clock.period = 2
	clock.period_seconds = 30.0
	assert_almost_eq(clock.elapsed(), 2730.0)


func test_period_ends_at_the_limit() -> void:
	var clock := MatchClock.new()
	clock.period_length = 10.0
	clock.running = true
	clock.advance(10.0)
	assert_true(clock.is_period_over())


func test_next_period_resets_the_period_clock() -> void:
	var clock := MatchClock.new()
	clock.period_length = 10.0
	clock.running = true
	clock.advance(12.0)
	clock.next_period()
	assert_eq(clock.period, 2)
	assert_almost_eq(clock.period_seconds, 0.0)
	assert_false(clock.running, "the clock waits for the kickoff whistle")
