class_name GameHUD
extends CanvasLayer
## Sleek tactical HUD for Project Aftermath.
## Features dynamic crosshair, destruction telemetry, clickable top quick-actions,
## 7-slot touch/desktop tool hotbar, contextual prompts, and toast notifications.

signal spawn_menu_button_pressed()
signal pause_menu_button_pressed()
signal tool_slot_selected(idx: int)

var _root: Control
var _stats_label: Label
var _fps_label: Label
var _slowmo_badge: PanelContainer
var _tool_hint_label: Label
var _status_pill: Label
var _toast_label: Label
var _toast_panel: PanelContainer
var _toast_timer: float = 0.0

var _crosshair_dot: ColorRect
var _crosshair_lines: Array[ColorRect] = []
var _slot_buttons: Array[Button] = []
var _slot_styles: Array[StyleBoxFlat] = []
var _active_tool_idx: int = 0
var _c4_count: int = 0
var _is_holding: bool = false
var _held_name: String = ""
var _tether_pending: bool = false


func _ready() -> void:
	layer = 10
	_build_ui()
	GameManager.stats_updated.connect(_on_stats_updated)
	GameManager.slow_motion_changed.connect(_on_slow_motion_changed)
	GameManager.notification_requested.connect(_on_notify)
	GameManager.touch_controls_changed.connect(func(_e: bool): _refresh_hints())


func set_hud_visible(vis: bool) -> void:
	if is_instance_valid(_root):
		_root.visible = vis


func bind_tool_system(ts: ToolSystem) -> void:
	ts.tool_changed.connect(_on_tool_changed)
	ts.c4_count_changed.connect(_on_c4_count_changed)
	ts.physgun_state_changed.connect(_on_physgun_state_changed)
	ts.tether_pending_changed.connect(_on_tether_pending_changed)
	_on_tool_changed(ts.current_tool, ToolSystem.TOOL_INFO[ts.current_tool])


func _process(delta: float) -> void:
	if not is_instance_valid(_root) or not _root.visible:
		return
	var fps := Engine.get_frames_per_second()
	var deb := DebrisManager.get_debris_count()
	_fps_label.text = "%d FPS  |  DEBRIS %d/%d" % [fps, deb, GameManager.get_max_debris_count()]

	if _toast_timer > 0.0:
		_toast_timer -= delta / maxf(Engine.time_scale, 0.1)
		if _toast_timer <= 0.0:
			_toast_panel.visible = false
		elif _toast_timer < 0.45:
			_toast_panel.modulate.a = clampf(_toast_timer / 0.45, 0.0, 1.0)


