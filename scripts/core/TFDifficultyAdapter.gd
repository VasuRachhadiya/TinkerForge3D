extends Node
## TFDifficultyAdapter: Ethical frustration guard.
## Gently widens magnetic snap tolerance & speeds hint recharge after 2 failed Test Runs.

const FAIL_THRESHOLD: int = 2
var _consecutive_fails: Dictionary = {} # level_id -> int


func record_test_run_fail(level_id: String) -> int:
	var count: int = int(_consecutive_fails.get(level_id, 0)) + 1
	_consecutive_fails[level_id] = count
	return count


func record_success(level_id: String) -> void:
	_consecutive_fails.erase(level_id)


func get_fail_count(level_id: String) -> int:
	return int(_consecutive_fails.get(level_id, 0))


func get_snap_tolerance_multiplier(level_id: String) -> float:
	var fails: int = get_fail_count(level_id)
	if fails < FAIL_THRESHOLD:
		return 1.0
	var boost_steps: int = fails - FAIL_THRESHOLD + 1
	return minf(1.45, 1.0 + 0.15 * float(boost_steps))


func get_hint_recharge_multiplier(level_id: String) -> float:
	var fails: int = get_fail_count(level_id)
	if fails < FAIL_THRESHOLD:
		return 1.0
	var boost_steps: int = fails - FAIL_THRESHOLD + 1
	return maxf(0.50, 1.0 - 0.25 * float(boost_steps))


func reset_all() -> void:
	_consecutive_fails.clear()
