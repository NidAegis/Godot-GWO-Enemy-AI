extends Node
## Optional P26 OpenField default Host runtime. Core is still the only Rank/Formal writer.
const DefaultEnemy = preload("res://addons/gwo_ai_defaults/default_enemy.gd")
const HitGate = preload("res://addons/gwo_ai_defaults/default_hit_gate.gd")
const PlayerVelocity = preload("res://addons/gwo_ai_defaults/default_player_velocity.gd")

@export_group("Full wiring / world-space arena")
@export var arena_bounds: Rect2 = Rect2(0, 0, 1800, 950)
@export var auto_spawn_perimeter: bool = true
@export_range(0.0, 1000.0, 1.0) var spawn_margin: float = 50.0
@export_group("Spawn and display")

@export var spawn_interval: float = 0.9
@export var spawn_bounds: Rect2 = Rect2(530, -50, 1320, 1050)
@export var show_extension_controls: bool = true
@onready var gwo_manager = $GWOManager
@onready var gwo_addon_manager = $GWOAddonManager
@onready var gwo_bridge = $GWOBridge
@onready var toolkit = $GWORuntimePanel
@onready var spawn_controller = $SpawnController
@onready var invincibility_controller = $InvincibilityController
@onready var demo_status: Label = $DemoOverlay/ModuleStatus
@onready var inv_button: Button = $DemoOverlay/InvincibilityButton
@onready var spawn_button: Button = $DemoOverlay/SpawnButton

var _player: Node2D
var _mob_scene: PackedScene
var _spawn_parent: Node
var _spawn_position: Callable
var _use_spawn_callback: bool = false
var _hit_gate: RefCounted
var _velocity_sampler = PlayerVelocity.new()
var _configured: bool = false
var _full_wiring: bool = false
var _hit_guard_calls: int = 0
var _last_configuration_error: String = "not_configured"
var _round_active: bool = false
var _session_elapsed: float = 0.0
var _labels_requested: bool = true
var _guide_requested: bool = true
var _radius_visual_requested: bool = false
var _overlay_refresh_elapsed: float = 0.0

# N05 is a Host-owned cap transaction; the P26 Toolkit only issues requests.
# Keep the old Host settings shell and its historical 3..30 cap range, but do
# NOT use its legacy trim_mobs_to_max_count() on this new Bridge/Registry.
const N05_MIN_CAP: int = 3
const N05_MAX_CAP: int = 30
const N05_POLICY: String = "reference_applied_omega_farthest_first"
var _n05_pending_target: int = -1
var _n05_pending_frames: int = 0
var _n05_status: String = "COMPLETE"
var _n05_reason: String = "initial_host_cap"



func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	process_physics_priority = 100
	$DemoOverlay.visible = false
	# Do not show guide/labels before a real Host has wired this runtime.
	gwo_manager.show_surround_guide = false
	gwo_manager.show_separation_radius_visuals = false
	gwo_manager.update_surround_guide()

## Call once from the Host's _ready, after this scene has entered the tree.
## Optional position callable returns world-space Vector2; otherwise rectangular perimeter.
## Optional gate must be an already-bound default_hit_gate object used by the actual Player.
func _configuration_error(reason: String) -> bool:
	_last_configuration_error = reason
	push_error("GWO Defaults configure: " + reason)
	return false

## Beginner full-function route. Player still owns its real death event.
## Call blocks_player_hit() in that event, not in a fabricated callback.
## A valid method name is checked, but only actual collision QA proves coverage.
func configure_full(player: Node2D, enemy_scene: PackedScene, spawn_parent: Node,
		death_handler: StringName) -> bool:
	if _configured:
		return _configuration_error("already configured; use reset_round, not configure again")
	if not is_instance_valid(player) or death_handler == &"" or not player.has_method(death_handler):
		return _configuration_error("Full wiring: Player real hit/death handler missing")
	_velocity_sampler.reset_sample(player)
	if typeof(PlayerVelocity.read(player, _velocity_sampler)) != TYPE_VECTOR2:
		return _configuration_error("Full wiring: explicit velocity callback must have zero arguments and return finite Vector2")
	if not arena_bounds.has_area() or not arena_bounds.position.is_finite() or not arena_bounds.size.is_finite():
		return _configuration_error("Full wiring: arena_bounds must be a finite positive Rect2")
	if not is_finite(spawn_margin) or spawn_margin < 0.0:
		return _configuration_error("Full wiring: spawn_margin must be non-negative")
	var previous_spawn_bounds: Rect2 = spawn_bounds
	if auto_spawn_perimeter:
		spawn_bounds = arena_bounds.grow(spawn_margin)
	var gate = HitGate.new()
	if not gate.bind_consumer(str(player.name) + "." + str(death_handler)):
		spawn_bounds = previous_spawn_bounds
		return _configuration_error("Full wiring: hit gate binding failed")
	_full_wiring = true
	if not configure(player, enemy_scene, spawn_parent, Callable(), gate):
		_full_wiring = false
		_velocity_sampler.reset_sample(null)
		spawn_bounds = previous_spawn_bounds
		return false
	return true

