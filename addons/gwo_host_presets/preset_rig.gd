extends Node2D
## Reusable wiring component for an existing single-player 2D Host.
## No game loop, player input, HP, attack, map or restart rules are imposed.

signal enemy_spawned(enemy: Node2D)
signal enemy_died(enemy: Node2D)
signal enemy_touched_player(enemy: Node2D)

const CoreWiring = preload("res://addons/gwo_host_presets/core_wiring.gd")
@export var player_path: NodePath = NodePath("../Player")
## Advanced legacy path only. Leave empty when using bind_damage_consumer().
@export var damage_host_path: NodePath = NodePath("")
@export var enemy_scene: PackedScene = preload("res://addons/gwo_host_presets/preset_enemy.tscn")
@export var spawn_points: Array[Vector2] = []
@export var navigation_probe: Vector2 = Vector2(680, 400)
## Enable for full GWO + real damage/invincibility route. False permits movement-only.
@export var require_damage_wiring: bool = false
@export var auto_contact_damage: bool = true
@export_range(1, 100, 1) var contact_damage_amount: int = 1
@export_range(0.01, 60.0, 0.01) var contact_damage_interval: float = 1.0
@export var show_invincibility_ring: bool = true
@export_range(1.0, 500.0, 1.0) var invincibility_ring_radius: float = 17.0
@export var initial_enemies: int = 4
@export var max_enemies: int = 12
@export var spawn_interval: float = 1.6
@export var min_player_distance: float = 320.0
var core_ready: bool = false
var _started: bool = false
var _player: Node2D = null
var _contact_left: float = 0.0
var _stopped: bool = false
var _damage_host: Node = null
var _startup_error: String = ""
var _binding_error: String = ""

@onready var _manager: Node = $GWOManager
@onready var _bridge: Node = $GWOBridge
@onready var _provider: Node = $GWOHostProvider
@onready var _spawner: Node = $Spawner
@onready var _controls: Node = $HostControls
@onready var _gate: Node = $DamageGate

func _ready() -> void:
	# Existing Host can bind its damage callback/connect signals in its own _ready().
	if not get_parent().is_node_ready():
		await get_parent().ready
	start()

func start() -> bool:
	if _started or _stopped:
		return core_ready
	_started = true
	if not _binding_error.is_empty():
		return _fail_start(_binding_error)
	var player: Node2D = get_node_or_null(player_path) as Node2D
	if not is_instance_valid(player) or not player.is_in_group(&"player") or get_tree().get_nodes_in_group(&"player").size() != 1:
		return _fail_start("Player Path must be the only Node2D in group player.")
	_player = player
	if not global_transform.is_equal_approx(Transform2D.IDENTITY) or not $Enemies.transform.is_equal_approx(Transform2D.IDENTITY):
		return _fail_start("Keep AI global transform and Enemies local transform at identity (including parent scale/rotation/position).")
	if spawn_points.is_empty() or initial_enemies < 0 or max_enemies < 4 or max_enemies > 20 or not is_finite(spawn_interval) or spawn_interval <= 0.0 or not is_finite(min_player_distance) or min_player_distance < 0.0 or not navigation_probe.is_finite():
		return _fail_start("Invalid spawn configuration; check Spawn Points, Max Enemies 4–20 and positive interval.")
	for point: Vector2 in spawn_points:
		if not point.is_finite():
			return _fail_start("Spawn Points must contain finite world coordinates.")
	if not bool(_provider.call(&"bind_player", player)) or not bool(_spawner.call(&"bind_player", player)):
		return _fail_start("Player binding failed. Spawner Auto Start must be OFF.")
	_spawner.set(&"enemy_scene", enemy_scene)
	_spawner.set(&"spawn_points", spawn_points)
	_spawner.set(&"navigation_probe", navigation_probe)
	_spawner.set(&"initial_enemies", initial_enemies)
	_spawner.set(&"max_enemies", max_enemies)
	_spawner.set(&"spawn_interval", spawn_interval)
	_spawner.set(&"min_player_distance", min_player_distance)
	if not damage_host_path.is_empty():
		_damage_host = get_node_or_null(damage_host_path)
		if not is_instance_valid(_damage_host):
			return _fail_start("Damage Host Path points to a missing node; clear it for the default gate.")
	else:
		var capability: Dictionary = _gate.call(&"get_invincibility_capability")
		if bool(capability.get("supported", false)):
			_damage_host = _gate
	if require_damage_wiring and _damage_host != _gate:
		return _fail_start("Full route needs bind_damage_consumer() or bind_damage_event() in parent _ready and empty Damage Host Path.")
	if _damage_host == _gate and auto_contact_damage and str(_gate.call(&"get_damage_binding_mode")) == "FIXED_HIT_EVENT" and contact_damage_amount != 1:
		return _fail_start("Fixed hit event requires Contact Damage Amount = 1; use amount consumer for variable damage.")
	if require_damage_wiring and (not bool(_controls.get(&"install_invincibility")) or not bool(_controls.get(&"install_spawn"))):
		return _fail_start("Full route needs HostControls Install Invincibility and Install Spawn ON.")
	if not is_instance_valid(_damage_host):
		push_warning("[GWO Preset Rig] Movement-only: no damage consumer; Invincibility unavailable.")
	var scene_issue: String = _spawner.call(&"validate_enemy_scene", auto_contact_damage and _damage_host == _gate)
	if not scene_issue.is_empty():
		return _fail_start(scene_issue)
	if not CoreWiring.connect_core(_manager, _bridge, self, bool(_provider.get(&"formal_enabled"))):
		return _fail_start("Core wiring failed. No enemies started.")
	_spawner.connect(&"enemy_spawned", _on_enemy_spawned)
	_spawner.connect(&"startup_finished", _on_startup_finished)
	_controls.call(&"setup", _damage_host, _provider, _spawner)
	if require_damage_wiring and (not is_instance_valid(_controls.get(&"invincibility_controller")) or not is_instance_valid(_controls.get(&"spawn_controller"))):
		return _fail_start("Required extension installation failed. Check Output.")
	core_ready = true
	if not bool(_spawner.call(&"start")):
		return _fail_start("Spawner start failed.")
	return core_ready

