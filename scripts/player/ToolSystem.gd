class_name ToolSystem
extends Node
## Complete 7-Tool Destruction & Sandbox Manipulation Arsenal.
## Supports both desktop (Mouse/Keys) and mobile touch controls seamlessly.

signal tool_changed(tool_idx: int, tool_info: Dictionary)
signal c4_count_changed(count: int)
signal physgun_state_changed(is_holding: bool, held_name: String)
signal tether_pending_changed(has_first_anchor: bool)

enum Tool {
	PHYSGUN = 0,
	SLEDGE = 1,
	SHOTGUN = 2,
	C4 = 3,
	RPG = 4,
	TETHER = 5,
	VORTEX = 6,
}

const TOOL_INFO := [
	{"id": 0, "name": "Physics Gun", "short": "PHYS", "key": "1", "primary": "HOLD / GRAB", "secondary": "PUNT / LAUNCH", "color": Color(0.25, 0.88, 1.0)},
	{"id": 1, "name": "Sledgehammer", "short": "SLEDGE", "key": "2", "primary": "SMASH", "secondary": "HEAVY SWING", "color": Color(0.95, 0.62, 0.22)},
	{"id": 2, "name": "Breach Shotgun", "short": "SHOTGUN", "key": "3", "primary": "FIRE", "secondary": "SLUG BLAST", "color": Color(0.92, 0.78, 0.35)},
	{"id": 3, "name": "C4 Charges", "short": "C4", "key": "4", "primary": "PLANT C4", "secondary": "DETONATE ALL", "color": Color(1.0, 0.32, 0.25)},
	{"id": 4, "name": "Rocket Launcher", "short": "RPG", "key": "5", "primary": "FIRE ROCKET", "secondary": "DIRECT FIRE", "color": Color(1.0, 0.48, 0.16)},
	{"id": 5, "name": "Tether Gun", "short": "TETHER", "key": "6", "primary": "LINK CABLE", "secondary": "CLEAR CABLES", "color": Color(1.0, 0.78, 0.18)},
	{"id": 6, "name": "Vortex Bomb", "short": "VORTEX", "key": "7", "primary": "THROW ORB", "secondary": "LOB HIGH", "color": Color(0.68, 0.40, 1.0)},
]

var camera: Camera3D
var viewmodel: ToolViewmodel
var player_body: CharacterBody3D

var current_tool: int = Tool.PHYSGUN
var _cooldown: float = 0.0
var _primary_held: bool = false

# Physics Gun state
var held_body: RigidBody3D = null
var hold_distance: float = 5.0
var _phys_beam: MeshInstance3D = null

# C4 & Tether tracking
var active_c4: Array[C4Charge] = []
var active_tethers: Array[TetherConstraint] = []
var _tether_first_body: Node3D = null
var _tether_first_pos: Vector3 = Vector3.ZERO
var _has_tether_first: bool = false

var _rng := RandomNumberGenerator.new()


func setup(p_player: CharacterBody3D, p_camera: Camera3D, p_viewmodel: ToolViewmodel) -> void:
	player_body = p_player
	camera = p_camera
	viewmodel = p_viewmodel
	_rng.randomize()
	_build_phys_beam()
	select_tool(Tool.PHYSGUN)


func _build_phys_beam() -> void:
	_phys_beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.025
	cyl.bottom_radius = 0.045
	cyl.height = 1.0
	cyl.radial_segments = 8
	_phys_beam.mesh = cyl
	_phys_beam.material_override = MaterialLibrary.beam_physgun_material
	_phys_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_phys_beam.visible = false
	add_child(_phys_beam)


func select_tool(idx: int) -> void:
	var new_idx := clampi(idx, 0, TOOL_INFO.size() - 1)
	if new_idx != current_tool:
		_release_held_body()
		_cancel_tether_pending()
	current_tool = new_idx
	if is_instance_valid(viewmodel):
		viewmodel.set_tool(current_tool)
	tool_changed.emit(current_tool, TOOL_INFO[current_tool])
	AudioManager.play_2d("ui_click", -10.0, 0.05)