## Use this in the existing confirmed enemy-hit/death event, before death side effects.
## Unconfigured runtime never pretends to provide immunity.
func blocks_player_hit() -> bool:
	if not _configured or not is_instance_valid(_hit_gate):
		return false
	_hit_guard_calls += 1
	return bool(_hit_gate.blocks_hit()) if _hit_gate.has_method(&"blocks_hit") else false

func is_gwo_enemy(body: Node) -> bool:
	return is_instance_valid(body) and body.is_in_group(&"gwo_default_mobs") and not body.is_queued_for_deletion()

## Diagnostic only: guard call observation is not proof of collision protection.
func get_wiring_report() -> Dictionary:
	var inv: Dictionary = invincibility_controller.get_status() if is_instance_valid(invincibility_controller) else {}
	return {"configured": _configured, "full_route": _full_wiring,
		"configuration_error": _last_configuration_error,
		"prediction_input_valid": typeof(_read_player_velocity()) == TYPE_VECTOR2,
		"prediction_source": PlayerVelocity.source(_player, _velocity_sampler if _full_wiring else null),
		"prediction_velocity": _read_player_velocity(),
		"invincibility_installed": bool(inv.get("installed", false)),
		"invincibility_supported": bool(inv.get("supported", false)),
		"hit_guard_calls": _hit_guard_calls,
		"round_active": _round_active,
		"spawn_status": spawn_controller.get_status() if is_instance_valid(spawn_controller) else {}}

