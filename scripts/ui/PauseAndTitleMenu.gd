class_name PauseAndTitleMenu
extends CanvasLayer
## Polished Title Screen (over live orbiting 3D compound) and Pause/Settings Menu.
## Lets players adjust Lighting, Graphics Quality, Touch Controls, Sensitivity, Volume,
## and trigger instant Compound Reset or Debris Cleanup.

signal start_game_requested()
signal resume_game_requested()
signal return_to_title_requested()

var _title_root: Control
var _pause_root: Control
var _touch_btn_title: CheckButton
var _touch_btn_pause: CheckButton
var _light_btn: OptionButton
var _qual_btn: OptionButton


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_title_screen()
	_build_pause_menu()
	show_title()


func show_title() -> void:
	_title_root.visible = true
	_pause_root.visible = false
	_sync_controls()


func hide_all() -> void:
	_title_root.visible = false
	_pause_root.visible = false


func show_pause() -> void:
	_title_root.visible = false
	_pause_root.visible = true
	_sync_controls()


func is_pause_visible() -> bool:
	return is_instance_valid(_pause_root) and _pause_root.visible


func _sync_controls() -> void:
	if is_instance_valid(_touch_btn_title):
		_touch_btn_title.set_pressed_no_signal(GameManager.touch_controls_enabled)
	if is_instance_valid(_touch_btn_pause):
		_touch_btn_pause.set_pressed_no_signal(GameManager.touch_controls_enabled)
	if is_instance_valid(_light_btn):
		_light_btn.select(GameManager.lighting_preset)
	if is_instance_valid(_qual_btn):
		_qual_btn.select(GameManager.quality_level)


func _make_style(bg: Color, border: Color, radius: int = 12, pad: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


func _build_title_screen() -> void:
	_title_root = Control.new()
	_title_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_title_root)

	# Soft cinematic gradient vignette panel on the left side so the live 3D compound shines on the right!
	var card := PanelContainer.new()
	card.anchor_left = 0.0
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = 44
	card.offset_right = 474
	card.offset_top = -238
	card.offset_bottom = 238
	card.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.12, 0.86), Color(1.0, 0.58, 0.18, 0.72), 14, 24))
	_title_root.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var badge := Label.new()
	badge.text = "GODOT 4  •  REAL-TIME STRUCTURAL DESTRUCTION"
	badge.add_theme_font_size_override("font_size", 11)
	badge.add_theme_color_override("font_color", Color(0.45, 0.85, 1.0))
	v.add_child(badge)

	var title := Label.new()
	title.text = "PROJECT AFTERMATH"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25))
	v.add_child(title)

	var sub := Label.new()
	sub.text = "Explore, spawn, tether, launch, and demolish physically simulated structures with emergent chain reactions."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94))
	v.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	v.add_child(spacer)

	var play_btn := Button.new()
	play_btn.text = "ENTER SANDBOX"
	play_btn.custom_minimum_size = Vector2(0, 52)
	play_btn.focus_mode = Control.FOCUS_NONE
	play_btn.add_theme_font_size_override("font_size", 18)
	play_btn.add_theme_stylebox_override("normal", _make_style(Color(0.92, 0.44, 0.12, 0.95), Color(1.0, 0.82, 0.42), 10, 10))
	play_btn.add_theme_stylebox_override("hover", _make_style(Color(1.0, 0.54, 0.18, 1.0), Color.WHITE, 10, 10))
	play_btn.pressed.connect(func():
		AudioManager.play_2d("ui_click", -4.0, 0.05)
		start_game_requested.emit()
	)
	v.add_child(play_btn)

	# Quick Sky Cycle & Touch toggle on Title
	var quick_row := HBoxContainer.new()
	quick_row.add_theme_constant_override("separation", 10)
	v.add_child(quick_row)

	var sky_btn := Button.new()
	sky_btn.text = "Cycle Lighting"
	sky_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sky_btn.focus_mode = Control.FOCUS_NONE
	sky_btn.add_theme_stylebox_override("normal", _make_style(Color(0.14, 0.18, 0.25, 0.9), Color(0.45, 0.55, 0.68), 8, 8))
	sky_btn.pressed.connect(func(): GameManager.cycle_lighting_preset())
	quick_row.add_child(sky_btn)

	_touch_btn_title = CheckButton.new()
	_touch_btn_title.text = "Touch Controls"
	_touch_btn_title.focus_mode = Control.FOCUS_NONE
	_touch_btn_title.toggled.connect(func(on: bool): GameManager.set_touch_controls(on))
	quick_row.add_child(_touch_btn_title)

	var sep := HSeparator.new()
	v.add_child(sep)

	var controls := Label.new()
	controls.text = "CONTROLS:\n• WASD + Space/Shift: Move, Jump, Sprint\n• 1–7 / Scroll: PhysGun, Sledge, Shotgun, C4, RPG, Tether, Vortex\n• LMB / RMB: Primary & Alt (Punt, Detonate C4, Clear Tethers)\n• Q: Spawn Menu  |  F: Freeze Object  |  T: Slow-Mo  |  Esc: Menu"
	controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls.add_theme_font_size_override("font_size", 11)
	controls.add_theme_color_override("font_color", Color(0.68, 0.76, 0.86))
	v.add_child(controls)


