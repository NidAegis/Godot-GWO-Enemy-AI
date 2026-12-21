extends SceneTree
## Supplemental diagnostic: records the existing Inspector/runtime contract.
## This intentionally verifies current behavior, not a repaired implementation.
const Manager = preload("res://addons/gwo_ai/gwo_manager.gd")
var failures: int = 0
func _initialize() -> void:
	call_deferred("_run")
func check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)
func _run() -> void:
	var manager = Manager.new()
	check(is_equal_approx(manager.rank_update_interval, 5.0), "default rank interval 5 seconds")
	manager.rank_update_interval = 0.5
	check(manager.get_p21_rank_interval_readback().is_empty(), "0.5-second property value is unsupported by runtime readback")
	manager.rank_update_interval = 1.5
	var readback: Dictionary = manager.get_p21_rank_interval_readback()
	check(readback.get("supported", false) and is_equal_approx(float(readback.get("value", 0.0)), 1.5), "1.5-second property value is readable")
	check(not manager.set_p21_rank_update_interval(2.5), "runtime setter rejects 2.5 seconds")
	check(manager.set_p21_rank_update_interval(2), "runtime setter accepts changed integer 2 seconds")
	manager.free()
	print("RANK INTERVAL DIAGNOSTIC FAILURES: ", failures)
	quit(1 if failures else 0)
