extends Node

# I-2 third/fourth/fifth-step minimum GWOManager implementation.
# Scope is intentionally limited to formal GWOEnemyAdapter registration state,
# duplicate-registration protection, the minimum remove_enemy/enemy_removed
# lifecycle, stale invalid-Adapter reference cleanup, the I-2 step-21 current
# Player position snapshot input state, the I-2 step-23 on-demand Euclidean
# distance Fitness query, the I-2 step-24 deterministic top-3 leader candidate
# query, the I-2 step-25 transient Rank Result query, the I-2 step-26 on-demand
# deterministic Adapter Rank application boundary, the I-2 step-27 explicit
# Runtime-driven dynamic Rank cadence, the I-2 step-28 transient Formal GWO Omega
# Target Result query, the I-2 step-29 on-demand Target Application boundary, and
# the I-2 step-31 independent Runtime Target cadence. It still does not hold a
# Player Node, persistent Rank/target copy, sync movement, or take over movement.

signal enemy_removed(enemy: GWOEnemyAdapter, reason: StringName)
signal rank_changed(enemy: GWOEnemyAdapter, old_rank: StringName, new_rank: StringName)


# I-2 step-28 Formal GWO hybrid baseline. The position-update formula uses the
# standard A/C/D/X1/X2/X3 structure, while this project currently keeps a fixed
# a value rather than the standard 2 -> 0 iteration schedule.
const FORMAL_GWO_A_VALUE: float = 1.2

# Internal implementation detail only. The public command contracts remain
# register_enemy(enemy) and remove_enemy(enemy, reason); this Dictionary is not
# a cross-module Interface contract.
var registered_adapters: Dictionary = {}


# I-2 step-21 minimum pure-data Player position input state. Vector2.ZERO can be
# a valid world position, so validity is tracked independently from the value.
# This is a current snapshot only: no Player Node, history, velocity, or tracking.
var _player_world_position: Vector2 = Vector2.ZERO
var _has_player_world_position: bool = false


# I-2 step-27 active Runtime Rank cadence state. main.gd only supplies delta;
# this Manager remains the single active source for interval and elapsed state.
@export_range(0.1, 10.0, 0.1)
var rank_update_interval: float = 5.0
var _rank_update_elapsed: float = 0.0


# P21 N04: the Core Manager alone owns both rank interval and elapsed.
# Explicit runtime setter resets the partial interval; next rank evaluation
# waits a full new interval. No immediate Rank reassignment or changed Fitness.
func get_p21_rank_interval_readback() -> Dictionary:
	if not is_finite(rank_update_interval) or rank_update_interval < 1.0 or rank_update_interval > 10.0:
		return {}
	return {"supported": true, "value": rank_update_interval,
		"minimum": 1.0, "maximum": 10.0, "step": 1.0, "unit": "s"}


func set_p21_rank_update_interval(value: Variant) -> bool:
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return false
	var proposed: float = float(value)
	if not is_finite(proposed) or proposed < 1.0 or proposed > 10.0:
		return false
	if not is_equal_approx(proposed, roundf(proposed)):
		return false
	if is_equal_approx(rank_update_interval, proposed):
		return false
	rank_update_interval = proposed
	_rank_update_elapsed = 0.0
	return true


# I-2 step-31 independent Runtime Target cadence state. This cadence is separate
# from Rank reevaluation and only schedules the already-approved Step-29 Omega
# Formal GWO Target application boundary. No persistent Target Result is stored.
@export_range(0.1, 10.0, 0.1)
var target_update_interval: float = 0.5
var _target_update_elapsed: float = 0.0


# I-2 step-33 manager-level initialization gate. Registration requests one
# immediate Initial Rank Application when a valid Player snapshot is available.
# This is intentionally separate from the 5-second periodic Rank reevaluation.
var _initial_rank_application_pending: bool = false


