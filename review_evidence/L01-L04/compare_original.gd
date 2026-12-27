extends SceneTree
const LEVELS = ["res://levels/L01_full.tscn","res://levels/L02_direct.tscn","res://levels/L03_no_formal.tscn","res://levels/L04_no_slots.tscn"]
const SEEDS = [101,102,103,104,105]
const TIMES = [5.0,10.0,15.0,20.0]
var output: FileAccess

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	output = FileAccess.open("/tmp/gwo_stage1/raw_positions.csv", FileAccess.WRITE)
	output.store_line("level,seed,time_s,elapsed_s,enemy_id,rank,enemy_x,enemy_y,player_x,player_y,branch,formal_blended,slot_mode")
	for trial_seed in SEEDS:
		for li in LEVELS.size():
			seed(trial_seed)
			change_scene_to_file(LEVELS[li])
			await process_frame
			while not is_instance_valid(current_scene) or not bool(current_scene.get("_demo_ready")):
				await physics_frame
			var host := current_scene
			var player := host.get_node("Player") as Node2D
			var provider := host.get_node("GWOHostProvider")
			var snap: Dictionary = provider.call("get_state_snapshot")
			if get_nodes_in_group("enemies").size() != 8 or snap["move_speed"] != 225.0 or snap["rank_interval"] != 10.0:
				push_error("Unexpected initial conditions"); quit(1); return
			var origin := player.global_position
			for sample_time in TIMES:
				while float(host.get("_elapsed")) + 0.00001 < sample_time:
					await physics_frame
				if get_nodes_in_group("enemies").size() != 8 or player.global_position.distance_to(origin) > 0.001 or not host.call("get_invincibility_enabled"):
					push_error("Invalid comparison state"); quit(1); return
				var enemies := get_nodes_in_group("enemies")
				for i in enemies.size():
					var enemy := enemies[i] as Node2D
					var decision: Dictionary = enemy.get("_last_choice")
					output.store_line("%d,%d,%.1f,%.6f,%d,%s,%.6f,%.6f,%.6f,%.6f,%s,%s,%s" % [li + 1, trial_seed, sample_time, float(host.get("_elapsed")), i, enemy.get("_rank"), enemy.global_position.x, enemy.global_position.y, player.global_position.x, player.global_position.y, decision.get("branch",""), decision.get("blended",false), decision.get("slot_mode","")])
			print("[COMPARE PASS] L0%d seed=%d" % [li+1,trial_seed])
	output.close()
	quit(0)
