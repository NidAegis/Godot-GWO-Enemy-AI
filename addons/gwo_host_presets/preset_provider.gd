extends Node
## [GWO STEP 3] Host-owned Provider for the optional Runtime Toolkit panel.
##
## The panel (addons/gwo_ai_tools) owns no gameplay state. It reads and requests
## through the public methods below, and every value it shows comes from HERE.
## This node is the single source of truth for the runtime settings that the
## panel can change; enemies read them from this node every frame.
## It discovers its collaborators by sibling name in _ready() so it works no
## matter when the panel's own _ready() polls it.

signal presentation_changed

# --- Host-owned runtime settings -------------------------------------------------
@export var direct_mode: bool = false
@export var formal_enabled: bool = true
@export var omega_slots_enabled: bool = true
@export var separation_enabled: bool = true
@export var prediction_enabled: bool = true
@export var labels_enabled: bool = true
@export var guide_enabled: bool = false
@export var separation_visuals_enabled: bool = false
@export var move_speed: float = 105.0
@export var omega_slot_radius: float = 90.0
@export var separation_radius: float = 30.0
@export var enemy_start_delay: float = 0.0

# --- Presentation permissions mirrored from the panel -----------------------------
var developer_view: bool = true          # panel Master (Enable Developer View)
var debug_visuals_allowed: bool = true   # Master AND Show GWO Debug Visuals
var show_rank_visuals: bool = true       # enemies show Rank colour
var show_labels: bool = true             # enemies show A/B/D/O labels

const SPEED_MIN: float = 40.0
const SPEED_MAX: float = 300.0
const SPEED_STEP: float = 15.0
const SLOT_RADIUS_MIN: float = 40.0
const SLOT_RADIUS_MAX: float = 200.0
const SLOT_RADIUS_STEP: float = 10.0
const SEPARATION_MIN: float = 10.0
const SEPARATION_MAX: float = 70.0
const SEPARATION_STEP: float = 5.0
const START_DELAY_MIN: float = 0.0
const START_DELAY_MAX: float = 5.0
const START_DELAY_STEP: float = 0.5
const MAX_COUNT_MIN: int = 4
const MAX_COUNT_MAX: int = 20

var _panel: Node = null
var _manager: Node = null
var _spawner: Node = null
var _player: Node2D = null
var _start_msec: int = 0


func _ready() -> void:
	_start_msec = Time.get_ticks_msec()
	_manager = get_node_or_null("../GWOManager")
	_spawner = get_node_or_null("../Spawner")
	_player = get_node_or_null("../Player") as Node2D
	_panel = get_node_or_null("../GWORuntimePanel")
	if is_instance_valid(_panel):
		# Connect, then immediately read the public getters (the panel's own _ready
		# may already have run before this listener was attached).
		_panel.connect(&"gwo_debug_visual_visibility_changed", _on_debug_visuals_changed)
		_panel.connect(&"developer_view_visibility_changed", _on_developer_view_changed)
		developer_view = bool(_panel.call(&"is_developer_view_enabled"))
		debug_visuals_allowed = bool(_panel.call(&"are_gwo_debug_visuals_enabled"))
	if is_instance_valid(_manager):
		_manager.call(&"set_setting", &"formal_gwo_for_omega", formal_enabled)
	_refresh_flags()


func _on_debug_visuals_changed(enabled: bool) -> void:
	debug_visuals_allowed = enabled
	_refresh_flags()


func _on_developer_view_changed(enabled: bool) -> void:
	developer_view = enabled
	_refresh_flags()


func _refresh_flags() -> void:
	show_rank_visuals = developer_view
	show_labels = labels_enabled and developer_view and debug_visuals_allowed
	presentation_changed.emit()


# --- Small public helpers (used by enemies, visuals and host controls) -------------

func get_valid_enemies() -> Array[Node2D]:
	var result: Array[Node2D] = []
	var root: Node = get_node_or_null("../Enemies")
	if not is_instance_valid(root):
		return result
	for node: Node in root.get_children():
		var enemy: Node2D = node as Node2D
		if enemy != null and not enemy.is_queued_for_deletion():
			result.append(enemy)
	return result


func enemy_count() -> int:
	return get_valid_enemies().size()


func bind_player(player_node: Node2D) -> bool:
	if not is_instance_valid(player_node):
		return false
	_player = player_node
	return true


func get_player() -> Node2D:
	return _player


func guide_visible() -> bool:
	return guide_enabled and developer_view and debug_visuals_allowed


func separation_visuals_visible() -> bool:
	return separation_visuals_enabled and developer_view and debug_visuals_allowed and enemy_count() > 0


