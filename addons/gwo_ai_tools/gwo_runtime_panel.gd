extends CanvasLayer
## P-13: optional F2 Mode control forwards an opt-in Host action; P-11/P-12 readbacks stay read-only.
## No Host node lookup, Sprite changes, Core API, Gameplay input or physics authority.
## Exported Inspector changes made while stopped take effect at next F5;
## the Remote Inspector or an explicit caller can change them in the same session.

# P-08 Toolkit-only notification: effective *opt-in* developer visuals state.
signal gwo_debug_visual_visibility_changed(enabled: bool)
# P-09: separate, master-only opt-in visibility contract for Host-owned diagnostics.
signal developer_view_visibility_changed(enabled: bool)

@export var enable_developer_view: bool = true:
    set(value):
        if enable_developer_view == value:
            return
        enable_developer_view = value
        if is_node_ready():
            _refresh_visibility()
            _notify_debug_visual_change()
            _notify_developer_view_change()

# P-07 approved, panel-only preference. Must not alter Host developer visuals.
@export var enable_runtime_panel: bool = true:
    set(value):
        if enable_runtime_panel == value:
            return
        enable_runtime_panel = value
        if is_node_ready():
            _refresh_visibility()

@export var show_gwo_debug_visuals: bool = true:
    set(value):
        if show_gwo_debug_visuals == value:
            return
        show_gwo_debug_visuals = value
        if is_node_ready():
            _notify_debug_visual_change()
            _p19_sync_guide_button(_get_status_provider())
            _p23_sync_f7_button(_get_status_provider())
            _p20_sync_debug_labels_button(_get_status_provider())

# P-11: Explicit opt-in NodePath. No implicit Host node names or private Host properties.
# Other Hosts may provide the same public readback method with different internal state.
@export var status_provider_path: NodePath = NodePath("")

@onready var _session_readout: Label = $UI/ExpandedPanel/MarginContainer/PanelColumn/ScrollContainer/Content/SessionRow/SessionValue
@onready var _mode_readout: Label = $UI/ExpandedPanel/MarginContainer/PanelColumn/ScrollContainer/Content/ModeRow/ModeValue
# P-12: independent, opt-in, read-only Pack Summary; no Core/Host writes.
@onready var _mob_readout: Label = $UI/ExpandedPanel/MarginContainer/PanelColumn/ScrollContainer/Content/MobRow/MobValue
@onready var _ranks_readout: Label = $UI/ExpandedPanel/MarginContainer/PanelColumn/ScrollContainer/Content/RanksRow/RanksValue
@onready var _f2_mode_button: Button = $UI/ExpandedPanel/MarginContainer/PanelColumn/ScrollContainer/Content/ModeControlRow/F2ModeButton
# P-14 optional F3 Formal controller: presentation/request only; Host keeps authority.
@onready var _f3_formal_button: Button = $UI/ExpandedPanel/MarginContainer/PanelColumn/ScrollContainer/Content/ModeControlRow/F3FormalButton
# P-15 optional one numeric control. Readback belongs only to Host.
@onready var _speed_minus: Button = $UI/ExpandedPanel/MarginContainer/PanelColumn/ScrollContainer/Content/MoveSpeedRow/MinusButton
@onready var _speed_plus: Button = $UI/ExpandedPanel/MarginContainer/PanelColumn/ScrollContainer/Content/MoveSpeedRow/PlusButton
@onready var _speed_value: Label = $UI/ExpandedPanel/MarginContainer/PanelColumn/ScrollContainer/Content/MoveSpeedRow/SpeedValue
# P19-V1 F11 correction: Panel and physical F11 share one Host-owned Preview request.
@onready var _f9_guide_button: Button = $UI/ExpandedPanel/MarginContainer/PanelColumn/ScrollContainer/Content/F9ControlRow/F9SurroundGuideButton
@onready var _p20_debug_labels_button: Button = $UI/ExpandedPanel/MarginContainer/PanelColumn/ScrollContainer/Content/F9ControlRow/F10DebugLabelsButton
# P20-BATCH02: Host-owned consumer behavior toggles; Toolkit never owns truth.
@onready var _p20_f4_button: Button = $UI/ExpandedPanel/MarginContainer/PanelColumn/ScrollContainer/Content/P20BehaviorRowA/F4OmegaSlotsButton
@onready var _p20_f5_button: Button = $UI/ExpandedPanel/MarginContainer/PanelColumn/ScrollContainer/Content/P20BehaviorRowA/F5SeparationButton
@onready var _p20_f6_button: Button = $UI/ExpandedPanel/MarginContainer/PanelColumn/ScrollContainer/Content/P20BehaviorRowB/F6PredictionButton
# P23-F7: this Button is presentation only; Host owns enabled and N02 radius.
@onready var _p23_f7_button: Button = $UI/ExpandedPanel/MarginContainer/PanelColumn/ScrollContainer/Content/P20BehaviorRowB/F7SeparationVisualsButton
var _p23_f7_request_busy: bool = false
# P21 numeric presentation uses Host/Core readback only: no Toolkit values.
var _p21_numeric_nodes: Dictionary = {}
var _p21_numeric_request_busy: bool = false
const P21_NUMERIC_FEATURES = [
    "omega_slot_radius", "separation_radius", "enemy_start_delay",
    "rank_update_interval", "max_mob_count"
]
var _p20_behavior_request_busy: bool = false
var _p20_debug_labels_request_busy: bool = false
var _p19_request_in_progress: bool = false
var _p15_request_in_progress: bool = false
# P-13-C1: F2-only opt-in trace, OFF by default; no global input monitor.
# Only available while Master and Panel are enabled, never a gameplay control.
@export var enable_f2_input_trace: bool = false
var _f2_mouse_down_count: int = 0
var _f2_mouse_up_count: int = 0
var _f2_button_pressed_count: int = 0
var _f2_provider_action_count: int = 0
var _f2_provider_true_count: int = 0
# Reentrancy protects one direct user dispatch; Host has its own method-boundary guard.
var _f2_request_in_progress: bool = false
# Separate reentrancy guard for F3; button and hotkey use one request entry.
var _f3_request_in_progress: bool = false
# P21 Move Speed focus fix: preserve P20-C1's F2/F3/F10/F11 SPACE
# protection and include only the existing focused Move Speed +/- buttons.
# The latch exists ONLY for a blocked focused SPACE key down;
# a later focus change must not leak that same key's echoes or key up.
# Unfocused, unrelated SPACE events remain available to Host gameplay.
var _focused_panel_space_pair: bool = false
# Poll for presentation only; never changes Host clocks, GWO modes or Toolkit permissions.
var _status_readback_elapsed: float = 0.0
const STATUS_POLL_SECONDS: float = 0.25

