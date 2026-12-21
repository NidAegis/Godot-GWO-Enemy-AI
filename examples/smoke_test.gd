extends SceneTree
## Optional headless smoke test. Run in a project with all bundled addons.
const DefaultScene = preload("res://addons/gwo_ai_defaults/gwo_defaults.tscn")
const EnemyScript = preload("res://addons/gwo_ai_defaults/default_enemy.gd")
const GateScript = preload("res://addons/gwo_ai_defaults/default_hit_gate.gd")

class SmokePlayer:
	extends Node2D
	func get_world_position() -> Vector2:
		return global_position
	func get_current_velocity() -> Vector2:
		return Vector2.ZERO

var failures: int = 0

func _initialize():
	call_deferred("_run")

func check(value: bool, label: String):
	if not value:
		failures += 1
		push_error("FAIL: " + label)
	else:
		print("PASS: " + label)

func _run():
	var host = Node.new()
	root.add_child(host)
	var player = SmokePlayer.new()
	player.position = Vector2(900, 475)
	host.add_child(player)
	var template = RigidBody2D.new()
	template.set_script(EnemyScript)
	template.gravity_scale = 0.0
	var collision = CollisionShape2D.new()
	var shape = CircleShape2D.new()
	shape.radius = 8.0
	collision.shape = shape
	template.add_child(collision)
	collision.owner = template
	var packed = PackedScene.new()
	check(packed.pack(template) == OK, "pack enemy scene")
	template.free()
	var runtime = DefaultScene.instantiate()
	host.add_child(runtime)
	runtime.gwo_manager.max_mob_count = 5
	var gate = GateScript.new()
	gate.bind_consumer("smoke test state only")
	check(runtime.configure(player, packed, host, Callable(), gate), "configure")
	check(runtime.start_round(false), "manual round")
	check(not runtime.spawn_one_at(Vector2(INF, 0)), "reject non-finite world position")
	check(runtime.spawn_one_at(Vector2(850, 400)), "manual spawn at position")
	var manual_enemy = runtime.get_enemies()[0] if not runtime.get_enemies().is_empty() else null
	if is_instance_valid(manual_enemy):
		check(manual_enemy.global_position.is_equal_approx(Vector2(850, 400)), "manual position")
		check(runtime.despawn_enemy(manual_enemy), "non-combat removal")
	else:
		check(false, "manual enemy missing")
	for i in range(12):
		await process_frame
	check(runtime.get_enemies().is_empty(), "manual removal settled")
	for i in range(5):
		check(runtime.spawn_one(), "spawn " + str(i + 1))
	check(not runtime.spawn_one(), "cap rejects sixth")
	var existing = runtime.gwo_manager.get_valid_mobs()[0] if runtime.gwo_manager.get_current_mob_count() > 0 else null
	if is_instance_valid(existing):
		var initial_delay: float = existing.start_delay
		check(runtime.request_p21_numeric_step("enemy_start_delay", 1), "N03 step")
		check(is_equal_approx(existing.start_delay, initial_delay), "N03 existing enemy unchanged")
	else:
		check(false, "N03 existing enemy unavailable")
	await process_frame
	await process_frame
	var ranks: Dictionary = runtime.get_gwo_runtime_readback()["rank_counts"]
	check(ranks["Alpha"] == 1 and ranks["Beta"] == 1 and ranks["Delta"] == 1 and ranks["Omega"] == 2, "core ranks")
	check(runtime.request_gwo_mode_toggle(), "Direct toggle")
	check(runtime.request_p21_numeric_step("max_mob_count", -1), "N05 request")
	for i in range(12):
		await process_frame
	var cap: Dictionary = runtime.get_p21_numeric_readback("max_mob_count")
	check(bool(cap.get("supported", false)) and int(cap.get("value", -1)) == 4 and not bool(cap.get("pending", true)), "N05 settle")
	check(runtime.request_gwo_mode_toggle(), "GWO toggle")
	ranks = runtime.get_gwo_runtime_readback()["rank_counts"]
	check(ranks["Alpha"] == 1 and ranks["Beta"] == 1 and ranks["Delta"] == 1 and ranks["Omega"] == 1, "leader counts after trim")
	runtime.invincibility_controller.request_enabled(true)
	check(gate.blocks_hit(), "gate readback ON (not collision test)")
	runtime.invincibility_controller.request_enabled(false)
	check(not gate.blocks_hit(), "gate readback OFF")
	var victim = runtime.get_enemies()[0] if not runtime.get_enemies().is_empty() else null
	check(is_instance_valid(victim) and runtime.kill_enemy(victim), "true death public wiring")
	for i in range(12):
		await process_frame
	check(runtime.get_enemies().size() == 3, "true death removed one enemy")
	runtime.reset_round()
	for i in range(12):
		await process_frame
	check(runtime.gwo_manager.get_current_mob_count() == 0 and runtime.gwo_addon_manager.p21_n05_registered_count() == 0 and runtime.gwo_bridge.p21_n05_mapping_count() == 0, "reset settled")
	print("SMOKE FAILURES: ", failures)
	quit(0 if failures == 0 else 1)