func cycle_tool(step: int) -> void:
	var next := (current_tool + step) % TOOL_INFO.size()
	if next < 0:
		next += TOOL_INFO.size()
	select_tool(next)


func clear_world_gadgets() -> void:
	_release_held_body()
	_cancel_tether_pending()
	for c in active_c4:
		if is_instance_valid(c):
			c.queue_free()
	active_c4.clear()
	c4_count_changed.emit(0)
	for t in active_tethers:
		if is_instance_valid(t):
			t.queue_free()
	active_tethers.clear()


func trigger_primary_pressed() -> void:
	_primary_held = true
	if current_tool == Tool.PHYSGUN:
		_try_physgun_grab()
		return
	if _cooldown > 0.0:
		return
	match current_tool:
		Tool.SLEDGE:
			_do_sledge_swing(false)
		Tool.SHOTGUN:
			_do_shotgun_fire(false)
		Tool.C4:
			_do_plant_c4()
		Tool.RPG:
			_do_fire_rpg()
		Tool.TETHER:
			_do_tether_click()
		Tool.VORTEX:
			_do_throw_vortex(18.0)


func trigger_primary_released() -> void:
	_primary_held = false
	if current_tool == Tool.PHYSGUN:
		_release_held_body()


func trigger_secondary_pressed() -> void:
	match current_tool:
		Tool.PHYSGUN:
			_do_physgun_punt()
		Tool.SLEDGE:
			if _cooldown <= 0.0:
				_do_sledge_swing(true)
		Tool.SHOTGUN:
			if _cooldown <= 0.0:
				_do_shotgun_fire(true)
		Tool.C4:
			_do_detonate_all_c4()
		Tool.RPG:
			if _cooldown <= 0.0:
				_do_fire_rpg()
		Tool.TETHER:
			_do_clear_tethers()
		Tool.VORTEX:
			if _cooldown <= 0.0:
				_do_throw_vortex(26.0)


func adjust_hold_distance(delta_m: float) -> void:
	if is_instance_valid(held_body):
		hold_distance = clampf(hold_distance + delta_m, 2.2, 22.0)


func toggle_freeze_held() -> void:
	if not is_instance_valid(held_body):
		# Also allow freezing/unfreezing whatever rigid body is under crosshair!
		var hit := _raycast(18.0, 2)
		if not hit.is_empty() and hit["collider"] is RigidBody3D:
			var rb: RigidBody3D = hit["collider"]
			if rb.has_method("set_user_frozen"):
				var next_state: bool = not rb.freeze
				rb.set_user_frozen(next_state)
				AudioManager.play_2d("physgun_grab", -6.0, 0.1)
				GameManager.notify("Object FROZEN" if next_state else "Object UNFROZEN", Color(0.35, 0.88, 1.0))
		return

	var target := held_body
	_release_held_body()
	if target.has_method("set_user_frozen"):
		target.set_user_frozen(true)
	else:
		target.freeze = true
	AudioManager.play_2d("physgun_grab", -5.0, 0.05)
	GameManager.notify("Object FROZEN in air", Color(0.35, 0.88, 1.0))


func rotate_held(delta_yaw: float) -> void:
	if is_instance_valid(held_body) and not held_body.freeze:
		held_body.angular_velocity.y = delta_yaw * 4.5


func _physics_process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown -= delta

	# Prune destroyed C4s
	var prev_c4 := active_c4.size()
	var i := active_c4.size() - 1
	while i >= 0:
		if not is_instance_valid(active_c4[i]):
			active_c4.remove_at(i)
		i -= 1
	if active_c4.size() != prev_c4:
		c4_count_changed.emit(active_c4.size())

	# Update Physics Gun beam & spring velocity tracking
	if is_instance_valid(held_body) and current_tool == Tool.PHYSGUN and _primary_held:
		if held_body.freeze:
			_release_held_body()
			return
		var target_pos := camera.global_position + (-camera.global_transform.basis.z) * hold_distance
		var diff := target_pos - held_body.global_position
		var target_vel := diff * 12.5
		if target_vel.length() > 32.0:
			target_vel = target_vel.normalized() * 32.0
		held_body.linear_velocity = held_body.linear_velocity.lerp(target_vel, minf(delta * 16.0, 1.0))
		held_body.angular_velocity *= pow(0.08, delta)
		held_body.sleeping = false
		_update_phys_beam(viewmodel.get_muzzle_world_position(), held_body.global_position)
	else:
		if is_instance_valid(held_body):
			_release_held_body()
		if is_instance_valid(_phys_beam):
			_phys_beam.visible = false


