extends GWOEnemyAdapter

# OpenField Adapter implementation. Step37 formalizes its portable Host handoff
# and lifecycle boundary while preserving the approved GWOEnemyAdapter base API.
# It remains wall-free and does not depend on Pathfinder / AStar / Constraint Handling.
# The Bridge assigns controlled_enemy and registers this Adapter with addon GWOManager.

const REQUIRED_OPEN_FIELD_HOST_METHODS: Array[StringName] = [
	&"apply_gwo_authoritative_rank",
	&"apply_gwo_pack_context",
	&"apply_gwo_fresh_formal_target",
	&"clear_gwo_fresh_formal_target",
	&"uses_host_gwo_movement_consumer",
]

var controlled_enemy: Node2D = null

var _target_position: Vector2 = Vector2.ZERO
var _move_speed: float = 0.0
var _wolf_rank: StringName = &"Omega"
var _has_target: bool = false
var _has_move_speed_command: bool = false
var _has_movement_ownership: bool = false
var _death_notified: bool = false


func _ready() -> void:
	if not is_in_group(&"gwo_enemies"):
		add_to_group(&"gwo_enemies")


func validate_open_field_host_contract() -> bool:
	if not is_instance_valid(controlled_enemy):
		push_warning("GWOOpenFieldAdapter: controlled Enemy is invalid; Host contract rejected.")
		return false

	for method_name in REQUIRED_OPEN_FIELD_HOST_METHODS:
		if not controlled_enemy.has_method(method_name):
			push_warning(
				"GWOOpenFieldAdapter: Host Enemy is missing required OpenField handoff method %s()."
				% method_name
			)
			return false

	var ownership_value: Variant = controlled_enemy.call(&"uses_host_gwo_movement_consumer")
	if typeof(ownership_value) != TYPE_BOOL or not bool(ownership_value):
		push_warning(
			"GWOOpenFieldAdapter: Host Enemy did not confirm host-owned movement consumer."
		)
		return false

	return true


func get_world_position() -> Vector2:
	if is_instance_valid(controlled_enemy):
		return controlled_enemy.global_position
	return Vector2.ZERO


func set_target_position(pos: Vector2) -> void:
	if not validate_open_field_host_contract():
		return

	var accepted: Variant = controlled_enemy.call(&"apply_gwo_fresh_formal_target", pos)
	if typeof(accepted) != TYPE_BOOL or not bool(accepted):
		push_warning("GWOOpenFieldAdapter: Host rejected fresh Formal target handoff.")
		return

	_target_position = pos
	_has_target = true

	# Production Step37 keeps the accepted Step33 Host movement consumer. A target
	# alone never arms Adapter physics ownership; set_move_speed() remains dormant.
	_try_claim_movement_ownership()


func clear_target_position() -> void:
	_clear_target_position_and_report()


func _clear_target_position_and_report() -> bool:
	_has_target = false
	_target_position = Vector2.ZERO

	if _has_movement_ownership:
		_release_movement_ownership()

	if not is_instance_valid(controlled_enemy):
		return false

	if not controlled_enemy.has_method(&"clear_gwo_fresh_formal_target"):
		push_warning("GWOOpenFieldAdapter: Host cannot clear fresh Formal target.")
		return false

	var cleared: Variant = controlled_enemy.call(&"clear_gwo_fresh_formal_target")
	if typeof(cleared) != TYPE_BOOL or not bool(cleared):
		push_warning("GWOOpenFieldAdapter: Host rejected Formal target clear handoff.")
		return false

	return true


func set_move_speed(speed: float) -> void:
	_move_speed = speed
	_has_move_speed_command = true
	_try_claim_movement_ownership()


func set_wolf_rank(rank: StringName) -> bool:
	match rank:
		&"Alpha", &"Beta", &"Delta", &"Omega":
			pass
		_:
			return false

	if not validate_open_field_host_contract():
		return false

	if _wolf_rank != rank:
		# Preserve the accepted Step33 rank-transition stale-target contract before
		# committing the new Host/Adapter Rank. A Host that rejects the clear keeps
		# this Rank application fail-closed instead of creating a half-applied state.
		if not _clear_target_position_and_report():
			return false
		_has_move_speed_command = false

	var accepted: Variant = controlled_enemy.call(&"apply_gwo_authoritative_rank", rank)
	if typeof(accepted) != TYPE_BOOL or not bool(accepted):
		push_warning("GWOOpenFieldAdapter: Host rejected authoritative Rank handoff.")
		return false

	_wolf_rank = rank
	return true


func get_wolf_rank() -> StringName:
	return _wolf_rank


