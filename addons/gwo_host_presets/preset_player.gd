extends CharacterBody2D
## Player: WASD / arrow keys to move, J for a short-range shockwave.
## Collides with walls (layer 1). Enemies do not push the player; contact is
## detected by each enemy's Hitbox (see enemy.gd / main.gd).

signal attacked(radius: float)

@export var move_speed: float = 220.0
@export var attack_radius: float = 110.0
@export var attack_cooldown: float = 1.2

var input_enabled: bool = true
## [GWO STEP 3] Set by main.gd while Invincibility is active (visual cue only).
var invincible_visual: bool = false
var _cooldown_left: float = 0.0
var _flash_left: float = 0.0


func _ready() -> void:
	add_to_group(&"player")


func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	if _flash_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - delta)
		queue_redraw()

	var direction: Vector2 = Vector2.ZERO
	if input_enabled:
		direction.x = _axis(KEY_D, KEY_RIGHT) - _axis(KEY_A, KEY_LEFT)
		direction.y = _axis(KEY_S, KEY_DOWN) - _axis(KEY_W, KEY_UP)
	velocity = direction.normalized() * move_speed
	move_and_slide()


func _unhandled_key_input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event != null and key_event.pressed and not key_event.echo and key_event.physical_keycode == KEY_J:
		try_attack()


func try_attack() -> bool:
	if not input_enabled or _cooldown_left > 0.0:
		return false
	_cooldown_left = attack_cooldown
	_flash_left = 0.25
	attacked.emit(attack_radius)
	queue_redraw()
	return true


func _axis(key_a: Key, key_b: Key) -> float:
	return 1.0 if (Input.is_physical_key_pressed(key_a) or Input.is_physical_key_pressed(key_b)) else 0.0


func _draw() -> void:
	draw_circle(Vector2.ZERO, 12.0, Color(0.25, 0.55, 1.0))
	draw_arc(Vector2.ZERO, 12.0, 0.0, TAU, 24, Color(1, 1, 1), 2.0)
	if invincible_visual:
		draw_arc(Vector2.ZERO, 17.0, 0.0, TAU, 32, Color(1.0, 0.85, 0.2), 2.5)
	if _flash_left > 0.0:
		var alpha: float = _flash_left / 0.25
		draw_arc(Vector2.ZERO, attack_radius, 0.0, TAU, 48, Color(0.6, 0.85, 1.0, alpha), 3.0)


# [GWO STEP 2] Player interface required by the GWO Bridge.
func get_world_position() -> Vector2:
	return global_position
