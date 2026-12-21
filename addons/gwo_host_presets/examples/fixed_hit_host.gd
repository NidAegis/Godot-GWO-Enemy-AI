extends Node2D
## Independent example Host with a pre-existing zero-argument, fixed one-hit function.
## The original game's HP logic remains here; the preset handles its GWO wiring.
@onready var hero: CharacterBody2D = $Hero
@onready var rig: Node2D = $AI
var health: int = 3
var hurt_left: float = 0.0
var kills: int = 0

func _ready() -> void:
	if not $AI.bind_damage_event(_try_damage_player):
		push_error("Fixed hit binding failed")
	$AI.enemy_died.connect(_on_enemy_died)
	$Hero.attacked.connect(_on_attack)
	_refresh_hud()

func _try_damage_player() -> void:
	if health <= 0 or hurt_left > 0.0:
		return
	health -= 1
	hurt_left = 1.0
	if health == 0:
		hero.set(&"input_enabled", false)
		$AI.stop_gameplay()
	_refresh_hud()

func _physics_process(delta: float) -> void:
	if health > 0:
		hurt_left = maxf(0.0, hurt_left - delta)

func _on_enemy_died(_enemy: Node2D) -> void:
	kills += 1
	_refresh_hud()

func _on_attack(radius: float) -> void:
	$AI.kill_enemies_in_radius(hero.global_position, radius)

func _refresh_hud() -> void:
	$HUD/Status.text = "Fixed hit | HP %d   Kills %d | WASD / J / R" % [health, kills]

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		get_tree().reload_current_scene()
