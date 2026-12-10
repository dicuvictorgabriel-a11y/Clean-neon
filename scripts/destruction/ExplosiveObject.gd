class_name ExplosiveObject
extends RigidBody3D
## Interactive explosive physics prop for emergent chain reactions!
## Supports:
## - FUEL_BARREL: Ignites and detonates with fiery chain-reaction stagger.
## - PROPANE_TANK: Ruptures into a wild hissing rocket missile before detonating!

enum ExplosiveKind { FUEL_BARREL, PROPANE_TANK }

var kind: int = ExplosiveKind.FUEL_BARREL
var max_health: float = 28.0
var current_health: float = 28.0
var blast_radius: float = 8.2
var blast_force: float = 2600.0
var blast_damage: float = 210.0

var is_ignited: bool = false
var is_detonated: bool = false
var fuse_timer: float = 0.0
var is_user_frozen: bool = false

var _mesh_instance: MeshInstance3D
var _flame_mesh: MeshInstance3D
var _flame_light: OmniLight3D
var _smoke_acc: float = 0.0
var _spawn_grace: float = 0.4
var _rng := RandomNumberGenerator.new()


func setup(p_kind: int = ExplosiveKind.FUEL_BARREL) -> void:
	kind = p_kind
	_rng.randomize()
	collision_layer = 2 # Destructibles
	collision_mask = 1 | 2 | 4 | 8 | 16
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 4
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC

	var col := CollisionShape3D.new()
	var cyl_shape := CylinderShape3D.new()
	_mesh_instance = MeshInstance3D.new()
	var cyl_mesh := CylinderMesh.new()

	if kind == ExplosiveKind.FUEL_BARREL:
		cyl_shape.radius = 0.38
		cyl_shape.height = 1.12
		cyl_mesh.top_radius = 0.38
		cyl_mesh.bottom_radius = 0.38
		cyl_mesh.height = 1.12
		cyl_mesh.radial_segments = 16
		_mesh_instance.material_override = MaterialLibrary.get_material(MaterialLibrary.MatType.EXPLOSIVE_RED)
		physics_material_override = MaterialLibrary.get_physics_material(MaterialLibrary.MatType.EXPLOSIVE_RED)
		mass = 58.0
		max_health = 26.0
		blast_radius = 8.5
		blast_force = 2700.0
		blast_damage = 220.0
	else:
		# Pressurized propane rocket cylinder!
		cyl_shape.radius = 0.24
		cyl_shape.height = 1.05
		cyl_mesh.top_radius = 0.21
		cyl_mesh.bottom_radius = 0.24
		cyl_mesh.height = 1.05
		cyl_mesh.radial_segments = 14
		_mesh_instance.material_override = MaterialLibrary.get_material(MaterialLibrary.MatType.PROPANE_BLUE)
		physics_material_override = MaterialLibrary.get_physics_material(MaterialLibrary.MatType.PROPANE_BLUE)
		mass = 36.0
		max_health = 18.0
		blast_radius = 7.4
		blast_force = 2300.0
		blast_damage = 185.0

	current_health = max_health
	col.shape = cyl_shape
	_mesh_instance.mesh = cyl_mesh
	add_child(col)
	add_child(_mesh_instance)

	# Valve cap detail on top
	var cap := MeshInstance3D.new()
	var cap_m := CylinderMesh.new()
	cap_m.top_radius = 0.08
	cap_m.bottom_radius = 0.1
	cap_m.height = 0.14
	cap.mesh = cap_m
	cap.material_override = MaterialLibrary.get_material(MaterialLibrary.MatType.STEEL)
	cap.position = Vector3(0, cyl_shape.height * 0.5 + 0.06, 0)
	add_child(cap)

	# Hidden jet flame indicator (shown when ignited / rocketing!)
	_flame_mesh = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = 0.16
	cone.height = 0.72
	_flame_mesh.mesh = cone
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.78, 0.25)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.55, 0.1)
	fmat.emission_energy_multiplier = 6.5
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mesh.material_override = fmat
	_flame_mesh.position = Vector3(0, cyl_shape.height * 0.5 + 0.36, 0)
	_flame_mesh.visible = false
	add_child(_flame_mesh)

	_flame_light = OmniLight3D.new()
	_flame_light.light_color = Color(1.0, 0.62, 0.2)
	_flame_light.light_energy = 5.5
	_flame_light.omni_range = 6.5
	_flame_light.position = Vector3(0, cyl_shape.height * 0.5 + 0.25, 0)
	_flame_light.visible = false
	add_child(_flame_light)


func _ready() -> void:
	add_to_group("destructible")
	add_to_group("explosive")


func set_user_frozen(frozen: bool) -> void:
	is_user_frozen = frozen
	freeze = frozen
	if not frozen:
		sleeping = false