# Step 33 F3 integration mirror. The legacy root GWOManager remains the single
# authoritative owner of Formal GWO ON/OFF; this fail-closed bool is only the
# addon-side snapshot received through set_setting().
var _formal_gwo_enabled: bool = false
var _death_rank_refresh_pending: bool = false


func _ready() -> void:
	if not is_in_group(&"gwo_manager"):
		add_to_group(&"gwo_manager")


# Receive one validated setting snapshot from the composition root. Step 33 only
# supports the Formal Omega toggle; other setting names are ignored safely.
func set_setting(setting_name: StringName, value: Variant) -> bool:
	if setting_name != &"formal_gwo_for_omega":
		return false

	if typeof(value) != TYPE_BOOL:
		push_warning(
			"GWOManager.set_setting(): formal_gwo_for_omega requires a bool value."
		)
		return false

	var enabled: bool = bool(value)
	if _formal_gwo_enabled == enabled:
		return true

	_formal_gwo_enabled = enabled
	_target_update_elapsed = 0.0

	if not enabled:
		_clear_formal_gwo_targets()

	return true


# Accept one already-validated Player position snapshot from the Bridge. A pending
# registration-time Initial Rank Application is completed before Target flow may
# resume; the normal 5-second Rank reevaluation cadence is not reset here.
func set_player_world_position(position: Vector2) -> void:
	_player_world_position = position
	_has_player_world_position = true
	if _initial_rank_application_pending:
		_try_apply_initial_rank_assignments()


# Clear current Player position input validity without performing any GWO decision.
func clear_player_world_position() -> void:
	_player_world_position = Vector2.ZERO
	_has_player_world_position = false


# I-2 step-23 minimum on-demand OpenField Fitness query.
# Valid Fitness is Euclidean distance (smaller is better); invalid input returns null.
# Fitness is calculated from the current Player snapshot and Adapter Interface only,
# then returned immediately without caching, sorting, Rank assignment, or movement.
func calculate_fitness(enemy: GWOEnemyAdapter) -> Variant:
	if not _has_player_world_position:
		return null

	if not is_instance_valid(enemy):
		return null

	if enemy.is_queued_for_deletion():
		return null

	var adapter_id: int = enemy.get_instance_id()
	if not registered_adapters.has(adapter_id):
		return null

	var enemy_position: Vector2 = enemy.get_world_position()
	var fitness: float = enemy_position.distance_to(_player_world_position)
	return fitness


# I-2 step-24 minimum on-demand deterministic Fitness top-3 leader candidate query.
# This is candidate selection only: Fitness entries, sorted results, and leaders are
# transient local data. No Rank is assigned and no persistent leader state is stored.
func get_fitness_leader_candidates() -> Array[GWOEnemyAdapter]:
	var fitness_entries: Array[Dictionary] = []

	for adapter_value in registered_adapters.values():
		if not is_instance_valid(adapter_value):
			continue

		if not (adapter_value is GWOEnemyAdapter):
			continue

		var adapter: GWOEnemyAdapter = adapter_value as GWOEnemyAdapter
		var fitness_value: Variant = calculate_fitness(adapter)
		if fitness_value == null:
			continue

		if typeof(fitness_value) != TYPE_FLOAT:
			continue

		fitness_entries.append(
			{
				"adapter": adapter,
				"fitness": float(fitness_value),
				"adapter_id": adapter.get_instance_id(),
			}
		)

	fitness_entries.sort_custom(_fitness_entry_less)

	var leader_candidates: Array[GWOEnemyAdapter] = []
	var candidate_count: int = mini(fitness_entries.size(), 3)
	for index in range(candidate_count):
		var entry: Dictionary = fitness_entries[index]
		var candidate: GWOEnemyAdapter = entry["adapter"] as GWOEnemyAdapter
		leader_candidates.append(candidate)

	return leader_candidates


