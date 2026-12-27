extends Node2D
## Level: floor, walls and walkable area.
##
## Everything is generated from ONE data source (the constants below), so the
## physical walls (StaticBody2D, real collision) and the NavigationRegion2D
## walkable area can never disagree with each other.
## Press F1 in game to show / hide the baked navigation mesh.

const ARENA: Rect2 = Rect2(24, 24, 1104, 600)   # walkable interior
const WALL_THICKNESS: float = 24.0
const AGENT_RADIUS: float = 9.0                 # navigation clearance around walls

# Interior obstacles (x, y, width, height). Walls are 24 px thick; every passage between walls is >= 60 px wide.
const INNER_WALLS: Array[Rect2] = [
	Rect2(206, 100, 24, 250),
	Rect2(200, 456, 260, 24),
	Rect2(420, 206, 300, 24),
	Rect2(566, 340, 24, 200),
	Rect2(806, 100, 24, 260),
	Rect2(800, 466, 260, 24),
	Rect2(940, 246, 110, 24),
	# Added later (more cover and more routes):
	Rect2(300, 290, 160, 24),
	Rect2(660, 24, 24, 110),
	Rect2(960, 330, 24, 70),
	Rect2(1000, 556, 24, 68),
	Rect2(660, 540, 100, 24),
	Rect2(480, 110, 100, 24),
]

const PLAYER_START: Vector2 = Vector2(680, 400)

# Enemy entrances (all in open floor space).
const SPAWN_POINTS: Array[Vector2] = [
	Vector2(70, 70), Vector2(1085, 70), Vector2(70, 585), Vector2(1085, 585),
	Vector2(580, 70), Vector2(580, 585), Vector2(100, 330), Vector2(1060, 330),
]

var show_navmesh: bool = false
var _nav_polygon: NavigationPolygon = null


func _ready() -> void:
	for rect: Rect2 in _all_wall_rects():
		_add_wall_body(rect)
	_build_navigation()


func _unhandled_key_input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event != null and key_event.pressed and not key_event.echo and key_event.physical_keycode == KEY_F1:
		show_navmesh = not show_navmesh
		queue_redraw()


func _all_wall_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var t: float = WALL_THICKNESS
	# Outer boundary (just outside the arena).
	rects.append(Rect2(0, 0, ARENA.end.x + t, t))
	rects.append(Rect2(0, ARENA.end.y, ARENA.end.x + t, t))
	rects.append(Rect2(0, 0, t, ARENA.end.y + t))
	rects.append(Rect2(ARENA.end.x, 0, t, ARENA.end.y + t))
	rects.append_array(INNER_WALLS)
	return rects


func _add_wall_body(rect: Rect2) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = rect.get_center()
	var shape_node: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = rect.size
	shape_node.shape = shape
	body.add_child(shape_node)
	add_child(body)


func _build_navigation() -> void:
	_nav_polygon = NavigationPolygon.new()
	_nav_polygon.agent_radius = AGENT_RADIUS
	var source: NavigationMeshSourceGeometryData2D = NavigationMeshSourceGeometryData2D.new()
	source.add_traversable_outline(_rect_outline(ARENA))
	for rect: Rect2 in INNER_WALLS:
		source.add_obstruction_outline(_rect_outline(rect))
	NavigationServer2D.bake_from_source_geometry_data(_nav_polygon, source)
	var region: NavigationRegion2D = NavigationRegion2D.new()
	region.navigation_polygon = _nav_polygon
	add_child(region)


func _rect_outline(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	])


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1152, 648)), Color(0.07, 0.08, 0.10))
	draw_rect(ARENA, Color(0.13, 0.15, 0.19))
	var grid_color: Color = Color(1, 1, 1, 0.04)
	var x: float = ARENA.position.x
	while x <= ARENA.end.x:
		draw_line(Vector2(x, ARENA.position.y), Vector2(x, ARENA.end.y), grid_color)
		x += 48.0
	var y: float = ARENA.position.y
	while y <= ARENA.end.y:
		draw_line(Vector2(ARENA.position.x, y), Vector2(ARENA.end.x, y), grid_color)
		y += 48.0
	for rect: Rect2 in _all_wall_rects():
		draw_rect(rect, Color(0.42, 0.47, 0.56))
		draw_rect(rect, Color(0.62, 0.68, 0.78), false, 2.0)
	if show_navmesh and _nav_polygon != null:
		var vertices: PackedVector2Array = _nav_polygon.get_vertices()
		for i: int in _nav_polygon.get_polygon_count():
			var indices: PackedInt32Array = _nav_polygon.get_polygon(i)
			var ring: PackedVector2Array = PackedVector2Array()
			for index: int in indices:
				ring.append(vertices[index])
			ring.append(ring[0])
			draw_polyline(ring, Color(0.2, 0.9, 0.5, 0.55), 1.0)