func _build_pause_menu() -> void:
	_pause_root = Control.new()
	_pause_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_pause_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.07, 0.62)
	_pause_root.add_child(dim)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -250
	panel.offset_right = 250
	panel.offset_top = -235
	panel.offset_bottom = 235
	panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.10, 0.14, 0.95), Color(1.0, 0.64, 0.22, 0.72), 14, 20))
	_pause_root.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	var hdr := Label.new()
	hdr.text = "SANDBOX MENU & SETTINGS"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.72, 0.28))
	v.add_child(hdr)

	var resume_btn := Button.new()
	resume_btn.text = "RESUME SANDBOX"
	resume_btn.custom_minimum_size = Vector2(0, 42)
	resume_btn.focus_mode = Control.FOCUS_NONE
	resume_btn.add_theme_stylebox_override("normal", _make_style(Color(0.88, 0.44, 0.12, 0.95), Color(1.0, 0.8, 0.35), 8, 8))
	resume_btn.pressed.connect(func(): resume_game_requested.emit())
	v.add_child(resume_btn)

	# World Action Row
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 8)
	v.add_child(act_row)

	var reset_btn := Button.new()
	reset_btn.text = "Reset Compound"
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_btn.focus_mode = Control.FOCUS_NONE
	reset_btn.add_theme_stylebox_override("normal", _make_style(Color(0.58, 0.20, 0.16, 0.9), Color(1.0, 0.42, 0.35), 8, 8))
	reset_btn.pressed.connect(func():
		GameManager.request_world_reset()
		resume_game_requested.emit()
	)
	act_row.add_child(reset_btn)

	var clear_btn := Button.new()
	clear_btn.text = "Clear Debris"
	clear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_btn.focus_mode = Control.FOCUS_NONE
	clear_btn.add_theme_stylebox_override("normal", _make_style(Color(0.18, 0.34, 0.48, 0.9), Color(0.45, 0.82, 1.0), 8, 8))
	clear_btn.pressed.connect(func(): GameManager.request_clear_debris())
	act_row.add_child(clear_btn)

	v.add_child(HSeparator.new())

	# Lighting selector
	var l_row := HBoxContainer.new()
	v.add_child(l_row)
	var l_lbl := Label.new()
	l_lbl.text = "Lighting Atmosphere:"
	l_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_row.add_child(l_lbl)
	_light_btn = OptionButton.new()
	_light_btn.add_item("Golden Hour", 0)
	_light_btn.add_item("Storm Overcast", 1)
	_light_btn.add_item("Midnight Floodlights", 2)
	_light_btn.focus_mode = Control.FOCUS_NONE
	_light_btn.item_selected.connect(func(idx: int): GameManager.set_lighting_preset(idx))
	l_row.add_child(_light_btn)

	# Graphics Quality selector
	var q_row := HBoxContainer.new()
	v.add_child(q_row)
	var q_lbl := Label.new()
	q_lbl.text = "Graphics & Debris Cap:"
	q_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q_row.add_child(q_lbl)
	_qual_btn = OptionButton.new()
	_qual_btn.add_item("Mobile / Performance", 0)
	_qual_btn.add_item("Balanced", 1)
	_qual_btn.add_item("Ultra / High", 2)
	_qual_btn.focus_mode = Control.FOCUS_NONE
	_qual_btn.item_selected.connect(func(idx: int): GameManager.set_quality(idx))
	q_row.add_child(_qual_btn)

	# Touch controls toggle
	_touch_btn_pause = CheckButton.new()
	_touch_btn_pause.text = "On-Screen Touch Controls (Mobile / Landscape)"
	_touch_btn_pause.focus_mode = Control.FOCUS_NONE
	_touch_btn_pause.toggled.connect(func(on: bool): GameManager.set_touch_controls(on))
	v.add_child(_touch_btn_pause)

	# Volume slider
	var vol_row := HBoxContainer.new()
	v.add_child(vol_row)
	var vol_lbl := Label.new()
	vol_lbl.text = "Master Volume:"
	vol_lbl.custom_minimum_size = Vector2(150, 0)
	vol_row.add_child(vol_lbl)
	var vol_slider := HSlider.new()
	vol_slider.min_value = 0.0
	vol_slider.max_value = 1.0
	vol_slider.step = 0.05
	vol_slider.value = GameManager.master_volume
	vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_slider.value_changed.connect(func(val: float): GameManager.master_volume = val)
	vol_row.add_child(vol_slider)

	# Sensitivity slider
	var sens_row := HBoxContainer.new()
	v.add_child(sens_row)
	var sens_lbl := Label.new()
	sens_lbl.text = "Look Sensitivity:"
	sens_lbl.custom_minimum_size = Vector2(150, 0)
	sens_row.add_child(sens_lbl)
	var sens_slider := HSlider.new()
	sens_slider.min_value = 0.5
	sens_slider.max_value = 2.5
	sens_slider.step = 0.1
	sens_slider.value = 1.0
	sens_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sens_slider.value_changed.connect(func(val: float):
		GameManager.mouse_sensitivity = 0.0022 * val
		GameManager.touch_sensitivity = 0.0045 * val
	)
	sens_row.add_child(sens_slider)

	var title_btn := Button.new()
	title_btn.text = "Return to Title Overview"
	title_btn.focus_mode = Control.FOCUS_NONE
	title_btn.add_theme_stylebox_override("normal", _make_style(Color(0.14, 0.16, 0.21, 0.9), Color(0.45, 0.5, 0.58), 8, 8))
	title_btn.pressed.connect(func():
		return_to_title_requested.emit()
	)
	v.add_child(title_btn)