func _update_phys_beam(pa: Vector3, pb: Vector3) -> void:
	_phys_beam.visible = true
	var dist := maxf(pa.distance_to(pb), 0.05)
	_phys_beam.global_position = (pa + pb) * 0.5
	var up := (pb - pa).normalized()
	var ref := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.92 else Vector3.RIGHT
	var x := ref.cross(up).normalized()
	var z := up.cross(x).normalized()
	_phys_beam.global_transform.basis = Basis(x, up, z) * Basis.from_scale(Vector3(1.0, dist, 1.0))


func _raycast(max_dist: float, mask: int = 1 | 2 | 8, dir_override: Vector3 = Vector3.ZERO) -> Dictionary:
	var space := camera.get_world_3d().direct_space_state
	if space == null:
		return {}
	var origin := camera.global_position
	var dir := dir_override.normalized() if dir_override.length_squared() > 0.01 else -camera.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_dist, mask)
	if is_instance_valid(player_body):
		q.exclude = [player_body.get_rid()]
	return space.intersect_ray(q)


func _try_physgun_grab() -> void:
	var hit := _raycast(22.0, 2 | 8)
	if hit.is_empty():
		return
	var col = hit["collider"]
	if not (col is RigidBody3D):
		return
	var rb := col as RigidBody3D

	# Unfreeze user-frozen objects OR pry loose non-massive structural blocks!
	if rb is DestructiblePiece and rb.is_structural_locked:
		if rb.mass > 1800.0 and rb.current_health > rb.max_health * 0.65:
			# Heavy intact concrete pillar: shake it & weaken it slightly with a visual spark!
			rb.apply_damage(24.0, hit["position"], hit["normal"], Vector3.ZERO, false)
			GameManager.notify("Prying heavy structure... hit again or weaken first!", Color(0.95, 0.78, 0.35))
			return
		StructuralSystem.detach_piece(rb, hit["position"], 0.5)
	elif rb.freeze and rb.has_method("set_user_frozen"):
		rb.set_user_frozen(false)

	if rb.freeze:
		return

	held_body = rb
	hold_distance = clampf(camera.global_position.distance_to(rb.global_position), 2.8, 16.0)
	AudioManager.play_2d("physgun_grab", -5.0, 0.08)
	var label := "Physics Object"
	if rb is ExplosiveObject:
		label = "Propane Rocket" if rb.kind == ExplosiveObject.ExplosiveKind.PROPANE_TANK else "Fuel Barrel"
	elif rb is DestructiblePiece:
		label = MaterialLibrary.get_spec(rb.material_type)["name"]
	physgun_state_changed.emit(true, label)


func _release_held_body() -> void:
	if held_body != null:
		held_body = null
		physgun_state_changed.emit(false, "")
	if is_instance_valid(_phys_beam):
		_phys_beam.visible = false


func _do_physgun_punt() -> void:
	var forward := -camera.global_transform.basis.z
	if is_instance_valid(held_body):
		var rb := held_body
		_release_held_body()
		rb.sleeping = false
		rb.linear_velocity = forward * 34.0 + Vector3(0, 3.2, 0)
		viewmodel.trigger_recoil(1.3)
		AudioManager.play_2d("physgun_punt", -2.0, 0.08)
		GameManager.request_screen_shake(0.18, camera.global_position)
		return

	# Gravity Pulse Push on whatever is aimed at!
	var hit := _raycast(18.0, 2 | 8)
	if hit.is_empty():
		return
	var col = hit["collider"]
	viewmodel.trigger_recoil(1.1)
	AudioManager.play_2d("physgun_punt", -3.0, 0.1)
	if col is DestructiblePiece:
		if col.is_structural_locked and col.mass < 2400.0:
			StructuralSystem.detach_piece(col, hit["position"], 0.9)
		col.apply_damage(28.0, hit["position"], hit["normal"], forward * clampf(col.mass * 24.0, 800.0, 26000.0), false)
	elif col is ExplosiveObject:
		col.apply_damage(12.0, hit["position"], hit["normal"], forward * col.mass * 28.0, false)
	elif col is RigidBody3D:
		col.sleeping = false
		col.apply_central_impulse(forward * col.mass * 28.0)


