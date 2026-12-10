extends Node
## Visual Effects Manager for Project Aftermath.
## Spawns explosions (fireball, shockwave ring, smoke plumes, spark showers,
## dynamic flash light, scorch decals), material impact puffs, and tracers.
## Designed for crisp visuals across Forward+, Mobile, and Compatibility renderers.

var _sphere_mesh: SphereMesh
var _box_mesh: BoxMesh
var _ring_mesh: TorusMesh
var _quad_mesh: PlaneMesh
var _active_effects: Array[Dictionary] = []
var _scorch_nodes: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()

const MAX_SCORCHES := 36


func _ready() -> void:
	_rng.seed = 777123
	_sphere_mesh = SphereMesh.new()
	_sphere_mesh.radial_segments = 12
	_sphere_mesh.rings = 8
	_sphere_mesh.radius = 0.5
	_sphere_mesh.height = 1.0

	_box_mesh = BoxMesh.new()
	_box_mesh.size = Vector3(0.14, 0.14, 0.14)

	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.78
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = 16
	_ring_mesh.ring_segments = 8

	_quad_mesh = PlaneMesh.new()
	_quad_mesh.size = Vector2(1.0, 1.0)


func _process(delta: float) -> void:
	if _active_effects.is_empty():
		return
	var i := _active_effects.size() - 1
	while i >= 0:
		var fx: Dictionary = _active_effects[i]
		var node: Node3D = fx["node"]
		if not is_instance_valid(node):
			_active_effects.remove_at(i)
			i -= 1
			continue

		fx["age"] = float(fx["age"]) + delta
		var age: float = fx["age"]
		var life: float = fx["life"]
		if age >= life:
			node.queue_free()
			_active_effects.remove_at(i)
			i -= 1
			continue

		var u := clampf(age / life, 0.0, 1.0)
		var kind: String = fx["kind"]
		match kind:
			"fireball":
				var max_s: float = fx["max_scale"]
				var s := lerpf(0.25, max_s, pow(u, 0.35))
				node.scale = Vector3.ONE * s
				var mat: StandardMaterial3D = fx["mat"]
				var c := Color(1.0, 0.92, 0.55).lerp(Color(0.95, 0.25, 0.05), minf(u * 1.5, 1.0))
				c = c.lerp(Color(0.16, 0.14, 0.14), maxf(0.0, (u - 0.45) / 0.55))
				c.a = pow(1.0 - u, 1.35) * 0.92
				mat.albedo_color = c
				mat.emission = Color(1.0, 0.55, 0.12) * maxf(0.0, 1.0 - u * 1.6)
				mat.emission_energy_multiplier = lerpf(6.5, 0.0, minf(u * 1.5, 1.0))
			"shockwave":
				var max_r: float = fx["max_scale"]
				var r := lerpf(0.4, max_r, pow(u, 0.55))
				node.scale = Vector3(r, 0.25, r)
				var mat_s: StandardMaterial3D = fx["mat"]
				mat_s.albedo_color.a = (1.0 - u) * 0.55
			"smoke":
				var vel: Vector3 = fx["vel"]
				node.position += vel * delta
				vel *= pow(0.35, delta)
				vel.y += 1.6 * delta
				fx["vel"] = vel
				var s2 := lerpf(float(fx["start_scale"]), float(fx["max_scale"]), pow(u, 0.5))
				node.scale = Vector3.ONE * s2
				var mat_sm: StandardMaterial3D = fx["mat"]
				mat_sm.albedo_color.a = sin(minf(u * 5.0, 1.0) * PI * 0.5) * pow(1.0 - u, 1.1) * float(fx["alpha"])
			"spark":
				var vel_sp: Vector3 = fx["vel"]
				vel_sp.y -= 13.0 * delta
				node.position += vel_sp * delta
				fx["vel"] = vel_sp
				var s_sp := lerpf(float(fx["start_scale"]), 0.02, u)
				node.scale = Vector3(s_sp, s_sp, s_sp * 2.4)
				if vel_sp.length_squared() > 0.1:
					node.look_at(node.global_position + vel_sp, Vector3.UP)
			"light":
				var light_node := node as OmniLight3D
				if light_node:
					light_node.light_energy = float(fx["energy"]) * pow(1.0 - u, 2.2)
			"tracer":
				var mat_t: StandardMaterial3D = fx["mat"]
				mat_t.albedo_color.a = (1.0 - u) * 0.85
		i -= 1


func _get_parent() -> Node3D:
	if is_instance_valid(GameManager.effects_root):
		return GameManager.effects_root
	return get_tree().current_scene as Node3D