func _requests_allowed() -> bool:
	return is_instance_valid(_panel) and developer_view and bool(_panel.call(&"is_runtime_panel_enabled"))


# --- P-11 / P-12: session, mode, mob count, rank counts ----------------------------

func get_gwo_runtime_readback() -> Dictionary:
	return {
		"session_seconds": float(Time.get_ticks_msec() - _start_msec) / 1000.0,
		"mode": "DIRECT" if direct_mode else "GWO",
		"mob_count": enemy_count(),
		"rank_counts": _rank_counts(),
	}


func _rank_counts() -> Dictionary:
	var counts: Dictionary = {"Alpha": 0, "Beta": 0, "Delta": 0, "Omega": 0}
	if not is_instance_valid(_manager):
		return counts
	for adapter: Variant in _manager.registered_adapters.values():
		if is_instance_valid(adapter):
			var rank_name: String = String(adapter.get_wolf_rank())
			if counts.has(rank_name):
				counts[rank_name] = int(counts[rank_name]) + 1
	return counts


# --- P-13: F2 mode ------------------------------------------------------------------

func request_gwo_mode_toggle() -> bool:
	if not _requests_allowed():
		return false
	direct_mode = not direct_mode
	return true


# --- P-14: F3 Formal GWO ---------------------------------------------------------------

func get_gwo_formal_readback() -> Dictionary:
	return {"formal_enabled": formal_enabled}


func request_gwo_formal_toggle() -> bool:
	if not _requests_allowed() or not is_instance_valid(_manager):
		return false
	var wanted: bool = not formal_enabled
	if not bool(_manager.call(&"set_setting", &"formal_gwo_for_omega", wanted)):
		return false
	formal_enabled = wanted
	return true


# --- P-15: Move Speed ----------------------------------------------------------------------

func get_gwo_move_speed_readback() -> Dictionary:
	return {
		"supported": true, "value": move_speed, "minimum": SPEED_MIN,
		"maximum": SPEED_MAX, "step": SPEED_STEP, "unit": "px/s",
		"consumer_count": enemy_count(),
	}


func request_gwo_move_speed_step(direction: int) -> bool:
	if not _requests_allowed() or direction not in [-1, 1]:
		return false
	var proposed: float = clampf(move_speed + float(direction) * SPEED_STEP, SPEED_MIN, SPEED_MAX)
	if is_equal_approx(proposed, move_speed):
		return false
	move_speed = proposed
	return true


# --- F11 Surround Guide / F7 Separation visuals / F10 labels ------------------------------

func get_gwo_surround_guide_readback() -> Dictionary:
	# F11 Surround Guide: a ring at the Omega slot radius around the player.
	return {
		"supported": true, "enabled": guide_enabled, "visible": guide_visible(),
		"kind": "host_visual_preview", "radius_px": omega_slot_radius,
	}


func request_gwo_surround_guide_toggle() -> bool:
	if not _requests_allowed():
		return false
	guide_enabled = not guide_enabled
	presentation_changed.emit()
	return true


func get_p20_debug_labels_readback() -> Dictionary:
	return {
		"supported": true, "enabled": labels_enabled, "visible": show_labels,
		"kind": "host_applied_rank_labels",
	}


func request_p20_debug_labels_toggle() -> bool:
	if not _requests_allowed():
		return false
	labels_enabled = not labels_enabled
	_refresh_flags()
	return true


# --- P20: F4 / F5 / F6 behaviour toggles ---------------------------------------------------

func get_p20_behavior_readback(feature: String) -> Dictionary:
	if feature not in ["omega_slots", "separation", "prediction"]:
		return {"supported": false}
	return {
		"supported": true, "feature": feature, "kind": "host_consumer_behavior",
		"enabled": _behavior_value(feature), "consumer_count": enemy_count(),
	}


func request_p20_behavior_toggle(feature: String) -> bool:
	if not _requests_allowed():
		return false
	match feature:
		"omega_slots":
			omega_slots_enabled = not omega_slots_enabled
		"separation":
			separation_enabled = not separation_enabled
		"prediction":
			prediction_enabled = not prediction_enabled
		_:
			return false
	return true


func _behavior_value(feature: String) -> bool:
	match feature:
		"omega_slots":
			return omega_slots_enabled
		"separation":
			return separation_enabled
		_:
			return prediction_enabled


# --- P21: numeric rows -------------------------------------------------------------------------

