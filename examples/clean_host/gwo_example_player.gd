extends Area2D
signal died
@onready var defaults = $"../GWODefaults"

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	if not visible:
		return
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	global_position = (global_position + direction * 350.0 * delta).clamp(Vector2(560, 25), Vector2(1775, 925))

func get_world_position() -> Vector2:
	return global_position

func _on_body_entered(body: Node2D) -> void:
	if not visible or not defaults.is_gwo_enemy(body) or defaults.blocks_player_hit():
		return
	hide()
	$CollisionShape2D.set_deferred("disabled", true)
	died.emit()

func restart() -> void:
	global_position = Vector2(1150, 475)
	show()
	$CollisionShape2D.set_deferred("disabled", false)