func spawn_explosion(pos: Vector3, radius: float = 6.5, intensity: float = 1.0, color_override: Color = Color(1.0, 0.55, 0.15)) -> void:
	var parent := _get_parent()
	if not is_instance_valid(parent):
		return

	GameManager.record_explosion()
	AudioManager.play_3d("explosion", pos, 3.0 + intensity * 2.0, 0.12, 45)
	GameManager.request_screen_shake(clampf(0.55 * intensity, 0.25, 1.1), pos)

	var mult := GameManager.get_particle_multiplier()

	# 1. Core Fireball
	var fb := MeshInstance3D.new()
	fb.mesh = _sphere_mesh
	fb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fb_mat := StandardMaterial3D.new()
	fb_mat.albedo_color = Color(1.0, 0.9, 0.55, 0.95)
	fb_mat.emission_enabled = true
	fb_mat.emission = color_override
	fb_mat.emission_energy_multiplier = 7.0
	fb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fb.material_override = fb_mat
	parent.add_child(fb)
	fb.global_position = pos
	_active_effects.append({
		"node": fb, "kind": "fireball", "age": 0.0,
		"life": 0.52 + intensity * 0.16, "max_scale": radius * 0.85, "mat": fb_mat
	})

	# 2. Horizontal Shockwave Ring
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_mesh
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(1.0, 0.82, 0.52, 0.55)
	ring_mat.emission_enabled = true
	ring_mat.emission = color_override
	ring_mat.emission_energy_multiplier = 2.6
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = ring_mat
	parent.add_child(ring)
	ring.global_position = pos + Vector3(0, 0.2, 0)
	_active_effects.append({
		"node": ring, "kind": "shockwave", "age": 0.0,
		"life": 0.42, "max_scale": radius * 1.45, "mat": ring_mat
	})

	# 3. Dynamic Blast Flash Light
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.64, 0.25)
	flash.light_energy = 14.0 * intensity
	flash.omni_range = radius * 3.4
	flash.shadow_enabled = false
	parent.add_child(flash)
	flash.global_position = pos + Vector3(0, 0.6, 0)
	_active_effects.append({
		"node": flash, "kind": "light", "age": 0.0,
		"life": 0.36, "energy": flash.light_energy
	})

	# 4. Rising Smoke Plumes
	var smoke_count := maxi(3, int(round(8.0 * mult * clampf(intensity, 0.6, 1.4))))
	for s in smoke_count:
		var sm := MeshInstance3D.new()
		sm.mesh = _sphere_mesh
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm_mat := StandardMaterial3D.new()
		var shade := _rng.randf_range(0.14, 0.28)
		sm_mat.albedo_color = Color(shade, shade * 0.96, shade * 0.92, 0.68)
		sm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm_mat.roughness = 1.0
		sm.material_override = sm_mat
		parent.add_child(sm)
		var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.25, 1.2), _rng.randf_range(-1, 1)).normalized()
		sm.global_position = pos + dir * _rng.randf_range(0.2, radius * 0.25)
		_active_effects.append({
			"node": sm, "kind": "smoke", "age": 0.0,
			"life": _rng.randf_range(1.4, 2.7),
			"vel": dir * _rng.randf_range(2.2, 6.5) * intensity,
			"start_scale": _rng.randf_range(0.7, 1.4),
			"max_scale": _rng.randf_range(2.4, 4.6) * clampf(intensity, 0.7, 1.5),
			"alpha": 0.66, "mat": sm_mat
		})

	# 5. Hot Flying Sparks
	var spark_count := maxi(5, int(round(16.0 * mult * clampf(intensity, 0.6, 1.4))))
	var spark_mat := StandardMaterial3D.new()
	spark_mat.albedo_color = Color(1.0, 0.85, 0.32)
	spark_mat.emission_enabled = true
	spark_mat.emission = color_override
	spark_mat.emission_energy_multiplier = 6.0
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for k in spark_count:
		var sp := MeshInstance3D.new()
		sp.mesh = _box_mesh
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.material_override = spark_mat
		parent.add_child(sp)
		sp.global_position = pos + Vector3(0, 0.15, 0)
		var v := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.15, 1.15), _rng.randf_range(-1, 1)).normalized() * _rng.randf_range(9.0, 24.0) * intensity
		_active_effects.append({
			"node": sp, "kind": "spark", "age": 0.0,
			"life": _rng.randf_range(0.35, 0.9),
			"vel": v, "start_scale": _rng.randf_range(0.6, 1.15)
		})

	# 6. Ground Scorch Mark (raycast straight down)
	_try_spawn_scorch(pos, radius * 0.65)