func _fail_start(reason: String) -> bool:
	_startup_error = reason
	stop_gameplay()
	push_error("[GWO Preset Rig] " + reason)
	return false

func _on_startup_finished(status: Dictionary) -> void:
	if str(status.get("state", "")) == "NAVIGATION_FAILED":
		_fail_start("Navigation probe failed. Fix the navmesh/probe and reload.")
	print("[GWO Preset Rig] ", get_wiring_status())

func _physics_process(delta: float) -> void:
	if not core_ready:
		return
	if not is_instance_valid(_player) or _player.is_queued_for_deletion():
		stop_gameplay()
		return
	if _damage_host == _gate:
		var capability: Dictionary = _gate.call(&"get_invincibility_capability")
		if not bool(capability.get("supported", false)):
			_fail_start("Bound damage consumer became invalid. Correct the wiring and reload.")
			return
	CoreWiring.tick(_manager, _bridge, delta)
	_contact_left = maxf(0.0, _contact_left - delta)
	if auto_contact_damage and _damage_host == _gate and _contact_left <= 0.0 and _is_touching_enemy():
		if try_damage(contact_damage_amount):
			_contact_left = maxf(0.01, contact_damage_interval)

func _on_enemy_spawned(enemy: Node2D) -> void:
	enemy.connect(&"died", _on_enemy_died)
	enemy.connect(&"touched_player", _on_enemy_touched_player)
	enemy_spawned.emit(enemy)

func _on_enemy_died(enemy: Node2D) -> void:
	if not CoreWiring.notify_death(_bridge, enemy):
		push_error("[GWO Preset Rig] Real death could not be forwarded to Core.")
	enemy_died.emit(enemy)

func _on_enemy_touched_player(enemy: Node2D) -> void:
	enemy_touched_player.emit(enemy)

## Game-over hook: stop new spawning and enemy/core updates (Host decides when).
func stop_gameplay() -> void:
	_stopped = true
	core_ready = false
	if is_instance_valid(_spawner):
		_spawner.set(&"enabled", false)
	if is_instance_valid(_controls):
		var controller: Node = _controls.get(&"spawn_controller") as Node
		if is_instance_valid(controller):
			controller.call(&"set_enabled", false)
		# Freeze buttons and their inspector synchronization as well as the timer.
		_controls.set_deferred(&"process_mode", Node.PROCESS_MODE_DISABLED)
		_controls.set_deferred(&"visible", false)
	$Enemies.set_deferred(&"process_mode", Node.PROCESS_MODE_DISABLED)


## Bridge adapter: no player script getter is required. Only the real player's position is used.
func get_world_position() -> Vector2:
	return _player.global_position if is_instance_valid(_player) else Vector2.ZERO

