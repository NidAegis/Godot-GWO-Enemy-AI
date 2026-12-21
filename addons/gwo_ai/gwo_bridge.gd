extends Node

# I-2 sixth-through-eleventh-step minimum Bridge implementation.
# Step 6: forwards an already-created, valid GWOEnemyAdapter through the formal
# enemy_spawned(adapter) Signal.
# Step 7: creates/reuses an OpenField Adapter for a raw external Node2D Enemy
# while preventing the same Enemy from being wrapped more than once.
# Step 9: cleans stale Bridge-internal raw Enemy -> Adapter mappings only.
# Step 10: when an Adapter is still valid but its controlled external Enemy is
# invalid, asks an explicitly supplied existing Manager to remove that Adapter
# with &"invalid_adapter_state" after clearing the Bridge-owned mapping.
# Step 11: exposes one thin Spawner-facing OpenField Enemy intake method that
# composes the already-passed Adapter mapping and enemy_spawned helpers while
# preventing duplicate enemy_spawned emission for the same still-valid mapping.
# Step 18: accepts one explicitly supplied Player reference, validates the
# minimum get_world_position() Interface, and stores that Node reference only.
# Step 19: exposes one on-demand read boundary that asks the stored Player
# Interface for its current world position, validates Vector2, and never caches it.
# Step 20: adds one validity-aware on-demand query that returns the current Vector2
# when valid and null when no valid Player position is available, without caching.
# Step 21: forwards one explicitly requested validity-safe Player position snapshot
# to an explicitly supplied addon Manager receiver without storing that Manager.
# Step37 formalizes the portable OpenField Host handoff boundary, Adapter group
# identity, and true-death intake while keeping explicit Player/Manager references
# and the existing Host-owned movement consumer.

const OPEN_FIELD_ADAPTER_SCRIPT: Script = preload("res://addons/gwo_ai/gwo_enemy_adapter_open_field.gd")

signal enemy_spawned(enemy: GWOEnemyAdapter)

# I-2 step-7 internal integration state only. The Dictionary shape and raw Enemy
# instance IDs are deliberately NOT a public cross-module Interface contract.
var _open_field_adapters_by_enemy_id: Dictionary = {}

# I-2 step-18 minimum Player integration state. This stores only the explicitly
# supplied Player Node reference; Player position remains owned by the Player.
var _player_reference: Node = null


# I-2 step-18 minimum Player reference wiring command. It validates only the
# required read-only Player Interface and does not read/cache position or forward
# the reference to GWOManager.
func set_player_reference(player: Node) -> bool:
	if not is_instance_valid(player):
		push_warning("GWOBridge: invalid Player reference ignored.")
		_player_reference = null
		return false

	if not player.has_method(&"get_world_position"):
		push_warning("GWOBridge: Player does not provide get_world_position().")
		_player_reference = null
		return false

	_player_reference = player
	return true


# I-2 step-19 minimum on-demand Player position read boundary. Each call asks
# the already-validated Player Interface for its current world position, returns
# that value immediately, and does not cache/history/forward it to GWOManager.
func get_player_world_position() -> Vector2:
	if not is_instance_valid(_player_reference):
		push_warning("GWOBridge: invalid Player reference; world position read ignored.")
		return Vector2.ZERO

	if not _player_reference.has_method(&"get_world_position"):
		push_warning("GWOBridge: Player no longer provides get_world_position().")
		return Vector2.ZERO

	var world_position: Variant = _player_reference.call(&"get_world_position")
	if typeof(world_position) != TYPE_VECTOR2:
		push_warning("GWOBridge: Player get_world_position() did not return Vector2.")
		return Vector2.ZERO

	return world_position as Vector2