func _do_sledge_swing(heavy: bool) -> void:
	_cooldown = 0.56 if heavy else 0.42
	viewmodel.trigger_swing()
	AudioManager.play_2d("sledge_swing", -4.0, 0.1)

	var reach := 4.2 if heavy else 3.8
	var dmg := 125.0 if heavy else 88.0
	var hit := _raycast(reach, 1 | 2 | 8)
	if hit.is_empty():
		return

	var col = hit["collider"]
	var pos: Vector3 = hit["position"]
	var norm: Vector3 = hit["normal"]
	var forward := -camera.global_transform.basis.z
	GameManager.request_screen_shake(0.28 if heavy else 0.2, pos)

	if col is DestructiblePiece:
		col.apply_damage(dmg, pos, norm, forward * clampf(col.mass * 12.0, 900.0, 14000.0), false)
	elif col is ExplosiveObject:
		col.apply_damage(dmg * 0.4, pos, norm, forward * col.mass * 18.0, false)
	elif col is RigidBody3D:
		col.sleeping = false
		col.apply_impulse(forward * col.mass * 16.0, pos - col.global_position)
		AudioManager.play_material_hit("concrete", pos, 0.8)
	else:
		EffectsManager.spawn_impact_burst(pos, norm, Color(0.7, 0.7, 0.68), true, false, 0.75)
		AudioManager.play_material_hit("concrete", pos, 0.7)


func _do_shotgun_fire(slug: bool) -> void:
	_cooldown = 0.55 if slug else 0.48
	viewmodel.trigger_recoil(1.35)
	AudioManager.play_2d("shotgun", -3.0, 0.09)
	EffectsManager.spawn_muzzle_flash(viewmodel.get_muzzle_world_position())
	GameManager.request_screen_shake(0.24, camera.global_position)

	var pellets := 1 if slug else 8
	var spread := 0.008 if slug else 0.068
	var dmg_per := 95.0 if slug else 22.0
	var imp_per := 1800.0 if slug else 380.0
	var muzzle := viewmodel.get_muzzle_world_position()

	for i in pellets:
		var basis := camera.global_transform.basis
		var dir := -basis.z + basis.x * _rng.randf_range(-spread, spread) + basis.y * _rng.randf_range(-spread, spread)
		dir = dir.normalized()
		var hit := _raycast(70.0, 1 | 2 | 8, dir)
		if hit.is_empty():
			if i < 3:
				EffectsManager.spawn_tracer(muzzle, camera.global_position + dir * 45.0)
			continue
		var pos: Vector3 = hit["position"]
		var norm: Vector3 = hit["normal"]
		var col = hit["collider"]
		if i < 4 or slug:
			EffectsManager.spawn_tracer(muzzle, pos)

		if col is DestructiblePiece:
			col.apply_damage(dmg_per, pos, norm, dir * imp_per, false)
		elif col is ExplosiveObject:
			col.apply_damage(dmg_per * 0.85, pos, norm, dir * imp_per * 0.6, false)
		elif col is RigidBody3D:
			col.sleeping = false
			col.apply_impulse(dir * imp_per * 0.5, pos - col.global_position)
		else:
			EffectsManager.spawn_impact_burst(pos, norm, Color(0.68, 0.68, 0.65), false, false, 0.45)


