extends RefCounted
## Reference hit -> death protection state, not generic HP/damage immunity.
## Host must actually consult blocks_hit() at its real hit/death gate.
var _enabled: bool = false
var _consumer: String = ""

func bind_consumer(consumer_name: String, initial_enabled: bool = false) -> bool:
	if consumer_name.strip_edges().is_empty() or not _consumer.is_empty():
		return false
	_consumer = consumer_name
	_enabled = initial_enabled
	return true

func blocks_hit() -> bool:
	return _enabled

func host_hit_gate_capability() -> Dictionary:
	return {"supported": not _consumer.is_empty(), "coverage": "player_hit_death_gate",
		"host_consumer": _consumer, "reason": "host_gate_not_bound" if _consumer.is_empty() else "host_gate_bound"}

func host_hit_gate_readback() -> bool:
	return _enabled

func host_hit_gate_set_enabled(value: bool) -> bool:
	if _consumer.is_empty():
		return false
	_enabled = value
	return _enabled == value