# P-18 UI correction: make the panel taller (B6 reference) while keeping its
# top and bottom inside the visible viewport even if a Host offsets this
# optional CanvasLayer below its diagnostics. No Host/Gameplay node lookups.
const PANEL_DESIRED_HEIGHT: float = 450.0
const PANEL_EDGE_MARGIN: float = 12.0


@onready var _panel: PanelContainer = $UI/ExpandedPanel
@onready var _open_button: Button = $UI/OpenButton
@onready var _close_button: Button = $UI/ExpandedPanel/MarginContainer/PanelColumn/FixedHeader/CloseRow/CloseButton

# P-07: preserve Open/Close preference during Inspector OFF/ON within one session.
var _expanded: bool = true
# P-08: only effective visual transitions emit, avoiding duplicate notifications.
var _last_announced_visual_state: bool = true
# P-09: cache effective Master independently of visual-only permission.
var _last_announced_developer_state: bool = true


func _ready() -> void:
    _close_button.pressed.connect(_on_close_pressed)
    _open_button.pressed.connect(_on_open_pressed)
    _f2_mode_button.pressed.connect(_on_f2_mode_pressed)
    _f3_formal_button.pressed.connect(_on_f3_formal_pressed)
    _speed_minus.pressed.connect(_on_speed_minus_pressed)
    _speed_plus.pressed.connect(_on_speed_plus_pressed)
    _f9_guide_button.pressed.connect(_on_f9_guide_pressed)
    _p20_debug_labels_button.pressed.connect(_p20_on_debug_labels_pressed)
    _p20_f4_button.pressed.connect(_p20_on_f4_pressed)
    _p20_f5_button.pressed.connect(_p20_on_f5_pressed)
    _p20_f6_button.pressed.connect(_p20_on_f6_pressed)
    _p23_f7_button.pressed.connect(_p23_on_f7_pressed)
    _p21_connect_numeric_rows()
    _f2_mode_button.button_down.connect(_on_f2_button_down)
    _f2_mode_button.button_up.connect(_on_f2_button_up)
    get_viewport().size_changed.connect(_refresh_panel_geometry)
    _refresh_panel_geometry()
    # Allow container layout to settle before measuring the pinned Close rect.
    call_deferred("_refresh_panel_geometry")
    _refresh_visibility()
    # A subscribing Host must connect then immediately call the public getter;
    # _ready() may already have run before the Host attaches its listener.
    _last_announced_visual_state = are_gwo_debug_visuals_enabled()
    _last_announced_developer_state = is_developer_view_enabled()
    _refresh_status_readback()


# P26-6C-A: Open is an exact 190x52 rect at UI (15,-25). Align the
# expanded pinned Close rect to that same on-screen origin, without moving
# Open or placing Close inside the ScrollContainer. A narrow viewport can
# reduce expanded height; the scroll content remains separate from its header.
# Use real container layout offsets, not a guessed title/font height.
func _refresh_panel_geometry() -> void:
    if not is_node_ready():
        return
    var ui: Control = $UI
    var viewport_size: Vector2 = get_viewport().get_visible_rect().size
    var relative_close: Vector2 = _close_button.global_position - _panel.global_position
    # On the initial ready tick Godot may still be sorting VBox children.
    # A deferred second pass measures their final positions.
    if relative_close.x < 0.0 or relative_close.x > 100.0:
        relative_close.x = 14.0
    if relative_close.y < 1.0 or relative_close.y > 150.0:
        relative_close.y = 43.0

    var desired_top: float = offset.y + ui.position.y + _open_button.position.y - relative_close.y
    # A short window must remain usable even when perfect y alignment is
    # impossible. Preserve a minimum visible header and scroll region.
    var maximum_top: float = maxf(PANEL_EDGE_MARGIN, viewport_size.y - PANEL_EDGE_MARGIN - 140.0)
    var screen_top: float = clampf(desired_top, PANEL_EDGE_MARGIN, maximum_top)
    # The OpenButton keeps its approved local (15, -25) position and (190, 52)
    # size. If the expanded panel was clamped inside the viewport, the collapsed
    # Open button must follow its pinned Close button, or it can be cropped at
    # the top edge (e.g. UI.y=20 gives Open.y=-5 in screen coordinates).
    # Shift only the Toolkit UI container, never the OpenButton local geometry.
    var open_screen_top: float = offset.y + ui.position.y + _open_button.position.y
    var open_alignment_shift: float = screen_top + relative_close.y - open_screen_top
    if absf(open_alignment_shift) > 0.5:
        ui.position = ui.position + Vector2(0.0, open_alignment_shift)
    var height_available: float = maxf(1.0, viewport_size.y - PANEL_EDGE_MARGIN - screen_top)
    var panel_height: float = minf(PANEL_DESIRED_HEIGHT, height_available)

    _panel.offset_left = _open_button.position.x - relative_close.x
    _panel.offset_right = _panel.offset_left + 510.0
    _panel.offset_top = screen_top - offset.y - ui.position.y
    _panel.offset_bottom = _panel.offset_top + panel_height


# P-08 Toolkit-only public readback; does not claim Host integration exists.
func are_gwo_debug_visuals_enabled() -> bool:
    return enable_developer_view and show_gwo_debug_visuals


# P-09 Toolkit-only public readback: only the sole Master, no child AND.
func is_developer_view_enabled() -> bool:
    return enable_developer_view


# P-14 optional Host-visible Panel permission; Master remains the sole root.
func is_runtime_panel_enabled() -> bool:
    return enable_developer_view and enable_runtime_panel


# P-09 emits only on effective Master transitions, never per frame.
func _notify_developer_view_change() -> void:
    var effective: bool = is_developer_view_enabled()
    if effective == _last_announced_developer_state:
        return
    _last_announced_developer_state = effective
    developer_view_visibility_changed.emit(effective)


func _notify_debug_visual_change() -> void:
    var effective: bool = are_gwo_debug_visuals_enabled()
    if effective == _last_announced_visual_state:
        return
    _last_announced_visual_state = effective
    gwo_debug_visual_visibility_changed.emit(effective)


func _on_close_pressed() -> void:
    _expanded = false
    _refresh_visibility()


func _on_open_pressed() -> void:
    _expanded = true
    _refresh_visibility()


