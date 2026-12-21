extends Node

# P22-SPAWN-CONTROLLER-C1. Optional scheduling only.
# The Host owns its Enemy Scene, Cap, Player, positioning, Bridge and Registry.
# There is no class_name: a Host without this extension must still parse.

signal spawn_attempted(accepted: bool, reason: String)

@export var enabled: bool = false

var _can_spawn: Callable = Callable()
var _request_spawn: Callable = Callable()
var _spawn_timer: Timer = null
var _interval_seconds: float = 2.0
var _configured: bool = false
var _status: String = "OFF"
var _reason: String = "disabled"
var _attempts: int = 0
var _accepted: int = 0
var _rejected: int = 0


func configure(can_spawn: Callable, request_spawn: Callable, interval_seconds: float = 2.0) -> bool:
    # Only zero-argument Callables are supported. Both callbacks are owned by
    # the Host, never by this component. Reconfiguration cannot duplicate a Timer.
    set_enabled(false)
    _configured = false
    _can_spawn = Callable()
    _request_spawn = Callable()
    if not is_finite(interval_seconds) or interval_seconds <= 0.0:
        _status = "UNSUPPORTED"
        _reason = "invalid_interval"
        return false
    if not _callback_ok(can_spawn) or not _callback_ok(request_spawn):
        _status = "INTEGRATION_PENDING"
        _reason = "missing_or_invalid_callback"
        return false
    _interval_seconds = interval_seconds
    _can_spawn = can_spawn
    _request_spawn = request_spawn
    _configured = true
    _ensure_timer()
    _status = "OFF"
    _reason = "disabled"
    return true


func _callback_ok(callback: Callable) -> bool:
    return callback.is_valid() and callback.get_argument_count() == 0


func _ensure_timer() -> void:
    if is_instance_valid(_spawn_timer):
        return
    var timer: Timer = Timer.new()
    timer.name = "P22OptionalSpawnTimer"
    timer.one_shot = false
    timer.autostart = false
    timer.wait_time = _interval_seconds
    add_child(timer)
    timer.timeout.connect(_on_spawn_timeout)
    _spawn_timer = timer


func set_enabled(value: bool) -> bool:
    if not value:
        enabled = false
        if is_instance_valid(_spawn_timer) and not _spawn_timer.is_stopped():
            _spawn_timer.stop()
        _status = "OFF"
        _reason = "disabled"
        return true
    # Do not silently retry an Unsupported callback on every Host frame.
    # Host must transition OFF -> ON after fixing a broken integration.
    if enabled and _status == "UNSUPPORTED":
        return false
    enabled = true
    if not _configured or not _callback_ok(_can_spawn) or not _callback_ok(_request_spawn):
        _status = "INTEGRATION_PENDING"
        _reason = "missing_or_invalid_callback"
        if is_instance_valid(_spawn_timer):
            _spawn_timer.stop()
        return false
    if not is_inside_tree():
        _status = "INTEGRATION_PENDING"
        _reason = "controller_outside_tree"
        return false
    _ensure_timer()
    if _spawn_timer.is_stopped():
        _spawn_timer.wait_time = _interval_seconds
        _spawn_timer.start()
    _status = "ACTIVE"
    _reason = "scheduled"
    return true


func _on_spawn_timeout() -> void:
    if not enabled or not _configured or not is_inside_tree():
        return
    if not _callback_ok(_can_spawn) or not _callback_ok(_request_spawn):
        _fail_closed("INTEGRATION_PENDING", "callback_became_invalid")
        return
    var gate: Variant = _can_spawn.call()
    if typeof(gate) != TYPE_DICTIONARY or not gate.has("allowed") or typeof(gate["allowed"]) != TYPE_BOOL:
        _fail_closed("UNSUPPORTED", "can_spawn_contract_invalid")
        return
    if not bool(gate["allowed"]):
        _rejected += 1
        _status = "REJECTED"
        _reason = String(gate.get("reason", "host_can_spawn_rejected"))
        spawn_attempted.emit(false, _reason)
        return
    _attempts += 1
    var outcome: Variant = _request_spawn.call()
    if typeof(outcome) != TYPE_BOOL:
        _fail_closed("UNSUPPORTED", "request_spawn_must_return_bool")
        return
    if bool(outcome):
        _accepted += 1
        _status = "ACTIVE"
        _reason = "host_confirmed_spawn"
        spawn_attempted.emit(true, _reason)
    else:
        _rejected += 1
        _status = "REJECTED"
        _reason = "host_request_rejected"
        spawn_attempted.emit(false, _reason)


func _fail_closed(state: String, reason: String) -> void:
    _status = state
    _reason = reason
    if is_instance_valid(_spawn_timer):
        _spawn_timer.stop()
    push_warning("P22 SPAWN CONTROLLER | " + state + " | " + reason)


func get_status() -> Dictionary:
    return {
        "state": _status,
        "reason": _reason,
        "enabled": enabled,
        "configured": _configured,
        "timer_count": 1 if is_instance_valid(_spawn_timer) else 0,
        "timer_running": is_instance_valid(_spawn_timer) and not _spawn_timer.is_stopped(),
        "interval_seconds": _interval_seconds,
        "attempts": _attempts,
        "accepted": _accepted,
        "rejected": _rejected
    }


func _exit_tree() -> void:
    if is_instance_valid(_spawn_timer):
        _spawn_timer.stop()