func spawn_impact_burst(pos: Vector3, normal: Vector3, color: Color, is_metal: bool = false, is_glass: bool = false, scale_mult: float = 1.0) -> void:
	var parent := _get_parent()
	if not is_instance_valid(parent):
		return
	var mult := GameManager.get_particle_multiplier()

	if not is_glass:
		var dust_cnt := maxi(1, int(round(3.0 * mult * scale_mult)))
		for i in dust_cnt:
			var sm := MeshInstance3D.new()
			sm.mesh = _sphere_mesh
			sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(color.r, color.g, color.b, 0.52)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.roughness = 1.0
			sm.material_override = mat
			parent.add_child(sm)
			sm.global_position = pos + normal * 0.12
			var v := (normal + Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(0.1, 0.8), _rng.randf_range(-0.7, 0.7))).normalized() * _rng.randf_range(1.0, 3.2) * scale_mult
			_active_effects.append({
				"node": sm, "kind": "smoke", "age": 0.0,
				"life": _rng.randf_range(0.45, 0.95),
				"vel": v,
				"start_scale": 0.25 * scale_mult,
				"max_scale": 1.15 * scale_mult,
				"alpha": 0.45, "mat": mat
			})

	var shard_cnt := maxi(2, int(round((8.0 if is_glass else 5.0) * mult * scale_mult)))
	var shard_mat := StandardMaterial3D.new()
	if is_metal:
		shard_mat.albedo_color = Color(1.0, 0.82, 0.35)
		shard_mat.emission_enabled = true
		shard_mat.emission = Color(1.0, 0.65, 0.18)
		shard_mat.emission_energy_multiplier = 5.0
		shard_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	elif is_glass:
		shard_mat.albedo_color = Color(0.80, 0.94, 1.0, 0.8)
		shard_mat.emission_enabled = true
		shard_mat.emission = Color(0.75, 0.92, 1.0)
		shard_mat.emission_energy_multiplier = 1.4
		shard_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	else:
		shard_mat.albedo_color = color
		shard_mat.roughness = 0.85

	for j in shard_cnt:
		var sp := MeshInstance3D.new()
		sp.mesh = _box_mesh
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.material_override = shard_mat
		parent.add_child(sp)
		sp.global_position = pos + normal * 0.08
		var dir := (normal + Vector3(_rng.randf_range(-0.85, 0.85), _rng.randf_range(-0.2, 0.95), _rng.randf_range(-0.85, 0.85))).normalized()
		var spd := _rng.randf_range(4.0, 12.0 if (is_metal or is_glass) else 8.0) * scale_mult
		_active_effects.append({
			"node": sp, "kind": "spark", "age": 0.0,
			"life": _rng.randf_range(0.25, 0.65),
			"vel": dir * spd,
			"start_scale": _rng.randf_range(0.45, 0.9) * scale_mult
		})


func spawn_tracer(from_pos: Vector3, to_pos: Vector3, color: Color = Color(1.0, 0.86, 0.45)) -> void:
	var parent := _get_parent()
	if not is_instance_valid(parent):
		return
	var dist := from_pos.distance_to(to_pos)
	if dist < 0.2:
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.028, 0.028, dist)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, 0.85)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 4.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	parent.add_child(mi)
	mi.global_position = (from_pos + to_pos) * 0.5
	mi.look_at(to_pos, Vector3.UP)
	_active_effects.append({
		"node": mi, "kind": "tracer", "age": 0.0, "life": 0.075, "mat": mat
	})


func spawn_muzzle_flash(pos: Vector3) -> void:
	var parent := _get_parent()
	if not is_instance_valid(parent):
		return
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.76, 0.34)
	light.light_energy = 7.5
	light.omni_range = 7.0
	parent.add_child(light)
	light.global_position = pos
	_active_effects.append({
		"node": light, "kind": "light", "age": 0.0, "life": 0.08, "energy": 7.5
	})


func _try_spawn_scorch(origin: Vector3, diameter: float) -> void:
	var parent := _get_parent()
	if not is_instance_valid(parent):
		return
	var space := parent.get_world_3d().direct_space_state
	if space == null:
		return
	var q := PhysicsRayQueryParameters3D.create(origin + Vector3(0, 0.35, 0), origin + Vector3(0, -4.0, 0), 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	var scorch := MeshInstance3D.new()
	scorch.mesh = _quad_mesh
	scorch.material_override = MaterialLibrary.scorch_material
	scorch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(scorch)
	scorch.global_position = hit["position"] + Vector3(0, 0.025, 0)
	scorch.scale = Vector3(diameter, 1.0, diameter)
	scorch.rotation.y = _rng.randf_range(0.0, TAU)
	_scorch_nodes.append(scorch)
	while _scorch_nodes.size() > MAX_SCORCHES:
		var old: Node3D = _scorch_nodes.pop_front()
		if is_instance_valid(old):
			old.queue_free()


func clear_all() -> void:
	for fx in _active_effects:
		var n: Node3D = fx["node"]
		if is_instance_valid(n):
			n.queue_free()
	_active_effects.clear()
	for sc in _scorch_nodes:
		if is_instance_valid(sc):
			sc.queue_free()
	_scorch_nodes.clear()