func configure(player: Node2D, enemy_scene: PackedScene, spawn_parent: Node,
		position_callback: Callable = Callable(), hit_gate: RefCounted = null) -> bool:
	if _configured or not is_node_ready() or not is_instance_valid(player) or enemy_scene == null:
		return _configuration_error("already configured, node not ready, or Player/Enemy Scene missing")
	if not is_instance_valid(spawn_parent) or not spawn_parent.is_inside_tree() or not player.is_inside_tree():
		return _configuration_error("Player and spawn parent must be in scene tree")
	if not position_callback.is_null() and (not position_callback.is_valid() or position_callback.get_argument_count() != 0):
		return _configuration_error("spawn callback must have zero arguments")
	if not get_tree().get_nodes_in_group(&"gwo_defaults_runtime_active").is_empty() or not get_tree().get_nodes_in_group(&"gwo_default_mobs").is_empty():
		return _configuration_error("only one active default arena is supported")
	if not player.has_method(&"get_world_position") or Callable(player, "get_world_position").get_argument_count() != 0:
		return _configuration_error("Player lacks get_world_position()")
	var player_position: Variant = player.call(&"get_world_position")
	if typeof(player_position) != TYPE_VECTOR2:
		return _configuration_error("Player position must be a Vector2")
	var checked_position: Vector2 = player_position
	if not checked_position.is_finite():
		return _configuration_error("Player position must be finite")
	if _full_wiring and not checked_position.is_equal_approx(player.global_position):
		return _configuration_error("Full wiring: get_world_position must return Player.global_position")
	if _full_wiring and get_tree().get_nodes_in_group(&"gwo_manager").size() != 1:
		return _configuration_error("Full wiring: remove duplicate Core Manager nodes")
	if not is_finite(spawn_interval) or spawn_interval <= 0.0 or not spawn_bounds.has_area() or not spawn_bounds.position.is_finite() or not spawn_bounds.size.is_finite():
		return _configuration_error("invalid spawn_interval or spawn_bounds")
	if gwo_manager.max_mob_count < N05_MIN_CAP or gwo_manager.max_mob_count > N05_MAX_CAP:
		return _configuration_error("max_mob_count must be 3..30")
	var probe: Node = enemy_scene.instantiate()
	if not is_instance_valid(probe):
		return _configuration_error("Enemy Scene cannot instantiate")
	var valid_enemy: bool = probe is DefaultEnemy
	var enemy_error: String = ""
	if valid_enemy and _full_wiring:
		var body = probe as RigidBody2D
		if not is_zero_approx(body.gravity_scale) or body.freeze:
			enemy_error = "Enemy gravity_scale must be 0 and freeze must be OFF"
		elif not (probe.get_node_or_null(NodePath(probe.get("visual_path"))) is CanvasItem):
			enemy_error = "Enemy visual_path must point to its visible Sprite2D/AnimatedSprite2D/CanvasItem"
		else:
			var has_shape: bool = false
			for child in probe.get_children():
				if child is CollisionShape2D and not child.disabled and child.shape != null:
					has_shape = true
				elif child is CollisionPolygon2D and not child.disabled and child.polygon.size() >= 3:
					has_shape = true
			if not has_shape:
				enemy_error = "Enemy requires an enabled direct collision shape/polygon"
	if valid_enemy and _full_wiring and player is Area2D:
		var area := player as Area2D
		var enemy_body := probe as RigidBody2D
		if not area.monitoring or (area.collision_mask & enemy_body.collision_layer) == 0:
			push_warning("GWO Defaults: direct Player Area2D body_entered may not fire; check Monitoring and Player Mask vs Enemy Layer, or use your actual separate hitbox")
	probe.free()
	if not valid_enemy:
		return _configuration_error("Enemy root must inherit default_enemy.gd (RigidBody2D)")
	if not enemy_error.is_empty():
		return _configuration_error(enemy_error)
	if not gwo_bridge.set_player_reference(player):
		return _configuration_error("Bridge rejected Player")
	_player = player
	_mob_scene = enemy_scene
	_spawn_parent = spawn_parent
	_spawn_position = position_callback
	_use_spawn_callback = not position_callback.is_null()
	_hit_gate = hit_gate
	gwo_manager.bind_player(player)
	var register_callback := Callable(gwo_addon_manager, "register_enemy")
	if not gwo_bridge.enemy_spawned.is_connected(register_callback):
		gwo_bridge.enemy_spawned.connect(register_callback)
	if not gwo_addon_manager.set_setting(&"formal_gwo_for_omega", gwo_manager.use_formal_gwo_for_omega):
		return _configuration_error("Core rejected initial Formal GWO setting")
	if not spawn_controller.configure(Callable(self, "_host_can_spawn"), Callable(self, "_host_request_spawn"), spawn_interval):
		return _configuration_error("Spawn Controller rejected setup")
	if is_instance_valid(_hit_gate):
		if not (_hit_gate.has_method(&"host_hit_gate_capability") and _hit_gate.has_method(&"host_hit_gate_readback") and _hit_gate.has_method(&"host_hit_gate_set_enabled")):
			push_warning("GWO Defaults: Invincibility gate lacks its three callbacks; Unsupported.")
		elif not invincibility_controller.install(Callable(_hit_gate, "host_hit_gate_capability"),
				Callable(_hit_gate, "host_hit_gate_readback"), Callable(_hit_gate, "host_hit_gate_set_enabled")):
			push_warning("GWO Defaults: Invincibility install rejected; inspect actual status.")
	if _full_wiring:
		var inv_status: Dictionary = invincibility_controller.get_status()
		if not bool(inv_status.get("installed", false)) or not bool(inv_status.get("supported", false)) or str(inv_status.get("reason", "")) != "applied":
			if bool(inv_status.get("installed", false)):
				invincibility_controller.uninstall()
			return _configuration_error("Full wiring: Invincibility installation/readback failed")
	toolkit.developer_view_visibility_changed.connect(_on_developer_view_changed)
	toolkit.gwo_debug_visual_visibility_changed.connect(_on_developer_visuals_changed)
	inv_button.pressed.connect(_on_invincibility_button_pressed)
	spawn_button.pressed.connect(_on_spawn_button_pressed)
	_configured = true
	_last_configuration_error = ""
	add_to_group(&"gwo_defaults_runtime_active")
	gwo_bridge.forward_player_world_position(gwo_addon_manager)
	toolkit.status_provider_path = toolkit.get_path_to(self)
	_sync_legacy_host_visuals()
	_refresh_demo_status()
	set_process(true)
	set_physics_process(_full_wiring)
	return true

## Reset after teleport/respawn, before the next movement sample.
func reset_player_prediction() -> void:
	_velocity_sampler.reset_sample(_player)

func _read_player_velocity() -> Variant:
	return PlayerVelocity.read(_player, _velocity_sampler if _full_wiring else null)

func _physics_process(delta: float) -> void:
	if _configured and _full_wiring:
		_velocity_sampler.sample(_player, delta)

func _process(delta: float) -> void:
	if not _configured:
		return
	_session_elapsed += delta
	_overlay_refresh_elapsed += delta
	if _overlay_refresh_elapsed >= 0.3:
		_overlay_refresh_elapsed = 0.0
		_refresh_demo_status()
	gwo_bridge.process_invalid_open_field_adapter_states(gwo_addon_manager)
	_n05_settle_if_ready()
	gwo_bridge.forward_player_world_position(gwo_addon_manager)
	gwo_addon_manager.process_rank_update(delta)
	gwo_addon_manager.process_omega_formal_gwo_target_update(delta)

