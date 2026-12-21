extends RefCounted
## R5: shared read-only velocity port and optional world-position sampler.
## Explicit callback wins; malformed callback never silently falls back.
var _sample_player: Node2D
var _previous: Vector2 = Vector2.ZERO
var _sample_velocity: Vector2 = Vector2.ZERO

func reset_sample(player: Node2D) -> void:
	_sample_player = player
	_previous = player.global_position if is_instance_valid(player) else Vector2.ZERO
	_sample_velocity = Vector2.ZERO

func sample(player: Node2D, delta: float) -> void:
	if not is_instance_valid(player):
		reset_sample(null)
		return
	if player != _sample_player or not player.is_visible_in_tree() or delta <= 0.0 or not is_finite(delta):
		reset_sample(player)
		return
	var now: Vector2 = player.global_position
	if not now.is_finite() or not _previous.is_finite():
		reset_sample(player)
		return
	_sample_velocity = (now - _previous) / delta
	_previous = now

func get_sample(player: Node2D) -> Variant:
	if not is_instance_valid(player) or player != _sample_player or not _sample_velocity.is_finite():
		return null
	return _sample_velocity

static func source(player: Node2D, sampler: Variant = null) -> String:
	if not is_instance_valid(player):
		return "missing"
	if player.has_method(&"get_current_velocity"):
		return "host_callback"
	if player is CharacterBody2D:
		return "character_real_velocity"
	if player is RigidBody2D:
		return "rigid_linear_velocity"
	if sampler != null:
		return "position_sample"
	return "missing"

static func read(player: Node2D, sampler: Variant = null) -> Variant:
	if not is_instance_valid(player):
		return null
	var value: Variant = null
	if player.has_method(&"get_current_velocity"):
		if Callable(player, "get_current_velocity").get_argument_count() != 0:
			return null
		value = player.call(&"get_current_velocity")
	elif player is CharacterBody2D:
		value = (player as CharacterBody2D).get_real_velocity()
	elif player is RigidBody2D:
		value = (player as RigidBody2D).linear_velocity
	elif sampler != null:
		value = sampler.get_sample(player)
	if typeof(value) != TYPE_VECTOR2:
		return null
	var checked: Vector2 = value
	return checked if checked.is_finite() else null
