extends CharacterBody2D
## Enemy: chases the player along the navigation mesh (goes around walls).
##
## [GWO STEP 2] The GWO Core now supplies this enemy's Rank, pack context and the
## raw Formal GWO target through the five handoff methods below. THIS script
## stays the only movement writer (NavigationAgent2D + move_and_slide):
## it deliberately does NOT define set_gwo_movement_controlled(), so the
## OpenField Adapter never claims movement ownership.
## _choose_target() is still the single place that decides where to go; it now
## depends on the Rank (Host target policy, not GWO Core).

signal died(enemy: Node2D)
signal touched_player(enemy: Node2D)

const RANKS: Array[StringName] = [&"Alpha", &"Beta", &"Delta", &"Omega"]

@export var draw_default_body: bool = true
## Optional Sprite2D/AnimatedSprite2D/CanvasItem path for developer rank tint.
@export var rank_tint_target: NodePath = NodePath("")
@export var move_speed: float = 105.0
@export var target_refresh_interval: float = 0.2
@export var surround_distance: float = 60.0      # Beta / Delta orbit ring radius around the player
@export var orbit_step: float = 0.5              # radians the Beta / Delta target leads along the ring
@export var omega_slot_radius: float = 90.0      # Omega slot ring radius around the player
@export var formal_weight: float = 0.5           # share of the Formal GWO target in the Omega hybrid
@export var prediction_time: float = 0.4         # Alpha looks this far ahead along player velocity
@export var formal_target_max_age: float = 3.0   # seconds before a stale Formal target is ignored

## Set by the spawner before the enemy enters the tree.
var player: Node2D = null
## [GWO STEP 3] Host settings node (runtime panel values). Optional: when it is
## missing every setting falls back to this script's own @export defaults.
var provider: Node = null
## Seconds this enemy stays still after spawning (Enemy Start Delay row).
var start_delay_left: float = 0.0

var _rank: StringName = &"Omega"
var _slot_index: int = -1
var _slot_total: int = 0
var _has_formal_target: bool = false
var _formal_target: Vector2 = Vector2.ZERO
var _formal_age: float = 0.0
var _refresh_left: float = 0.0
var _dead: bool = false
var _label: Label = null
var _visual_signature: String = ""
var _tint_target: CanvasItem = null
var _original_tint: Color = Color.WHITE
const SEPARATION_STRENGTH: float = 60.0

@onready var _agent: NavigationAgent2D = $NavigationAgent2D
@onready var _hitbox: Area2D = $Hitbox


func _ready() -> void:
	if not rank_tint_target.is_empty():
		_tint_target = get_node_or_null(rank_tint_target) as CanvasItem
		if is_instance_valid(_tint_target):
			_original_tint = _tint_target.self_modulate
	add_to_group(&"enemies")
	_hitbox.body_entered.connect(_on_hitbox_body_entered)
	_refresh_left = randf() * target_refresh_interval
	_label = Label.new()
	_label.position = Vector2(-5.0, -34.0)
	_label.add_theme_font_size_override(&"font_size", 14)
	add_child(_label)
	_sync_visual()


# --- GWO Host behavior handoff (required by the OpenField Adapter) --------------

func apply_gwo_authoritative_rank(rank: StringName) -> bool:
	if not RANKS.has(rank):
		return false
	_rank = rank
	_refresh_left = 0.0  # re-evaluate the target right after a Rank change
	_sync_visual()
	return true


func apply_gwo_pack_context(
	_alpha: Node2D,
	_beta: Node2D,
	_delta: Node2D,
	slot_index: int,
	slot_total: int
) -> bool:
	_slot_index = slot_index
	_slot_total = slot_total
	return true


func apply_gwo_fresh_formal_target(pos: Vector2) -> bool:
	_formal_target = pos
	_has_formal_target = true
	_formal_age = 0.0
	return true


func clear_gwo_fresh_formal_target() -> bool:
	_has_formal_target = false
	return true


func uses_host_gwo_movement_consumer() -> bool:
	return true


# --- Movement (the only writer) --------------------------------------------------

func _physics_process(delta: float) -> void:
	_sync_visual()
	if _dead or not is_instance_valid(player):
		return

	if _has_formal_target:
		_formal_age += delta
		if _formal_age > formal_target_max_age:
			_has_formal_target = false

	# The navigation map is empty until it has been synchronized once.
	if NavigationServer2D.map_get_iteration_id(_agent.get_navigation_map()) == 0:
		return

	# Enemy Start Delay: stay put (but already registered and ranked) after spawning.
	if start_delay_left > 0.0:
		start_delay_left -= delta
		velocity = Vector2.ZERO
		return

	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh_left = target_refresh_interval
		_agent.target_position = _choose_target()

	var desired: Vector2 = Vector2.ZERO
	if not _agent.is_navigation_finished():
		desired = global_position.direction_to(_agent.get_next_path_position()) * _float_setting(&"move_speed", move_speed)
	if _bool_setting(&"separation_enabled", true):
		desired += _separation_vector(_float_setting(&"separation_radius", 30.0))
	desired = desired.limit_length(_float_setting(&"move_speed", move_speed) * 1.2)
	velocity = velocity.lerp(desired, 0.25)
	move_and_slide()
	if velocity.length() > 5.0:
		queue_redraw()


# --- Host settings access (values come from gwo_host_provider.gd) --------------------

func _bool_setting(setting_name: StringName, fallback: bool) -> bool:
	if is_instance_valid(provider):
		var value: Variant = provider.get(setting_name)
		if typeof(value) == TYPE_BOOL:
			return value as bool
	return fallback