func sync_host_rank_handoff() -> bool:
	if not validate_open_field_host_contract():
		return false

	var accepted: Variant = controlled_enemy.call(&"apply_gwo_authoritative_rank", _wolf_rank)
	return typeof(accepted) == TYPE_BOOL and bool(accepted)


func set_open_field_pack_context(
	alpha_adapter: GWOEnemyAdapter,
	beta_adapter: GWOEnemyAdapter,
	delta_adapter: GWOEnemyAdapter,
	omega_slot_index: int,
	omega_slot_total: int
) -> bool:
	if not validate_open_field_host_contract():
		return false

	var alpha_enemy: Node2D = _get_host_enemy_from_adapter(alpha_adapter)
	var beta_enemy: Node2D = _get_host_enemy_from_adapter(beta_adapter)
	var delta_enemy: Node2D = _get_host_enemy_from_adapter(delta_adapter)

	var accepted: Variant = controlled_enemy.call(
		&"apply_gwo_pack_context",
		alpha_enemy,
		beta_enemy,
		delta_enemy,
		omega_slot_index,
		omega_slot_total
	)
	return typeof(accepted) == TYPE_BOOL and bool(accepted)


func _get_host_enemy_from_adapter(adapter: GWOEnemyAdapter) -> Node2D:
	if adapter == null or not is_instance_valid(adapter):
		return null

	var host_enemy_value: Variant = adapter.get("controlled_enemy")
	if host_enemy_value is Node2D and is_instance_valid(host_enemy_value):
		return host_enemy_value as Node2D

	return null


func notify_enemy_died() -> bool:
	if _death_notified:
		return false

	if not is_instance_valid(controlled_enemy):
		push_warning("GWOOpenFieldAdapter: true-death notification requires a valid Host Enemy.")
		return false

	_death_notified = true
	enemy_died.emit(self)
	controlled_enemy = null
	call_deferred(&"queue_free")
	return true


func _try_claim_movement_ownership() -> bool:
	if _has_movement_ownership:
		return true

	if not _has_target or not _has_move_speed_command:
		return false

	if not is_instance_valid(controlled_enemy):
		return false

	if controlled_enemy.get_script() == null:
		_has_movement_ownership = true
		return true

	if not controlled_enemy.has_method(&"set_gwo_movement_controlled"):
		return false

	var claim_result: Variant = controlled_enemy.call(&"set_gwo_movement_controlled", true)
	if typeof(claim_result) != TYPE_BOOL or not bool(claim_result):
		return false

	_has_movement_ownership = true
	return true


func _release_movement_ownership() -> void:
	if not _has_movement_ownership:
		return

	if (
		is_instance_valid(controlled_enemy)
		and controlled_enemy.get_script() != null
		and controlled_enemy.has_method(&"set_gwo_movement_controlled")
	):
		controlled_enemy.call(&"set_gwo_movement_controlled", false)

	_has_movement_ownership = false


func despawn_by_manager() -> void:
	if is_instance_valid(controlled_enemy):
		controlled_enemy.queue_free()
		controlled_enemy = null
	queue_free()


func _physics_process(delta: float) -> void:
	if (
		not _has_target
		or not _has_move_speed_command
		or not _has_movement_ownership
		or not is_instance_valid(controlled_enemy)
	):
		return

	var to_target: Vector2 = _target_position - controlled_enemy.global_position
	if to_target.length_squared() <= 1.0:
		_stop_controlled_enemy()
		return

	var safe_delta: float = maxf(delta, 0.000001)
	var max_speed_without_overshoot: float = to_target.length() / safe_delta
	var clamped_speed: float = minf(_move_speed, max_speed_without_overshoot)
	var target_velocity: Vector2 = to_target.normalized() * clamped_speed

	if controlled_enemy is CharacterBody2D:
		var character_body := controlled_enemy as CharacterBody2D
		character_body.velocity = target_velocity
		character_body.move_and_slide()
	elif controlled_enemy is RigidBody2D:
		var rigid_body := controlled_enemy as RigidBody2D
		rigid_body.linear_velocity = target_velocity
	else:
		controlled_enemy.global_position += target_velocity * delta


func _stop_controlled_enemy() -> void:
	if not is_instance_valid(controlled_enemy):
		return

	if controlled_enemy is CharacterBody2D:
		var character_body := controlled_enemy as CharacterBody2D
		character_body.velocity = Vector2.ZERO
	elif controlled_enemy is RigidBody2D:
		var rigid_body := controlled_enemy as RigidBody2D
		rigid_body.linear_velocity = Vector2.ZERO