# I-2 step-20 validity-aware on-demand Player position query. A valid Vector2,
# including Vector2.ZERO, is returned unchanged. Invalid reference, missing
# Interface, or wrong return type yields null so invalid data cannot be confused
# with the legal world origin. The result and validity are never cached.
func try_get_player_world_position() -> Variant:
	if not is_instance_valid(_player_reference):
		push_warning("GWOBridge: invalid Player reference; validity-aware position query ignored.")
		return null

	if not _player_reference.has_method(&"get_world_position"):
		push_warning("GWOBridge: Player no longer provides get_world_position().")
		return null

	var world_position: Variant = _player_reference.call(&"get_world_position")
	if typeof(world_position) != TYPE_VECTOR2:
		push_warning("GWOBridge: Player get_world_position() did not return Vector2.")
		return null

	return world_position as Vector2


# I-2 step-21 minimum validity-safe Player position snapshot forwarding boundary.
# The caller supplies the Manager for this one command; Bridge does not store it.
# A valid Vector2 snapshot is forwarded, while invalid Player input clears the
# Manager's current input validity instead of turning invalid into Vector2.ZERO.
func forward_player_world_position(manager: Variant) -> bool:
	if not (manager is Object) or not is_instance_valid(manager):
		push_warning("GWOBridge: invalid Manager reference; Player position forwarding skipped.")
		return false

	if not manager.has_method(&"set_player_world_position"):
		push_warning("GWOBridge: supplied Manager has no set_player_world_position() method.")
		return false

	if not manager.has_method(&"clear_player_world_position"):
		push_warning("GWOBridge: supplied Manager has no clear_player_world_position() method.")
		return false

	var player_position: Variant = try_get_player_world_position()
	if typeof(player_position) == TYPE_VECTOR2:
		manager.set_player_world_position(player_position as Vector2)
		return true

	manager.clear_player_world_position()
	return false


# Internal step-6 helper used by the isolated test fixture to represent the
# moment when Bridge has already received a valid Adapter from an external
# integration path. This is not a new public cross-module Interface contract.
func _emit_existing_adapter(enemy: GWOEnemyAdapter) -> void:
	if not is_instance_valid(enemy):
		push_warning("GWOBridge: invalid Adapter ignored; enemy_spawned was not emitted.")
		return

	enemy_spawned.emit(enemy)


# Internal step-7 helper. It receives an already-existing raw OpenField Enemy,
# returns the Adapter already associated with that exact Enemy when available,
# or creates one minimum OpenField Adapter when this Enemy is seen for the first
# time. This helper does NOT emit enemy_spawned; step 7 tests Enemy -> Adapter
# only, while step 6 already tested Adapter -> enemy_spawned -> GWOManager.
func _get_or_create_open_field_adapter(external_enemy: Node2D) -> GWOEnemyAdapter:
	if not is_instance_valid(external_enemy):
		push_warning("GWOBridge: invalid external Enemy ignored; no Adapter was created.")
		return null

	var external_enemy_instance_id: int = external_enemy.get_instance_id()
	if _open_field_adapters_by_enemy_id.has(external_enemy_instance_id):
		var existing_adapter: Variant = _open_field_adapters_by_enemy_id.get(external_enemy_instance_id)
		if is_instance_valid(existing_adapter):
			return existing_adapter as GWOEnemyAdapter

		# Stale Bridge-internal mapping only. Do not expose raw Enemy identity to
		# GWOManager and do not emit any lifecycle Signal here.
		_open_field_adapters_by_enemy_id.erase(external_enemy_instance_id)

	if external_enemy.is_in_group(&"gwo_enemies"):
		push_warning(
			"GWOBridge: raw external Enemy is already in gwo_enemies; independent Adapter intake rejected."
		)
		return null

	var adapter = OPEN_FIELD_ADAPTER_SCRIPT.new()
	adapter.name = "OpenFieldAdapter_%d" % external_enemy_instance_id
	adapter.controlled_enemy = external_enemy
	add_child(adapter)

	if (
		not adapter.has_method(&"validate_open_field_host_contract")
		or not bool(adapter.call(&"validate_open_field_host_contract"))
	):
		push_warning("GWOBridge: external Enemy rejected by OpenField Host contract validation.")
		adapter.queue_free()
		return null

	var death_cleanup := Callable(self, "_on_open_field_adapter_enemy_died")
	if not adapter.enemy_died.is_connected(death_cleanup):
		adapter.enemy_died.connect(death_cleanup)

	_open_field_adapters_by_enemy_id[external_enemy_instance_id] = adapter
	return adapter


