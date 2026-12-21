extends RigidBody2D

@export var ai_mode: String = "GWO"
@export var move_speed: float = 180.0
@export var show_debug_label: bool = true
@export var show_dev_rank_colors: bool = true
@export var visual_path: NodePath = ^"AnimatedSprite2D"
@export var label_offset: Vector2 = Vector2(-55, -60)
@export var surround_distance: float = 140.0
@export var start_delay: float = 1.0
@export var game_area_size: Vector2 = Vector2(1800, 950)
@export var game_area_origin: Vector2 = Vector2.ZERO
const PlayerVelocity = preload("res://addons/gwo_ai_defaults/default_player_velocity.gd")
@export var use_player_prediction: bool = true
@export var prediction_time: float = 0.45

@export_group("Formal GWO Settings")
@export var use_formal_gwo_for_omega: bool = true
@export var gwo_target_blend: float = 0.3

@export_group("Separation Settings")
@export var enable_separation: bool = true
@export var separation_radius: float = 80.0
@export var separation_strength: float = 0.6

@export_group("Omega Slot Settings")
@export var enable_omega_slots: bool = true
@export var omega_slot_radius: float = 220.0
@export var omega_slot_gwo_blend: float = 0.45

var player: Node2D = null
var player_velocity_sampler: RefCounted = null
var alpha_wolf: Node2D = null
var beta_wolf: Node2D = null
var delta_wolf: Node2D = null

var wolf_rank: String = "Omega"
# Step37 Host contract keeps the Addon authoritative GWO Rank separate from the
# temporary Direct-mode "Chaser" display overlay.
var _addon_authoritative_gwo_rank: StringName = &"Omega"
var action_state: String = "Entering"

var rank_label: Label
@onready var _rank_visual: CanvasItem = get_node_or_null(visual_path) as CanvasItem

var has_entered_screen: bool = false
var start_delay_timer: float = 0.0
var can_move: bool = false
var omega_slot_index: int = -1
var omega_slot_total: int = 0
var _gwo_movement_controlled: bool = false

# Step 33 project-specific target handoff state. This is data only; the existing
# mob movement consumer remains the sole production physics writer.
var _addon_gwo_target_position: Vector2 = Vector2.ZERO
var _has_addon_gwo_target: bool = false


func _ready():
	has_entered_screen = is_inside_game_area()
	can_move = false

	if has_entered_screen:
		start_delay_timer = start_delay
	else:
		start_delay_timer = 0.0

	create_rank_label()
	set_wolf_rank("Omega")

	if has_entered_screen:
		if start_delay <= 0.0:
			can_move = true
			update_action_state_by_rank()
		else:
			set_action_state("Waiting")
	else:
		set_action_state("Entering")

func create_rank_label():
	rank_label = Label.new()
	add_child(rank_label)

	rank_label.text = "Omega"
	rank_label.position = label_offset
	rank_label.size = Vector2(120, 40)
	rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rank_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rank_label.add_theme_font_size_override("font_size", 14)
	rank_label.visible = show_debug_label

func set_target(target: Node2D):
	player = target

func set_gwo_movement_controlled(enabled: bool) -> bool:
	_gwo_movement_controlled = enabled
	return true


# Step37 portable OpenField Host Behavior Handoff Contract. These wrappers only
# route Addon-owned data into the already-accepted Host gameplay functions/state;
# they do not change target math, blends, separation, smoothing, or physics.

func apply_gwo_authoritative_rank(rank: StringName) -> bool:
	match rank:
		&"Alpha", &"Beta", &"Delta", &"Omega":
			_addon_authoritative_gwo_rank = rank
		_:
			return false

	if ai_mode == "GWO":
		set_wolf_rank(str(rank))

	return true

func get_gwo_authoritative_rank() -> StringName:
	return _addon_authoritative_gwo_rank

func apply_gwo_pack_context(
	alpha: Node2D,
	beta: Node2D,
	delta: Node2D,
	slot_index: int,
	slot_total: int
) -> bool:
	set_leaders(alpha, beta, delta)
	set_omega_slot(slot_index, slot_total)
	return true

func apply_gwo_fresh_formal_target(pos: Vector2) -> bool:
	set_addon_gwo_target_position(pos)
	return true

func clear_gwo_fresh_formal_target() -> bool:
	clear_addon_gwo_target_position()
	return true

func uses_host_gwo_movement_consumer() -> bool:
	return true

func set_addon_gwo_target_position(pos: Vector2) -> void:
	_addon_gwo_target_position = pos
	_has_addon_gwo_target = true

func clear_addon_gwo_target_position() -> void:
	_has_addon_gwo_target = false

func set_leaders(alpha: Node2D, beta: Node2D, delta: Node2D):
	alpha_wolf = alpha
	beta_wolf = beta
	delta_wolf = delta

func set_omega_slot(slot_index: int, slot_total: int):
	omega_slot_index = slot_index
	omega_slot_total = slot_total