func _refresh_visibility() -> void:
    # Master OFF wins over both sub-options. The decorative scene Controls
    # have MOUSE_FILTER_IGNORE; no Toolkit input or hotkey bypass is installed.
    var allow_panel: bool = enable_developer_view and enable_runtime_panel
    visible = allow_panel
    _panel.visible = allow_panel and _expanded
    _open_button.visible = allow_panel and not _expanded
    if not allow_panel:
        _f2_mode_button.disabled = true
        _f3_formal_button.disabled = true
        _speed_minus.disabled = true
        _speed_plus.disabled = true
        _f9_guide_button.disabled = true
        _p20_debug_labels_button.disabled = true
        _p20_f4_button.disabled = true
        _p20_f5_button.disabled = true
        _p20_f6_button.disabled = true
        _p23_f7_button.disabled = true
        _p21_disable_numeric_rows()
    else:
        _refresh_status_readback()


# P21: retain P20-C1's localized _input-before-GUI behavior.
# F4/F5/F6 and the five P21 Numeric rows intentionally do not take focus.
# The existing Move Speed +/- controls DO take focus after a mouse click;
# otherwise SPACE can invoke their Button ui_accept and step speed again.
# Consume only focused F2/F3/F10/F11/Move-Speed +/- SPACE down/up/echo pairs.
# Do not change Focus Mode, Tab/Enter navigation or the global InputMap.
func _is_guarded_space_focus(focus_owner: Control) -> bool:
    if not is_instance_valid(focus_owner):
        return false
    return (
        (is_instance_valid(_f2_mode_button) and focus_owner == _f2_mode_button)
        or (is_instance_valid(_f3_formal_button) and focus_owner == _f3_formal_button)
        or (is_instance_valid(_p20_debug_labels_button) and focus_owner == _p20_debug_labels_button)
        or (is_instance_valid(_f9_guide_button) and focus_owner == _f9_guide_button)
        or (is_instance_valid(_speed_minus) and focus_owner == _speed_minus)
        or (is_instance_valid(_speed_plus) and focus_owner == _speed_plus)
    )


func _input(event: InputEvent) -> void:
    if not (event is InputEventKey):
        return
    var key: InputEventKey = event as InputEventKey
    if key.keycode != KEY_SPACE and key.physical_keycode != KEY_SPACE:
        return
    var viewport: Viewport = get_viewport()
    if _focused_panel_space_pair:
        # Paired up and echo remain suppressed if focus or permission changed
        # after an intercepted down. Release clears the latch exactly once.
        viewport.set_input_as_handled()
        if not key.pressed:
            _focused_panel_space_pair = false
        return
    if not is_node_ready() or not enable_developer_view or not enable_runtime_panel:
        return
    var focus_owner: Control = viewport.gui_get_focus_owner()
    if not _is_guarded_space_focus(focus_owner):
        # No eligible focus AND no matching blocked down: preserve Host SPACE.
        return
    # Handle both down and up for guarded focus. Only a blocked down latches;
    # a lone up here must not capture any future, unrelated SPACE sequence.
    if key.pressed:
        _focused_panel_space_pair = true
    viewport.set_input_as_handled()


# P-13: F2 is received ONLY by this opt-in Toolkit's unhandled key path.
# Unconnected/unsupported/denied events are never consumed; another Host may
# use F2 for Gameplay when it has not opted in to this optional capability.
func _unhandled_key_input(event: InputEvent) -> void:
    if not (event is InputEventKey):
        return
    var key: InputEventKey = event as InputEventKey
    if not key.pressed or key.echo:
        return
    if key.keycode == KEY_F2:
        if _request_f2_mode_toggle("hotkey"):
            get_viewport().set_input_as_handled()
    elif key.keycode == KEY_F3:
        if _request_f3_formal_toggle():
            get_viewport().set_input_as_handled()
    elif key.keycode == KEY_F4 or key.physical_keycode == KEY_F4:
        if _p20_request_behavior_toggle("omega_slots"):
            get_viewport().set_input_as_handled()
    elif key.keycode == KEY_F5 or key.physical_keycode == KEY_F5:
        if _p20_request_behavior_toggle("separation"):
            get_viewport().set_input_as_handled()
    elif key.keycode == KEY_F6 or key.physical_keycode == KEY_F6:
        if _p20_request_behavior_toggle("prediction"):
            get_viewport().set_input_as_handled()
    elif key.keycode == KEY_F7 or key.physical_keycode == KEY_F7:
        if _p23_request_f7_toggle():
            get_viewport().set_input_as_handled()
    elif key.keycode == KEY_F10 or key.physical_keycode == KEY_F10:
        # Game-window shortcut only; do not override Godot Editor Step Over.
        if _p20_request_debug_labels_toggle():
            get_viewport().set_input_as_handled()
    elif key.keycode == KEY_F11 or key.physical_keycode == KEY_F11:
        # ReferenceLeader F9 parity: physical F11 and the Panel button share
        # one request and the same authoritative Host enabled/readback state.
        # No InputMap or editor-shortcut overrides. A denied/unsupported request
        # stays unhandled; key repeat and releases are ignored above.
        if _p19_request_guide_toggle():
            get_viewport().set_input_as_handled()


# The down/up signals observe only mouse events delivered to this actual Button;
# they cannot count clicks intercepted elsewhere in the viewport. QA also records
# physical click counts independently to distinguish delivery from Host rejection.
func _f2_trace_allowed() -> bool:
    return enable_f2_input_trace and enable_developer_view and enable_runtime_panel


func _trace_f2(stage: String, detail: String = "") -> void:
    if not _f2_trace_allowed():
        return
    print("P13C1 F2TRACE | ", stage,
        " | down=", _f2_mouse_down_count,
        " up=", _f2_mouse_up_count,
        " pressed=", _f2_button_pressed_count,
        " action=", _f2_provider_action_count,
        " action_true=", _f2_provider_true_count,
        " | ", detail)


func _on_f2_button_down() -> void:
    if not _f2_trace_allowed():
        return
    _f2_mouse_down_count += 1
    _trace_f2("mouse_down")


func _on_f2_button_up() -> void:
    if not _f2_trace_allowed():
        return
    _f2_mouse_up_count += 1
    _trace_f2("mouse_up")


func _on_f2_mode_pressed() -> void:
    if _f2_trace_allowed():
        _f2_button_pressed_count += 1
        _trace_f2("button_pressed")
    _request_f2_mode_toggle("button")