func _physics_process(delta: float) -> void:
	if _spawn_grace > 0.0:
		_spawn_grace -= delta
	if global_position.y < -35.0:
		queue_free()
		return

	if is_ignited and not is_detonated:
		fuse_timer -= delta
		_smoke_acc += delta

		if kind == ExplosiveKind.PROPANE_TANK and not freeze:
			# Rocket thrust pushes opposite the top valve (along -local Y) with wild wobble!
			var jet_axis := -global_transform.basis.y
			apply_central_force(jet_axis * mass * 42.0)
			apply_torque(Vector3(
				sin(Time.get_ticks_msec() * 0.025) * mass * 2.8,
				cos(Time.get_ticks_msec() * 0.019) * mass * 1.5,
				cos(Time.get_ticks_msec() * 0.031) * mass * 2.8
			))
			_flame_mesh.scale = Vector3(1.0, _rng.randf_range(0.85, 1.45), 1.0)
			if _smoke_acc >= 0.045:
				_smoke_acc = 0.0
				var nozzle := global_position + global_transform.basis.y * 0.6
				EffectsManager.spawn_impact_burst(nozzle, global_transform.basis.y, Color(0.95, 0.72, 0.25), true, false, 0.55)
		else:
			if _smoke_acc >= 0.07:
				_smoke_acc = 0.0
				EffectsManager.spawn_impact_burst(global_position + Vector3(0, 0.55, 0), Vector3.UP, Color(1.0, 0.45, 0.12), true, false, 0.65)

		if fuse_timer <= 0.0:
			detonate()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if is_detonated or freeze or _spawn_grace > 0.0:
		return
	var count := state.get_contact_count()
	if count == 0:
		return
	var max_dv := 0.0
	var hit_pos := global_position
	var hit_obj: Object = null
	for i in count:
		var dv := state.get_contact_impulse(i).length() / maxf(mass, 1.0)
		if dv > max_dv:
			max_dv = dv
			hit_pos = state.get_contact_collider_position(i)
			hit_obj = state.get_contact_collider_object(i)

	# Rocketing propane tank blows up on hard slam!
	if is_ignited and kind == ExplosiveKind.PROPANE_TANK and max_dv > 5.2:
		if is_instance_valid(hit_obj) and hit_obj.has_method("apply_damage"):
			hit_obj.call_deferred("apply_damage", 65.0, hit_pos, Vector3.UP, Vector3.ZERO, false)
		call_deferred("detonate")
		return

	if max_dv > 8.0:
		call_deferred("apply_damage", (max_dv - 6.5) * 4.2, hit_pos, Vector3.UP, Vector3.ZERO, false)


func apply_damage(amount: float, hit_pos: Vector3, hit_normal: Vector3, impulse: Vector3 = Vector3.ZERO, is_explosion: bool = false) -> void:
	if is_detonated or amount <= 0.0:
		return
	current_health -= amount
	if not freeze and impulse.length_squared() > 0.01:
		sleeping = false
		apply_impulse(impulse, (hit_pos - global_position) * 0.4)
	if not is_explosion:
		EffectsManager.spawn_impact_burst(hit_pos, hit_normal, Color(1.0, 0.68, 0.2), true, false, 0.85)
		AudioManager.play_material_hit("metal", hit_pos, 0.8)

	if current_health <= 0.0:
		if kind == ExplosiveKind.PROPANE_TANK and not is_explosion and not is_ignited:
			ignite(_rng.randf_range(0.65, 1.25))
		elif is_explosion:
			ignite(_rng.randf_range(0.08, 0.22))
		else:
			ignite(0.18)
	elif current_health <= max_health * 0.65 and not is_ignited:
		ignite(_rng.randf_range(0.75, 1.3) if kind == ExplosiveKind.PROPANE_TANK else _rng.randf_range(0.32, 0.55))


func on_explosion_hit(origin: Vector3, dmg: float, impulse: Vector3) -> void:
	if is_detonated:
		return
	if not freeze:
		sleeping = false
		apply_central_impulse(impulse * 0.28)
	if dmg > 18.0:
		# Dramatic staggered chain reaction!
		if not is_ignited:
			ignite(_rng.randf_range(0.09, 0.24))
		else:
			fuse_timer = minf(fuse_timer, _rng.randf_range(0.06, 0.16))


func ignite(delay_sec: float) -> void:
	if is_detonated:
		return
	is_ignited = true
	fuse_timer = delay_sec
	is_user_frozen = false
	freeze = false
	sleeping = false
	_flame_mesh.visible = true
	_flame_light.visible = true
	if kind == ExplosiveKind.PROPANE_TANK:
		AudioManager.play_3d("propane_hiss", global_position, 1.5, 0.15, 60)
		# Give initial upward/tilted kick so it takes off dramatically!
		apply_central_impulse(Vector3(_rng.randf_range(-3.0, 3.0), 5.5, _rng.randf_range(-3.0, 3.0)) * mass * 0.25)
		apply_torque_impulse(Vector3(_rng.randf_range(-1.5, 1.5), 0.0, _rng.randf_range(-1.5, 1.5)) * mass * 0.45)
	else:
		AudioManager.play_3d("propane_hiss", global_position, -2.0, 0.2, 70)


func detonate() -> void:
	if is_detonated:
		return
	is_detonated = true
	var pos := global_position
	var mat := MaterialLibrary.MatType.EXPLOSIVE_RED if kind == ExplosiveKind.FUEL_BARREL else MaterialLibrary.MatType.PROPANE_BLUE
	var blast_col := Color(1.0, 0.52, 0.12) if kind == ExplosiveKind.FUEL_BARREL else Color(0.45, 0.82, 1.0)
	DebrisManager.spawn_fracture_chunks(global_transform, Vector3(0.7, 1.0, 0.7), mat, linear_velocity, pos, 2.2)
	queue_free()
	StructuralSystem.apply_explosion(pos, blast_radius, blast_force, blast_damage, blast_col)
