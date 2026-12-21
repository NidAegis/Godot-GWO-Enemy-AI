extends Node
## Enemy spawner: a fixed number at the start, then one every few seconds up to
## a cap. Spawning goes through spawn_one(), gated by can_spawn().

signal enemy_spawned(enemy: Node2D)
signal startup_finished(status: Dictionary)

const CoreWiring = preload("res://addons/gwo_host_presets/core_wiring.gd")

@export var enemy_scene: PackedScene = preload("res://addons/gwo_host_presets/preset_enemy.tscn")
## World-space points. Set these to walkable points in your map.
@export var spawn_points: Array[Vector2] = []
@export var navigation_probe: Vector2 = Vector2(680, 400)

@export var auto_start: bool = true
@export var initial_enemies: int = 4
@export var max_enemies: int = 12
@export var spawn_interval: float = 1.6
@export var min_player_distance: float = 320.0

var enabled: bool = true
## [GWO STEP 3] Host's own repeating timer. Turned off when the optional Spawn
## Controller takes over the schedule.
var internal_timer_enabled: bool = true
var _timer: float = 0.0
var _started: bool = false
var _starting: bool = false
var _startup_state: String = "NOT_STARTED"
var _initial_spawned: int = 0

@onready var _enemies_root: Node2D = get_node("../Enemies")
@onready var _player: Node2D = get_node_or_null("../Player") as Node2D


func _ready() -> void:
	if auto_start:
		start()


## R3: bind the existing Host player before the initial spawn.
func bind_player(player_node: Node2D) -> bool:
	if _starting or _started or not is_instance_valid(player_node):
		return false
	_player = player_node
	return true


func start() -> bool:
	if _starting or _started or not is_instance_valid(_player):
		return false
	_starting = true
	_startup_state = "WAITING_NAVIGATION"
	_start_when_navigation_is_ready()
	return true


func _physics_process(delta: float) -> void:
	if not _started or not enabled or not internal_timer_enabled or not is_finite(spawn_interval) or spawn_interval <= 0.0:
		return
	_timer += delta
	if _timer >= spawn_interval:
		_timer = 0.0
		if can_spawn():
			spawn_one()


func can_spawn() -> bool:
	return _started and enabled and is_instance_valid(_player) and enemy_scene != null and not spawn_points.is_empty() and _valid_enemy_count() < max_enemies


func _valid_enemy_count() -> int:
	var count: int = 0
	for child: Node in _enemies_root.get_children():
		if not child.is_queued_for_deletion():
			count += 1
	return count


func spawn_one() -> bool:
	if not can_spawn() or enemy_scene == null:
		return false
	var map: RID = _player.get_world_2d().navigation_map
	if not map.is_valid() or NavigationServer2D.map_get_iteration_id(map) == 0:
		return false
	var candidates: Array[Vector2] = []
	for point: Vector2 in spawn_points:
		if point.distance_to(_player.global_position) >= min_player_distance and NavigationServer2D.map_get_closest_point(map, point).distance_to(point) < 4.0:
			candidates.append(point)
	if candidates.is_empty():
		return false

	var raw: Node = enemy_scene.instantiate()
	var issue: String = _enemy_contract_issue(raw)
	if not issue.is_empty():
		if is_instance_valid(raw):
			raw.free()
		push_error("[GWO Preset] " + issue)
		return false
	var enemy: CharacterBody2D = raw as CharacterBody2D
	enemy.set(&"player", _player)
	# [GWO STEP 3] Runtime-panel settings node + Enemy Start Delay (future spawns only).
	var provider: Node = get_node_or_null("../GWOHostProvider")
	if not is_instance_valid(provider):
		enemy.free()
		push_error("[GWO Preset] GWOHostProvider missing.")
		return false
	enemy.set(&"provider", provider)
	if provider != null:
		enemy.set(&"start_delay_left", float(provider.get(&"enemy_start_delay")))
	_enemies_root.add_child(enemy)
	enemy.global_position = candidates[randi() % candidates.size()]

	# [GWO STEP 2] Host-owned spawn -> Bridge intake (exactly once per enemy).
	var bridge: Node = get_node_or_null("../GWOBridge")
	var manager: Node = get_node_or_null("../GWOManager")
	if not CoreWiring.intake(manager, bridge, enemy):
		push_warning("[GWO Preset] Bridge/Manager intake failed; removing enemy.")
		enemy.queue_free()
		return false

	enemy_spawned.emit(enemy)
	return true