# I-2 step-11 minimum external OpenField Enemy intake. This is the single thin
# Bridge entry intended for a future external Spawner/Runtime caller. It does not
# expose mapping details, require the caller to order internal helpers, or connect
# any Runtime wiring itself. Existing internal helpers remain unchanged.
func accept_external_open_field_enemy(external_enemy: Node2D) -> GWOEnemyAdapter:
	if not is_instance_valid(external_enemy):
		push_warning("GWOBridge: invalid external Enemy ignored by formal intake.")
		return null

	var external_enemy_instance_id: int = external_enemy.get_instance_id()
	var already_has_valid_adapter: bool = false

	if _open_field_adapters_by_enemy_id.has(external_enemy_instance_id):
		var existing_adapter: Variant = _open_field_adapters_by_enemy_id.get(
			external_enemy_instance_id
		)
		already_has_valid_adapter = is_instance_valid(existing_adapter)

	var adapter: GWOEnemyAdapter = _get_or_create_open_field_adapter(external_enemy)
	if not is_instance_valid(adapter):
		return null

	if not already_has_valid_adapter:
		_emit_existing_adapter(adapter)

	return adapter


# Step37 portable true-death intake. The Host must call this before queue_free()
# for a real combat death. Non-death cleanup continues to use the existing invalid
# state/remove path and must not be routed through enemy_died.
func notify_external_open_field_enemy_died(external_enemy: Node2D) -> bool:
	if not is_instance_valid(external_enemy):
		push_warning("GWOBridge: true-death notification requires a valid external Enemy.")
		return false

	var external_enemy_instance_id: int = external_enemy.get_instance_id()
	if not _open_field_adapters_by_enemy_id.has(external_enemy_instance_id):
		push_warning("GWOBridge: true-death notification has no registered OpenField Adapter mapping.")
		return false

	var adapter_value: Variant = _open_field_adapters_by_enemy_id.get(external_enemy_instance_id)
	if not is_instance_valid(adapter_value):
		_open_field_adapters_by_enemy_id.erase(external_enemy_instance_id)
		push_warning("GWOBridge: true-death Adapter mapping was stale and has been cleared.")
		return false

	if not adapter_value.has_method(&"notify_enemy_died"):
		push_warning("GWOBridge: OpenField Adapter has no true-death notification command.")
		return false

	var notified: Variant = adapter_value.call(&"notify_enemy_died")
	return typeof(notified) == TYPE_BOOL and bool(notified)


func _on_open_field_adapter_enemy_died(adapter: GWOEnemyAdapter) -> void:
	if not is_instance_valid(adapter):
		return

	for external_enemy_instance_id in _open_field_adapters_by_enemy_id.keys():
		if _open_field_adapters_by_enemy_id.get(external_enemy_instance_id) == adapter:
			_open_field_adapters_by_enemy_id.erase(external_enemy_instance_id)
			return


# I-2 step-13 public maintenance boundary; P-05-C1 lifecycle correction.
# Validate Manager BEFORE handling/removing invalid raw identities or cleaning
# Bridge-owned stale mappings, so a missing Manager cannot bypass registry removal.
# Handle first preserves N (invalid_adapter_state); cleanup second repairs stale
# entries left by M (manual_despawn) without requiring a new public API.
func process_invalid_open_field_adapter_states(manager: Variant) -> void:
	if not (manager is Object) or not is_instance_valid(manager):
		push_warning("GWOBridge: invalid Manager reference; public maintenance skipped.")
		return

	if not manager.has_method(&"remove_enemy"):
		push_warning("GWOBridge: supplied Manager has no remove_enemy() method; public maintenance skipped.")
		return

	_handle_invalid_open_field_adapter_states(manager)
	_cleanup_invalid_open_field_adapter_mappings()