# Step-24 deterministic local-entry ordering: lower Fitness first, then lower
# Adapter instance_id for exact-Fitness ties. This helper stores no state.
func _fitness_entry_less(a: Dictionary, b: Dictionary) -> bool:
	var fitness_a: float = float(a["fitness"])
	var fitness_b: float = float(b["fitness"])

	if fitness_a < fitness_b:
		return true
	if fitness_a > fitness_b:
		return false

	return int(a["adapter_id"]) < int(b["adapter_id"])


# I-2 step-25 minimum on-demand deterministic Rank Result query.
# This pure query consumes the Step-24 leader candidates, assigns StringName Rank
# literals only in a transient local Dictionary keyed by Adapter instance_id, and
# returns the result without mutating Adapter Rank or storing persistent Rank state.
func get_rank_assignments() -> Variant:
	if not _has_player_world_position:
		return null

	var leader_candidates: Array[GWOEnemyAdapter] = get_fitness_leader_candidates()
	var rank_assignments: Dictionary = {}

	for adapter_value in registered_adapters.values():
		if not is_instance_valid(adapter_value):
			continue

		if not (adapter_value is GWOEnemyAdapter):
			continue

		var adapter: GWOEnemyAdapter = adapter_value as GWOEnemyAdapter
		var fitness_value: Variant = calculate_fitness(adapter)
		if fitness_value == null:
			continue

		if typeof(fitness_value) != TYPE_FLOAT:
			continue

		rank_assignments[adapter.get_instance_id()] = &"Omega"

	if leader_candidates.size() > 0:
		rank_assignments[leader_candidates[0].get_instance_id()] = &"Alpha"
	if leader_candidates.size() > 1:
		rank_assignments[leader_candidates[1].get_instance_id()] = &"Beta"
	if leader_candidates.size() > 2:
		rank_assignments[leader_candidates[2].get_instance_id()] = &"Delta"

	return rank_assignments


# I-2 step-26 minimum on-demand deterministic Adapter Rank application.
# The Step-25 transient Rank Result remains the single new-Rank source. Applied
# Rank remains owned by each Adapter and is mutated only through set_wolf_rank().
# Application is best-effort and deterministic by ascending Adapter instance_id:
# unchanged entries are no-op successes; entry failures warn, do not emit
# rank_changed, do not roll back earlier successes, and do not stop later entries.
func apply_rank_assignments() -> Variant:
	var rank_assignments_value: Variant = get_rank_assignments()
	if rank_assignments_value == null:
		return null

	if typeof(rank_assignments_value) != TYPE_DICTIONARY:
		push_warning(
			"GWOManager.apply_rank_assignments(): unexpected Rank Result type; application aborted."
		)
		return false

	var rank_assignments: Dictionary = rank_assignments_value
	if rank_assignments.is_empty():
		return true

	var adapter_ids: Array[int] = []
	for adapter_id_value in rank_assignments.keys():
		adapter_ids.append(int(adapter_id_value))
	adapter_ids.sort()

	var overall_success: bool = true

	for adapter_id in adapter_ids:
		if not registered_adapters.has(adapter_id):
			push_warning(
				"GWOManager.apply_rank_assignments(): Adapter %d is no longer registered; entry failed."
				% adapter_id
			)
			overall_success = false
			continue

		var adapter_value: Variant = registered_adapters.get(adapter_id)
		if not is_instance_valid(adapter_value):
			push_warning(
				"GWOManager.apply_rank_assignments(): Adapter %d is invalid; entry failed."
				% adapter_id
			)
			overall_success = false
			continue

		if not (adapter_value is GWOEnemyAdapter):
			push_warning(
				"GWOManager.apply_rank_assignments(): registered entry %d is not a GWOEnemyAdapter; entry failed."
				% adapter_id
			)
			overall_success = false
			continue

		var adapter: GWOEnemyAdapter = adapter_value as GWOEnemyAdapter
		if adapter.is_queued_for_deletion():
			push_warning(
				"GWOManager.apply_rank_assignments(): Adapter %d is queued for deletion; entry failed."
				% adapter_id
			)
			overall_success = false
			continue

		# Re-check the exact registered object immediately before Interface access.
		if registered_adapters.get(adapter_id) != adapter:
			push_warning(
				"GWOManager.apply_rank_assignments(): Adapter %d registration changed before application; entry failed."
				% adapter_id
			)
			overall_success = false
			continue

		var new_rank: StringName = StringName(rank_assignments.get(adapter_id, &""))
		var old_rank: StringName = adapter.get_wolf_rank()

		if old_rank == new_rank:
			continue

		if not adapter.set_wolf_rank(new_rank):
			push_warning(
				"GWOManager.apply_rank_assignments(): Adapter %d rejected Rank %s -> %s; entry failed."
				% [adapter_id, old_rank, new_rank]
			)
			overall_success = false
			continue

		rank_changed.emit(adapter, old_rank, new_rank)

	if not sync_open_field_host_handoffs():
		overall_success = false

	return overall_success