# P-13: Toolkit is a permission-checked requestor, never a Mode owner.
func _request_f2_mode_toggle(origin: String = "unknown") -> bool:
    if _f2_request_in_progress or not is_node_ready():
        return false
    if not enable_developer_view or not enable_runtime_panel:
        return false
    var provider: Node = _get_status_provider()
    if not is_instance_valid(provider):
        _refresh_status_readback()
        return false
    if not provider.has_method(&"get_gwo_runtime_readback") or not provider.has_method(&"request_gwo_mode_toggle"):
        _refresh_status_readback()
        return false
    var before: Variant = provider.call(&"get_gwo_runtime_readback")
    if typeof(before) != TYPE_DICTIONARY:
        _refresh_status_readback()
        return false
    var before_data: Dictionary = before
    var mode_before: Variant = before_data.get("mode", null)
    if typeof(mode_before) != TYPE_STRING or (mode_before != "GWO" and mode_before != "DIRECT"):
        _refresh_status_readback()
        return false
    _f2_request_in_progress = true
    if _f2_trace_allowed():
        _f2_provider_action_count += 1
        _trace_f2("provider_call", "origin=" + origin + " mode_before=" + String(mode_before))
    # The Host performs the authoritative Master check AGAIN at method entry.
    var outcome: Variant = provider.call(&"request_gwo_mode_toggle")
    var successful: bool = typeof(outcome) == TYPE_BOOL and bool(outcome)
    _refresh_status_readback()  # Never predict a mode by click count.
    if _f2_trace_allowed():
        if successful:
            _f2_provider_true_count += 1
        _trace_f2("provider_return", "origin=" + origin + " return_type=" + str(typeof(outcome))
            + " strict_true=" + str(successful) + " mode_before=" + String(mode_before)
            + " mode_after=" + _mode_readout.text)
    _f2_request_in_progress = false
    return successful


# P-14: optional Host-owned Formal readback and action. No second Formal state.
# A Host may omit both methods: F3 remains safely unsupported, while F2 and
# all P-11/P-12 readonly fields continue to work normally.
func _f3_formal_snapshot(provider: Node) -> Dictionary:
    if not is_instance_valid(provider):
        return {}
    if not provider.has_method(&"get_gwo_formal_readback") or not provider.has_method(&"request_gwo_formal_toggle"):
        return {}
    var value: Variant = provider.call(&"get_gwo_formal_readback")
    if typeof(value) != TYPE_DICTIONARY:
        return {}
    var data: Dictionary = value
    if typeof(data.get("formal_enabled", null)) != TYPE_BOOL:
        return {}
    return data


func _on_f3_formal_pressed() -> void:
    _request_f3_formal_toggle()


func _request_f3_formal_toggle() -> bool:
    if _f3_request_in_progress or not is_node_ready() or not enable_developer_view or not enable_runtime_panel:
        return false
    var provider: Node = _get_status_provider()
    var before: Dictionary = _f3_formal_snapshot(provider)
    if before.is_empty():
        _sync_f3_formal_button(provider)
        return false
    _f3_request_in_progress = true
    var outcome: Variant = provider.call(&"request_gwo_formal_toggle")
    var accepted: bool = typeof(outcome) == TYPE_BOOL and bool(outcome)
    # Only a fresh true Host readback can verify the requested transition.
    var after: Dictionary = _f3_formal_snapshot(provider)
    _sync_f3_formal_button(provider)
    _f3_request_in_progress = false
    return accepted and not after.is_empty() and bool(after["formal_enabled"]) != bool(before["formal_enabled"])


func _sync_f3_formal_button(provider: Node) -> void:
    var expected_label: String = "F3: Not connected"
    var expected_disabled: bool = true
    if is_instance_valid(provider):
        expected_label = "F3: Unsupported"
        if provider.has_method(&"get_gwo_formal_readback") and provider.has_method(&"request_gwo_formal_toggle"):
            var snapshot: Dictionary = _f3_formal_snapshot(provider)
            if snapshot.is_empty():
                expected_label = "F3: N/A"
            else:
                expected_label = "F3 Formal GWO: ON" if bool(snapshot["formal_enabled"]) else "F3 Formal GWO: OFF"
                expected_disabled = not (enable_developer_view and enable_runtime_panel)
    # Avoid disrupting a button-down / button-up pair during status polling.
    if _f3_formal_button.text != expected_label:
        _f3_formal_button.text = expected_label
    if _f3_formal_button.disabled != expected_disabled:
        _f3_formal_button.disabled = expected_disabled


# P19-V1: a strict, opt-in Host Preview contract. A missing/invalid
# Provider, malformed value or unsupported Host fails closed. No Toolkit state.
func _p19_guide_snapshot(provider: Node) -> Dictionary:
    if not is_instance_valid(provider):
        return {}
    if not provider.has_method(&"get_gwo_surround_guide_readback") or not provider.has_method(&"request_gwo_surround_guide_toggle"):
        return {}
    var result: Variant = provider.call(&"get_gwo_surround_guide_readback")
    if typeof(result) != TYPE_DICTIONARY:
        return {}
    var data: Dictionary = result
    if typeof(data.get("supported", null)) != TYPE_BOOL or not bool(data["supported"]):
        return {}
    if typeof(data.get("enabled", null)) != TYPE_BOOL or typeof(data.get("visible", null)) != TYPE_BOOL:
        return {}
    if typeof(data.get("kind", null)) != TYPE_STRING or String(data["kind"]) != "host_visual_preview":
        return {}
    var radius: Variant = data.get("radius_px", null)
    if (typeof(radius) != TYPE_FLOAT and typeof(radius) != TYPE_INT) or not is_finite(float(radius)) or float(radius) <= 0.0:
        return {}
    if bool(data["visible"]) and not bool(data["enabled"]):
        return {}
    return data


func _on_f9_guide_pressed() -> void:
    _p19_request_guide_toggle()


func _p19_request_guide_toggle() -> bool:
    if _p19_request_in_progress or not is_node_ready() or not enable_developer_view or not enable_runtime_panel or not show_gwo_debug_visuals:
        return false
    var provider: Node = _get_status_provider()
    var before: Dictionary = _p19_guide_snapshot(provider)
    if before.is_empty():
        _p19_sync_guide_button(provider)
        return false
    _p19_request_in_progress = true
    var outcome: Variant = provider.call(&"request_gwo_surround_guide_toggle")
    var accepted: bool = typeof(outcome) == TYPE_BOOL and bool(outcome)
    var after: Dictionary = _p19_guide_snapshot(provider)
    _p19_sync_guide_button(provider)
    _p19_request_in_progress = false
    # Do not claim ON merely because the button was clicked or Action returned true.
    return accepted and not after.is_empty() and bool(after["enabled"]) != bool(before["enabled"])


