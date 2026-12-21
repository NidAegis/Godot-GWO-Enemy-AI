extends Node
## Optional Host damage gate. Bind the actual damage consumer before Rig starts.
## ALL damage/death paths covered by the extension must call try_damage().
## Host owns HP, cooldown, death and UI; this component owns only the invincibility flag.

var _consumer: Callable = Callable()
var _invincible: bool = false
var _returns_bool: bool = true
var _reported_bad_result: bool = false
var _fixed_hit_event: bool = false
var _reported_amount_mismatch: bool = false
var _dispatching: bool = false

func bind_damage_consumer(consumer: Callable, returns_bool: bool = true) -> bool:
	if _consumer.is_valid() or not consumer.is_valid() or consumer.get_argument_count() != 1:
		push_error("[GWO DamageGate] Bind exactly one valid one-argument damage consumer, once, in parent _ready().")
		return false
	_consumer = consumer
	_returns_bool = returns_bool
	_fixed_hit_event = false
	return true

## Optional fixed one-hit callback: preserve an existing zero-argument Host function.
## Never use this route for variable damage amounts. A void callback confirms dispatch only.
func bind_damage_event(consumer: Callable, returns_bool: bool = false) -> bool:
	if _consumer.is_valid() or not consumer.is_valid() or consumer.get_argument_count() != 0:
		push_error("[GWO DamageGate] Bind exactly one valid zero-argument hit event, once, in parent _ready().")
		return false
	_consumer = consumer
	_returns_bool = returns_bool
	_fixed_hit_event = true
	return true

func get_damage_binding_mode() -> String:
	if not _consumer.is_valid():
		return "UNBOUND"
	return "FIXED_HIT_EVENT" if _fixed_hit_event else "AMOUNT_CONSUMER"

func try_damage(amount: int = 1) -> bool:
	if _dispatching:
		push_error("[GWO DamageGate] Recursive damage call: bound HP consumer must not call try_damage(). Reload after fixing wiring.")
		_consumer = Callable()
		return false
	if _invincible or amount <= 0 or not _consumer.is_valid():
		return false
	if _fixed_hit_event and amount != 1:
		if not _reported_amount_mismatch:
			_reported_amount_mismatch = true
			push_error("[GWO DamageGate] Fixed hit event accepts amount=1 only; use bind_damage_consumer() for variable damage.")
		return false
	_dispatching = true
	var result: Variant = _consumer.call() if _fixed_hit_event else _consumer.call(amount)
	_dispatching = false
	if not _consumer.is_valid():
		return false
	if _returns_bool and typeof(result) != TYPE_BOOL:
		if not _reported_bad_result:
			_reported_bad_result = true
			push_error("[GWO DamageGate] Consumer must return bool; for void set returns_bool=false when binding.")
		# Disable further calls: the first call may already have applied damage. Reload after fixing wiring.
		_consumer = Callable()
		return false
	return bool(result) if _returns_bool else true

func get_invincibility_capability() -> Dictionary:
	var supported: bool = _consumer.is_valid()
	return {"supported": supported, "coverage": "player_hit_death_gate", "host_consumer": "preset_hit_gate.try_damage -> bound Host damage consumer", "reason": "supported" if supported else "damage_consumer_not_bound"}

func get_invincibility_enabled() -> bool:
	return _invincible

func set_invincibility_enabled(value: bool) -> bool:
	if not _consumer.is_valid():
		return false
	_invincible = value
	return true