func get_p21_numeric_readback(feature: String) -> Dictionary:
	match feature:
		"omega_slot_radius":
			return _numeric(omega_slot_radius, SLOT_RADIUS_MIN, SLOT_RADIUS_MAX, SLOT_RADIUS_STEP, "px")
		"separation_radius":
			return _numeric(separation_radius, SEPARATION_MIN, SEPARATION_MAX, SEPARATION_STEP, "px")
		"enemy_start_delay":
			var data: Dictionary = _numeric(enemy_start_delay, START_DELAY_MIN, START_DELAY_MAX, START_DELAY_STEP, "s")
			data["policy"] = "future_spawns_only"
			return data
		"rank_update_interval":
			if not is_instance_valid(_manager):
				return {"supported": false}
			var raw: Dictionary = _manager.call(&"get_p21_rank_interval_readback")
			if raw.is_empty():
				return {"supported": false}
			raw["owner"] = "Core Manager"
			return raw
		"max_mob_count":
			return _max_count_readback()
		_:
			return {"supported": false}


func _numeric(value: float, minimum: float, maximum: float, step: float, unit: String) -> Dictionary:
	return {
		"supported": true, "value": value, "minimum": minimum, "maximum": maximum,
		"step": step, "unit": unit, "owner": "Host",
	}


func _max_count_readback() -> Dictionary:
	if not is_instance_valid(_spawner) or not is_instance_valid(_manager):
		return {"supported": false}
	var cap: int = int(_spawner.get(&"max_enemies"))
	var active: int = enemy_count()
	var pending: bool = active > cap
	var data: Dictionary = _numeric(float(cap), float(MAX_COUNT_MIN), float(MAX_COUNT_MAX), 1.0, "mobs")
	data["active_count"] = active
	data["registered_count"] = _manager.registered_adapters.size()
	data["pending"] = pending
	data["status"] = "PENDING" if pending else "COMPLETE"
	data["reason"] = "leaders_not_removable" if pending else "within_cap"
	data["policy"] = "reference_applied_omega_farthest_first"
	return data


func request_p21_numeric_step(feature: String, direction: int) -> bool:
	if not _requests_allowed() or direction not in [-1, 1]:
		return false
	var data: Dictionary = get_p21_numeric_readback(feature)
	if data.is_empty() or not bool(data.get("supported", false)):
		return false
	var current: float = float(data["value"])
	var proposed: float = clampf(current + float(direction) * float(data["step"]), float(data["minimum"]), float(data["maximum"]))
	if is_equal_approx(proposed, current):
		return false
	match feature:
		"omega_slot_radius":
			omega_slot_radius = proposed
		"separation_radius":
			separation_radius = proposed
		"enemy_start_delay":
			enemy_start_delay = proposed
		"rank_update_interval":
			return bool(_manager.call(&"set_p21_rank_update_interval", proposed))
		"max_mob_count":
			_spawner.set(&"max_enemies", int(roundf(proposed)))
			_apply_max_count()
		_:
			return false
	return true


## Reference N05 policy: when the cap drops below the live count, remove Omegas
## farthest from the player first, through the formal Manager command. Alpha,
## Beta and Delta are never removed by this policy.
func _apply_max_count() -> void:
	var cap: int = int(_spawner.get(&"max_enemies"))
	var excess: int = enemy_count() - cap
	if excess <= 0 or not is_instance_valid(_player):
		return
	var omegas: Array = []
	for adapter: Variant in _manager.registered_adapters.values():
		if is_instance_valid(adapter) and adapter.get_wolf_rank() == &"Omega" and is_instance_valid(adapter.controlled_enemy):
			omegas.append(adapter)
	var player_position: Vector2 = _player.global_position
	omegas.sort_custom(func(a: Variant, b: Variant) -> bool:
		return a.get_world_position().distance_to(player_position) > b.get_world_position().distance_to(player_position))
	for adapter: Variant in omegas:
		if excess <= 0:
			break
		_manager.call(&"remove_enemy", adapter, &"max_count_reduced")
		excess -= 1


# --- F7 Separation Visuals (panel contract: *_separation_guide_*) ------------------------

func get_gwo_separation_guide_readback() -> Dictionary:
	return {
		"supported": true, "enabled": separation_visuals_enabled,
		"visible": separation_visuals_visible(), "allowed": true,
		"behavior_enabled": separation_enabled,
		"kind": "host_separation_radius_visual",
		"valid_enemy_count": enemy_count(), "radius_px": separation_radius,
	}


func request_gwo_separation_guide_toggle() -> bool:
	if not _requests_allowed():
		return false
	separation_visuals_enabled = not separation_visuals_enabled
	presentation_changed.emit()
	return true