func _p19_sync_guide_button(provider: Node) -> void:
    var label: String = "F11 Surround Guide: N/A"
    var disabled: bool = true
    if is_instance_valid(provider):
        label = "F11: Unsupported"
        var snapshot: Dictionary = _p19_guide_snapshot(provider)
        if not snapshot.is_empty():
            if not enable_developer_view:
                label = "F11: Master OFF"
            elif not show_gwo_debug_visuals:
                label = "F11: Visuals OFF"
            else:
                label = "F11 Surround Guide: ON" if bool(snapshot["enabled"]) else "F11 Surround Guide: OFF"
                disabled = not enable_runtime_panel
    if _f9_guide_button.text != label:
        _f9_guide_button.text = label
    if _f9_guide_button.disabled != disabled:
        _f9_guide_button.disabled = disabled


# P-15: only a strictly typed, opt-in Host snapshot can enable +/-.
# Malformed metadata or consumer mismatch => N/A / disabled; no local truth.
func _p15_is_number(value: Variant) -> bool:
    return (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT) and is_finite(float(value))


func _p15_speed_snapshot(provider: Node) -> Dictionary:
    if not is_instance_valid(provider) or not provider.has_method(&"get_gwo_move_speed_readback") or not provider.has_method(&"request_gwo_move_speed_step"):
        return {}
    var result: Variant = provider.call(&"get_gwo_move_speed_readback")
    if typeof(result) != TYPE_DICTIONARY:
        return {}
    var data: Dictionary = result
    if typeof(data.get("supported", null)) != TYPE_BOOL or not bool(data["supported"]):
        return {}
    for key_name in ["value", "minimum", "maximum", "step"]:
        if not _p15_is_number(data.get(key_name, null)):
            return {}
    var value: float = float(data["value"])
    var minimum: float = float(data["minimum"])
    var maximum: float = float(data["maximum"])
    var step: float = float(data["step"])
    if minimum < 0.0 or maximum <= minimum or step <= 0.0 or value < minimum or value > maximum:
        return {}
    if typeof(data.get("unit", null)) != TYPE_STRING or String(data["unit"]).is_empty():
        return {}
    var count: Variant = data.get("consumer_count", null)
    if typeof(count) != TYPE_INT or int(count) < 0:
        return {}
    return data


func _on_speed_minus_pressed() -> void:
    _p15_request_speed_step(-1)


func _on_speed_plus_pressed() -> void:
    _p15_request_speed_step(1)


func _p15_request_speed_step(direction: int) -> bool:
    if _p15_request_in_progress or not is_node_ready() or not enable_developer_view or not enable_runtime_panel:
        return false
    if direction not in [-1, 1]:
        return false
    var provider: Node = _get_status_provider()
    var before: Dictionary = _p15_speed_snapshot(provider)
    if before.is_empty():
        _p15_sync_speed_controls(provider)
        return false
    var old_speed: float = float(before["value"])
    var expected: float = clampf(old_speed + float(direction) * float(before["step"]),
        float(before["minimum"]), float(before["maximum"]))
    if is_equal_approx(old_speed, expected):
        return false
    _p15_request_in_progress = true
    var result: Variant = provider.call(&"request_gwo_move_speed_step", direction)
    var accepted: bool = typeof(result) == TYPE_BOOL and bool(result)
    var after: Dictionary = _p15_speed_snapshot(provider)
    _p15_sync_speed_controls(provider)
    _p15_request_in_progress = false
    return accepted and not after.is_empty() and is_equal_approx(float(after["value"]), expected)


func _p15_sync_speed_controls(provider: Node) -> void:
    var label: String = "Not connected"
    if is_instance_valid(provider):
        label = "Unsupported"
        if provider.has_method(&"get_gwo_move_speed_readback") and provider.has_method(&"request_gwo_move_speed_step"):
            label = "N/A"
    var allow_minus: bool = false
    var allow_plus: bool = false
    var snapshot: Dictionary = _p15_speed_snapshot(provider)
    if not snapshot.is_empty():
        var value: float = float(snapshot["value"])
        label = "%.1f %s" % [value, String(snapshot["unit"])]
        if enable_developer_view and enable_runtime_panel:
            allow_minus = value > float(snapshot["minimum"]) and not is_equal_approx(value, float(snapshot["minimum"]))
            allow_plus = value < float(snapshot["maximum"]) and not is_equal_approx(value, float(snapshot["maximum"]))
    if _speed_value.text != label:
        _speed_value.text = label
    if _speed_minus.disabled != (not allow_minus):
        _speed_minus.disabled = not allow_minus
    if _speed_plus.disabled != (not allow_plus):
        _speed_plus.disabled = not allow_plus


func _get_status_provider() -> Node:
    if status_provider_path.is_empty():
        return null
    return get_node_or_null(status_provider_path)


# Valid mode + explicit action method are required before enabling F2.
# Unsupported actions never affect the P-11/P-12 read-only labels.
func _sync_f2_button(provider: Node, mode: String) -> void:
    # P-13-C1: compute the full desired state BEFORE updating the Control.
    # Repeated disabled=true -> disabled=false within each 0.25s readback poll
    # can interrupt an in-progress mouse down/up pair. Never write a property
    # when the effective label or disabled value has not actually changed.
    var expected_label: String = "F2 Mode: Not connected"
    var expected_disabled: bool = true
    if is_instance_valid(provider):
        if not provider.has_method(&"request_gwo_mode_toggle"):
            expected_label = "F2 Mode: Unsupported"
        elif mode != "GWO" and mode != "DIRECT":
            expected_label = "F2 Mode: N/A"
        else:
            expected_label = "F2 Mode: " + mode
            expected_disabled = not (enable_developer_view and enable_runtime_panel)
    if _f2_mode_button.text != expected_label:
        _f2_mode_button.text = expected_label
    if _f2_mode_button.disabled != expected_disabled:
        _f2_mode_button.disabled = expected_disabled


# P-11: Presenter-only polling, independent from Open/Close/Master visibility.
# Visibility never resets the Host session clock; the Provider owns no writes.
func _process(delta: float) -> void:
    _status_readback_elapsed += delta
    if _status_readback_elapsed < STATUS_POLL_SECONDS:
        return
    _status_readback_elapsed = 0.0
    _refresh_status_readback()