func _start_when_navigation_is_ready() -> void:
	# Parent _ready must complete the Core wiring before any intake.
	if not get_parent().is_node_ready():
		await get_parent().ready
	await get_tree().physics_frame
	if not enabled:
		_startup_state = "STOPPED"
		startup_finished.emit(get_startup_status())
		return
	if spawn_points.is_empty():
		_startup_state = "NO_SPAWN_POINTS"
		push_warning("[GWO Preset] No Spawn Points configured. Set them in the Spawner Inspector.")
		startup_finished.emit(get_startup_status())
		return
	var map: RID = (get_parent() as Node2D).get_world_2d().navigation_map
	var waited: int = 0
	while waited < 300:
		if map.is_valid() and NavigationServer2D.map_get_iteration_id(map) > 0:
			if NavigationServer2D.map_get_closest_point(map, navigation_probe).distance_to(navigation_probe) < 4.0:
				break
		await get_tree().physics_frame
		waited += 1
	if waited >= 300:
		_startup_state = "NAVIGATION_FAILED"
		push_error("[GWO Preset] Navigation not ready or probe is outside mesh; spawning stopped.")
		startup_finished.emit(get_startup_status())
		return
	if not enabled:
		_startup_state = "STOPPED"
		startup_finished.emit(get_startup_status())
		return
	_started = true
	var initial_spawned: int = 0
	for _i in initial_enemies:
		if spawn_one():
			initial_spawned += 1
	_initial_spawned = initial_spawned
	_startup_state = "READY" if initial_spawned >= mini(initial_enemies, max_enemies) else "PARTIAL_INITIAL_SPAWN"
	if initial_spawned < mini(initial_enemies, max_enemies):
		push_warning("[GWO Preset] Initial spawn incomplete. Check walkable points, minimum player distance and enemy contract.")
	startup_finished.emit(get_startup_status())


func get_startup_status() -> Dictionary:
	return {"state": _startup_state if enabled else "STOPPED", "initial_spawned": _initial_spawned, "initial_expected": mini(initial_enemies, max_enemies), "live_count": _valid_enemy_count()}

## Static scene-instance preflight, before adding anything to the live tree.
func validate_enemy_scene(check_contact: bool = false) -> String:
	if enemy_scene == null:
		return "Enemy Scene is empty. Select preset_enemy.tscn or an inherited scene."
	var sample: Node = enemy_scene.instantiate()
	var issue: String = _enemy_contract_issue(sample)
	if issue.is_empty() and check_contact:
		var hitbox: Area2D = sample.get_node("Hitbox") as Area2D
		var body: PhysicsBody2D = _player as PhysicsBody2D
		if body == null:
			issue = "Auto Contact Damage needs a PhysicsBody2D player."
		elif not hitbox.monitoring or (hitbox.collision_mask & body.collision_layer) == 0:
			issue = "Hitbox monitoring/mask cannot detect Player collision layer."
	if is_instance_valid(sample):
		sample.free()
	return issue

func _enemy_contract_issue(raw: Node) -> String:
	if not (raw is CharacterBody2D):
		return "Enemy Scene root must be CharacterBody2D."
	for method: StringName in [&"apply_gwo_authoritative_rank", &"apply_gwo_pack_context", &"apply_gwo_fresh_formal_target", &"clear_gwo_fresh_formal_target", &"uses_host_gwo_movement_consumer", &"die"]:
		if not raw.has_method(method):
			return "Enemy lacks method " + String(method)
	for property_name: StringName in [&"player", &"provider", &"start_delay_left"]:
		var found: bool = false
		for property: Dictionary in raw.get_property_list():
			if StringName(property.get("name", "")) == property_name:
				found = true
				break
		if not found:
			return "Enemy lacks property " + String(property_name)
	if not raw.has_signal(&"died") or not raw.has_signal(&"touched_player"):
		return "Enemy lacks died or touched_player signal."
	if not (raw.get_node_or_null("NavigationAgent2D") is NavigationAgent2D) or not (raw.get_node_or_null("Hitbox") is Area2D):
		return "Enemy lacks NavigationAgent2D or Hitbox (Area2D)."
	for path: String in ["CollisionShape2D", "Hitbox/CollisionShape2D"]:
		var shape_node: CollisionShape2D = raw.get_node_or_null(path) as CollisionShape2D
		if shape_node == null or shape_node.shape == null or shape_node.disabled:
			return "Enemy collision shape missing/disabled: " + path
	return ""
