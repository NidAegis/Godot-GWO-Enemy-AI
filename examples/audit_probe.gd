extends SceneTree
var failures: int = 0
var checks: int = 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, name: String) -> void:
	checks += 1
	if ok:
		print("PASS: ", name)
	else:
		failures += 1
		push_error("FAIL: " + name)
func run() -> void:
	for scene_path: String in ["existing_host_example", "fixed_hit_host_example"]:
		var scene: PackedScene = load("res://addons/gwo_host_presets/examples/" + scene_path + ".tscn")
		var host: Node = scene.instantiate()
		root.add_child(host)
		var rig: Node = host.get_node("AI")
		for frame: int in range(12):
			await physics_frame
		var status: Dictionary = rig.call("get_wiring_status")
		check(status.get("state") == "READY" and int(status.get("spawn", {}).get("initial_spawned", 0)) == 4, scene_path + " READY and four initial enemies")
		var mgr: Node = rig.get_node("GWOManager")
		check(int(mgr.call("p21_n05_registered_count")) == 4, scene_path + " registry 4")
		var controls: Node = rig.get_node("HostControls")
		var inv: Node = controls.get("invincibility_controller")
		var spawn: Node = controls.get("spawn_controller")
		inv.call("request_enabled", true)
		var before: int = host.get("health")
		rig.call("try_damage", 1)
		check(int(host.get("health")) == before, scene_path + " gate ON preserves HP")
		inv.call("request_enabled", false)
		host.set("hurt_left", 0.0)
		rig.call("try_damage", 1)
		check(int(host.get("health")) == before - 1, scene_path + " gate OFF invokes real HP callback")
		var killed: int = rig.call("kill_enemies_in_radius", Vector2.ZERO, 10000.0)
		for frame: int in range(3):
			await process_frame
		check(killed == 4 and int(host.get("kills")) == 4 and int(mgr.call("p21_n05_registered_count")) == 0, scene_path + " true death removes registry and updates kills")
		rig.call("stop_gameplay")
		await process_frame
		var spawn_status: Dictionary = spawn.call("get_status")
		check(not bool(spawn_status.get("enabled", true)) and not bool(spawn_status.get("timer_running", true)) and rig.call("get_wiring_status").get("state") == "STOPPED", scene_path + " stop disables schedule")
		host.queue_free()
		await process_frame
		await process_frame
	print("AUDIT PROBE CHECKS=", checks, " FAILURES=", failures)
	quit(1 if failures else 0)