# P-11 public Provider method (implemented by Host):
# get_gwo_runtime_readback() -> Dictionary
# Required keys: session_seconds: float >= 0, mode: String DIRECT|GWO.
# A bad/missing individual field displays N/A; a missing Provider says Not connected.
func _refresh_status_readback() -> void:
    var provider: Node = _get_status_provider()
    _sync_f3_formal_button(provider)
    _p15_sync_speed_controls(provider)
    _p19_sync_guide_button(provider)
    _p23_sync_f7_button(provider)
    _p20_sync_debug_labels_button(provider)
    _p20_sync_behavior_buttons(provider)
    _p21_sync_numeric_rows(provider)
    if not is_instance_valid(provider) or not provider.has_method(&"get_gwo_runtime_readback"):
        _sync_f2_button(provider, "")
        _session_readout.text = "Not connected"
        _mode_readout.text = "Not connected"
        _mob_readout.text = "Not connected"
        _ranks_readout.text = "Not connected"
        return

    var readback: Variant = provider.call(&"get_gwo_runtime_readback")
    if typeof(readback) != TYPE_DICTIONARY:
        _sync_f2_button(provider, "")
        _session_readout.text = "N/A"
        _mode_readout.text = "N/A"
        _mob_readout.text = "N/A"
        _ranks_readout.text = "N/A"
        return

    var value: Dictionary = readback
    var seconds: Variant = value.get("session_seconds", null)
    if typeof(seconds) == TYPE_FLOAT and is_finite(float(seconds)) and float(seconds) >= 0.0:
        _session_readout.text = "%.1f s" % float(seconds)
    else:
        _session_readout.text = "N/A"

    var mode: Variant = value.get("mode", null)
    if typeof(mode) == TYPE_STRING and (mode == "DIRECT" or mode == "GWO"):
        _mode_readout.text = mode
        _sync_f2_button(provider, String(mode))
    else:
        _mode_readout.text = "N/A"
        _sync_f2_button(provider, "")

    # P-12: a genuine zero is valid; missing/wrong/negative input stays N/A.
    # Independent fields: a damaged Rank value never hides valid Mob/Mode/Time.
    var mob_count: Variant = value.get("mob_count", null)
    if typeof(mob_count) == TYPE_INT and int(mob_count) >= 0:
        _mob_readout.text = str(int(mob_count))
    else:
        _mob_readout.text = "N/A"

    var rank_counts_value: Variant = value.get("rank_counts", null)
    var rank_counts_valid: bool = typeof(rank_counts_value) == TYPE_DICTIONARY
    var validated: Array[int] = []
    if rank_counts_valid:
        var rank_counts: Dictionary = rank_counts_value
        for rank_name in ["Alpha", "Beta", "Delta", "Omega"]:
            var count_value: Variant = rank_counts.get(rank_name, null)
            if typeof(count_value) != TYPE_INT or int(count_value) < 0:
                rank_counts_valid = false
                break
            validated.append(int(count_value))
    if rank_counts_valid:
        _ranks_readout.text = "%d/%d/%d/%d" % [validated[0], validated[1], validated[2], validated[3]]
    else:
        _ranks_readout.text = "N/A"


# P21: five optional Numeric rows share one strict Request/Readback path.
# A missing/invalid Host Provider leaves the row disabled; display is never
# optimistic or backed by local values. Both buttons have Focus Mode=None.
func _p21_connect_numeric_rows() -> void:
    var root_path: String = "UI/ExpandedPanel/MarginContainer/PanelColumn/ScrollContainer/Content/"
    for feature in P21_NUMERIC_FEATURES:
        var row_name: String = ""
        match feature:
            "omega_slot_radius": row_name = "P21_OmegaSlotRadiusRow"
            "separation_radius": row_name = "P21_SeparationRadiusRow"
            "enemy_start_delay": row_name = "P21_EnemyStartDelayRow"
            "rank_update_interval": row_name = "P21_RankUpdateIntervalRow"
            "max_mob_count": row_name = "P21_MaxMobCountRow"
            _: continue
        var row: Node = get_node_or_null(NodePath(root_path + row_name))
        if not is_instance_valid(row):
            continue
        var minus_button: Button = row.get_node_or_null("MinusButton") as Button
        var plus_button: Button = row.get_node_or_null("PlusButton") as Button
        var value_label: Label = row.get_node_or_null("SettingValue") as Label
        if not is_instance_valid(minus_button) or not is_instance_valid(plus_button) or not is_instance_valid(value_label):
            continue
        _p21_numeric_nodes[feature] = {"minus": minus_button, "plus": plus_button, "label": value_label}
        minus_button.pressed.connect(_p21_request_numeric_step.bind(feature, -1))
        plus_button.pressed.connect(_p21_request_numeric_step.bind(feature, 1))


func _p21_disable_numeric_rows() -> void:
    for feature in _p21_numeric_nodes.keys():
        var row: Dictionary = _p21_numeric_nodes[feature]
        (row["minus"] as Button).disabled = true
        (row["plus"] as Button).disabled = true


func _p21_numeric_snapshot(provider: Node, feature: String) -> Dictionary:
    if not is_instance_valid(provider) or not provider.has_method(&"get_p21_numeric_readback") or not provider.has_method(&"request_p21_numeric_step"):
        return {}
    var raw: Variant = provider.call(&"get_p21_numeric_readback", feature)
    if typeof(raw) != TYPE_DICTIONARY:
        return {}
    var data: Dictionary = raw
    if typeof(data.get("supported", null)) != TYPE_BOOL or not bool(data["supported"]):
        return {}
    for name in ["value", "minimum", "maximum", "step"]:
        var item: Variant = data.get(name, null)
        if (typeof(item) != TYPE_INT and typeof(item) != TYPE_FLOAT) or not is_finite(float(item)):
            return {}
    var value: float = float(data["value"])
    var minimum: float = float(data["minimum"])
    var maximum: float = float(data["maximum"])
    var step: float = float(data["step"])
    if minimum > value or value > maximum or step <= 0.0 or maximum <= minimum:
        return {}
    if typeof(data.get("unit", null)) != TYPE_STRING or String(data["unit"]).is_empty():
        return {}
    if typeof(data.get("owner", null)) != TYPE_STRING or String(data["owner"]).is_empty():
        return {}
    # H-2 portable Provider contract: never show an N05 cap as actionable
    # when its lifecycle status/count/policy fields are missing or malformed.
    if feature == "max_mob_count":
        for name in ["active_count", "registered_count"]:
            if typeof(data.get(name, null)) != TYPE_INT or int(data[name]) < 0:
                return {}
        if typeof(data.get("pending", null)) != TYPE_BOOL or typeof(data.get("status", null)) != TYPE_STRING or typeof(data.get("reason", null)) != TYPE_STRING or typeof(data.get("policy", null)) != TYPE_STRING:
            return {}
        var state: String = String(data["status"])
        if state not in ["COMPLETE", "PENDING", "REJECTED", "ERROR"] or String(data["policy"]) != "reference_applied_omega_farthest_first":
            return {}
        if (state == "PENDING" and not bool(data["pending"])) or (state in ["COMPLETE", "REJECTED"] and bool(data["pending"])):
            return {}
    if feature == "enemy_start_delay":
        if typeof(data.get("policy", null)) != TYPE_STRING or String(data["policy"]) != "future_spawns_only":
            return {}
    return data