func start_round(enable_spawn: bool = true) -> bool:
	if not _configured or not is_instance_valid(_player):
		return false
	reset_player_prediction()
	_round_active = true
	var accepted: bool = spawn_controller.set_enabled(enable_spawn)
	if not accepted:
		_round_active = false
	_refresh_demo_status()
	return accepted

func stop_round() -> void:
	_round_active = false
	if is_instance_valid(spawn_controller):
		spawn_controller.set_enabled(false)
	if _configured:
		_refresh_demo_status()

## Non-combat round cleanup. Registry/Bridge settle on subsequent frames.
func reset_round() -> void:
	stop_round()
	reset_player_prediction()
	if not _configured:
		return
	for enemy in gwo_manager.get_valid_mobs():
		enemy.queue_free()

## True death, called before queue_free by Host; no fake death for cap/round removal.
func notify_enemy_died(enemy: Node2D) -> bool:
	if not _configured or not is_instance_valid(enemy) or not enemy.is_in_group(&"gwo_default_mobs") or enemy.is_queued_for_deletion():
		return false
	return gwo_bridge.notify_external_open_field_enemy_died(enemy)

## Public Host wiring: use these instead of accessing internal managers.
func get_enemies() -> Array:
	return gwo_manager.get_valid_mobs() if _configured else []

## True death and removal in one call. Only for a confirmed combat death.
func kill_enemy(enemy: Node2D) -> bool:
	if not notify_enemy_died(enemy):
		return false
	enemy.queue_free()
	return true

## Non-combat removal: do not emit a true-death event.
func despawn_enemy(enemy: Node2D) -> bool:
	if not _configured or not is_instance_valid(enemy) or not enemy.is_in_group(&"gwo_default_mobs") or enemy.is_queued_for_deletion():
		return false
	enemy.queue_free()
	return true

## Default manual spawn uses the same capacity / lifecycle path as the Timer.
func spawn_one() -> bool:
	return _host_request_spawn()

func default_spawn_position() -> Vector2:
	var s: Vector2 = spawn_bounds.size
	var d: float = randf() * (2.0 * (s.x + s.y))
	var p: Vector2 = spawn_bounds.position
	if d < s.x:
		return p + Vector2(d, 0)
	d -= s.x
	if d < s.y:
		return p + Vector2(s.x, d)
	d -= s.y
	if d < s.x:
		return p + Vector2(s.x - d, s.y)
	d -= s.x
	return p + Vector2(0, s.y - d)

func _host_can_spawn() -> Dictionary:
	if not _configured or not is_instance_valid(_player) or not is_instance_valid(_spawn_parent):
		return {"allowed": false, "reason": "host_not_configured"}
	if _n05_pending_target >= 0:
		return {"allowed": false, "reason": "n05_cap_settlement_pending"}
	if not _round_active or not _player.is_visible_in_tree():
		return {"allowed": false, "reason": "round_inactive"}
	if not _n05_counts_settled():
		return {"allowed": false, "reason": "lifecycle_not_settled"}
	if not gwo_manager.can_spawn_mob():
		return {"allowed": false, "reason": "host_mob_cap"}
	return {"allowed": true, "reason": "host_ready"}

func _host_request_spawn() -> bool:
	if not bool(_host_can_spawn().get("allowed", false)):
		return false
	if _use_spawn_callback and not _spawn_position.is_valid():
		return false
	var position_value: Variant = _spawn_position.call() if _use_spawn_callback else default_spawn_position()
	if typeof(position_value) != TYPE_VECTOR2:
		return false
	return spawn_one_at(position_value as Vector2)

## Host can supply its own world-space position without writing Bridge or AI code.
func spawn_one_at(world_position: Vector2) -> bool:
	if not bool(_host_can_spawn().get("allowed", false)) or not world_position.is_finite():
		return false
	var mob = _mob_scene.instantiate()
	if not (mob is DefaultEnemy):
		mob.free()
		push_error("GWO Defaults: Enemy must extend default_enemy.gd (RigidBody2D).")
		return false
	# Apply initial spawn settings before Enemy._ready consumes the delay.
	gwo_manager.apply_gwo_settings_to_mob(mob, true)
	if _full_wiring:
		mob.game_area_origin = arena_bounds.position
		mob.game_area_size = arena_bounds.size
		mob.player_velocity_sampler = _velocity_sampler
	mob.set_target(_player)
	mob.position = (_spawn_parent as Node2D).to_local(world_position) if _spawn_parent is Node2D else world_position
	_spawn_parent.add_child(mob)
	gwo_manager.register_mob(mob)
	gwo_bridge.forward_player_world_position(gwo_addon_manager)
	var adapter: Variant = gwo_bridge.accept_external_open_field_enemy(mob)
	if not is_instance_valid(adapter) or not gwo_addon_manager.p21_n05_has_registered_adapter(adapter):
		mob.queue_free()
		return false
	_sync_legacy_host_visuals()
	return true