func _do_plant_c4() -> void:
	if active_c4.size() >= 16:
		GameManager.notify("Max 16 C4 charges active — Detonate first!", Color(1.0, 0.55, 0.3))
		return
	var hit := _raycast(10.0, 1 | 2)
	if hit.is_empty():
		GameManager.notify("Aim closer to a surface to plant C4", Color(0.95, 0.8, 0.45))
		return

	_cooldown = 0.28
	viewmodel.trigger_recoil(0.6)
	var parent := GameManager.dynamic_root if is_instance_valid(GameManager.dynamic_root) else get_tree().current_scene
	var c4 := C4Charge.new()
	parent.add_child(c4)
	var target_node: Node3D = hit["collider"] as Node3D
	c4.setup(hit["position"], hit["normal"], target_node)
	active_c4.append(c4)
	c4_count_changed.emit(active_c4.size())


func _do_detonate_all_c4() -> void:
	if active_c4.is_empty():
		GameManager.notify("No C4 planted", Color(0.8, 0.8, 0.85))
		return
	AudioManager.play_2d("c4_beep", -4.0, 0.03)
	var delay := 0.0
	for c4 in active_c4:
		if is_instance_valid(c4):
			c4.trigger_detonate(delay)
			delay += 0.095
	active_c4.clear()
	c4_count_changed.emit(0)


func _do_fire_rpg() -> void:
	_cooldown = 0.78
	viewmodel.trigger_recoil(1.8)
	AudioManager.play_2d("rpg_fire", -2.0, 0.08)
	EffectsManager.spawn_muzzle_flash(viewmodel.get_muzzle_world_position())
	GameManager.request_screen_shake(0.32, camera.global_position)

	var parent := GameManager.dynamic_root if is_instance_valid(GameManager.dynamic_root) else get_tree().current_scene
	var dir := -camera.global_transform.basis.z
	var spawn_pos := camera.global_position + dir * 0.95 + camera.global_transform.basis.x * 0.18 + Vector3(0, -0.06, 0)
	var rocket := ProjectileRocket.new()
	parent.add_child(rocket)
	rocket.setup(spawn_pos, dir)


func _do_tether_click() -> void:
	var hit := _raycast(26.0, 1 | 2 | 8)
	if hit.is_empty():
		return
	_cooldown = 0.22
	viewmodel.trigger_recoil(0.55)
	var body: Node3D = hit["collider"] as Node3D
	var pos: Vector3 = hit["position"]

	if not _has_tether_first:
		_tether_first_body = body
		_tether_first_pos = pos
		_has_tether_first = true
		AudioManager.play_2d("c4_plant", -7.0, 0.15)
		tether_pending_changed.emit(true)
		GameManager.notify("Tether Anchor A set — Click target B to connect!", Color(1.0, 0.82, 0.25))
	else:
		if body == _tether_first_body and pos.distance_to(_tether_first_pos) < 0.35:
			_cancel_tether_pending()
			return
		var parent := GameManager.dynamic_root if is_instance_valid(GameManager.dynamic_root) else get_tree().current_scene
		var tether := TetherConstraint.new()
		parent.add_child(tether)
		tether.setup(_tether_first_body, _tether_first_pos, body, pos)
		active_tethers.append(tether)
		_cancel_tether_pending()
		GameManager.notify("Physical Tether Linked!", Color(1.0, 0.82, 0.25))


func _cancel_tether_pending() -> void:
	_has_tether_first = false
	_tether_first_body = null
	tether_pending_changed.emit(false)


func _do_clear_tethers() -> void:
	_cancel_tether_pending()
	var count := 0
	for t in active_tethers:
		if is_instance_valid(t):
			t.queue_free()
			count += 1
	active_tethers.clear()
	if count > 0:
		AudioManager.play_2d("ui_click", -5.0, 0.1)
		GameManager.notify("Cleared %d tether(s)" % count, Color(1.0, 0.82, 0.3))


func _do_throw_vortex(speed: float) -> void:
	_cooldown = 0.85
	viewmodel.trigger_recoil(1.1)
	AudioManager.play_2d("sledge_swing", -5.0, 0.15)
	var parent := GameManager.dynamic_root if is_instance_valid(GameManager.dynamic_root) else get_tree().current_scene
	var dir := -camera.global_transform.basis.z
	var orb := VortexCharge.new()
	parent.add_child(orb)
	orb.setup(camera.global_position + dir * 0.9, dir * speed + Vector3(0, 3.8, 0))
