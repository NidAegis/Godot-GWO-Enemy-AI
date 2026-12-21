extends Control
## [GWO STEP 4] Heart display for the player's health. Pure view: main.gd owns the
## health value and calls set_health(). Always visible (it is gameplay UI, not a
## developer visual, so the panel's Developer View switch does not hide it).

const HEART_SIZE: float = 11.0
const HEART_SPACING: float = 34.0
const COLOR_FULL: Color = Color(0.95, 0.2, 0.28)
const COLOR_EMPTY: Color = Color(0.22, 0.25, 0.32)
const COLOR_OUTLINE: Color = Color(1, 1, 1, 0.85)

var current: int = 0
var maximum: int = 0


func set_health(current_health: int, maximum_health: int) -> void:
	current = current_health
	maximum = maximum_health
	queue_redraw()


func _draw() -> void:
	# Hearts are right-aligned inside this Control.
	for i: int in maximum:
		var center: Vector2 = Vector2(size.x - HEART_SIZE * 1.2 - float(maximum - 1 - i) * HEART_SPACING, size.y * 0.5)
		_draw_heart(center, COLOR_FULL if i < current else COLOR_EMPTY)


func _draw_heart(center: Vector2, color: Color) -> void:
	var s: float = HEART_SIZE
	var left: Vector2 = center + Vector2(-s * 0.5, -s * 0.25)
	var right: Vector2 = center + Vector2(s * 0.5, -s * 0.25)
	draw_circle(left, s * 0.55, color)
	draw_circle(right, s * 0.55, color)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-s * 1.03, -s * 0.02),
		center + Vector2(s * 1.03, -s * 0.02),
		center + Vector2(0.0, s * 1.15),
	]), color)
	draw_arc(left, s * 0.55, PI * 0.9, PI * 2.0, 12, COLOR_OUTLINE, 1.5)
	draw_arc(right, s * 0.55, PI, PI * 2.1, 12, COLOR_OUTLINE, 1.5)
