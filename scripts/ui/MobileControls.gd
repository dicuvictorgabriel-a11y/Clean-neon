class_name MobileControls
extends CanvasLayer
## Landscape-Optimized Mobile Touch Control Overlay.
## Features a floating left virtual thumbstick (with auto-sprint outer ring),
## right-side multi-touch camera look pad, Fire/Alt/Jump action cluster,
## and contextual PhysGun Pull/Push/Freeze buttons.

var player: PlayerController
var _root: Control
var _joystick_draw: Control
var _fire_btn: Button
var _alt_btn: Button
var _jump_btn: Button
var _phys_cluster: HBoxContainer

var _move_touch_id: int = -1
var _look_touch_id: int = -1
var _joy_center := Vector2.ZERO
var _joy_knob := Vector2.ZERO
var _joy_active: bool = false
var _joy_radius: float = 64.0


func _ready() -> void:
	layer = 15
	_build_ui()
	GameManager.touch_controls_changed.connect(_on_touch_changed)
	_refresh_visibility()


func bind_player(p: PlayerController) -> void:
	player = p
	p.tool_system.tool_changed.connect(_on_tool_changed)
	p.tool_system.physgun_state_changed.connect(_on_physgun_changed)
	_on_tool_changed(p.tool_system.current_tool, ToolSystem.TOOL_INFO[p.tool_system.current_tool])


func _on_touch_changed(_enabled: bool) -> void:
	_refresh_visibility()


func _refresh_visibility() -> void:
	if not is_instance_valid(_root):
		return
	var show_touch := GameManager.touch_controls_enabled and GameManager.is_playing and not GameManager.is_paused and not GameManager.is_spawn_menu_open
	_root.visible = show_touch
	if not show_touch:
		_reset_touches()


func update_visibility() -> void:
	_refresh_visibility()


func _reset_touches() -> void:
	_move_touch_id = -1
	_look_touch_id = -1
	_joy_active = false
	if is_instance_valid(player):
		player.set_mobile_move(Vector2.ZERO, false)
	if is_instance_valid(_joystick_draw):
		_joystick_draw.queue_redraw()


