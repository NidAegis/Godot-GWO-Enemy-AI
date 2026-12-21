extends Node
# P25 optional Gameplay Extension. True gameplay authority is always the Host.
# Only callable dependencies; no preload, static Host node path, or Spawn Controller dependency.

const COVERAGE: String = "player_hit_death_gate"

# Inspector setting is REQUESTED intent only, not a second Gameplay state.
@export var enable_invincibility: bool = true:
	set(value):
		enable_invincibility = value
		if _installed:
			_apply_requested(value)

var _capability_callback: Callable = Callable()
var _readback_callback: Callable = Callable()
var _setter_callback: Callable = Callable()
var _installed: bool = false
var _baseline_enabled: bool = false
var _last_applied_enabled: bool = false
var _last_reason: String = "not_installed"


func _callables_valid() -> bool:
	if not _capability_callback.is_valid() or not _readback_callback.is_valid() or not _setter_callback.is_valid():
		return false
	if _capability_callback.get_argument_count() != 0:
		return false
	if _readback_callback.get_argument_count() != 0:
		return false
	if _setter_callback.get_argument_count() != 1:
		return false
	for callback in [_capability_callback, _readback_callback, _setter_callback]:
		if not is_instance_valid(callback.get_object()):
			return false
	return true


func _capability() -> Dictionary:
	if not _callables_valid():
		return {"supported": false, "reason": "missing_or_invalid_host_callbacks"}
	var raw: Variant = _capability_callback.call()
	if typeof(raw) != TYPE_DICTIONARY:
		return {"supported": false, "reason": "invalid_capability_type"}
	var result: Dictionary = raw
	if typeof(result.get("supported")) != TYPE_BOOL:
		return {"supported": false, "reason": "invalid_supported_type"}
	if not result["supported"]:
		return {"supported": false, "reason": str(result.get("reason", "host_unsupported"))}
	if typeof(result.get("coverage")) != TYPE_STRING or result["coverage"] != COVERAGE:
		return {"supported": false, "reason": "unsupported_coverage"}
	if typeof(result.get("host_consumer")) != TYPE_STRING or result["host_consumer"].is_empty():
		return {"supported": false, "reason": "missing_host_consumer"}
	return {
		"supported": true,
		"coverage": result["coverage"],
		"host_consumer": result["host_consumer"],
		"reason": str(result.get("reason", "supported"))
	}


func _host_actual() -> Variant:
	if not _callables_valid():
		return null
	var value: Variant = _readback_callback.call()
	if typeof(value) != TYPE_BOOL:
		return null
	return value


func install(capability_callback: Callable, readback_callback: Callable, setter_callback: Callable) -> bool:
	if _installed:
		_last_reason = "already_installed"
		return false
	_capability_callback = capability_callback
	_readback_callback = readback_callback
	_setter_callback = setter_callback
	var capability: Dictionary = _capability()
	if not bool(capability.get("supported", false)):
		_last_reason = str(capability.get("reason", "host_unsupported"))
		return false
	var actual: Variant = _host_actual()
	if typeof(actual) != TYPE_BOOL:
		_last_reason = "invalid_host_readback"
		return false
	_baseline_enabled = actual
	_last_applied_enabled = actual
	_installed = true
	_last_reason = "baseline_captured"
	return _apply_requested(enable_invincibility)


func _apply_requested(requested: bool) -> bool:
	if not _installed:
		_last_reason = "not_installed"
		return false
	var capability: Dictionary = _capability()
	if not bool(capability.get("supported", false)):
		_last_reason = str(capability.get("reason", "host_unsupported"))
		return false
	var before: Variant = _host_actual()
	if typeof(before) != TYPE_BOOL:
		_last_reason = "invalid_host_readback"
		return false
	if before != _last_applied_enabled:
		_last_reason = "external_host_write_conflict_no_override"
		push_warning("P25 Invincibility: Host state changed outside this Controller; write refused.")
		return false
	var accepted: Variant = _setter_callback.call(requested)
	var after: Variant = _host_actual()
	if typeof(accepted) != TYPE_BOOL or not accepted or typeof(after) != TYPE_BOOL or after != requested:
		_last_reason = "host_rejected_or_readback_mismatch"
		return false
	_last_applied_enabled = after
	_last_reason = "applied"
	return true


func request_enabled(value: bool) -> Dictionary:
	# A single Requested value is shared by Inspector and historical Host control.
	# The exported property setter performs exactly one guarded Host action.
	enable_invincibility = value
	return get_status()


func get_status() -> Dictionary:
	var capability: Dictionary = _capability()
	var supported: bool = bool(capability.get("supported", false))
	var actual_value: Variant = _host_actual() if supported else null
	if typeof(actual_value) != TYPE_BOOL:
		supported = false
		capability = {"reason": "missing_or_invalid_host_readback"}
	var reason: String = _last_reason
	if not supported:
		reason = str(capability.get("reason", "host_unsupported"))
	elif not _installed:
		reason = "not_installed"
	elif actual_value != _last_applied_enabled:
		reason = "external_host_write_conflict_no_override"
	elif actual_value != enable_invincibility and reason == "applied":
		reason = "requested_actual_mismatch"
	return {
		"requested": enable_invincibility,
		"supported": supported,
		"actual_enabled": bool(actual_value) if supported else false,
		"reason": reason,
		"coverage": str(capability.get("coverage", "unsupported")) if supported else "unsupported",
		"host_consumer": str(capability.get("host_consumer", "none")) if supported else "none",
		"installed": _installed
	}


func uninstall() -> bool:
	if not _installed:
		_last_reason = "not_installed"
		return true
	var capability: Dictionary = _capability()
	if not bool(capability.get("supported", false)):
		_last_reason = "restore_unsupported_host"
		return false
	var before: Variant = _host_actual()
	if typeof(before) != TYPE_BOOL:
		_last_reason = "restore_invalid_host_readback"
		return false
	if before != _last_applied_enabled:
		_last_reason = "restore_conflict_external_host_write"
		push_warning("P25 Invincibility: External Host write; baseline restore refused.")
		return false
	var accepted: Variant = _setter_callback.call(_baseline_enabled)
	var after: Variant = _host_actual()
	if typeof(accepted) != TYPE_BOOL or not accepted or typeof(after) != TYPE_BOOL or after != _baseline_enabled:
		_last_reason = "baseline_restore_failed"
		return false
	_last_reason = "baseline_restored"
	_installed = false
	_capability_callback = Callable()
	_readback_callback = Callable()
	_setter_callback = Callable()
	return true


func _exit_tree() -> void:
	if _installed and not uninstall():
		push_warning("P25 Invincibility: Auto-restore failed; Host retained its own state.")
