extends Node2D
@export var enemy_scene: PackedScene
@onready var defaults = $GWODefaults
@onready var player = $Player
@onready var status: Label = $Status
var _wiring_ok: bool = false

func _ready() -> void:
	player.died.connect(_on_player_died)
	if not defaults.configure_full(player, enemy_scene, self, &"_on_body_entered"):
		status.text = "Configure failed: see Output"
		return
	_wiring_ok = true
	if not defaults.start_round():
		status.text = "Start failed: see Output"
		push_error("GWO example: start_round failed")

func _on_player_died() -> void:
	defaults.stop_round()
	status.text = "Collision death — press R to restart"

func _unhandled_key_input(event: InputEvent) -> void:
	if not _wiring_ok:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		defaults.reset_round()
		player.restart()
		if not defaults.start_round():
			status.text = "Restart failed: see Output"
			push_error("GWO example: restart failed")
			return
		status.text = "Arrow keys | R restart | J remove nearby enemies"
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_J and player.visible:
		for enemy in defaults.get_enemies():
			if enemy.global_position.distance_to(player.global_position) <= 180.0:
				defaults.kill_enemy(enemy)