# Step37 OpenField integration seam. Applied Adapter Rank remains authoritative;
# this method only reasserts that Rank to the Host and builds leader/slot context
# from the same currently applied Adapter snapshot. It never computes a second Rank.
func sync_open_field_host_handoffs() -> bool:
	var valid_adapters: Array[GWOEnemyAdapter] = _get_registered_adapter_snapshot()
	if valid_adapters.is_empty():
		return true

	var alpha_adapter: GWOEnemyAdapter = null
	var beta_adapter: GWOEnemyAdapter = null
	var delta_adapter: GWOEnemyAdapter = null
	var omega_adapters: Array[GWOEnemyAdapter] = []
	var overall_success: bool = true

	for adapter in valid_adapters:
		match adapter.get_wolf_rank():
			&"Alpha":
				if alpha_adapter != null:
					overall_success = false
				else:
					alpha_adapter = adapter
			&"Beta":
				if beta_adapter != null:
					overall_success = false
				else:
					beta_adapter = adapter
			&"Delta":
				if delta_adapter != null:
					overall_success = false
				else:
					delta_adapter = adapter
			&"Omega":
				omega_adapters.append(adapter)
			_:
				overall_success = false

	omega_adapters.sort_custom(_open_field_omega_less)
	var omega_slot_by_adapter_id: Dictionary = {}
	for omega_index in range(omega_adapters.size()):
		omega_slot_by_adapter_id[omega_adapters[omega_index].get_instance_id()] = omega_index

	for adapter in valid_adapters:
		if adapter.has_method(&"sync_host_rank_handoff"):
			var rank_handoff_value: Variant = adapter.call(&"sync_host_rank_handoff")
			if typeof(rank_handoff_value) != TYPE_BOOL or not bool(rank_handoff_value):
				overall_success = false

		if adapter.has_method(&"set_open_field_pack_context"):
			var slot_index: int = -1
			if adapter.get_wolf_rank() == &"Omega":
				slot_index = int(omega_slot_by_adapter_id.get(adapter.get_instance_id(), -1))

			var context_value: Variant = adapter.call(
				&"set_open_field_pack_context",
				alpha_adapter,
				beta_adapter,
				delta_adapter,
				slot_index,
				omega_adapters.size()
			)
			if typeof(context_value) != TYPE_BOOL or not bool(context_value):
				overall_success = false

	return overall_success


func _get_registered_adapter_snapshot() -> Array[GWOEnemyAdapter]:
	var adapters: Array[GWOEnemyAdapter] = []
	for adapter_value in registered_adapters.values():
		if not is_instance_valid(adapter_value):
			continue
		if not (adapter_value is GWOEnemyAdapter):
			continue
		var adapter: GWOEnemyAdapter = adapter_value as GWOEnemyAdapter
		if adapter.is_queued_for_deletion():
			continue
		if registered_adapters.get(adapter.get_instance_id()) != adapter:
			continue
		adapters.append(adapter)

	adapters.sort_custom(_adapter_instance_id_less)
	return adapters


