extends Node2D
## [GWO STEP 3] Host-owned developer visuals, shown only while the panel allows them.
##   F11 Surround Guide: yellow ring at the Omega slot radius around the player.
##   F7  Separation Visuals: white ring of the separation radius around every enemy.
## State lives in gwo_host_provider.gd; this node only draws it.

var _provider: Node = null
var _was_drawing: bool = false


func _ready() -> void:
	z_index = 10
	_provider = get_node_or_null("../GWOHostProvider")


func _process(_delta: float) -> void:
	if _provider == null:
		return
	var drawing: bool = _provider.guide_visible() or _provider.separation_visuals_visible() or _invincibility_ring_visible()
	if drawing or _was_drawing:
		queue_redraw()
	_was_drawing = drawing


func _draw() -> void:
	if _provider == null:
		return
	if _provider.guide_visible():
		var player: Node2D = _provider.get_player()
		if is_instance_valid(player):
			draw_arc(to_local(player.global_position), _provider.omega_slot_radius, 0.0, TAU, 72, Color(1.0, 0.85, 0.2, 0.9), 2.0)
	if _provider.separation_visuals_visible():
		for enemy: Node2D in _provider.get_valid_enemies():
			draw_arc(to_local(enemy.global_position), _provider.separation_radius, 0.0, TAU, 28, Color(1, 1, 1, 0.5), 1.5)

	if _invincibility_ring_visible():
		var target: Node2D = _provider.get_player()
		if is_instance_valid(target):
			draw_arc(to_local(target.global_position), float(get_parent().get(&"invincibility_ring_radius")), 0.0, TAU, 32, Color(1.0, 0.85, 0.2), 2.5)

func _invincibility_ring_visible() -> bool:
	return get_parent().has_method(&"get_invincibility_ring_visible") and bool(get_parent().call(&"get_invincibility_ring_visible"))
