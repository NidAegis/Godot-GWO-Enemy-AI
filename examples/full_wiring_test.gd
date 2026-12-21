extends SceneTree
## R6 automated acceptance candidate. Runs the actual clean Host scene and its collision signal.
## Run after Godot editor import; not executed in the delivery environment.
const HostScene = preload("res://examples/clean_host/gwo_example_main.tscn")
const DefaultScene = preload("res://addons/gwo_ai_defaults/gwo_defaults.tscn")
const EnemyScene = preload("res://examples/clean_host/gwo_example_enemy.tscn")
const VelocityPort = preload("res://addons/gwo_ai_defaults/default_player_velocity.gd")
var failures: int = 0

class InvalidVelocityPlayer:
	extends Area2D
	func get_world_position() -> Vector2:
		return global_position
	func get_current_velocity() -> String:
		return "not velocity"
	func hit(_body: Node2D) -> void:
		pass

class ReferenceVelocityPlayer:
	extends Area2D
	func get_current_velocity() -> Vector2:
		return Vector2(73, -19)

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	if value:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	# Original P26 supplies an explicit velocity callback. It must win over sampling.
	var reference = ReferenceVelocityPlayer.new()
	root.add_child(reference)
	var reference_sampler = VelocityPort.new()
	reference_sampler.reset_sample(reference)
	reference.global_position += Vector2(100, 0)
	reference_sampler.sample(reference, 0.1)
	check(VelocityPort.source(reference, reference_sampler) == "host_callback", "original P26 callback takes precedence")
	check(VelocityPort.read(reference, reference_sampler) == Vector2(73, -19), "original P26 callback value preserved despite divergent sampler")
	reference.queue_free()
	var invalid_host = Node2D.new()
	root.add_child(invalid_host)
	var invalid_player = InvalidVelocityPlayer.new()
	invalid_host.add_child(invalid_player)
	var invalid_runtime = DefaultScene.instantiate()
	invalid_host.add_child(invalid_runtime)
	check(not invalid_runtime.configure_full(invalid_player, EnemyScene, invalid_host, &"hit"), "reject invalid explicit Area2D velocity")
	check(not invalid_runtime.start_round(), "rejected wiring cannot start")
	invalid_host.queue_free()
	for i in range(4):
		await process_frame
	var host = HostScene.instantiate()
	root.add_child(host)
	var runtime = host.get_node("GWODefaults")
	var player = host.get_node("Player")
	var report: Dictionary = runtime.get_wiring_report()
	check(bool(report.get("configured", false)) and bool(report.get("full_route", false)), "clean Host full wiring")
	check(bool(report.get("prediction_input_valid", false)), "prediction input")
	check(report.get("prediction_source") == "position_sample", "Area2D without callback uses sampler")
	check(not player.has_method("get_current_velocity"), "no Host velocity implementation")
	check(bool(report.get("invincibility_installed", false)), "invincibility installed")
	runtime.stop_round()
	check(runtime.start_round(false), "manual test round")
	# Unit-level sampler assertion, independent of frame order in headless test.
	var sampler = VelocityPort.new()
	sampler.reset_sample(player)
	var original_position: Vector2 = player.global_position
	player.global_position += Vector2(10, 0)
	sampler.sample(player, 0.1)
	check(VelocityPort.read(player, sampler) == Vector2(100, 0), "sample actual world displacement / delta")
	player.global_position = original_position
	runtime.reset_player_prediction()
	check(runtime.get_wiring_report().get("prediction_velocity") == Vector2.ZERO, "teleport reset clears sample")
	# Drive the actual demo Player through its existing input; no velocity code in Host.
	Input.action_press(&"ui_right")
	for i in range(5):
		await physics_frame
		await process_frame
	var moved_velocity: Variant = runtime.get_wiring_report().get("prediction_velocity")
	check(typeof(moved_velocity) == TYPE_VECTOR2 and moved_velocity.x > 0.0, "real Player movement produces positive sampled velocity")
	Input.action_release(&"ui_right")
	check(runtime.spawn_one_at(player.global_position + Vector2(0, 300)), "spawn distant prediction consumer")
	var movers: Array = runtime.get_enemies()
	if not movers.is_empty():
		var mover = movers[0]
		check(mover.get_player_velocity() == moved_velocity, "real enemy reads same nonzero sample")
		check(mover.get_player_target_position().is_equal_approx(player.global_position + moved_velocity * mover.prediction_time), "Prediction ON consumes sampled velocity")
		check(runtime.request_p20_behavior_toggle("prediction"), "Prediction OFF request")
		check(mover.get_player_target_position().is_equal_approx(player.global_position), "Prediction OFF consumes actual position")
		check(runtime.request_p20_behavior_toggle("prediction"), "restore Prediction ON")
	else:
		check(false, "distant enemy missing")
	runtime.reset_round()
	for i in range(10):
		await process_frame
	check(runtime.start_round(false), "start fresh collision round")
	# Controller is intentionally touched by QA only, not by Host wiring.
	runtime.invincibility_controller.request_enabled(true)
	check(runtime.spawn_one_at(player.global_position), "spawn overlapping player with immunity ON")
	var enemies: Array = runtime.get_enemies()
	if not enemies.is_empty():
		check(enemies[0].player_velocity_sampler != null, "enemy receives shared sampler")
		check(enemies[0].get_player_velocity() == runtime.get_wiring_report().get("prediction_velocity"), "enemy consumes same velocity as report")
	else:
		check(false, "enemy missing")
	for i in range(10):
		await physics_frame
		await process_frame
	check(player.visible, "actual collision while ON leaves player alive")
	check(int(runtime.get_wiring_report().get("hit_guard_calls", 0)) > 0, "real death handler reached guard")
	runtime.reset_round()
	for i in range(10):
		await process_frame
	check(runtime.get_enemies().is_empty(), "reset clears enemies")
	check(runtime.start_round(false), "second manual round")
	runtime.invincibility_controller.request_enabled(false)
	var before: int = int(runtime.get_wiring_report().get("hit_guard_calls", 0))
	check(runtime.spawn_one_at(player.global_position), "fresh collision with immunity OFF")
	for i in range(10):
		await physics_frame
		await process_frame
	check(not player.visible, "actual collision while OFF kills player")
	check(int(runtime.get_wiring_report().get("hit_guard_calls", 0)) > before, "OFF reached guard")
	check(not bool(runtime.get_wiring_report().get("round_active", true)), "death stopped round")
	print("FULL WIRING FAILURES: ", failures)
	quit(0 if failures == 0 else 1)