func _dev_allowed() -> bool:
	return _configured and toolkit.is_developer_view_enabled() and toolkit.is_runtime_panel_enabled()

func _visual_allowed() -> bool:
	return _configured and toolkit.are_gwo_debug_visuals_enabled()

func _on_developer_view_changed(_enabled: bool) -> void:
	_sync_legacy_host_visuals()
	_refresh_demo_status()

func _on_developer_visuals_changed(_enabled: bool) -> void:
	_sync_legacy_host_visuals()

func _sync_legacy_host_visuals() -> void:
	var allowed: bool = _visual_allowed()
	gwo_manager.show_debug_label = allowed and _labels_requested
	gwo_manager.show_surround_guide = allowed and _guide_requested
	gwo_manager.show_separation_radius_visuals = allowed and _radius_visual_requested
	gwo_manager.update_surround_guide()
	for mob in gwo_manager.get_valid_mobs():
		mob.show_debug_label = gwo_manager.show_debug_label
		mob.show_dev_rank_colors = allowed
		mob.set_wolf_rank(str(mob.get_gwo_authoritative_rank()))

func _refresh_demo_status() -> void:
	$DemoOverlay.visible = show_extension_controls and _dev_allowed()
	if not $DemoOverlay.visible:
		return
	var spawn: Dictionary = spawn_controller.get_status()
	var inv: Dictionary = invincibility_controller.get_status()
	var actual: String = ("ON" if bool(inv.get("actual_enabled", false)) else "OFF") if bool(inv.get("supported", false)) and bool(inv.get("installed", false)) else "UNSUPPORTED"
	var requested: String = "ON" if bool(inv.get("requested", false)) else "OFF"
	demo_status.text = ("GWO DEFAULT HOST / OPEN FIELD\n"
		+ "GWO: %s | Formal: %s | Mobs: %d/%d\n" % [
			gwo_manager.ai_mode, "ON" if gwo_manager.use_formal_gwo_for_omega else "OFF",
			gwo_manager.get_current_mob_count(), gwo_manager.max_mob_count]
		+ "Spawn: %s | Timer %s | Accepted %d\n" % [
			str(spawn.get("state", "N/A")),
			"RUN" if bool(spawn.get("timer_running", false)) else "STOP",
			int(spawn.get("accepted", 0))]
		+ "Invincibility: Requested %s / Actual %s\n" % [requested, actual]
		+ "P26 Core + Toolkit + Spawn + Invincibility")
	inv_button.text = "Invincibility Actual: " + actual + " (toggle)"
	inv_button.disabled = not (bool(inv.get("supported", false)) and bool(inv.get("installed", false)))
	spawn_button.text = "Spawn: " + ("ON" if bool(spawn.get("enabled", false)) else "OFF") + " (toggle)"
	spawn_button.disabled = not _round_active

func _on_invincibility_button_pressed() -> void:
	if not _dev_allowed():
		return
	var before: Dictionary = invincibility_controller.get_status()
	if not bool(before.get("supported", false)) or not bool(before.get("installed", false)):
		return
	invincibility_controller.request_enabled(not bool(before.get("requested", false)))
	_refresh_demo_status()

func _on_spawn_button_pressed() -> void:
	if not _dev_allowed() or not _round_active:
		return
	var before: Dictionary = spawn_controller.get_status()
	spawn_controller.set_enabled(not bool(before.get("enabled", false)))
	_refresh_demo_status()


# Toolkit status Readback: real Host mob group and authoritative raw Mob Rank.

func get_gwo_runtime_readback() -> Dictionary:
	var ranks: Dictionary = {"Alpha": 0, "Beta": 0, "Delta": 0, "Omega": 0}
	var mobs: Array = gwo_manager.get_valid_mobs()
	for mob in mobs:
		var rank: String = str(mob.get_gwo_authoritative_rank())
		if ranks.has(rank):
			ranks[rank] += 1
	return {"session_seconds": _session_elapsed,
		"mode": "GWO" if gwo_manager.ai_mode == "GWO" else "DIRECT",
		"mob_count": mobs.size(), "rank_counts": ranks}