func _open_field_omega_less(a: GWOEnemyAdapter, b: GWOEnemyAdapter) -> bool:
	if _has_player_world_position:
		var fitness_a: Variant = calculate_fitness(a)
		var fitness_b: Variant = calculate_fitness(b)
		if typeof(fitness_a) == TYPE_FLOAT and typeof(fitness_b) == TYPE_FLOAT:
			if float(fitness_a) < float(fitness_b):
				return true
			if float(fitness_a) > float(fitness_b):
				return false

	return a.get_instance_id() < b.get_instance_id()


# I-2 step-27 explicit Runtime-facing cadence entry. The caller supplies delta;
# this Manager owns due detection and invokes the already-approved Step-26
# application boundary at most once per process call. No remainder is retained.
func process_rank_update(delta: float) -> void:
	if delta <= 0.0:
		return

	_rank_update_elapsed += delta
	if _rank_update_elapsed < rank_update_interval:
		return

	_rank_update_elapsed = 0.0
	apply_rank_assignments()


# I-2 step-31 explicit Runtime-facing Omega Formal GWO Target cadence entry.
# The caller supplies delta; this Manager owns due detection independently from
# Rank cadence. A due valid-Player tick reuses the Step-29 application boundary
# exactly once. Elapsed time is reset without remainder and no catch-up is done.
func process_omega_formal_gwo_target_update(delta: float) -> void:
	if delta <= 0.0:
		return

	if not _formal_gwo_enabled:
		return

	# Initial Rank must be formally applied before any production Formal GWO
	# Target query/application. Do not advance this independent cadence while the
	# initialization gate is pending.
	if _initial_rank_application_pending:
		return

	_target_update_elapsed += delta
	if _target_update_elapsed < target_update_interval:
		return

	_target_update_elapsed = 0.0
	if not _has_player_world_position:
		return

	apply_omega_formal_gwo_target_results()


# I-2 step-28 production random-sample seam. Production remains stochastic;
# deterministic sample sequences belong only to test subclasses.
func _sample_gwo_unit() -> float:
	return randf()


# Calculate one leader contribution for the Formal GWO position update. Vector2
# x/y components intentionally receive independent r1/r2 samples.
func _calculate_gwo_a_coefficient(r1: Vector2) -> Vector2:
	return Vector2(
		2.0 * FORMAL_GWO_A_VALUE * r1.x - FORMAL_GWO_A_VALUE,
		2.0 * FORMAL_GWO_A_VALUE * r1.y - FORMAL_GWO_A_VALUE
	)


func _calculate_gwo_c_coefficient(r2: Vector2) -> Vector2:
	return Vector2(2.0 * r2.x, 2.0 * r2.y)


func _calculate_formal_gwo_leader_target(
	current_position: Vector2,
	leader_position: Vector2
) -> Vector2:
	var r1: Vector2 = Vector2(_sample_gwo_unit(), _sample_gwo_unit())
	var r2: Vector2 = Vector2(_sample_gwo_unit(), _sample_gwo_unit())
	var a_coefficient: Vector2 = _calculate_gwo_a_coefficient(r1)
	var c_coefficient: Vector2 = _calculate_gwo_c_coefficient(r2)
	var distance_to_leader: Vector2 = Vector2(
		abs(c_coefficient.x * leader_position.x - current_position.x),
		abs(c_coefficient.y * leader_position.y - current_position.y)
	)
	return leader_position - a_coefficient * distance_to_leader


# Re-check that an Adapter is still the exact valid registered object before a
# Step-28 Interface read. This does not mutate lifecycle state.
func _is_current_registered_adapter(adapter: GWOEnemyAdapter) -> bool:
	if not is_instance_valid(adapter):
		return false
	if adapter.is_queued_for_deletion():
		return false

	var adapter_id: int = adapter.get_instance_id()
	if not registered_adapters.has(adapter_id):
		return false
	return registered_adapters.get(adapter_id) == adapter


