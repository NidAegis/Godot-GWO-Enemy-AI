class_name GWOEnemyAdapter
extends Node

# Formal lifecycle event. This signal means the controlled gameplay Enemy has
# truly died; non-death removal continues to use GWOManager.remove_enemy().
signal enemy_died(enemy: GWOEnemyAdapter)

# Formal minimum Adapter API from the approved project specification. Concrete
# profiles (for example the OpenField Adapter) implement Runtime forwarding while
# this base remains a neutral typed contract. Step37 adds only the formal true-death
# event above; the existing method signatures remain unchanged.


func get_world_position() -> Vector2:
	return Vector2.ZERO


func set_target_position(pos: Vector2) -> void:
	# Base contract only. Concrete Adapter profiles implement Runtime forwarding.
	var _contract_pos: Vector2 = pos


func clear_target_position() -> void:
	# Formal target lifecycle command. Concrete Adapters clear their own target
	# state and forward any project-specific external target invalidation.
	pass


func set_move_speed(speed: float) -> void:
	# Base contract only. Concrete Adapter profiles implement Runtime forwarding.
	var _contract_speed: float = speed


func set_wolf_rank(rank: StringName) -> bool:
	# Contract only. False means no real rank change has been applied by this base scaffold.
	var _contract_rank: StringName = rank
	return false


func get_wolf_rank() -> StringName:
	return &""


func despawn_by_manager() -> void:
	# Base contract only. Concrete Adapter profiles own external Enemy removal.
	pass