func request_gwo_mode_toggle() -> bool:
	if not _dev_allowed():
		return false
	gwo_manager.toggle_ai_mode()
	gwo_manager.apply_settings_to_all_mobs()
	gwo_manager.update_wolf_ranks()
	_sync_legacy_host_visuals()
	return true

func get_gwo_formal_readback() -> Dictionary:
	return {"formal_enabled": gwo_manager.use_formal_gwo_for_omega}

func request_gwo_formal_toggle() -> bool:
	if not _dev_allowed():
		return false
	var proposed: bool = not gwo_manager.use_formal_gwo_for_omega
	if not gwo_addon_manager.set_setting(&"formal_gwo_for_omega", proposed):
		return false
	gwo_manager.use_formal_gwo_for_omega = proposed
	gwo_manager.apply_settings_to_all_mobs()
	return true

func get_gwo_move_speed_readback() -> Dictionary:
	return {"supported": true, "value": gwo_manager.mob_move_speed,
		"minimum": 20.0, "maximum": 1500.0, "step": 50.0,
		"unit": "px/s", "consumer_count": gwo_manager.get_current_mob_count()}

func request_gwo_move_speed_step(direction: int) -> bool:
	if not _dev_allowed() or direction not in [-1, 1]:
		return false
	var before: float = gwo_manager.mob_move_speed
	var after: float = clampf(before + float(direction) * 50.0, 20.0, 1500.0)
	if is_equal_approx(before, after):
		return false
	gwo_manager.mob_move_speed = after
	gwo_manager.apply_settings_to_all_mobs()
	return true

func get_p20_behavior_readback(feature: String) -> Dictionary:
	var props: Dictionary = {"omega_slots": "enable_omega_slots",
		"separation": "enable_separation", "prediction": "use_player_prediction"}
	if not props.has(feature):
		return {"supported": false, "reason": "unknown_feature"}
	if feature == "prediction" and typeof(_read_player_velocity()) != TYPE_VECTOR2:
		return {"supported": false, "reason": "player_velocity_not_wired_or_invalid"}
	var count: int = gwo_manager.get_current_mob_count()
	if count <= 0:
		return {"supported": false, "reason": "no_live_consumer"}
	return {"supported": true, "feature": feature,
		"kind": "host_consumer_behavior", "enabled": bool(gwo_manager.get(props[feature])),
		"consumer_count": count}

func request_p20_behavior_toggle(feature: String) -> bool:
	if not _dev_allowed():
		return false
	var before: Dictionary = get_p20_behavior_readback(feature)
	if not bool(before.get("supported", false)):
		return false
	var props: Dictionary = {"omega_slots": "enable_omega_slots",
		"separation": "enable_separation", "prediction": "use_player_prediction"}
	var key: String = props[feature]
	gwo_manager.set(key, not bool(gwo_manager.get(key)))
	gwo_manager.apply_settings_to_all_mobs()
	return true

func get_p20_debug_labels_readback() -> Dictionary:
	return {"supported": true, "kind": "host_applied_rank_labels",
		"enabled": _labels_requested,
		"visible": _visual_allowed() and _labels_requested}

func request_p20_debug_labels_toggle() -> bool:
	if not _dev_allowed() or not _visual_allowed():
		return false
	_labels_requested = not _labels_requested
	_sync_legacy_host_visuals()
	return true

func get_gwo_surround_guide_readback() -> Dictionary:
	return {"supported": true, "kind": "host_visual_preview",
		"enabled": _guide_requested, "visible": _visual_allowed() and _guide_requested,
		"radius_px": gwo_manager.omega_slot_radius}

func request_gwo_surround_guide_toggle() -> bool:
	if not _dev_allowed() or not _visual_allowed():
		return false
	_guide_requested = not _guide_requested
	_sync_legacy_host_visuals()
	return true

func get_gwo_separation_guide_readback() -> Dictionary:
	var count: int = gwo_manager.get_current_mob_count()
	return {"supported": true, "kind": "host_separation_radius_visual",
		"enabled": _radius_visual_requested,
		"visible": _visual_allowed() and _radius_visual_requested and count > 0,
		"allowed": _visual_allowed(),
		"behavior_enabled": gwo_manager.enable_separation,
		"valid_enemy_count": count,
		"radius_px": gwo_manager.separation_radius}

func request_gwo_separation_guide_toggle() -> bool:
	if not _dev_allowed() or not _visual_allowed():
		return false
	_radius_visual_requested = not _radius_visual_requested
	_sync_legacy_host_visuals()
	return true


# P26 Toolkit N05: Host-owned cap, with readback from live Raw + Registry state.
# N05 must never be reported Supported just because a +/- UI exists.