# I-2 step-28 minimum on-demand Formal GWO Omega three-leader Target Result
# query. Leader identity comes only from currently applied Adapter Rank. Results
# are transient and this function performs no Rank, target, cadence, or movement
# side effect. Missing/duplicate Alpha, Beta, or Delta returns null; complete
# leaders with zero valid Omegas returns an empty Dictionary.
func get_omega_formal_gwo_target_results() -> Variant:
	var alpha_adapter: GWOEnemyAdapter = null
	var beta_adapter: GWOEnemyAdapter = null
	var delta_adapter: GWOEnemyAdapter = null
	var omega_adapters: Array[GWOEnemyAdapter] = []

	for adapter_value in registered_adapters.values():
		if not is_instance_valid(adapter_value):
			continue
		if not (adapter_value is GWOEnemyAdapter):
			continue

		var adapter: GWOEnemyAdapter = adapter_value as GWOEnemyAdapter
		if not _is_current_registered_adapter(adapter):
			continue

		match adapter.get_wolf_rank():
			&"Alpha":
				if alpha_adapter != null:
					return null
				alpha_adapter = adapter
			&"Beta":
				if beta_adapter != null:
					return null
				beta_adapter = adapter
			&"Delta":
				if delta_adapter != null:
					return null
				delta_adapter = adapter
			&"Omega":
				omega_adapters.append(adapter)
			_:
				pass

	if alpha_adapter == null or beta_adapter == null or delta_adapter == null:
		return null

	if not _is_current_registered_adapter(alpha_adapter):
		return null
	if not _is_current_registered_adapter(beta_adapter):
		return null
	if not _is_current_registered_adapter(delta_adapter):
		return null

	var alpha_position: Vector2 = alpha_adapter.get_world_position()
	var beta_position: Vector2 = beta_adapter.get_world_position()
	var delta_position: Vector2 = delta_adapter.get_world_position()

	omega_adapters.sort_custom(_adapter_instance_id_less)

	var target_results: Dictionary = {}
	for omega_adapter in omega_adapters:
		if not _is_current_registered_adapter(omega_adapter):
			continue

		var current_position: Vector2 = omega_adapter.get_world_position()
		var x1: Vector2 = _calculate_formal_gwo_leader_target(
			current_position, alpha_position
		)
		var x2: Vector2 = _calculate_formal_gwo_leader_target(
			current_position, beta_position
		)
		var x3: Vector2 = _calculate_formal_gwo_leader_target(
			current_position, delta_position
		)

		target_results[omega_adapter.get_instance_id()] = (x1 + x2 + x3) / 3.0

	return target_results