# Internal step-9 helper. It only cleans Bridge-owned raw Enemy -> Adapter
# identification state. It does NOT emit enemy_spawned, call GWOManager, despawn
# an Adapter, or free any object. The Dictionary shape and cleanup helper remain
# Bridge-internal implementation details rather than a public Interface contract.

# P21-N05-C1: read-only mapping identity/settlement probe.
# Return IDs and lifecycle flags, never mutable mapping references.
func p21_n05_mapping_count() -> int:
	return _open_field_adapters_by_enemy_id.size()


func p21_n05_mapping_status(raw_id: int) -> Dictionary:
	if raw_id <= 0:
		return {"present": false, "adapter_id": -1, "valid": false}
	if not _open_field_adapters_by_enemy_id.has(raw_id):
		return {"present": false, "adapter_id": -1, "valid": false}
	var mapped: Variant = _open_field_adapters_by_enemy_id.get(raw_id)
	if not (mapped is GWOEnemyAdapter) or not is_instance_valid(mapped):
		return {"present": true, "adapter_id": -1, "valid": false}
	var adapter: GWOEnemyAdapter = mapped as GWOEnemyAdapter
	var raw: Variant = adapter.get("controlled_enemy")
	return {
		"present": true,
		"adapter_id": adapter.get_instance_id(),
		"valid": not adapter.is_queued_for_deletion() and is_instance_valid(raw) and not raw.is_queued_for_deletion()
	}


func _cleanup_invalid_open_field_adapter_mappings() -> void:
	for external_enemy_instance_id in _open_field_adapters_by_enemy_id.keys():
		var adapter: Variant = _open_field_adapters_by_enemy_id.get(external_enemy_instance_id)

		if not is_instance_valid(adapter):
			_open_field_adapters_by_enemy_id.erase(external_enemy_instance_id)
			continue

		var controlled_enemy: Variant = adapter.controlled_enemy
		if not is_instance_valid(controlled_enemy):
			_open_field_adapters_by_enemy_id.erase(external_enemy_instance_id)

# Internal step-10 helper. The caller must explicitly supply the already-existing
# Manager reference; this helper does not search Groups, the SceneTree, an
# Autoload, or any Runtime singleton. It only handles the specific state where
# an OpenField Adapter is still valid while its controlled external Enemy is no
# longer valid. Bridge clears its own mapping first, then delegates formal
# management removal to the existing Manager contract.
func _handle_invalid_open_field_adapter_states(manager: Variant) -> void:
	if not is_instance_valid(manager):
		push_warning("GWOBridge: invalid Manager reference; invalid Adapter state handling skipped.")
		return

	if not manager.has_method("remove_enemy"):
		push_warning("GWOBridge: supplied Manager has no remove_enemy() method; handling skipped.")
		return

	for external_enemy_instance_id in _open_field_adapters_by_enemy_id.keys():
		var adapter: Variant = _open_field_adapters_by_enemy_id.get(external_enemy_instance_id)

		# Adapter-invalid cleanup remains the responsibility of the already-passed
		# step-9 mapping cleanup helper. Step 10 only handles a valid Adapter whose
		# controlled external Enemy has become invalid.
		if not is_instance_valid(adapter):
			continue

		# A queued-but-still-valid Adapter has already begun formal removal.
		# Never issue a second invalid_adapter_state removal for that identity;
		# public maintenance phase 2 will clean its stale Bridge mapping.
		if adapter.is_queued_for_deletion():
			continue

		var controlled_enemy: Variant = adapter.controlled_enemy
		if is_instance_valid(controlled_enemy):
			continue

		_open_field_adapters_by_enemy_id.erase(external_enemy_instance_id)
		manager.remove_enemy(adapter, &"invalid_adapter_state")