func _p21_request_numeric_step(feature: String, direction: int) -> void:
    if _p21_numeric_request_busy or not is_node_ready() or not enable_developer_view or not enable_runtime_panel or direction not in [-1, 1]:
        return
    var provider: Node = _get_status_provider()
    var before: Dictionary = _p21_numeric_snapshot(provider, feature)
    if before.is_empty():
        _p21_sync_numeric_rows(provider)
        return
    var expected: float = clampf(float(before["value"]) + float(direction) * float(before["step"]), float(before["minimum"]), float(before["maximum"]))
    if is_equal_approx(expected, float(before["value"])):
        return
    _p21_numeric_request_busy = true
    var result: Variant = provider.call(&"request_p21_numeric_step", feature, direction)
    var after: Dictionary = _p21_numeric_snapshot(provider, feature)
    _p21_sync_numeric_rows(provider)
    _p21_numeric_request_busy = false
    var pending_ok: bool = feature == "max_mob_count" and not after.is_empty() and bool(after.get("pending", false)) and String(after.get("status", "")) == "PENDING"
    if typeof(result) != TYPE_BOOL or not bool(result) or after.is_empty() or (not pending_ok and not is_equal_approx(float(after["value"]), expected)):
        push_warning("P21 numeric action rejected or readback mismatch: " + feature)


func _p21_sync_numeric_rows(provider: Node) -> void:
    for feature in P21_NUMERIC_FEATURES:
        if not _p21_numeric_nodes.has(feature):
            continue
        var row: Dictionary = _p21_numeric_nodes[feature]
        var value_label: Label = row["label"] as Label
        var minus_button: Button = row["minus"] as Button
        var plus_button: Button = row["plus"] as Button
        var label_text: String = "Not connected"
        if is_instance_valid(provider):
            label_text = "Unsupported"
        var allowed_minus: bool = false
        var allowed_plus: bool = false
        var data: Dictionary = _p21_numeric_snapshot(provider, feature)
        if not data.is_empty():
            var value: float = float(data["value"])
            label_text = "%.1f %s" % [value, String(data["unit"])]
            var locked: bool = false
            if feature == "max_mob_count":
                var status: String = String(data.get("status", "COMPLETE"))
                label_text = "%d mobs" % int(roundf(value))
                if status == "PENDING":
                    label_text += " (pending)"
                elif status == "ERROR":
                    label_text += " (error)"
                elif status == "REJECTED":
                    label_text += " (rejected)"
                value_label.tooltip_text = "N05 %s | %s | active=%d registry=%d" % [status,
                    String(data.get("reason", "")), int(data.get("active_count", -1)), int(data.get("registered_count", -1))]
                locked = bool(data.get("pending", false)) or status == "ERROR"
            var allowed: bool = enable_developer_view and enable_runtime_panel and not locked
            allowed_minus = allowed and value > float(data["minimum"]) and not is_equal_approx(value, float(data["minimum"]))
            allowed_plus = allowed and value < float(data["maximum"]) and not is_equal_approx(value, float(data["maximum"]))
        if value_label.text != label_text:
            value_label.text = label_text
        if minus_button.disabled == allowed_minus:
            minus_button.disabled = not allowed_minus
        if plus_button.disabled == allowed_plus:
            plus_button.disabled = not allowed_plus


# P20: rank-label presentation/action only. The Host visual adapter owns enabled,
# visible and real applied-rank content. F10 and click share one Provider request.
func _p20_debug_labels_snapshot(provider: Node) -> Dictionary:
    if not is_instance_valid(provider):
        return {}
    if not provider.has_method(&"get_p20_debug_labels_readback") or not provider.has_method(&"request_p20_debug_labels_toggle"):
        return {}
    var result: Variant = provider.call(&"get_p20_debug_labels_readback")
    if typeof(result) != TYPE_DICTIONARY:
        return {}
    var data: Dictionary = result
    if typeof(data.get("supported", null)) != TYPE_BOOL or not bool(data["supported"]):
        return {}
    if typeof(data.get("enabled", null)) != TYPE_BOOL or typeof(data.get("visible", null)) != TYPE_BOOL:
        return {}
    if typeof(data.get("kind", null)) != TYPE_STRING or String(data["kind"]) != "host_applied_rank_labels":
        return {}
    if bool(data["visible"]) and not bool(data["enabled"]):
        return {}
    return data


func _p20_on_debug_labels_pressed() -> void:
    _p20_request_debug_labels_toggle()


func _p20_request_debug_labels_toggle() -> bool:
    if _p20_debug_labels_request_busy or not is_node_ready() or not enable_developer_view or not enable_runtime_panel or not show_gwo_debug_visuals:
        return false
    var provider: Node = _get_status_provider()
    var before: Dictionary = _p20_debug_labels_snapshot(provider)
    if before.is_empty():
        _p20_sync_debug_labels_button(provider)
        return false
    _p20_debug_labels_request_busy = true
    var response: Variant = provider.call(&"request_p20_debug_labels_toggle")
    var accepted: bool = typeof(response) == TYPE_BOOL and bool(response)
    var after: Dictionary = _p20_debug_labels_snapshot(provider)
    _p20_sync_debug_labels_button(provider)
    _p20_debug_labels_request_busy = false
    return accepted and not after.is_empty() and bool(after["enabled"]) != bool(before["enabled"])


func _p20_sync_debug_labels_button(provider: Node) -> void:
    var label: String = "F10: Not connected"
    var disabled: bool = true
    if is_instance_valid(provider):
        label = "F10: Unsupported"
        var state: Dictionary = _p20_debug_labels_snapshot(provider)
        if not state.is_empty():
            if not enable_developer_view:
                label = "F10: Master OFF"
            elif not show_gwo_debug_visuals:
                label = "F10: Visuals OFF"
            else:
                label = "F10 Debug Labels: ON" if bool(state["enabled"]) else "F10 Debug Labels: OFF"
                disabled = not enable_runtime_panel
    if _p20_debug_labels_button.text != label:
        _p20_debug_labels_button.text = label
    if _p20_debug_labels_button.disabled != disabled:
        _p20_debug_labels_button.disabled = disabled