# I-2 step-29 minimum on-demand Formal GWO Omega Target Result application.
# Exactly one Step-28 stochastic query is performed per operation. The returned
# transient mapping is then dispatched deterministically by ascending Adapter ID.
# Each entry is revalidated immediately before the generic Adapter target command.
# Application is best-effort: rejected entries warn, do not roll back earlier
# commands, and do not prevent later valid entries from being processed.
func apply_omega_formal_gwo_target_results() -> Variant:
	var target_results_value: Variant = get_omega_formal_gwo_target_results()
	if target_results_value == null:
		return null

	if typeof(target_results_value) != TYPE_DICTIONARY:
		push_warning(
			"GWOManager.apply_omega_formal_gwo_target_results(): unexpected Target Result type; application aborted."
		)
		return false

	var target_results: Dictionary = target_results_value
	if target_results.is_empty():
		return true

	var adapter_ids: Array[int] = []
	var overall_success: bool = true

	for adapter_id_value in target_results.keys():
		if typeof(adapter_id_value) != TYPE_INT:
			push_warning(
				"GWOManager.apply_omega_formal_gwo_target_results(): Target Result key is not an int Adapter ID; entry failed."
			)
			overall_success = false
			continue
		adapter_ids.append(int(adapter_id_value))

	adapter_ids.sort()

	for adapter_id in adapter_ids:
		var target_value: Variant = target_results.get(adapter_id)
		if typeof(target_value) != TYPE_VECTOR2:
			push_warning(
				"GWOManager.apply_omega_formal_gwo_target_results(): Target Result for Adapter %d is not Vector2; entry failed."
				% adapter_id
			)
			overall_success = false
			continue

		if not registered_adapters.has(adapter_id):
			push_warning(
				"GWOManager.apply_omega_formal_gwo_target_results(): Adapter %d is no longer registered; entry failed."
				% adapter_id
			)
			overall_success = false
			continue

		var adapter_value: Variant = registered_adapters.get(adapter_id)
		if not is_instance_valid(adapter_value):
			push_warning(
				"GWOManager.apply_omega_formal_gwo_target_results(): Adapter %d is invalid; entry failed."
				% adapter_id
			)
			overall_success = false
			continue

		if not (adapter_value is GWOEnemyAdapter):
			push_warning(
				"GWOManager.apply_omega_formal_gwo_target_results(): registered entry %d is not a GWOEnemyAdapter; entry failed."
				% adapter_id
			)
			overall_success = false
			continue

		var adapter: GWOEnemyAdapter = adapter_value as GWOEnemyAdapter
		if adapter.is_queued_for_deletion():
			push_warning(
				"GWOManager.apply_omega_formal_gwo_target_results(): Adapter %d is queued for deletion; entry failed."
				% adapter_id
			)
			overall_success = false
			continue

		# A Result key identifies the exact Adapter instance that participated in
		# the Step-28 query. Reject test/lifecycle replacement under the same key.
		if adapter.get_instance_id() != adapter_id:
			push_warning(
				"GWOManager.apply_omega_formal_gwo_target_results(): Adapter %d registration object no longer matches the Result ID; entry failed."
				% adapter_id
			)
			overall_success = false
			continue

		if registered_adapters.get(adapter_id) != adapter:
			push_warning(
				"GWOManager.apply_omega_formal_gwo_target_results(): Adapter %d registration changed before target application; entry failed."
				% adapter_id
			)
			overall_success = false
			continue

		var target: Vector2 = target_value
		adapter.set_target_position(target)

	return overall_success


# Invalidate every currently registered Adapter Target through the formal Adapter
# Interface. Iteration is deterministic and revalidates the exact registered object.
func _clear_formal_gwo_targets() -> void:
	var adapter_ids: Array[int] = []
	for adapter_id_value in registered_adapters.keys():
		adapter_ids.append(int(adapter_id_value))
	adapter_ids.sort()

	for adapter_id in adapter_ids:
		if not registered_adapters.has(adapter_id):
			continue

		var adapter_value: Variant = registered_adapters.get(adapter_id)
		if not is_instance_valid(adapter_value):
			continue
		if not (adapter_value is GWOEnemyAdapter):
			continue

		var adapter: GWOEnemyAdapter = adapter_value as GWOEnemyAdapter
		if adapter.is_queued_for_deletion():
			continue
		if adapter.get_instance_id() != adapter_id:
			continue
		if registered_adapters.get(adapter_id) != adapter:
			continue

		adapter.clear_target_position()


func _adapter_instance_id_less(a: GWOEnemyAdapter, b: GWOEnemyAdapter) -> bool:
	return a.get_instance_id() < b.get_instance_id()



# P21-N05-C1: read-only Registry identity seam. No Rank or Registry mutation.
func p21_n05_has_registered_adapter(adapter: GWOEnemyAdapter) -> bool:
	if not is_instance_valid(adapter) or adapter.is_queued_for_deletion():
		return false
	var adapter_id: int = adapter.get_instance_id()
	return registered_adapters.has(adapter_id) and registered_adapters.get(adapter_id) == adapter