func _make_round_style(bg: Color, border: Color, rad: int = 36) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(rad)
	return sb


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Custom-drawn virtual thumbstick visualizer (left bottom zone)
	_joystick_draw = Control.new()
	_joystick_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_joystick_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joystick_draw.draw.connect(_draw_joystick)
	_root.add_child(_joystick_draw)

	# --- RIGHT-SIDE THUMB ACTION CLUSTER ---
	# FIRE button (primary)
	_fire_btn = Button.new()
	_fire_btn.text = "FIRE"
	_fire_btn.focus_mode = Control.FOCUS_NONE
	_fire_btn.anchor_left = 1.0
	_fire_btn.anchor_right = 1.0
	_fire_btn.anchor_top = 1.0
	_fire_btn.anchor_bottom = 1.0
	_fire_btn.offset_left = -126
	_fire_btn.offset_right = -24
	_fire_btn.offset_top = -184
	_fire_btn.offset_bottom = -82
	_fire_btn.add_theme_font_size_override("font_size", 16)
	_fire_btn.add_theme_stylebox_override("normal", _make_round_style(Color(0.88, 0.32, 0.14, 0.68), Color(1.0, 0.68, 0.35, 0.92), 52))
	_fire_btn.add_theme_stylebox_override("pressed", _make_round_style(Color(1.0, 0.46, 0.18, 0.92), Color.WHITE, 52))
	_fire_btn.button_down.connect(func():
		if is_instance_valid(player):
			player.tool_system.trigger_primary_pressed()
	)
	_fire_btn.button_up.connect(func():
		if is_instance_valid(player):
			player.tool_system.trigger_primary_released()
	)
	_root.add_child(_fire_btn)

	# ALT button (secondary: Punt, Detonate, Clear, Heavy)
	_alt_btn = Button.new()
	_alt_btn.text = "PUNT"
	_alt_btn.focus_mode = Control.FOCUS_NONE
	_alt_btn.anchor_left = 1.0
	_alt_btn.anchor_right = 1.0
	_alt_btn.anchor_top = 1.0
	_alt_btn.anchor_bottom = 1.0
	_alt_btn.offset_left = -214
	_alt_btn.offset_right = -136
	_alt_btn.offset_top = -152
	_alt_btn.offset_bottom = -82
	_alt_btn.add_theme_font_size_override("font_size", 12)
	_alt_btn.add_theme_stylebox_override("normal", _make_round_style(Color(0.14, 0.38, 0.60, 0.68), Color(0.45, 0.85, 1.0, 0.9), 36))
	_alt_btn.add_theme_stylebox_override("pressed", _make_round_style(Color(0.24, 0.55, 0.85, 0.92), Color.WHITE, 36))
	_alt_btn.pressed.connect(func():
		if is_instance_valid(player):
			player.tool_system.trigger_secondary_pressed()
	)
	_root.add_child(_alt_btn)

	# JUMP button
	_jump_btn = Button.new()
	_jump_btn.text = "JUMP"
	_jump_btn.focus_mode = Control.FOCUS_NONE
	_jump_btn.anchor_left = 1.0
	_jump_btn.anchor_right = 1.0
	_jump_btn.anchor_top = 1.0
	_jump_btn.anchor_bottom = 1.0
	_jump_btn.offset_left = -108
	_jump_btn.offset_right = -32
	_jump_btn.offset_top = -268
	_jump_btn.offset_bottom = -196
	_jump_btn.add_theme_font_size_override("font_size", 13)
	_jump_btn.add_theme_stylebox_override("normal", _make_round_style(Color(0.14, 0.18, 0.24, 0.65), Color(0.75, 0.82, 0.92, 0.8), 36))
	_jump_btn.add_theme_stylebox_override("pressed", _make_round_style(Color(0.30, 0.38, 0.48, 0.9), Color.WHITE, 36))
	_jump_btn.pressed.connect(func():
		if is_instance_valid(player):
			player.trigger_mobile_jump()
	)
	_root.add_child(_jump_btn)

	# Contextual PhysGun Pull / Push / Freeze bar (only shown while holding!)
	_phys_cluster = HBoxContainer.new()
	_phys_cluster.anchor_left = 1.0
	_phys_cluster.anchor_right = 1.0
	_phys_cluster.anchor_top = 1.0
	_phys_cluster.anchor_bottom = 1.0
	_phys_cluster.offset_left = -330
	_phys_cluster.offset_right = -136
	_phys_cluster.offset_top = -216
	_phys_cluster.offset_bottom = -168
	_phys_cluster.add_theme_constant_override("separation", 6)
	_phys_cluster.visible = false
	_root.add_child(_phys_cluster)

	_add_phys_mini_btn("PULL", func():
		if is_instance_valid(player):
			player.tool_system.adjust_hold_distance(-2.0)
	)
	_add_phys_mini_btn("PUSH", func():
		if is_instance_valid(player):
			player.tool_system.adjust_hold_distance(2.0)
	)
	_add_phys_mini_btn("FREEZE", func():
		if is_instance_valid(player):
			player.tool_system.toggle_freeze_held()
	)