# P23-F7: no Toolkit shadow state. Button and physical KEY_F7 call the
# same Provider action, then validate the authoritative Host after-readback.
func _p23_f7_snapshot(provider: Node) -> Dictionary:
    if not is_instance_valid(provider) or not provider.has_method(&"get_gwo_separation_guide_readback") or not provider.has_method(&"request_gwo_separation_guide_toggle"):
        return {}
    var value: Variant = provider.call(&"get_gwo_separation_guide_readback")
    if typeof(value) != TYPE_DICTIONARY:
        return {}
    var data: Dictionary = value
    if typeof(data.get("supported", null)) != TYPE_BOOL or not bool(data["supported"]):
        return {}
    for field in ["enabled", "visible", "allowed", "behavior_enabled"]:
        if typeof(data.get(field, null)) != TYPE_BOOL:
            return {}
    if typeof(data.get("kind", null)) != TYPE_STRING or String(data["kind"]) != "host_separation_radius_visual":
        return {}
    if typeof(data.get("valid_enemy_count", null)) != TYPE_INT or int(data["valid_enemy_count"]) < 0:
        return {}
    var radius: Variant = data.get("radius_px", null)
    if (typeof(radius) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(radius)) or float(radius) <= 0.0):
        return {}
    if bool(data["visible"]) and (not bool(data["enabled"]) or int(data["valid_enemy_count"]) == 0):
        return {}
    return data


func _p23_on_f7_pressed() -> void:
    _p23_request_f7_toggle()


func _p23_request_f7_toggle() -> bool:
    if _p23_f7_request_busy or not is_node_ready() or not enable_developer_view or not enable_runtime_panel or not show_gwo_debug_visuals:
        return false
    var provider: Node = _get_status_provider()
    var before: Dictionary = _p23_f7_snapshot(provider)
    if before.is_empty() or not bool(before["allowed"]):
        _p23_sync_f7_button(provider)
        return false
    _p23_f7_request_busy = true
    var response: Variant = provider.call(&"request_gwo_separation_guide_toggle")
    var accepted: bool = typeof(response) == TYPE_BOOL and bool(response)
    var after: Dictionary = _p23_f7_snapshot(provider)
    _p23_sync_f7_button(provider)
    _p23_f7_request_busy = false
    return accepted and not after.is_empty() and bool(after["enabled"]) != bool(before["enabled"])


func _p23_sync_f7_button(provider: Node) -> void:
    var label: String = "F7 Separation Visuals: Not connected"
    var disabled: bool = true
    if is_instance_valid(provider):
        label = "F7 Separation Visuals: Unsupported"
        var state: Dictionary = _p23_f7_snapshot(provider)
        if not state.is_empty():
            if not enable_developer_view:
                label = "F7: Master OFF"
            elif not show_gwo_debug_visuals:
                label = "F7: Visuals OFF"
            else:
                label = "F7 Separation Visuals: ON" if bool(state["enabled"]) else "F7 Separation Visuals: OFF"
                disabled = not (enable_runtime_panel and bool(state["allowed"]))
                _p23_f7_button.tooltip_text = "F7 N02 %.1f px | %d enemies | F5 Separation: %s (reference only)" % [
                    float(state["radius_px"]), int(state["valid_enemy_count"]),
                    "ON" if bool(state["behavior_enabled"]) else "OFF"]
    if _p23_f7_button.text != label:
        _p23_f7_button.text = label
    if _p23_f7_button.disabled != disabled:
        _p23_f7_button.disabled = disabled


# P20-BATCH02: all three keys and GUI click paths use this identical verified action.
func _p20_behavior_snapshot(provider: Node, feature: String) -> Dictionary:
    if not is_instance_valid(provider) or feature not in ["omega_slots", "separation", "prediction"]:
        return {}
    if not provider.has_method(&"get_p20_behavior_readback") or not provider.has_method(&"request_p20_behavior_toggle"):
        return {}
    var result: Variant = provider.call(&"get_p20_behavior_readback", feature)
    if typeof(result) != TYPE_DICTIONARY:
        return {}
    var data: Dictionary = result
    if typeof(data.get("supported", null)) != TYPE_BOOL or not bool(data["supported"]):
        return {}
    if typeof(data.get("feature", null)) != TYPE_STRING or String(data["feature"]) != feature:
        return {}
    if typeof(data.get("kind", null)) != TYPE_STRING or String(data["kind"]) != "host_consumer_behavior":
        return {}
    if typeof(data.get("enabled", null)) != TYPE_BOOL:
        return {}
    if typeof(data.get("consumer_count", null)) != TYPE_INT or int(data["consumer_count"]) <= 0:
        return {}
    return data


func _p20_on_f4_pressed() -> void:
    _p20_request_behavior_toggle("omega_slots")


func _p20_on_f5_pressed() -> void:
    _p20_request_behavior_toggle("separation")


func _p20_on_f6_pressed() -> void:
    _p20_request_behavior_toggle("prediction")


func _p20_request_behavior_toggle(feature: String) -> bool:
    if _p20_behavior_request_busy or not is_node_ready() or not enable_developer_view or not enable_runtime_panel:
        return false
    var provider: Node = _get_status_provider()
    var before: Dictionary = _p20_behavior_snapshot(provider, feature)
    if before.is_empty():
        _p20_sync_behavior_buttons(provider)
        return false
    _p20_behavior_request_busy = true
    var outcome: Variant = provider.call(&"request_p20_behavior_toggle", feature)
    var accepted: bool = typeof(outcome) == TYPE_BOOL and bool(outcome)
    var after: Dictionary = _p20_behavior_snapshot(provider, feature)
    _p20_sync_behavior_buttons(provider)
    _p20_behavior_request_busy = false
    return accepted and not after.is_empty() and bool(after["enabled"]) != bool(before["enabled"])


func _p20_sync_behavior_buttons(provider: Node) -> void:
    var buttons: Dictionary = {
        "omega_slots": _p20_f4_button,
        "separation": _p20_f5_button,
        "prediction": _p20_f6_button
    }
    var names: Dictionary = {
        "omega_slots": "F4 Omega Slots",
        "separation": "F5 Separation",
        "prediction": "F6 Prediction"
    }
    for feature in ["omega_slots", "separation", "prediction"]:
        var button: Button = buttons[feature]
        var state: Dictionary = _p20_behavior_snapshot(provider, feature)
        var caption: String = String(names[feature])
        var label: String = caption + ": N/A" if not is_instance_valid(provider) else caption + ": Unsupported"
        var disabled: bool = true
        if not state.is_empty():
            label = caption + (": ON" if bool(state["enabled"]) else ": OFF")
            disabled = not (enable_developer_view and enable_runtime_panel)
        if button.text != label:
            button.text = label
        if button.disabled != disabled:
            button.disabled = disabled
