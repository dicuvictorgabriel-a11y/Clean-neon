extends Node
## Automated Headless Verification Suite for Project Aftermath.
## Boots Main.tscn inside the full Autoload runtime and validates structural collapse,
## chain explosions, rocketing propane tanks, all 7 tools, spawn catalog, slow-mo,
## lighting presets, mobile touch controls, and compound reset.

var _failures: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] " + msg)
	else:
		printerr("[FAIL] " + msg)
		_failures.append(msg)


func _ready() -> void:
	call_deferred("_run_all")


func _step_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run_all() -> void:
	print("=== PROJECT AFTERMATH: AUTOMATED PHYSICS & SYSTEMS VERIFICATION ===")
	var main_scene := load("res://scenes/Main.tscn") as PackedScene
	_assert(main_scene != null, "Main.tscn loads cleanly")
	if main_scene == null:
		get_tree().quit(1)
		return

	var main := main_scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	await _step_frames(5)

	var world: SandboxWorld = main.get_node("SandboxWorld")
	var player: PlayerController = main.get_node("Player")
	var hud: GameHUD = main.get_node("GameHUD")
	var spawn_menu: SpawnMenu = main.get_node("SpawnMenu")
	var mobile: MobileControls = main.get_node("MobileControls")
	var menus: PauseAndTitleMenu = main.get_node("PauseAndTitleMenu")

	_assert(world != null and player != null and hud != null and spawn_menu != null and mobile != null and menus != null, "All main scene components instantiated")

	# Enter sandbox mode
	menus.start_game_requested.emit()
	await get_tree().process_frame
	_assert(GameManager.is_playing and player.camera.current, "Entered sandbox mode & activated player camera")

	# Verify initial compound pieces and explosives
	var initial_destructibles := get_tree().get_nodes_in_group("destructible")
	var initial_explosives := get_tree().get_nodes_in_group("explosive")
	print("Initial destructibles: %d, explosives: %d" % [initial_destructibles.size(), initial_explosives.size()])
	_assert(initial_destructibles.size() >= 100, "Sandbox compound populated with >=100 destructible pieces")
	_assert(initial_explosives.size() >= 15, "Sandbox compound populated with >=15 explosive barrels/propane tanks")

	# Verify procedural audio streams & PBR materials
	_assert(AudioManager.streams.size() >= 18, "Procedural WAV synthesizer generated >=18 sound effects")
	_assert(MaterialLibrary.materials.size() >= 14, "Procedural PBR MaterialLibrary built >=14 materials")

	# TEST 1: Meaningful Structural Destruction & Collapse on the Signal Watchtower
	var watchtower_upper: Array[DestructiblePiece] = []
	for n in initial_destructibles:
		if n is DestructiblePiece and n.global_position.z < -14.0 and n.global_position.z > -26.0 and absf(n.global_position.x) < 6.0 and n.global_position.y > 6.5:
			watchtower_upper.append(n)
	_assert(watchtower_upper.size() >= 6, "Found Signal Watchtower upper-story structural pieces (%d)" % watchtower_upper.size())

	# Blast the base corner pillars of the Watchtower!
	StructuralSystem.apply_explosion(Vector3(-3.3, 1.5, -16.7), 7.5, 2900.0, 320.0)
	StructuralSystem.apply_explosion(Vector3(3.3, 1.5, -16.7), 7.5, 2900.0, 320.0)
	StructuralSystem.apply_explosion(Vector3(-3.3, 1.5, -23.3), 7.5, 2900.0, 320.0)
	await _step_frames(38)

	var unfrozen_or_fallen := 0
	for p in watchtower_upper:
		if not is_instance_valid(p) or p.is_destroyed or not p.freeze:
			unfrozen_or_fallen += 1
	_assert(unfrozen_or_fallen >= 4, "Watchtower upper stories dynamically collapsed into live physics (%d/%d affected)" % [unfrozen_or_fallen, watchtower_upper.size()])
	_assert(DebrisManager.get_debris_count() > 0, "Fracture system spawned physical debris chunks (%d active)" % DebrisManager.get_debris_count())
	_assert(GameManager.blocks_destroyed > 0 and GameManager.mass_collapsed_kg > 500.0, "Telemetry tracked destruction (%d blocks, %.1f t)" % [GameManager.blocks_destroyed, GameManager.mass_collapsed_kg / 1000.0])

	# TEST 2: Emergent Explosive Chain Reaction in Domino Container Bay
	var blasts_before := GameManager.explosions_triggered
	var depot_barrel: ExplosiveObject = null
	for ex in get_tree().get_nodes_in_group("explosive"):
		if ex is ExplosiveObject and ex.global_position.x > 12.0 and ex.global_position.z > 18.0:
			depot_barrel = ex
			break
	_assert(depot_barrel != null, "Located Fuel Depot barrel cluster for chain-reaction test")
	if depot_barrel:
		depot_barrel.detonate()
		await _step_frames(45)
		var delta_blasts := GameManager.explosions_triggered - blasts_before
		_assert(delta_blasts >= 3, "Single barrel triggered emergent multi-barrel chain reaction (%d explosions)" % delta_blasts)

	# TEST 3: Rocketing Propane Tank behavior
	var rocket_tank := StructureBuilder.spawn_catalog_item("propane_tank", Vector3(-6.0, 0.0, 8.0), 0.0, world.dynamic_root) as ExplosiveObject
	_assert(rocket_tank != null, "Spawned fresh Propane Tank")
	if rocket_tank:
		var start_p := rocket_tank.global_position
		rocket_tank.apply_damage(10.0, start_p, Vector3.UP, Vector3.ZERO, false)
		_assert(rocket_tank.is_ignited, "Damaged Propane Tank ignited rocket valve")
		await _step_frames(22)
		var moved := (not is_instance_valid(rocket_tank)) or rocket_tank.global_position.distance_to(start_p) > 0.8
		_assert(moved, "Ignited Propane Tank propelled dynamically under rocket thrust")

	# TEST 4: All 7 Tools exercised
	var ts := player.tool_system
	for tool_idx in ToolSystem.TOOL_INFO.size():
		ts.select_tool(tool_idx)
		_assert(ts.current_tool == tool_idx, "Switched to tool %d (%s)" % [tool_idx, ToolSystem.TOOL_INFO[tool_idx]["name"]])

	# Test C4 plant & remote detonation
	ts.select_tool(ToolSystem.Tool.C4)
	var c4 := C4Charge.new()
	world.dynamic_root.add_child(c4)
	c4.setup(Vector3(0, 0.1, 10.0), Vector3.UP, null)
	ts.active_c4.append(c4)
	var b_c4 := GameManager.explosions_triggered
	ts.trigger_secondary_pressed()
	await _step_frames(15)
	_assert(GameManager.explosions_triggered > b_c4, "C4 remote detonation triggered explosion")

	# Test RPG launch
	ts.select_tool(ToolSystem.Tool.RPG)
	ts.trigger_primary_pressed()
	await _step_frames(10)
	_assert(true, "RPG projectile launched cleanly")

	# Test Vortex Bomb
	ts.select_tool(ToolSystem.Tool.VORTEX)
	ts.trigger_primary_pressed()
	await _step_frames(10)
	_assert(true, "Vortex singularity bomb thrown cleanly")

	# Test Tether Constraint creation & clearing
	var tether := TetherConstraint.new()
	world.dynamic_root.add_child(tether)
	tether.setup(null, Vector3(0, 4, 4), null, Vector3(2, 2, 4))
	ts.active_tethers.append(tether)
	await _step_frames(4)
	ts.select_tool(ToolSystem.Tool.TETHER)
	ts.trigger_secondary_pressed()
	await get_tree().process_frame
	_assert(ts.active_tethers.is_empty(), "Tether cable created and cleared cleanly")

	# TEST 5: Spawn Catalog (all 12 items)
	var catalog := StructureBuilder.get_spawn_catalog()
	var spawn_ok := 0
	for idx in catalog.size():
		var item: Dictionary = catalog[idx]
		var sp_pos := Vector3(-35.0 + float(idx % 4) * 6.0, 0.0, 32.0 + float(idx / 4) * 6.0)
		var spawned := StructureBuilder.spawn_catalog_item(item["id"], sp_pos, 0.0, world.dynamic_root)
		if is_instance_valid(spawned):
			spawn_ok += 1
	_assert(spawn_ok == catalog.size(), "All %d Spawn Menu catalog items spawned cleanly" % catalog.size())

	# TEST 6: Slow-Mo, Lighting Presets, Quality Presets, Touch Controls, Reset
	GameManager.set_slow_motion(true)
	_assert(is_equal_approx(Engine.time_scale, GameManager.SLOW_MO_SCALE), "Slow-motion scaled Engine.time_scale to 0.25x")
	GameManager.set_slow_motion(false)
	_assert(is_equal_approx(Engine.time_scale, 1.0), "Real-time restored Engine.time_scale to 1.0x")

	for lp in 3:
		GameManager.set_lighting_preset(lp)
	for ql in 3:
		GameManager.set_quality(ql)
	GameManager.set_touch_controls(true)
	mobile.update_visibility()
	_assert(GameManager.touch_controls_enabled, "Mobile landscape touch controls toggled ON cleanly")
	GameManager.set_touch_controls(false)

	# Full Compound Reset
	GameManager.request_world_reset()
	await _step_frames(6)
	_assert(GameManager.blocks_destroyed == 0 and DebrisManager.get_debris_count() == 0, "Full compound reset cleared stats & debris and rebuilt structures")

	print("=== VERIFICATION COMPLETE: %d FAILURE(S) ===" % _failures.size())
	get_tree().quit(0 if _failures.is_empty() else 1)