func _add_phys_mini_btn(label: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(60, 42)
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_stylebox_override("normal", _make_round_style(Color(0.10, 0.36, 0.48, 0.78), Color(0.32, 0.92, 1.0), 10))
	b.pressed.connect(cb)
	_phys_cluster.add_child(b)


func _on_tool_changed(idx: int, _info: Dictionary) -> void:
	match idx:
		ToolSystem.Tool.PHYSGUN:
			_fire_btn.text = "GRAB"
			_alt_btn.text = "PUNT"
		ToolSystem.Tool.SLEDGE:
			_fire_btn.text = "SMASH"
			_alt_btn.text = "HEAVY"
		ToolSystem.Tool.SHOTGUN:
			_fire_btn.text = "FIRE"
			_alt_btn.text = "SLUG"
		ToolSystem.Tool.C4:
			_fire_btn.text = "PLANT"
			_alt_btn.text = "BOOM!"
		ToolSystem.Tool.RPG:
			_fire_btn.text = "FIRE"
			_alt_btn.text = "RPG"
		ToolSystem.Tool.TETHER:
			_fire_btn.text = "LINK"
			_alt_btn.text = "CLEAR"
		ToolSystem.Tool.VORTEX:
			_fire_btn.text = "THROW"
			_alt_btn.text = "LOB"


func _on_physgun_changed(holding: bool, _name: String) -> void:
	if is_instance_valid(_phys_cluster):
		_phys_cluster.visible = holding


func _input(event: InputEvent) -> void:
	if not is_instance_valid(_root) or not _root.visible or not is_instance_valid(player):
		return

	var vp_size := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position
		if event.pressed:
			# Ignore top HUD strip and bottom hotbar strip so buttons work cleanly
			if pos.y < 64.0 or (pos.y > vp_size.y - 76.0 and pos.x > vp_size.x * 0.25 and pos.x < vp_size.x * 0.75):
				return
			# Left 42% of screen -> Floating Virtual Joystick
			if pos.x < vp_size.x * 0.42 and _move_touch_id == -1:
				_move_touch_id = event.index
				_joy_center = pos
				_joy_knob = pos
				_joy_active = true
				_joystick_draw.queue_redraw()
			# Right 58% of screen (excluding action button area) -> Look Drag
			elif pos.x >= vp_size.x * 0.42 and _look_touch_id == -1:
				if not _is_on_action_buttons(pos):
					_look_touch_id = event.index
		else:
			if event.index == _move_touch_id:
				_move_touch_id = -1
				_joy_active = false
				player.set_mobile_move(Vector2.ZERO, false)
				_joystick_draw.queue_redraw()
			elif event.index == _look_touch_id:
				_look_touch_id = -1

	elif event is InputEventScreenDrag:
		var drag_ev := event as InputEventScreenDrag
		if drag_ev.index == _move_touch_id:
			var delta_v: Vector2 = drag_ev.position - _joy_center
			var dist: float = delta_v.length()
			if dist > _joy_radius:
				delta_v = delta_v.normalized() * _joy_radius
			_joy_knob = _joy_center + delta_v
			var norm: Vector2 = delta_v / _joy_radius
			var sprint: bool = norm.length() > 0.86
			player.set_mobile_move(norm, sprint)
			_joystick_draw.queue_redraw()
		elif drag_ev.index == _look_touch_id:
			player.add_look_delta(drag_ev.relative, true)


func _is_on_action_buttons(pos: Vector2) -> bool:
	for btn in [_fire_btn, _alt_btn, _jump_btn]:
		if is_instance_valid(btn) and btn.visible and btn.get_global_rect().has_point(pos):
			return true
	if is_instance_valid(_phys_cluster) and _phys_cluster.visible and _phys_cluster.get_global_rect().has_point(pos):
		return true
	return false


func _draw_joystick() -> void:
	if not _root.visible:
		return
	var vp := get_viewport().get_visible_rect().size
	var base_pos := _joy_center if _joy_active else Vector2(115.0, vp.y - 132.0)
	var knob_pos := _joy_knob if _joy_active else base_pos
	var alpha := 0.72 if _joy_active else 0.34
	_joystick_draw.draw_circle(base_pos, _joy_radius, Color(0.08, 0.11, 0.16, alpha * 0.55))
	_joystick_draw.draw_arc(base_pos, _joy_radius, 0.0, TAU, 36, Color(0.85, 0.90, 0.96, alpha), 2.5)
	_joystick_draw.draw_circle(knob_pos, 26.0, Color(1.0, 0.68, 0.25, alpha + 0.18))
	_joystick_draw.draw_arc(knob_pos, 26.0, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, alpha), 2.0)
