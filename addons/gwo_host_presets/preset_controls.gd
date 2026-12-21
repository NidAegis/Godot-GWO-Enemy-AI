extends CanvasLayer
## [GWO STEP 3] Host-owned test controls (lower-left) and installation of the two
## optional gameplay extensions. Hidden together with the other developer
## visuals when the panel's Developer View is OFF (the Remote Inspector still works).
##
##   Spawn Controller  (addons/gwo_ai_gameplay_extensions/spawn_controller.gd)
##       Scheduling only. The Host owns the enemy scene, the cap, the positions
##       and the actual spawning (spawner.gd).
##   Invincibility     (addons/gwo_ai_gameplay_extensions/invincibility/)
##       Bound to the real player-hit / death gate in main.gd.
## Both are optional: if a script file is missing, the matching button stays hidden.

const SPAWN_CONTROLLER_PATH: String = "res://addons/gwo_ai_gameplay_extensions/spawn_controller.gd"
const INVINCIBILITY_PATH: String = "res://addons/gwo_ai_gameplay_extensions/invincibility/invincibility_controller.gd"
@export var install_spawn: bool = true
@export var install_invincibility: bool = true
@export var spawn_button_position: Vector2 = Vector2(34, 596)
@export var invincibility_button_position: Vector2 = Vector2(34, 560)

var spawn_controller: Node = null
var invincibility_controller: Node = null

var _main: Node = null
var _provider: Node = null
var _spawner: Node = null
var _spawn_button: Button = null
var _invincibility_button: Button = null


func setup(main_node: Node, provider: Node, spawner: Node) -> void:
	if _spawn_button != null:
		return
	_main = main_node
	_provider = provider
	_spawner = spawner
	layer = 10
	if install_spawn:
		_install_spawn_controller()
	if install_invincibility and is_instance_valid(_main):
		if _main.has_method(&"get_invincibility_capability") and _main.has_method(&"get_invincibility_enabled") and _main.has_method(&"set_invincibility_enabled"):
			_install_invincibility()
		else:
			push_warning("[GWO Preset] Damage Host lacks the three Invincibility callbacks.")
	_spawn_button = _make_button("Spawn", spawn_button_position, _on_spawn_pressed)
	_invincibility_button = _make_button("Invincibility", invincibility_button_position, _on_invincibility_pressed)


func _make_button(label: String, button_position: Vector2, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.text = label
	button.position = button_position
	button.custom_minimum_size = Vector2(190, 30)
	button.focus_mode = Control.FOCUS_NONE   # keep keyboard input for the game
	button.add_theme_font_size_override(&"font_size", 15)
	button.pressed.connect(handler)
	add_child(button)
	return button


# --- Spawn Controller ---------------------------------------------------------------

func _install_spawn_controller() -> void:
	spawn_controller = _load_extension_node(SPAWN_CONTROLLER_PATH, "SpawnController")
	if spawn_controller == null:
		return
	var configured: bool = bool(spawn_controller.call(&"configure", Callable(self, "_spawn_gate"), Callable(self, "_request_spawn"), float(_spawner.get(&"spawn_interval"))))
	if not configured:
		push_warning("[GWO] Spawn Controller could not be configured: %s" % str(spawn_controller.call(&"get_status")))
		spawn_controller.queue_free()
		spawn_controller = null
		return
	# The controller now owns the schedule: stop the Host's own repeating timer so
	# Spawn OFF really means "no new enemies" (initial enemies are unaffected).
	if not bool(spawn_controller.call(&"set_enabled", true)):
		push_warning("[GWO Preset] Spawn Controller failed to start; Host timer retained.")
		spawn_controller.queue_free()
		spawn_controller = null
		return
	_spawner.set(&"internal_timer_enabled", false)


func _spawn_gate() -> Dictionary:
	var allowed: bool = bool(_spawner.call(&"can_spawn"))
	return {"allowed": allowed, "reason": "ok" if allowed else "cap_reached_or_game_over"}


func _request_spawn() -> bool:
	return bool(_spawner.call(&"spawn_one"))


func _on_spawn_pressed() -> void:
	if spawn_controller != null:
		spawn_controller.call(&"set_enabled", not bool(spawn_controller.get(&"enabled")))


## The controller's Inspector `enabled` flag is a plain variable. If it was changed
## in the Remote Inspector, apply it through the controller's own API.
func _sync_spawn_inspector() -> void:
	var status: Dictionary = spawn_controller.call(&"get_status")
	var wanted: bool = bool(spawn_controller.get(&"enabled"))
	var running: bool = bool(status.get("timer_running", false))
	var state: String = String(status.get("state", ""))
	if wanted and not running and state != "UNSUPPORTED" and state != "INTEGRATION_PENDING":
		spawn_controller.call(&"set_enabled", true)
	elif not wanted and running:
		spawn_controller.call(&"set_enabled", false)


# --- Invincibility ------------------------------------------------------------------

func _install_invincibility() -> void:
	invincibility_controller = _load_extension_node(INVINCIBILITY_PATH, "InvincibilityController")
	if invincibility_controller == null:
		return
	var installed: bool = bool(invincibility_controller.call(
		&"install",
		Callable(_main, "get_invincibility_capability"),
		Callable(_main, "get_invincibility_enabled"),
		Callable(_main, "set_invincibility_enabled")))
	if not installed:
		push_warning("[GWO] Invincibility install refused: %s" % str(invincibility_controller.call(&"get_status")))
		invincibility_controller.queue_free()
		invincibility_controller = null


func _on_invincibility_pressed() -> void:
	if invincibility_controller != null:
		invincibility_controller.call(&"request_enabled", not bool(invincibility_controller.get(&"enable_invincibility")))


# --- Shared ---------------------------------------------------------------------------

func _load_extension_node(script_path: String, node_name: String) -> Node:
	if not ResourceLoader.exists(script_path):
		return null
	var script: Script = load(script_path) as Script
	if script == null:
		return null
	var node: Node = Node.new()
	node.name = node_name
	node.set_script(script)
	add_child(node)
	return node


func _process(_delta: float) -> void:
	if _spawn_button == null:
		return
	var show_controls: bool = bool(_provider.get(&"developer_view"))
	_spawn_button.visible = show_controls and spawn_controller != null
	_invincibility_button.visible = show_controls and invincibility_controller != null
	if spawn_controller != null:
		_sync_spawn_inspector()
		_spawn_button.text = "Spawn: " + ("ON" if bool(spawn_controller.get(&"enabled")) else "OFF")
	if invincibility_controller != null:
		var status: Dictionary = invincibility_controller.call(&"get_status")
		_invincibility_button.text = "Invincibility: " + ("ON" if bool(status.get("actual_enabled", false)) else "OFF")