func _make_panel_style(bg: Color, border: Color, radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# --- TOP LEFT: TELEMETRY ---
	var tl_panel := PanelContainer.new()
	tl_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.13, 0.72), Color(1.0, 0.62, 0.2, 0.35)))
	tl_panel.position = Vector2(14, 14)
	tl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(tl_panel)

	var tl_v := VBoxContainer.new()
	tl_v.add_theme_constant_override("separation", 2)
	tl_panel.add_child(tl_v)

	var title_lbl := Label.new()
	title_lbl.text = "PROJECT AFTERMATH"
	title_lbl.add_theme_font_size_override("font_size", 13)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.68, 0.26))
	tl_v.add_child(title_lbl)

	_stats_label = Label.new()
	_stats_label.text = "DESTROYED: 0   |   COLLAPSED: 0.0 t   |   BLASTS: 0"
	_stats_label.add_theme_font_size_override("font_size", 12)
	_stats_label.add_theme_color_override("font_color", Color(0.92, 0.94, 0.97))
	tl_v.add_child(_stats_label)

	_fps_label = Label.new()
	_fps_label.text = "60 FPS  |  DEBRIS 0/200"
	_fps_label.add_theme_font_size_override("font_size", 11)
	_fps_label.add_theme_color_override("font_color", Color(0.62, 0.72, 0.82))
	tl_v.add_child(_fps_label)

	# Slow-motion indicator badge below telemetry
	_slowmo_badge = PanelContainer.new()
	_slowmo_badge.add_theme_stylebox_override("panel", _make_panel_style(Color(0.10, 0.32, 0.45, 0.85), Color(0.35, 0.88, 1.0, 0.85), 6))
	_slowmo_badge.position = Vector2(14, 92)
	_slowmo_badge.visible = false
	var sm_lbl := Label.new()
	sm_lbl.text = "SLOW MOTION  0.25x"
	sm_lbl.add_theme_font_size_override("font_size", 12)
	sm_lbl.add_theme_color_override("font_color", Color(0.65, 0.95, 1.0))
	_slowmo_badge.add_child(sm_lbl)
	_root.add_child(_slowmo_badge)

	# --- TOP RIGHT: QUICK ACTION BUTTONS ---
	var tr_bar := HBoxContainer.new()
	tr_bar.anchor_left = 1.0
	tr_bar.anchor_right = 1.0
	tr_bar.offset_left = -456
	tr_bar.offset_right = -14
	tr_bar.offset_top = 14
	tr_bar.offset_bottom = 52
	tr_bar.alignment = BoxContainer.ALIGNMENT_END
	tr_bar.add_theme_constant_override("separation", 6)
	_root.add_child(tr_bar)

	_add_quick_btn(tr_bar, "SPAWN [Q]", Color(0.18, 0.56, 0.36), func(): spawn_menu_button_pressed.emit())
	_add_quick_btn(tr_bar, "SLOW-MO [T]", Color(0.16, 0.42, 0.62), func(): GameManager.toggle_slow_motion())
	_add_quick_btn(tr_bar, "SKY", Color(0.55, 0.38, 0.16), func(): GameManager.cycle_lighting_preset())
	_add_quick_btn(tr_bar, "RESET", Color(0.62, 0.22, 0.18), func(): GameManager.request_world_reset())
	_add_quick_btn(tr_bar, "MENU", Color(0.20, 0.24, 0.30), func(): pause_menu_button_pressed.emit())

	# --- CENTER CROSSHAIR ---
	var ch := Control.new()
	ch.anchor_left = 0.5
	ch.anchor_top = 0.5
	ch.anchor_right = 0.5
	ch.anchor_bottom = 0.5
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(ch)

	_crosshair_dot = ColorRect.new()
	_crosshair_dot.color = Color(1, 1, 1, 0.9)
	_crosshair_dot.size = Vector2(4, 4)
	_crosshair_dot.position = Vector2(-2, -2)
	_crosshair_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ch.add_child(_crosshair_dot)

	var line_specs := [
		Rect2(-14, -1, 8, 2),
		Rect2(6, -1, 8, 2),
		Rect2(-1, -14, 2, 8),
		Rect2(-1, 6, 2, 8),
	]
	for r in line_specs:
		var lr := ColorRect.new()
		lr.color = Color(1, 1, 1, 0.72)
		lr.position = r.position
		lr.size = r.size
		lr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ch.add_child(lr)
		_crosshair_lines.append(lr)

	# Status pill right below crosshair (e.g., "HOLDING: Fuel Barrel" or "C4 ARMED: 4")
	_status_pill = Label.new()
	_status_pill.anchor_left = 0.5
	_status_pill.anchor_top = 0.5
	_status_pill.anchor_right = 0.5
	_status_pill.anchor_bottom = 0.5
	_status_pill.offset_left = -160
	_status_pill.offset_right = 160
	_status_pill.offset_top = 22
	_status_pill.offset_bottom = 48
	_status_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_pill.add_theme_font_size_override("font_size", 13)
	_status_pill.add_theme_color_override("font_color", Color(0.98, 0.92, 0.65))
	_status_pill.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_status_pill.add_theme_constant_override("shadow_offset_x", 1)
	_status_pill.add_theme_constant_override("shadow_offset_y", 1)
	_root.add_child(_status_pill)

	# --- TOP-CENTER TOAST NOTIFICATION ---
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.offset_left = -210
	_toast_panel.offset_right = 210
	_toast_panel.offset_top = 64
	_toast_panel.offset_bottom = 100
	_toast_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.10, 0.15, 0.86), Color(1.0, 0.7, 0.25, 0.55), 8))
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 14)
	_toast_panel.add_child(_toast_label)

	# --- BOTTOM TOOL HINT & 7-SLOT HOTBAR ---
	_tool_hint_label = Label.new()
	_tool_hint_label.anchor_left = 0.5
	_tool_hint_label.anchor_right = 0.5
	_tool_hint_label.anchor_top = 1.0
	_tool_hint_label.anchor_bottom = 1.0
	_tool_hint_label.offset_left = -360
	_tool_hint_label.offset_right = 360
	_tool_hint_label.offset_top = -92
	_tool_hint_label.offset_bottom = -68
	_tool_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tool_hint_label.add_theme_font_size_override("font_size", 12)
	_tool_hint_label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	_tool_hint_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_tool_hint_label.add_theme_constant_override("shadow_offset_x", 1)
	_tool_hint_label.add_theme_constant_override("shadow_offset_y", 1)
	_root.add_child(_tool_hint_label)

	var hotbar := HBoxContainer.new()
	hotbar.anchor_left = 0.5
	hotbar.anchor_right = 0.5
	hotbar.anchor_top = 1.0
	hotbar.anchor_bottom = 1.0
	hotbar.offset_left = -295
	hotbar.offset_right = 295
	hotbar.offset_top = -64
	hotbar.offset_bottom = -12
	hotbar.alignment = BoxContainer.ALIGNMENT_CENTER
	hotbar.add_theme_constant_override("separation", 6)
	_root.add_child(hotbar)

	for i in ToolSystem.TOOL_INFO.size():
		var info: Dictionary = ToolSystem.TOOL_INFO[i]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(78, 50)
		btn.text = "%s\n%s" % [info["key"], info["short"]]
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 11)
		var sb := _make_panel_style(Color(0.08, 0.10, 0.14, 0.78), Color(0.32, 0.38, 0.48, 0.5), 8)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.14, 0.18, 0.24, 0.88), info["color"], 8))
		btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.18, 0.22, 0.30, 0.95), info["color"], 8))
		var idx := i
		btn.pressed.connect(func(): tool_slot_selected.emit(idx))
		hotbar.add_child(btn)
		_slot_buttons.append(btn)
		_slot_styles.append(sb)