func get_p21_numeric_readback(feature: String) -> Dictionary:
	if feature == "max_mob_count":
		return _n05_readback()
	var supported: Dictionary = {
		"omega_slot_radius": ["omega_slot_radius", 20.0, 900.0, 20.0, "px"],
		"separation_radius": ["separation_radius", 0.0, 500.0, 10.0, "px"],
		"enemy_start_delay": ["enemy_start_delay", 0.0, 10.0, 0.25, "s"]}
	if feature == "rank_update_interval":
		var core: Dictionary = gwo_addon_manager.get_p21_rank_interval_readback()
		if core.is_empty():
			return {"supported": false, "reason": "core_unsupported"}
		return {"supported": true, "value": core["value"],
			"minimum": core["minimum"], "maximum": core["maximum"],
			"step": core["step"], "unit": "s", "owner": "P26 Core Manager"}
	if not supported.has(feature):
		return {"supported": false, "reason": "no_settled_host_cap_contract"}
	var spec: Array = supported[feature]
	var data: Dictionary = {"supported": true, "value": float(gwo_manager.get(spec[0])),
		"minimum": spec[1], "maximum": spec[2], "step": spec[3],
		"unit": spec[4], "owner": "Default Host Settings"}
	if feature == "enemy_start_delay":
		data["policy"] = "future_spawns_only"
	return data

func request_p21_numeric_step(feature: String, direction: int) -> bool:
	if not _dev_allowed() or direction not in [-1, 1]:
		return false
	if feature == "max_mob_count":
		return _n05_request_cap_step(direction)
	var before: Dictionary = get_p21_numeric_readback(feature)
	if not bool(before.get("supported", false)):
		return false
	var after: float = clampf(float(before["value"]) + float(direction) * float(before["step"]),
		float(before["minimum"]), float(before["maximum"]))
	if is_equal_approx(after, float(before["value"])):
		return false
	if feature == "rank_update_interval":
		if not gwo_addon_manager.set_p21_rank_update_interval(after):
			return false
		gwo_manager.rank_update_interval = after
		return true
	var props: Dictionary = {"omega_slot_radius": "omega_slot_radius",
		"separation_radius": "separation_radius", "enemy_start_delay": "enemy_start_delay"}
	gwo_manager.set(props[feature], after)
	gwo_manager.apply_settings_to_all_mobs()
	_sync_legacy_host_visuals()
	return true




# N05 applied-Omega cap: a local demonstration Host implementation, not a
# generic GWO addon algorithm. The Addon remains authoritative for applied Rank;
# the Host remains authoritative for spawn, despawn and physical enemy lifetime.

func _n05_raw_count() -> int:
	# Deliberately includes queued raw enemies until SceneTree has freed them.
	# This prevents a cap being committed before Bridge/Registry settle.
	var result: int = 0
	for mob in get_tree().get_nodes_in_group(&"gwo_default_mobs"):
		if is_instance_valid(mob):
			result += 1
	return result

func _n05_registry_count() -> int:
	if not is_instance_valid(gwo_addon_manager) or not gwo_addon_manager.has_method(&"p21_n05_registered_count"):
		return -1
	return int(gwo_addon_manager.p21_n05_registered_count())

func _n05_mapping_count() -> int:
	if not is_instance_valid(gwo_bridge) or not gwo_bridge.has_method(&"p21_n05_mapping_count"):
		return -1
	return int(gwo_bridge.p21_n05_mapping_count())

func _n05_counts_settled() -> bool:
	var active_count: int = _n05_raw_count()
	var registered_count: int = _n05_registry_count()
	var mapping_count: int = _n05_mapping_count()
	return registered_count >= 0 and mapping_count >= 0 and active_count == registered_count and registered_count == mapping_count

func _n05_readback() -> Dictionary:
	if not is_instance_valid(spawn_controller) or not is_instance_valid(gwo_manager):
		return {"supported": false, "reason": "missing_host_authority"}
	var active_count: int = _n05_raw_count()
	var registered_count: int = _n05_registry_count()
	var mapping_count: int = _n05_mapping_count()
	if registered_count < 0 or mapping_count < 0:
		return {"supported": false, "reason": "missing_registry_or_bridge_probe"}
	# An external combat removal can briefly be between queue_free and cleanup.
	# This is not an N05 capability claim until that pre-existing activity settles.
	if _n05_pending_target < 0 and (active_count != registered_count or registered_count != mapping_count):
		return {"supported": false, "reason": "external_lifecycle_not_settled"}
	return {"supported": true, "value": float(gwo_manager.max_mob_count),
		"minimum": N05_MIN_CAP, "maximum": N05_MAX_CAP, "step": 1.0,
		"unit": "mobs", "owner": "Default Host Spawn/Cap",
		"active_count": active_count, "registered_count": registered_count,
		"policy": N05_POLICY, "pending": _n05_pending_target >= 0,
		"status": _n05_status, "reason": _n05_reason}

