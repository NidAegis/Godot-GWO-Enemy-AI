extends Node2D
## Example of an existing Host: only wiring calls, no GWO algorithm or movement strategy.
## HP/cooldown, input and attack remain Host rules. This is not a required addon script.

@onready var hero: CharacterBody2D = $Hero
@onready var rig: Node2D = $AI
var health: int = 3
var hurt_left: float = 0.0
var kills: int = 0

func _ready() -> void:
	if not bool(rig.call(&"bind_damage_consumer", _apply_damage)):
		push_error("Damage consumer binding failed")
	$AI.enemy_died.connect(_on_enemy_died)
	$Hero.attacked.connect(_on_attack)
	_refresh_hud()

func _apply_damage(amount: int) -> bool:
	if health <= 0 or hurt_left > 0.0:
		return false
	health = maxi(0, health - amount)
	hurt_left = 1.0
	if health == 0:
		hero.set(&"input_enabled", false)
		rig.call(&"stop_gameplay")
	_refresh_hud()
	return true

func _physics_process(delta: float) -> void:
	if health <= 0:
		return
	hurt_left = maxf(0.0, hurt_left - delta)

func _on_enemy_died(_enemy: Node2D) -> void:
	kills += 1
	_refresh_hud()

func _on_attack(radius: float) -> void:
	rig.call(&"kill_enemies_in_radius", hero.global_position, radius)

func _refresh_hud() -> void:
	$HUD/Status.text = "HP %d   Kills %d | WASD / J / R" % [health, kills]

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		get_tree().reload_current_scene()
