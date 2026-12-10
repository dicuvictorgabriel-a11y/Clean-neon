extends Node3D
## Main coordinator for Project Aftermath.
## Wires SandboxWorld, PlayerController, GameHUD, SpawnMenu, MobileControls,
## and PauseAndTitleMenu into an immediately playable experience.

const PLAYER_SPAWN_POS := Vector3(0.0, 1.35, 16.5)

@onready var world: SandboxWorld = $SandboxWorld
@onready var player: PlayerController = $Player
@onready var hud: GameHUD = $GameHUD
@onready var spawn_menu: SpawnMenu = $SpawnMenu
@onready var mobile_controls: MobileControls = $MobileControls
@onready var menus: PauseAndTitleMenu = $PauseAndTitleMenu


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	hud.bind_tool_system(player.tool_system)
	mobile_controls.bind_player(player)

	hud.spawn_menu_button_pressed.connect(_toggle_spawn_menu)
	hud.pause_menu_button_pressed.connect(_toggle_pause)
	hud.tool_slot_selected.connect(func(idx: int):
		if GameManager.is_playing and not GameManager.is_paused:
			player.tool_system.select_tool(idx)
	)

	spawn_menu.item_spawn_requested.connect(_on_spawn_item)
	spawn_menu.menu_closed.connect(func(): mobile_controls.update_visibility())

	menus.start_game_requested.connect(_enter_sandbox)
	menus.resume_game_requested.connect(_resume_sandbox)
	menus.return_to_title_requested.connect(_return_to_title)

	GameManager.world_reset_requested.connect(_on_world_reset)

	# Initial title state
	player.reset_spawn(PLAYER_SPAWN_POS, 0.0)
	player.camera.current = false
	world.set_title_camera_active(true)
	hud.set_hud_visible(false)
	mobile_controls.update_visibility()
	GameManager.is_playing = false
	GameManager.update_mouse_mode()


func _enter_sandbox() -> void:
	GameManager.is_playing = true
	GameManager.is_paused = false
	get_tree().paused = false
	menus.hide_all()
	world.set_title_camera_active(false)
	player.camera.current = true
	hud.set_hud_visible(true)
	mobile_controls.update_visibility()
	GameManager.update_mouse_mode()
	GameManager.notify("SANDBOX ACTIVE — Press Q to Spawn, 1-7 for Tools, T for Slow-Mo!", Color(1.0, 0.78, 0.34))


func _resume_sandbox() -> void:
	GameManager.is_paused = false
	get_tree().paused = false
	menus.hide_all()
	hud.set_hud_visible(true)
	mobile_controls.update_visibility()
	GameManager.update_mouse_mode()


func _return_to_title() -> void:
	get_tree().paused = false
	GameManager.is_paused = false
	GameManager.is_playing = false
	GameManager.set_slow_motion(false)
	spawn_menu.set_open(false)
	hud.set_hud_visible(false)
	mobile_controls.update_visibility()
	player.camera.current = false
	world.set_title_camera_active(true)
	menus.show_title()
	GameManager.update_mouse_mode()


func _toggle_pause() -> void:
	if not GameManager.is_playing:
		return
	if spawn_menu.is_open():
		spawn_menu.set_open(false)
		return
	if GameManager.is_paused:
		_resume_sandbox()
	else:
		GameManager.is_paused = true
		get_tree().paused = true
		player.tool_system.trigger_primary_released()
		menus.show_pause()
		mobile_controls.update_visibility()
		GameManager.update_mouse_mode()


func _toggle_spawn_menu() -> void:
	if not GameManager.is_playing or GameManager.is_paused:
		return
	player.tool_system.trigger_primary_released()
	spawn_menu.toggle()
	mobile_controls.update_visibility()


func _on_world_reset() -> void:
	player.tool_system.clear_world_gadgets()
	world.rebuild_structures()
	player.reset_spawn(PLAYER_SPAWN_POS, 0.0)
	GameManager.notify("Compound Rebuilt!", Color(0.45, 0.92, 0.62))


func _on_spawn_item(item_id: String) -> void:
	var cam := player.camera
	var forward := -cam.global_transform.basis.z
	var space := get_world_3d().direct_space_state
	var spawn_pos := player.global_position + Vector3(forward.x, 0.0, forward.z).normalized() * 6.5
	spawn_pos.y = 0.0

	if space:
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + forward * 24.0, 1 | 2)
		q.exclude = [player.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			spawn_pos = hit["position"]
			if hit["normal"].y < 0.5:
				spawn_pos += hit["normal"] * 1.6
				spawn_pos.y = maxf(0.0, spawn_pos.y)

	# Clamp inside the playable yard
	spawn_pos.x = clampf(spawn_pos.x, -54.0, 54.0)
	spawn_pos.z = clampf(spawn_pos.z, -54.0, 54.0)

	var spawned := StructureBuilder.spawn_catalog_item(item_id, spawn_pos, player.yaw, world.dynamic_root)
	if is_instance_valid(spawned):
		EffectsManager.spawn_impact_burst(spawn_pos + Vector3(0, 0.6, 0), Vector3.UP, Color(0.35, 0.92, 0.62), false, false, 0.9)
		AudioManager.play_3d("physgun_grab", spawn_pos, -4.0, 0.12, 20)
		GameManager.notify("Spawned: " + item_id.replace("_", " ").capitalize(), Color(0.45, 0.95, 0.68))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("pause_menu"):
			if GameManager.is_playing:
				_toggle_pause()
				get_viewport().set_input_as_handled()
		elif event.is_action_pressed("spawn_menu"):
			if GameManager.is_playing and not GameManager.is_paused:
				_toggle_spawn_menu()
				get_viewport().set_input_as_handled()
		elif event.keycode == KEY_BACKSPACE and GameManager.is_playing and not GameManager.is_paused:
			GameManager.request_world_reset()
			get_viewport().set_input_as_handled()

	# Recapture mouse smoothly on desktop when clicking the viewport during gameplay
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if GameManager.is_playing and not GameManager.is_paused and not GameManager.is_spawn_menu_open and not GameManager.touch_controls_enabled:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				# Don't steal clicks on HUD buttons (only recapture if unhandled later or click is central)
				var vp := get_viewport().get_visible_rect().size
				if event.position.y > 60.0 and event.position.y < vp.y - 74.0:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