func _n05_omega_farther_first(a: Node2D, b: Node2D) -> bool:
	var player: Node2D = _player
	var a_distance: float = a.global_position.distance_squared_to(player.global_position)
	var b_distance: float = b.global_position.distance_squared_to(player.global_position)
	if not is_equal_approx(a_distance, b_distance):
		return a_distance > b_distance
	return a.get_instance_id() < b.get_instance_id()

func _n05_request_cap_step(direction: int) -> bool:
	if not is_instance_valid(_player) or _n05_pending_target >= 0 or _n05_status == "ERROR":
		return false
	if not _n05_counts_settled():
		_n05_status = "REJECTED"
		_n05_reason = "raw_bridge_registry_not_settled"
		return false
	var old_cap: int = int(gwo_manager.max_mob_count)
	var proposed: int = clampi(old_cap + direction, N05_MIN_CAP, N05_MAX_CAP)
	if proposed == old_cap:
		return false
	var live_mobs: Array = gwo_manager.get_valid_mobs()
	var excess: int = maxi(0, live_mobs.size() - proposed)
	if excess == 0:
		gwo_manager.max_mob_count = proposed
		_n05_status = "COMPLETE"
		_n05_reason = "cap_changed_no_trim_needed"
		_refresh_demo_status()
		return true

	# Candidates must be actual, presently applied Omega. Never use the
	# temporary Direct/Chaser display overlay as the authoritative Rank.
	var candidates: Array[Node2D] = []
	for mob in live_mobs:
		if not is_instance_valid(mob) or mob.is_queued_for_deletion():
			continue
		if not mob.has_method(&"get_gwo_authoritative_rank"):
			_n05_status = "REJECTED"
			_n05_reason = "missing_applied_rank"
			return false
		if String(mob.get_gwo_authoritative_rank()) != "Omega":
			continue
		var mapping: Dictionary = gwo_bridge.p21_n05_mapping_status(mob.get_instance_id())
		if not bool(mapping.get("present", false)) or not bool(mapping.get("valid", false)):
			_n05_status = "REJECTED"
			_n05_reason = "omega_adapter_mapping_unsettled"
			return false
		candidates.append(mob as Node2D)
	if candidates.size() < excess:
		_n05_status = "REJECTED"
		_n05_reason = "not_enough_applied_omega_to_preserve_leaders"
		return false
	candidates.sort_custom(_n05_omega_farther_first)

	# Reserve the target before queueing frees: this blocks the sole Spawn
	# Controller's Host callback throughout the asynchronous Registry settlement.
	_n05_pending_target = proposed
	_n05_pending_frames = 0
	_n05_status = "PENDING"
	_n05_reason = "awaiting_raw_bridge_registry_settlement"
	for index in range(excess):
		# N05 is non-death despawn: never call the true-death Adapter signal.
		candidates[index].queue_free()
	_refresh_demo_status()
	return true

func _n05_settle_if_ready() -> void:
	if _n05_pending_target < 0:
		return
	_n05_pending_frames += 1
	if _n05_counts_settled() and _n05_raw_count() <= _n05_pending_target:
		gwo_manager.max_mob_count = _n05_pending_target
		_n05_pending_target = -1
		_n05_status = "COMPLETE"
		_n05_reason = "applied_omega_trim_settled"
		# Let the same addon Manager refresh applied leadership after removals.
		# The legacy shell only consumes these ranks (it never computes them).
		gwo_addon_manager.apply_rank_assignments()
		gwo_manager.update_wolf_ranks()
		_refresh_demo_status()
	elif _n05_pending_frames > 30:
		# Do not commit the new cap or silently pretend the registry is settled.
		# Keep pending=true while ERROR; this locks the Toolkit N05 +/- controls.
		_n05_status = "ERROR"
		_n05_reason = "settlement_timeout_inspect_raw_bridge_registry"

func _exit_tree() -> void:
	if is_in_group(&"gwo_defaults_runtime_active"):
		remove_from_group(&"gwo_defaults_runtime_active")
	if is_instance_valid(spawn_controller):
		spawn_controller.set_enabled(false)
	if is_instance_valid(invincibility_controller):
		var status: Dictionary = invincibility_controller.get_status()
		if bool(status.get("installed", false)):
			if not invincibility_controller.uninstall():
				push_warning("GWO Defaults: Invincibility baseline restore conflict")