## Call once in the parent Host _ready(), before Rig starts. Existing HP function stays Host-owned.
## returns_bool=false is ONLY for a void consumer; true means dispatched, not confirmed damage.
func bind_damage_consumer(consumer: Callable, returns_bool: bool = true) -> bool:
	if _started or _stopped:
		push_error("[GWO Preset Rig] Bind in parent _ready before Rig start; reload to change binding.")
		return false
	if not damage_host_path.is_empty() or not is_instance_valid(_gate):
		_binding_error = "Clear Damage Host Path and bind in parent _ready, after Rig children are ready."
		push_error("[GWO Preset Rig] " + _binding_error)
		return false
	if not bool(_gate.call(&"bind_damage_consumer", consumer, returns_bool)):
		_binding_error = "Damage binding rejected. Select exactly one valid callback with the documented signature; reload."
		return false
	return true

## For an existing zero-argument, fixed one-hit function. No custom wrapper needed.
## Same timing as bind_damage_consumer(); select exactly one of the two binding methods.
func bind_damage_event(consumer: Callable, returns_bool: bool = false) -> bool:
	if _started or _stopped:
		push_error("[GWO Preset Rig] Bind in parent _ready before Rig start; reload to change binding.")
		return false
	if not damage_host_path.is_empty() or not is_instance_valid(_gate):
		_binding_error = "Clear Damage Host Path and bind in parent _ready, after Rig children are ready."
		push_error("[GWO Preset Rig] " + _binding_error)
		return false
	if not bool(_gate.call(&"bind_damage_event", consumer, returns_bool)):
		_binding_error = "Damage binding rejected. Select exactly one valid callback with the documented signature; reload."
		return false
	return true

## Route other Host damage sources here too. Never also call the original consumer directly.
func try_damage(amount: int = 1) -> bool:
	if not core_ready or _stopped or _damage_host != _gate:
		return false
	var accepted: bool = bool(_gate.call(&"try_damage", amount))
	var capability: Dictionary = _gate.call(&"get_invincibility_capability")
	if not bool(capability.get("supported", false)):
		_fail_start("Damage consumer became invalid. Correct its signature/return type and reload.")
	return accepted

## Original WallArena shockwave strategy: call from an existing successful attack event.
## Does not implement weapon input, cooldown, enemy HP, or attack effects.
func kill_enemies_in_radius(center: Vector2, radius: float) -> int:
	if not core_ready or not center.is_finite() or radius < 0.0 or not is_finite(radius):
		return 0
	var count: int = 0
	for enemy: Node in $Enemies.get_children():
		if enemy is Node2D and not enemy.is_queued_for_deletion() and enemy.global_position.distance_to(center) <= radius:
			enemy.call(&"die")
			count += 1
	return count

func _is_touching_enemy() -> bool:
	for enemy: Node in $Enemies.get_children():
		var hitbox: Area2D = enemy.get_node_or_null("Hitbox") as Area2D
		if not enemy.is_queued_for_deletion() and hitbox != null and hitbox.overlaps_body(_player):
			return true
	return false

func get_invincibility_ring_visible() -> bool:
	if not core_ready or _stopped or not show_invincibility_ring or not is_instance_valid(_damage_host) or not is_instance_valid(_controls.get(&"invincibility_controller")):
		return false
	if _damage_host == _gate:
		var capability: Dictionary = _gate.call(&"get_invincibility_capability")
		if not bool(capability.get("supported", false)):
			return false
	return bool(_damage_host.call(&"get_invincibility_enabled"))

func get_wiring_status() -> Dictionary:
	var spawn: Dictionary = _spawner.call(&"get_startup_status")
	var invincibility_installed: bool = is_instance_valid(_controls.get(&"invincibility_controller"))
	var capability: Dictionary = _gate.call(&"get_invincibility_capability")
	var gate_bound: bool = bool(capability.get("supported", false))
	var state: String = "NOT_STARTED"
	if not _startup_error.is_empty():
		state = "FAILED"
	elif _stopped:
		state = "STOPPED"
	elif core_ready:
		state = str(spawn.get("state", "UNKNOWN"))
	return {"state": state, "error": _startup_error, "core_ready": core_ready, "stopped": _stopped,
		"spawn": spawn, "damage_consumer_bound": gate_bound,
		"damage_binding_mode": str(_gate.call(&"get_damage_binding_mode")),
		"damage_route": ("INTERNAL_GATE" if gate_bound else "INVALID_GATE") if _damage_host == _gate else ("LEGACY" if is_instance_valid(_damage_host) else "MOVEMENT_ONLY"),
		"require_damage_wiring": require_damage_wiring,
		"invincibility_installed": invincibility_installed,
		"spawn_controller_installed": is_instance_valid(_controls.get(&"spawn_controller")),
		"automatic_contact": core_ready and auto_contact_damage and _damage_host == _gate and gate_bound}

## Optional one-line diagnostic, e.g. call after startup from Remote or your debug action.
func print_wiring_status() -> void:
	print("[GWO Preset Rig] ", get_wiring_status())