func _float_setting(setting_name: StringName, fallback: float) -> float:
	if is_instance_valid(provider):
		var value: Variant = provider.get(setting_name)
		if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
			return float(value)
	return fallback


# --- Host target policy per Rank ----------------------------------------------------

func _choose_target() -> Vector2:
	var player_position: Vector2 = player.global_position
	# F2 Direct mode: every enemy simply chases the player (no Rank behaviour).
	if _bool_setting(&"direct_mode", false):
		return player_position
	match _rank:
		&"Alpha":
			# F6 Prediction: aim ahead of the player's motion.
			if _bool_setting(&"prediction_enabled", true):
				return player_position + _player_velocity() * prediction_time
			return player_position
		&"Beta":
			return _orbit_target(player_position, 1.0)    # circles one way around the player
		&"Delta":
			return _orbit_target(player_position, -1.0)   # circles the opposite way
		_:
			return _omega_target(player_position)


func _omega_target(player_position: Vector2) -> Vector2:
	var radius: float = _float_setting(&"omega_slot_radius", omega_slot_radius)
	var slot_target: Vector2 = player_position
	if _bool_setting(&"omega_slots_enabled", true) and _slot_total > 0 and _slot_index >= 0:
		# F4 ON: every Omega gets its own angle on the ring (spread around the player).
		var angle: float = TAU * float(_slot_index) / float(_slot_total)
		slot_target = player_position + Vector2.RIGHT.rotated(angle) * radius
	else:
		# F4 OFF: each Omega just holds the bearing it already has (they bunch up).
		var away: Vector2 = global_position - player_position
		if away.length() > 0.001:
			slot_target = player_position + away.normalized() * radius
	# F3 Formal GWO: blend in the Formal target the Core computed for this Omega.
	if _bool_setting(&"formal_enabled", true) and _has_formal_target:
		return slot_target.lerp(_formal_target, formal_weight)
	return slot_target


func _orbit_target(player_position: Vector2, direction_sign: float) -> Vector2:
	# Stable ring around the player: keep the current bearing, advance it by a
	# fixed angle each refresh, hold the ring radius (surround_distance).
	var bearing: Vector2 = global_position - player_position
	if bearing.length() < 0.001:
		bearing = Vector2.RIGHT
	return player_position + bearing.normalized().rotated(orbit_step * direction_sign) * surround_distance


func _player_velocity() -> Vector2:
	if player is CharacterBody2D:
		return (player as CharacterBody2D).velocity
	var value: Variant = null
	for property: Dictionary in player.get_property_list():
		if StringName(property.get("name", "")) == &"velocity":
			value = player.get(&"velocity")
			break
	if typeof(value) == TYPE_VECTOR2:
		return value as Vector2
	return Vector2.ZERO


func _separation_vector(radius: float) -> Vector2:
	var push: Vector2 = Vector2.ZERO
	var root: Node = get_parent()
	if not is_instance_valid(root):
		return push
	for other: Node in root.get_children():
		if other == self or not (other is Node2D) or other.is_queued_for_deletion():
			continue
		var offset: Vector2 = global_position - (other as Node2D).global_position
		var distance: float = offset.length()
		if distance > 0.001 and distance < radius:
			push += offset / distance * (1.0 - distance / radius)
	return push * SEPARATION_STRENGTH


# --- Lifecycle ---------------------------------------------------------------------

func die() -> void:
	if _dead:
		return
	_dead = true
	died.emit(self)   # main.gd notifies the Bridge here, BEFORE queue_free()
	queue_free()


func _on_hitbox_body_entered(body: Node2D) -> void:
	if not _dead and body.is_in_group(&"player"):
		touched_player.emit(self)


# --- Visuals ------------------------------------------------------------------------

func _rank_color() -> Color:
	# Player view (Developer View OFF) and Direct mode show no Rank information.
	if _bool_setting(&"direct_mode", false) or not _bool_setting(&"show_rank_visuals", true):
		return Color(0.85, 0.25, 0.25)
	match _rank:
		&"Alpha":
			return Color(1.0, 0.25, 0.25)
		&"Beta":
			return Color(1.0, 0.65, 0.2)
		&"Delta":
			return Color(0.3, 0.6, 1.0)
		_:
			return Color(0.8, 0.8, 0.8)


func _sync_visual() -> void:
	if _label == null:
		return
	var direct: bool = _bool_setting(&"direct_mode", false)
	var show_rank: bool = _bool_setting(&"show_rank_visuals", true)
	var show_label: bool = _bool_setting(&"show_labels", true)
	var signature: String = "%s|%s|%s|%s" % [_rank, direct, show_rank, show_label]
	if signature == _visual_signature:
		return
	_visual_signature = signature
	_label.text = "C" if direct else String(_rank).substr(0, 1)
	_label.visible = show_label
	if is_instance_valid(_tint_target):
		_tint_target.self_modulate = _original_tint * _rank_color() if show_rank and not direct else _original_tint
	queue_redraw()


func _draw() -> void:
	if not draw_default_body:
		return
	draw_circle(Vector2.ZERO, 11.0, _rank_color())
	draw_arc(Vector2.ZERO, 11.0, 0.0, TAU, 20, Color(0.15, 0.05, 0.05), 2.0)
	var facing: Vector2 = velocity.normalized() if velocity.length() > 5.0 else Vector2.RIGHT
	draw_line(Vector2.ZERO, facing * 11.0, Color(1, 1, 1), 2.0)
