class_name SpawnMenu
extends CanvasLayer
## Garry's Mod-inspired Spawn Menu for spawning individual physics props,
## explosives, and complete destructible prefab structures at the player's aim point.

signal item_spawn_requested(item_id: String)
signal menu_closed()

var _root: Control
var _grid: GridContainer
var _keep_open_check: CheckButton
var _active_category: String = "All"
var _cat_buttons: Dictionary = {}


func _ready() -> void:
	layer = 20
	_build_ui()
	set_open(false)


func is_open() -> bool:
	return is_instance_valid(_root) and _root.visible


func set_open(open: bool) -> void:
	if not is_instance_valid(_root):
		return
	_root.visible = open
	GameManager.is_spawn_menu_open = open
	GameManager.update_mouse_mode()
	if not open:
		menu_closed.emit()


func toggle() -> void:
	set_open(not is_open())


func _make_style(bg: Color, border: Color, radius: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	# Subtle dim backdrop (clicking outside closes menu)
	var bg_btn := Button.new()
	bg_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_btn.flat = true
	var dim := StyleBoxFlat.new()
	dim.bg_color = Color(0.03, 0.04, 0.07, 0.56)
	bg_btn.add_theme_stylebox_override("normal", dim)
	bg_btn.add_theme_stylebox_override("hover", dim)
	bg_btn.add_theme_stylebox_override("pressed", dim)
	bg_btn.pressed.connect(func(): set_open(false))
	_root.add_child(bg_btn)

	# Main centered modal card (compact enough for mobile landscape too!)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -380
	panel.offset_right = 380
	panel.offset_top = -235
	panel.offset_bottom = 235
	panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.10, 0.14, 0.94), Color(1.0, 0.65, 0.22, 0.65), 12))
	_root.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	# Header bar
	var header := HBoxContainer.new()
	vbox.add_child(header)

	var title := Label.new()
	title.text = "SANDBOX SPAWN MENU"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.28))
	header.add_child(title)

	_keep_open_check = CheckButton.new()
	_keep_open_check.text = "Keep Open"
	_keep_open_check.button_pressed = false
	_keep_open_check.focus_mode = Control.FOCUS_NONE
	header.add_child(_keep_open_check)

	var close_btn := Button.new()
	close_btn.text = "  X  "
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.add_theme_stylebox_override("normal", _make_style(Color(0.55, 0.18, 0.16), Color(1.0, 0.4, 0.3), 6))
	close_btn.pressed.connect(func(): set_open(false))
	header.add_child(close_btn)

	# Category filter row
	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 8)
	vbox.add_child(cat_row)

	for cat in ["All", "Explosives", "Props", "Structures"]:
		var cb := Button.new()
		cb.text = cat
		cb.focus_mode = Control.FOCUS_NONE
		cb.custom_minimum_size = Vector2(96, 32)
		var c_name: String = cat
		cb.pressed.connect(func(): _select_category(c_name))
		cat_row.add_child(cb)
		_cat_buttons[c_name] = cb

	# Scrollable spawn grid
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)

	var tip := Label.new()
	tip.text = "Click any object or structure to spawn it at your crosshair!"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size", 12)
	tip.add_theme_color_override("font_color", Color(0.68, 0.75, 0.84))
	vbox.add_child(tip)

	_select_category("All")


func _select_category(cat: String) -> void:
	_active_category = cat
	for c_name in _cat_buttons.keys():
		var b: Button = _cat_buttons[c_name]
		if c_name == cat:
			b.add_theme_stylebox_override("normal", _make_style(Color(0.85, 0.48, 0.14, 0.9), Color(1.0, 0.78, 0.35), 6))
		else:
			b.add_theme_stylebox_override("normal", _make_style(Color(0.14, 0.17, 0.22, 0.85), Color(0.35, 0.42, 0.52, 0.6), 6))
	_populate_grid()


func _populate_grid() -> void:
	for child in _grid.get_children():
		child.queue_free()

	var catalog := StructureBuilder.get_spawn_catalog()
	for item in catalog:
		if _active_category != "All" and item["cat"] != _active_category:
			continue
		var col: Color = item["color"]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(218, 72)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = "%s\n%s" % [item["name"], item["desc"]]
		btn.add_theme_font_size_override("font_size", 12)
		btn.add_theme_stylebox_override("normal", _make_style(Color(0.12, 0.15, 0.20, 0.9), Color(col.r, col.g, col.b, 0.75), 8))
		btn.add_theme_stylebox_override("hover", _make_style(Color(col.r * 0.35, col.g * 0.35, col.b * 0.35, 0.95), col, 8))
		btn.add_theme_stylebox_override("pressed", _make_style(Color(col.r * 0.5, col.g * 0.5, col.b * 0.5, 1.0), Color.WHITE, 8))
		var item_id: String = item["id"]
		btn.pressed.connect(func():
			AudioManager.play_2d("ui_click", -6.0, 0.08)
			item_spawn_requested.emit(item_id)
			if not _keep_open_check.button_pressed:
				set_open(false)
		)
		_grid.add_child(btn)