func _add_quick_btn(parent: Control, label: String, accent: Color, callback: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(68, 34)
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_stylebox_override("normal", _make_panel_style(Color(0.08, 0.10, 0.14, 0.78), accent, 6))
	b.add_theme_stylebox_override("hover", _make_panel_style(accent.darkened(0.35), accent, 6))
	b.add_theme_stylebox_override("pressed", _make_panel_style(accent.darkened(0.15), Color.WHITE, 6))
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


func _on_tool_changed(idx: int, info: Dictionary) -> void:
	_active_tool_idx = idx
	var col: Color = info["color"]
	_crosshair_dot.color = col
	for lr in _crosshair_lines:
		lr.color = Color(col.r, col.g, col.b, 0.78)

	for i in _slot_styles.size():
		var sb := _slot_styles[i]
		var tcol: Color = ToolSystem.TOOL_INFO[i]["color"]
		if i == idx:
			sb.bg_color = Color(tcol.r * 0.28, tcol.g * 0.28, tcol.b * 0.28, 0.92)
			sb.border_color = tcol
			sb.set_border_width_all(2)
			_slot_buttons[i].add_theme_color_override("font_color", Color.WHITE)
		else:
			sb.bg_color = Color(0.08, 0.10, 0.14, 0.76)
			sb.border_color = Color(0.32, 0.38, 0.48, 0.45)
			sb.set_border_width_all(1)
			_slot_buttons[i].add_theme_color_override("font_color", Color(0.76, 0.80, 0.86))

	_refresh_hints()


func _refresh_hints() -> void:
	var info: Dictionary = ToolSystem.TOOL_INFO[_active_tool_idx]
	if GameManager.touch_controls_enabled:
		_tool_hint_label.text = "%s  —  FIRE: %s  |  ALT: %s" % [info["name"].to_upper(), info["primary"], info["secondary"]]
	else:
		var extra := "  |  SCROLL: DIST  |  F: FREEZE" if _active_tool_idx == ToolSystem.Tool.PHYSGUN else "  |  Q: SPAWN  |  T: SLOW-MO"
		_tool_hint_label.text = "%s  —  LMB: %s  |  RMB: %s%s" % [info["name"].to_upper(), info["primary"], info["secondary"], extra]

	if _is_holding:
		_status_pill.text = "HOLDING: %s  (F to Freeze / RMB to Punt)" % _held_name
	elif _active_tool_idx == ToolSystem.Tool.C4 and _c4_count > 0:
		_status_pill.text = "C4 ARMED: %d  (RMB / ALT to Detonate)" % _c4_count
	elif _tether_pending:
		_status_pill.text = "TETHER ANCHOR A LOCKED — Select Target B"
	else:
		_status_pill.text = ""


func _on_c4_count_changed(count: int) -> void:
	_c4_count = count
	_refresh_hints()


func _on_physgun_state_changed(holding: bool, held_name: String) -> void:
	_is_holding = holding
	_held_name = held_name
	_refresh_hints()


func _on_tether_pending_changed(pending: bool) -> void:
	_tether_pending = pending
	_refresh_hints()


func _on_stats_updated(blocks: int, tons: float, blasts: int) -> void:
	_stats_label.text = "DESTROYED: %d   |   COLLAPSED: %.1f t   |   BLASTS: %d" % [blocks, tons, blasts]


func _on_slow_motion_changed(enabled: bool, _scale: float) -> void:
	_slowmo_badge.visible = enabled


func _on_notify(text: String, color: Color) -> void:
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", color)
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	_toast_timer = 2.2
