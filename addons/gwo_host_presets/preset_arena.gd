extends Node2D
## Game flow: score, game over, restart. Contains no enemy movement logic.
##
## J = shockwave (kills nearby enemies)   R = restart   F1 = show navigation mesh

const CoreWiring = preload("res://addons/gwo_host_presets/core_wiring.gd")

@export var player_start: Vector2 = Vector2(680, 400)
var _core_ready: bool = false

var _elapsed: float = 0.0
var _kills: int = 0
var _game_over: bool = false
var _invincible: bool = false   # [GWO STEP 3] state owned by this Host

# [GWO STEP 4] Player health. Contact with an enemy costs one point; after each hit
# the player is briefly immune so a crowd cannot drain it in one instant.
@export var max_health: int = 3
@export var hurt_invulnerable_seconds: float = 1.0
var _health: int = 3
var _hurt_left: float = 0.0

@onready var _player: CharacterBody2D = $Player
@onready var _enemies: Node2D = $Enemies
@onready var _spawner: Node = $Spawner
@onready var _hud: Label = $HUD/Status
@onready var _banner: Label = $HUD/Banner
@onready var _health_hud: Control = $HUD/Health   # [GWO STEP 4]
@onready var _manager = $GWOManager   # [GWO STEP 2]
@onready var _bridge = $GWOBridge     # [GWO STEP 2]


func _ready() -> void:
	_player.global_position = player_start
	_banner.visible = false
	_health = max_health
	_health_hud.call(&"set_health", _health, max_health)
	_spawner.enemy_spawned.connect(_on_enemy_spawned)
	_player.attacked.connect(_on_player_attacked)

	# [PRESET] Default wiring: original Bridge -> Manager, exactly once.
	_core_ready = CoreWiring.connect_core(_manager, _bridge, _player, bool($GWOHostProvider.formal_enabled))
	if not _core_ready:
		push_error("[GWO Preset] Core wiring failed; spawning is disabled.")
		_spawner.set(&"enabled", false)
		return
	_manager.rank_changed.connect(_on_gwo_rank_changed)

	# [GWO STEP 3] Optional Toolkit panel + extensions. All children are ready here,
	# so the Provider already discovered the panel, Manager, Spawner and Player.
	$HostControls.setup(self, $GWOHostProvider, _spawner)

	_update_hud()


func _physics_process(delta: float) -> void:
	if _game_over or not _core_ready:
		return
	_elapsed += delta
	_update_hurt_state(delta)
	# [GWO STEP 2] Per-frame drive: the Host supplies the player position and delta,
	# the Manager owns the Rank / Formal cadence.
	CoreWiring.tick(_manager, _bridge, delta)
	_update_hud()


func _unhandled_key_input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event != null and key_event.pressed and not key_event.echo and key_event.physical_keycode == KEY_R:
		restart()


func restart() -> void:
	get_tree().reload_current_scene()


func _on_enemy_spawned(enemy: Node2D) -> void:
	enemy.connect(&"touched_player", _on_enemy_touched_player)
	enemy.connect(&"died", _on_enemy_died)


func _on_enemy_touched_player(_enemy: Node2D) -> void:
	_try_damage_player()


## [GWO STEP 4] The player hit gate: the ONE place where a hit becomes damage.
## Invincibility (extension) binds to this decision: while it is on, no damage.
func _try_damage_player() -> void:
	if _game_over or _invincible or _hurt_left > 0.0:
		return
	_health -= 1
	_health_hud.call(&"set_health", _health, max_health)
	if _health <= 0:
		_end_game()
		return
	_hurt_left = hurt_invulnerable_seconds


func _update_hurt_state(delta: float) -> void:
	if _hurt_left > 0.0:
		_hurt_left = maxf(0.0, _hurt_left - delta)
		# Blink while immune; fully opaque again when it ends.
		_player.modulate.a = 0.35 if int(_hurt_left * 12.0) % 2 == 0 and _hurt_left > 0.0 else 1.0
	elif not _invincible:
		# Enemies that keep touching the player cause no new body_entered signal,
		# so check sustained contact once the immunity window is over.
		if _is_touching_enemy():
			_try_damage_player()


func _is_touching_enemy() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var hitbox: Area2D = node.get_node_or_null("Hitbox") as Area2D
		if hitbox != null and not node.is_queued_for_deletion() and hitbox.overlaps_body(_player):
			return true
	return false


# --- [GWO STEP 3] Invincibility extension: Host callbacks ------------------------------

func get_invincibility_capability() -> Dictionary:
	return {
		"supported": true,
		"coverage": "player_hit_death_gate",
		"host_consumer": "preset_arena.gd _try_damage_player",
		"reason": "supported",
	}


func get_invincibility_enabled() -> bool:
	return _invincible


func set_invincibility_enabled(value: bool) -> bool:
	_invincible = value
	if _player != null:
		_player.set(&"invincible_visual", value)
		_player.queue_redraw()
	# When turned OFF while an enemy is already touching the player, the per-frame
	# contact check in _update_hurt_state() applies damage on the next physics frame.
	return true


func _on_enemy_died(enemy: Node2D) -> void:
	# [GWO STEP 2] True death: notify the Bridge BEFORE the enemy is freed
	# (enemy.die() emits this signal first, then calls queue_free()).
	CoreWiring.notify_death(_bridge, enemy)
	if not _game_over:
		_kills += 1


func _on_gwo_rank_changed(enemy: Variant, old_rank: StringName, new_rank: StringName) -> void:
	var enemy_name: String = "<invalid>"
	if is_instance_valid(enemy):
		enemy_name = str(enemy.name)
	print("[GWO] rank_changed %s: %s -> %s" % [enemy_name, old_rank, new_rank])


func _on_player_attacked(radius: float) -> void:
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy: Node2D = node as Node2D
		if enemy != null and not enemy.is_queued_for_deletion() and enemy.global_position.distance_to(_player.global_position) <= radius:
			enemy.call(&"die")


func _end_game() -> void:
	if _game_over:
		return
	_game_over = true
	_player.set(&"input_enabled", false)
	_spawner.set(&"enabled", false)
	# Deferred: this runs inside a physics callback (Hitbox body_entered).
	_enemies.set_deferred(&"process_mode", Node.PROCESS_MODE_DISABLED)
	_banner.text = "GAME OVER\nSurvived %.1f s   Kills %d\nPress R to restart" % [_elapsed, _kills]
	_banner.visible = true
	_update_hud()


func _update_hud() -> void:
	_hud.text = "TIME %.1f   KILLS %d   ENEMIES %d\nWASD move | J shockwave | R restart | F1 navmesh | F2-F11 panel" % [
		_elapsed, _kills, get_tree().get_nodes_in_group(&"enemies").size()
	]
