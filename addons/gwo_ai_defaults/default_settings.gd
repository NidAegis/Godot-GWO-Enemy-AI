extends Node


class GWOGuideDrawerLocal:
	extends Node2D

	var manager: Node = null


	func _process(_delta):
		queue_redraw()


	func _draw():
		if manager == null:
			return

		if not is_instance_valid(manager):
			return

		var show_guide = manager.get("show_surround_guide")
		var show_radius: bool = bool(manager.get("show_separation_radius_visuals"))
		if (show_guide == null or not bool(show_guide)) and not show_radius:
			return

		if not manager.has_method("get_player_node"):
			return

		var player = manager.get_player_node()
		if player == null:
			return

		if not is_instance_valid(player):
			return

		var center = to_local(player.global_position)
		var omega_slot_radius = float(manager.get("omega_slot_radius"))

		# Simple guide: only show the Omega Slot Radius circle.
		# This keeps F9 Guide easy to explain during the presentation.
		if bool(show_guide):
			draw_arc(center, omega_slot_radius, 0.0, TAU, 96, Color(1.0, 0.92, 0.55, 0.72), 2.5)

		# Separation guide: draw each enemy's separation radius.
		# This is more accurate than drawing the radius around the player,
		# because Separation Radius is checked between enemies.
		if show_radius:
			var separation_radius = float(manager.get("separation_radius"))
			if separation_radius > 0.0 and manager.has_method("get_valid_mobs"):
				var mobs = manager.get_valid_mobs()
				for mob in mobs:
					if mob == null:
						continue
					if not is_instance_valid(mob):
						continue
					if mob.is_queued_for_deletion():
						continue

					var mob_center = to_local(mob.global_position)
					draw_arc(mob_center, separation_radius, 0.0, TAU, 48, Color(0.95, 1.0, 1.0, 0.22), 1.2)


@export_group("GWO Basic Settings")
@export_enum("GWO", "Direct Chase") var ai_mode: String = "GWO"
@export var show_debug_label: bool = true
@export var show_surround_guide: bool = true
@export var show_separation_radius_visuals: bool = false
var rank_update_interval: float = 5.0 # Core readback mirror only
@export var enemy_start_delay: float = 1.0
@export var mob_move_speed: float = 1000.0
@export var surround_distance: float = 300.0
@export_range(3, 30, 1) var max_mob_count: int = 10

@export_group("Prediction Settings")
@export var use_player_prediction: bool = true
@export var prediction_time: float = 0.45

@export_group("Formal GWO Settings")
@export var use_formal_gwo_for_omega: bool = true
@export var gwo_target_blend: float = 0.3

@export_group("Separation Settings")
@export var enable_separation: bool = true
@export var separation_radius: float = 80.0
@export var separation_strength: float = 5.0

@export_group("Omega Slot Settings")
@export var enable_omega_slots: bool = true
@export var omega_slot_radius: float = 220.0
@export var omega_slot_gwo_blend: float = 0.6

var guide_drawer: Node2D = null
var _player: Node2D = null

func _ready():
	create_surround_guide()

func bind_player(player: Node2D) -> void:
	_player = player

func get_player_node() -> Node2D:
	return _player if is_instance_valid(_player) else null

func register_mob(mob: Node):
	if mob == null:
		return

	if not is_instance_valid(mob):
		return

	if not mob.is_in_group(&"gwo_default_mobs"):
		mob.add_to_group(&"gwo_default_mobs")

	var player = get_player_node()

	if player != null and is_instance_valid(player):
		if mob.has_method("set_target"):
			mob.set_target(player)

	apply_gwo_settings_to_mob(mob)

	update_wolf_ranks()

func toggle_ai_mode():
	if ai_mode == "GWO":
		ai_mode = "Direct Chase"
	else:
		ai_mode = "GWO"

func apply_settings_to_all_mobs():
	var mobs = get_valid_mobs()

	for mob in mobs:
		apply_gwo_settings_to_mob(mob)

func create_surround_guide():
	guide_drawer = GWOGuideDrawerLocal.new()
	guide_drawer.name = "GWOSurroundGuide"
	guide_drawer.z_index = 100
	add_child(guide_drawer)
	guide_drawer.manager = self
	update_surround_guide()

func update_surround_guide():
	if guide_drawer == null:
		return

	if not is_instance_valid(guide_drawer):
		return

	guide_drawer.visible = show_surround_guide or show_separation_radius_visuals

func apply_gwo_settings_to_mob(mob: Node, initial_spawn: bool = false):
	if mob == null:
		return

	if not is_instance_valid(mob):
		return

	# 這些 set() 對目前的 Mob.gd 可正常套用。
	# 如果未來套用到同學敵人，該敵人最好也提供相同變數或對應 Adapter。
	mob.set("ai_mode", ai_mode)
	mob.set("show_debug_label", show_debug_label)
	# N03 is future-spawns-only, including enemies still entering.
	if initial_spawn:
		mob.set("start_delay", enemy_start_delay)
	mob.set("move_speed", mob_move_speed)
	mob.set("surround_distance", surround_distance)

	mob.set("use_player_prediction", use_player_prediction)
	mob.set("prediction_time", prediction_time)

	mob.set("use_formal_gwo_for_omega", use_formal_gwo_for_omega)
	mob.set("gwo_target_blend", gwo_target_blend)

	mob.set("enable_separation", enable_separation)
	mob.set("separation_radius", separation_radius)
	mob.set("separation_strength", separation_strength)

	mob.set("enable_omega_slots", enable_omega_slots)
	mob.set("omega_slot_radius", omega_slot_radius)
	mob.set("omega_slot_gwo_blend", omega_slot_gwo_blend)

func get_valid_mobs() -> Array:
	var mobs = get_tree().get_nodes_in_group(&"gwo_default_mobs")
	var valid_mobs = []

	for mob in mobs:
		if not is_instance_valid(mob):
			continue

		if mob.is_queued_for_deletion():
			continue

		valid_mobs.append(mob)

	return valid_mobs

func update_wolf_ranks():
	var mobs = get_valid_mobs()

	if mobs.size() == 0:
		return

	if ai_mode == "Direct Chase":
		for mob in mobs:
			if not is_instance_valid(mob):
				continue
			if mob.is_queued_for_deletion():
				continue

			apply_gwo_settings_to_mob(mob)

			# Direct is a temporary Host gameplay/display overlay. Do not erase the
			# Addon-authoritative GWO leader/slot context; Direct targeting ignores it,
			# and preserving it avoids inventing a second context rebuild cadence.
			if mob.has_method("set_wolf_rank"):
				mob.set_wolf_rank("Chaser")

		return

	# GWO Mode no longer sorts or produces Alpha/Beta/Delta/Omega here. The Host
	# shell only consumes the Rank already handed off by the addon Adapter. This
	# preserves Direct "Chaser" overlay compatibility without creating a second
	# authoritative GWO Rank truth. Pack context is synchronized by the addon path.
	for mob in mobs:
		if not is_instance_valid(mob):
			continue
		if mob.is_queued_for_deletion():
			continue

		apply_gwo_settings_to_mob(mob)
		if (
			mob.has_method("get_gwo_authoritative_rank")
			and mob.has_method("apply_gwo_authoritative_rank")
		):
			var authoritative_rank: Variant = mob.call("get_gwo_authoritative_rank")
			if typeof(authoritative_rank) == TYPE_STRING_NAME:
				mob.call("apply_gwo_authoritative_rank", authoritative_rank)

func get_current_mob_count() -> int:
	return get_valid_mobs().size()

func can_spawn_mob() -> bool:
	return get_current_mob_count() < max_mob_count

