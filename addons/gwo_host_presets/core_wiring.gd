extends RefCounted
## Default wiring for the original GWO Core. Does not compute ranks or targets.

static func connect_core(manager: Node, bridge: Node, player: Node, formal_enabled: bool = true) -> bool:
	if not is_instance_valid(manager) or not is_instance_valid(bridge) or not is_instance_valid(player):
		return false
	if not bool(bridge.call(&"set_player_reference", player)):
		return false
	var register_callback := Callable(manager, "register_enemy")
	if not bridge.is_connected(&"enemy_spawned", register_callback):
		bridge.connect(&"enemy_spawned", register_callback)
	if not bool(manager.call(&"set_setting", &"formal_gwo_for_omega", formal_enabled)):
		return false
	return bool(bridge.call(&"forward_player_world_position", manager))

static func tick(manager: Node, bridge: Node, delta: float) -> void:
	bridge.call(&"forward_player_world_position", manager)
	bridge.call(&"process_invalid_open_field_adapter_states", manager)
	manager.call(&"process_rank_update", delta)
	manager.call(&"process_omega_formal_gwo_target_update", delta)

static func intake(manager: Node, bridge: Node, enemy: Node2D) -> bool:
	if not is_instance_valid(manager) or not is_instance_valid(bridge) or not is_instance_valid(enemy):
		return false
	var adapter: Variant = bridge.call(&"accept_external_open_field_enemy", enemy)
	if not is_instance_valid(adapter):
		return false
	var registry: Dictionary = manager.get(&"registered_adapters")
	return registry.get(adapter.get_instance_id()) == adapter

static func notify_death(bridge: Node, enemy: Node2D) -> bool:
	return bool(bridge.call(&"notify_external_open_field_enemy_died", enemy))