func set_wolf_rank(new_rank: String):
	wolf_rank = new_rank

	if ai_mode == "Direct Chase":
		wolf_rank = "Chaser"
		_set_rank_color(Color(1, 1, 1))
	elif wolf_rank == "Alpha":
		_set_rank_color(Color(1, 0.2, 0.2))
	elif wolf_rank == "Beta":
		_set_rank_color(Color(0.2, 0.4, 1))
	elif wolf_rank == "Delta":
		_set_rank_color(Color(1, 0.9, 0.2))
	else:
		_set_rank_color(Color(1, 1, 1))

	# Host visual permission: never leak Alpha/Beta/Delta colors in player view.
	if not show_dev_rank_colors:
		_set_rank_color(Color.WHITE)

	if not has_entered_screen:
		set_action_state("Entering")
	elif not can_move:
		set_action_state("Waiting")
	else:
		update_action_state_by_rank()

func _set_rank_color(value: Color) -> void:
	if is_instance_valid(_rank_visual):
		_rank_visual.modulate = value

func update_action_state_by_rank():
	if ai_mode == "Direct Chase":
		set_action_state("Direct Chase")
		return

	if wolf_rank == "Alpha":
		set_action_state("Direct Chase")
	elif wolf_rank == "Beta":
		set_action_state("Left Surround")
	elif wolf_rank == "Delta":
		set_action_state("Right Surround")
	else:
		if enable_omega_slots and omega_slot_index >= 0:
			set_action_state("Slot " + str(omega_slot_index + 1))
		elif use_formal_gwo_for_omega:
			set_action_state("Formal GWO")
		else:
			set_action_state("GWO Update")

func set_action_state(new_state: String):
	action_state = new_state
	update_debug_label()

func update_debug_label():
	if rank_label == null:
		return

	rank_label.visible = show_debug_label
	rank_label.text = wolf_rank + "\n" + action_state

	if wolf_rank == "Alpha":
		rank_label.modulate = Color(1, 0.2, 0.2)
	elif wolf_rank == "Beta":
		rank_label.modulate = Color(0.2, 0.4, 1)
	elif wolf_rank == "Delta":
		rank_label.modulate = Color(1, 0.9, 0.2)
	else:
		rank_label.modulate = Color(1, 1, 1)

func is_inside_game_area() -> bool:
	var end_position: Vector2 = game_area_origin + game_area_size
	return (global_position.x >= game_area_origin.x and global_position.x <= end_position.x
		and global_position.y >= game_area_origin.y and global_position.y <= end_position.y)

func get_player_velocity() -> Vector2:
	var value: Variant = PlayerVelocity.read(player, player_velocity_sampler)
	return value as Vector2 if typeof(value) == TYPE_VECTOR2 else Vector2.ZERO

func get_player_target_position() -> Vector2:
	if player == null:
		return global_position

	if not is_instance_valid(player):
		return global_position

	if ai_mode == "Direct Chase":
		return player.global_position

	if not use_player_prediction:
		return player.global_position

	var player_velocity = get_player_velocity()
	return player.global_position + player_velocity * prediction_time

func get_distance_to_player() -> float:
	if player == null:
		return 999999.0

	if not is_instance_valid(player):
		return 999999.0

	return global_position.distance_to(player.global_position)

func update_entering_state():
	if has_entered_screen:
		return

	if is_inside_game_area():
		has_entered_screen = true
		start_delay_timer = start_delay

		if start_delay <= 0.0:
			can_move = true
			update_action_state_by_rank()
		else:
			can_move = false
			linear_velocity = Vector2.ZERO
			set_action_state("Waiting")

func update_start_delay(delta):
	if not has_entered_screen:
		return

	if can_move:
		return

	start_delay_timer -= delta
	linear_velocity = Vector2.ZERO

	if start_delay_timer <= 0.0:
		can_move = true
		update_action_state_by_rank()

func get_entering_target() -> Vector2:
	if player != null and is_instance_valid(player):
		return player.global_position

	return game_area_origin + game_area_size / 2.0

func move_while_entering():
	var target_position = get_entering_target()
	var direction = target_position - global_position

	if direction.length() <= 1:
		linear_velocity = Vector2.ZERO
		return

	direction = direction.normalized()
	var target_velocity = direction * move_speed
	linear_velocity = linear_velocity.lerp(target_velocity, 0.08)

	if linear_velocity.length() > 5:
		rotation = linear_velocity.angle()

func get_move_target(_delta: float) -> Vector2:
	if player == null:
		clear_addon_gwo_target_position()
		return global_position

	if not is_instance_valid(player):
		clear_addon_gwo_target_position()
		return global_position

	# Direct Chase remains the highest-priority gameplay target source.
	if ai_mode == "Direct Chase":
		return player.global_position

	var player_target_position = get_player_target_position()
	var to_player = player_target_position - global_position

	if to_player.length() <= 1:
		return player_target_position

	var direction_to_player = to_player.normalized()
	var side_direction = Vector2(-direction_to_player.y, direction_to_player.x)

	if wolf_rank == "Alpha":
		return player_target_position

	elif wolf_rank == "Beta":
		return player_target_position + side_direction * surround_distance

	elif wolf_rank == "Delta":
		return player_target_position - side_direction * surround_distance

	# Step 33 correction: only Omega consumes the fresh Addon raw Formal GWO
	# target, and that raw Result is first composed with the existing Safe/Simple
	# target and then, when valid, with the current-frame Omega Slot target.
	# Fresh-target-missing and Formal-OFF windows stay on non-Formal Safe/Slot
	# fallback and never revive the legacy cached Formal source.
	if use_formal_gwo_for_omega and _has_addon_gwo_target:
		return _get_composed_addon_formal_omega_target()

	return _get_nonformal_omega_target()