func p21_n05_registered_count() -> int:
	return registered_adapters.size()


func register_enemy(enemy: GWOEnemyAdapter) -> void:
	if not is_instance_valid(enemy):
		push_warning("GWOManager.register_enemy(): invalid Adapter ignored.")
		return

	var adapter_id: int = enemy.get_instance_id()
	if registered_adapters.has(adapter_id):
		push_warning("GWOManager.register_enemy(): duplicate Adapter registration ignored.")
		return

	registered_adapters[adapter_id] = enemy

	var death_handler := Callable(self, "_on_adapter_enemy_died")
	if not enemy.enemy_died.is_connected(death_handler):
		enemy.enemy_died.connect(death_handler)

	_initial_rank_application_pending = true
	_try_apply_initial_rank_assignments()


# I-2 step-33 event-driven Initial Rank Application. This uses the already-
# approved Rank Result/Application flow for the complete registered cohort.
# Player-invalid registration stays pending; success clears only the manager-level
# initialization gate and does not alter the periodic Rank accumulator.
func _try_apply_initial_rank_assignments() -> bool:
	if not _initial_rank_application_pending:
		return true

	if not _has_player_world_position:
		return false

	var application_result: Variant = apply_rank_assignments()
	if typeof(application_result) != TYPE_BOOL or not bool(application_result):
		return false

	_initial_rank_application_pending = false
	return true


func _on_adapter_enemy_died(enemy: GWOEnemyAdapter) -> void:
	if not is_instance_valid(enemy):
		push_warning("GWOManager: enemy_died payload is invalid; death cleanup ignored.")
		return

	var adapter_id: int = enemy.get_instance_id()
	if not registered_adapters.has(adapter_id):
		return
	if registered_adapters.get(adapter_id) != enemy:
		push_warning("GWOManager: enemy_died Adapter does not match current registration.")
		return

	registered_adapters.erase(adapter_id)

	# True death is its own formal lifecycle event, so no new enemy_removed reason
	# literal is invented here. Defer one Rank refresh to the end of the current
	# frame so multiple deaths from one attack batch are all removed first and the
	# surviving cohort is ranked only once, matching the formal lifecycle contract.
	if not _death_rank_refresh_pending:
		_death_rank_refresh_pending = true
		call_deferred(&"_apply_deferred_death_rank_refresh")


func _apply_deferred_death_rank_refresh() -> void:
	_death_rank_refresh_pending = false

	if registered_adapters.is_empty():
		_initial_rank_application_pending = false
		return

	if _has_player_world_position:
		var application_result: Variant = apply_rank_assignments()
		if typeof(application_result) == TYPE_BOOL and bool(application_result):
			_initial_rank_application_pending = false
			return

	_initial_rank_application_pending = true


func remove_enemy(enemy: GWOEnemyAdapter, reason: StringName) -> void:
	if not is_instance_valid(enemy):
		push_warning("GWOManager.remove_enemy(): invalid Adapter ignored.")
		return

	var adapter_id: int = enemy.get_instance_id()
	if not registered_adapters.has(adapter_id):
		push_warning("GWOManager.remove_enemy(): Adapter is not registered; removal ignored.")
		return

	registered_adapters.erase(adapter_id)
	enemy_removed.emit(enemy, reason)
	enemy.despawn_by_manager()

# Internal lifecycle helper for I-2 step 5. This is not a public cross-module
# Interface contract. It only removes entries whose Adapter object is already
# invalid; it intentionally does not emit enemy_removed or call despawn.
func _cleanup_invalid_adapters() -> void:
	for adapter_id in registered_adapters.keys():
		var adapter: Variant = registered_adapters.get(adapter_id)
		if not is_instance_valid(adapter):
			registered_adapters.erase(adapter_id)