func _has_valid_omega_slot() -> bool:
	return (
		enable_omega_slots
		and omega_slot_index >= 0
		and omega_slot_total > 0
	)

func _get_current_omega_slot_position() -> Vector2:
	var player_target_position = get_player_target_position()
	var angle_step = TAU / float(omega_slot_total)
	var base_angle = -PI / 2.0
	var slot_angle = base_angle + angle_step * float(omega_slot_index)
	var slot_direction = Vector2(cos(slot_angle), sin(slot_angle))
	return player_target_position + slot_direction * omega_slot_radius

func _get_nonformal_omega_target() -> Vector2:
	if _has_valid_omega_slot():
		return _get_current_omega_slot_position()

	return get_simple_gwo_target()

func _get_composed_addon_formal_omega_target() -> Vector2:
	var safe_target = get_simple_gwo_target()
	var formal_safe_target = safe_target.lerp(
		_addon_gwo_target_position,
		gwo_target_blend
	)

	if _has_valid_omega_slot():
		var slot_target = _get_current_omega_slot_position()
		return slot_target.lerp(formal_safe_target, omega_slot_gwo_blend)

	return formal_safe_target

func get_simple_gwo_target() -> Vector2:
	var target_sum = Vector2.ZERO
	var leader_count = 0

	if alpha_wolf != null and is_instance_valid(alpha_wolf):
		target_sum += alpha_wolf.global_position
		leader_count += 1

	if beta_wolf != null and is_instance_valid(beta_wolf):
		target_sum += beta_wolf.global_position
		leader_count += 1

	if delta_wolf != null and is_instance_valid(delta_wolf):
		target_sum += delta_wolf.global_position
		leader_count += 1

	var player_target_position = get_player_target_position()

	if leader_count == 0:
		return player_target_position

	var leader_center = target_sum / leader_count

	var direction_from_player = global_position - player_target_position
	if direction_from_player.length() <= 1:
		direction_from_player = Vector2.RIGHT

	direction_from_player = direction_from_player.normalized()

	var omega_offset_position = player_target_position + direction_from_player * surround_distance
	var final_target = (leader_center + omega_offset_position) / 2.0

	return final_target

func get_separation_force() -> Vector2:
	if not enable_separation:
		return Vector2.ZERO

	var mobs = get_tree().get_nodes_in_group(&"gwo_default_mobs")
	var separation_force = Vector2.ZERO
	var neighbor_count = 0

	for mob in mobs:
		if mob == self:
			continue

		if not is_instance_valid(mob) or mob.is_queued_for_deletion():
			continue

		var away_vector = global_position - mob.global_position
		var distance = away_vector.length()

		if distance <= 0:
			continue

		if distance < separation_radius:
			var strength = 1.0 - (distance / separation_radius)
			separation_force += away_vector.normalized() * strength
			neighbor_count += 1

	if neighbor_count == 0:
		return Vector2.ZERO

	separation_force = separation_force / neighbor_count
	return separation_force.normalized() * separation_strength

func _physics_process(delta):
	if _gwo_movement_controlled:
		if rank_label != null:
			rank_label.rotation = -rotation
		return

	update_entering_state()

	if not has_entered_screen:
		move_while_entering()

		if rank_label != null:
			rank_label.rotation = -rotation

		return

	update_start_delay(delta)

	if not can_move:
		if rank_label != null:
			rank_label.rotation = -rotation

		return

	if player == null:
		clear_addon_gwo_target_position()
		return

	if not is_instance_valid(player):
		clear_addon_gwo_target_position()
		return

	var target_position = get_move_target(delta)
	var target_direction = target_position - global_position

	if target_direction.length() <= 10:
		target_direction = Vector2.ZERO
	else:
		target_direction = target_direction.normalized()

	var separation_force = Vector2.ZERO

	if ai_mode == "GWO":
		separation_force = get_separation_force()

	var final_direction = target_direction + separation_force

	if final_direction.length() <= 0.01:
		linear_velocity = linear_velocity.lerp(Vector2.ZERO, 0.15)
		return

	final_direction = final_direction.normalized()

	var target_velocity = final_direction * move_speed
	linear_velocity = linear_velocity.lerp(target_velocity, 0.08)

	if linear_velocity.length() > 5:
		rotation = linear_velocity.angle()

	if rank_label != null:
		rank_label.rotation = -rotation

func _on_VisibilityNotifier2D_screen_exited():
	queue_free()

