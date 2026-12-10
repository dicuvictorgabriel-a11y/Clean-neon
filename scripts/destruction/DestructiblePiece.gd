class_name DestructiblePiece
extends RigidBody3D
## Physically simulated destructible structural element or prop.
## Supports static-frozen structural locking (for zero-jitter buildings),
## real kinetic impact damage via contact impulses, visual damage darkening,
## and procedural fracture subdivision into physical debris.

var material_type: int = MaterialLibrary.MatType.CONCRETE
var block_size: Vector3 = Vector3.ONE
var shape_kind: String = "box" # "box", "cylinder", "sphere"

var max_health: float = 100.0
var current_health: float = 100.0
var is_destroyed: bool = false

# Structural graph membership
var structure_id: int = -1
var is_anchored: bool = false
var is_structural_locked: bool = false
var is_user_frozen: bool = false

var _mesh_instance: MeshInstance3D
var _collision_shape: CollisionShape3D
var _spawn_grace: float = 0.45
var _impact_cooldown: float = 0.0
var _mat_instance: StandardMaterial3D = null


func setup(
	p_mat_type: int,
	p_size: Vector3,
	p_shape_kind: String = "box",
	p_anchored: bool = false,
	p_structure_id: int = -1,
	p_health_mult: float = 1.0
) -> void:
	material_type = p_mat_type
	block_size = p_size
	shape_kind = p_shape_kind
	is_anchored = p_anchored
	structure_id = p_structure_id

	var spec := MaterialLibrary.get_spec(material_type)
	var vol := _compute_volume()
	var size_health_factor := clampf(pow(maxf(vol, 0.08), 0.28), 0.55, 2.2)
	max_health = float(spec["health"]) * size_health_factor * p_health_mult
	current_health = max_health

	collision_layer = 2 # Layer 2: Destructibles
	collision_mask = 1 | 2 | 4 | 8 | 16
	physics_material_override = MaterialLibrary.get_physics_material(material_type)
	mass = clampf(vol * float(spec["density"]) * 0.65, 8.0, 4800.0)
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 4
	linear_damp = 0.12
	angular_damp = 0.18
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC

	_build_geometry(spec)


func _ready() -> void:
	add_to_group("destructible")
	if structure_id >= 0:
		StructuralSystem.register_piece(self, structure_id, is_anchored)


func _compute_volume() -> float:
	match shape_kind:
		"sphere":
			var r := block_size.x * 0.5
			return (4.0 / 3.0) * PI * r * r * r
		"cylinder":
			var r := block_size.x * 0.5
			return PI * r * r * block_size.y
		_:
			return block_size.x * block_size.y * block_size.z


func _build_geometry(spec: Dictionary) -> void:
	_collision_shape = CollisionShape3D.new()
	_mesh_instance = MeshInstance3D.new()
	var mat := MaterialLibrary.get_material(material_type)
	_mesh_instance.material_override = mat
	if spec["is_glass"]:
		_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	match shape_kind:
		"sphere":
			var sph_shape := SphereShape3D.new()
			sph_shape.radius = block_size.x * 0.5
			_collision_shape.shape = sph_shape
			var sph_mesh := SphereMesh.new()
			sph_mesh.radius = block_size.x * 0.5
			sph_mesh.height = block_size.x
			sph_mesh.radial_segments = 20
			sph_mesh.rings = 12
			_mesh_instance.mesh = sph_mesh
		"cylinder":
			var cyl_shape := CylinderShape3D.new()
			cyl_shape.radius = block_size.x * 0.5
			cyl_shape.height = block_size.y
			_collision_shape.shape = cyl_shape
			var cyl_mesh := CylinderMesh.new()
			cyl_mesh.top_radius = block_size.x * 0.5
			cyl_mesh.bottom_radius = block_size.x * 0.5
			cyl_mesh.height = block_size.y
			cyl_mesh.radial_segments = 16
			_mesh_instance.mesh = cyl_mesh
		_:
			var box_shape := BoxShape3D.new()
			box_shape.size = block_size
			_collision_shape.shape = box_shape
			var box_mesh := BoxMesh.new()
			box_mesh.size = block_size
			_mesh_instance.mesh = box_mesh

	add_child(_collision_shape)
	add_child(_mesh_instance)


func _physics_process(delta: float) -> void:
	if _spawn_grace > 0.0:
		_spawn_grace -= delta
	if _impact_cooldown > 0.0:
		_impact_cooldown -= delta
	# Cleanup if somehow fell out of world bounds
	if global_position.y < -35.0:
		queue_free()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if is_destroyed or freeze or _spawn_grace > 0.0 or _impact_cooldown > 0.0:
		return
	var count := state.get_contact_count()
	if count == 0:
		return

	var max_delta_v := 0.0
	var best_pos := global_position
	var best_normal := Vector3.UP
	var best_collider: Object = null
	var best_impulse := Vector3.ZERO

	for i in count:
		var imp := state.get_contact_impulse(i)
		var dv := imp.length() / maxf(mass, 1.0)
		if dv > max_delta_v:
			max_delta_v = dv
			best_pos = state.get_contact_collider_position(i)
			best_normal = state.get_contact_local_normal(i)
			best_collider = state.get_contact_collider_object(i)
			best_impulse = imp

	var spec := MaterialLibrary.get_spec(material_type)
	var threshold := 3.2 if spec["is_glass"] else 5.8
	if max_delta_v < threshold:
		return

	_impact_cooldown = 0.14
	var intensity := clampf((max_delta_v - threshold) / 14.0, 0.15, 1.0)
	AudioManager.play_material_hit(spec["sound"], best_pos, intensity)

	# Compute kinetic impact damage scaled by impact velocity jump
	var self_damage := (max_delta_v - threshold) * (10.5 if spec["is_glass"] else 7.2)
	if self_damage > 6.0:
		call_deferred("apply_damage", self_damage, best_pos, best_normal, best_impulse * 0.25, false)

	# Heavy falling or thrown objects also deal crushing damage to what they strike!
	if is_instance_valid(best_collider):
		var impact_energy_dmg := clampf(best_impulse.length() * 0.016, 0.0, 145.0)
		if impact_energy_dmg > 10.0:
			if best_collider is DestructiblePiece and best_collider != self:
				best_collider.call_deferred("apply_damage", impact_energy_dmg, best_pos, -best_normal, -best_impulse * 0.35, false)
			elif best_collider.has_method("apply_damage"):
				best_collider.call_deferred("apply_damage", impact_energy_dmg, best_pos, -best_normal, -best_impulse * 0.35, false)


func lock_to_structure() -> void:
	is_structural_locked = true
	is_user_frozen = false
	freeze = true


func release_from_structure(nudge_impulse: Vector3 = Vector3.ZERO) -> void:
	is_structural_locked = false
	structure_id = -1
	if not is_user_frozen:
		freeze = false
		sleeping = false
		if nudge_impulse.length_squared() > 0.001:
			apply_central_impulse(nudge_impulse)


func set_user_frozen(frozen: bool) -> void:
	if is_structural_locked and not frozen:
		StructuralSystem.detach_piece(self, global_position, 0.2)
	is_user_frozen = frozen
	freeze = frozen
	if not frozen:
		sleeping = false


func get_world_aabb() -> AABB:
	var half := block_size * 0.5
	# Compute conservative world-space AABB from basis
	var b := global_transform.basis
	var ext := Vector3(
		absf(b.x.x) * half.x + absf(b.y.x) * half.y + absf(b.z.x) * half.z,
		absf(b.x.y) * half.x + absf(b.y.y) * half.y + absf(b.z.y) * half.z,
		absf(b.x.z) * half.x + absf(b.y.z) * half.y + absf(b.z.z) * half.z
	)
	return AABB(global_position - ext, ext * 2.0)


func apply_damage(amount: float, hit_pos: Vector3, hit_normal: Vector3, impulse: Vector3 = Vector3.ZERO, is_explosion: bool = false) -> void:
	if is_destroyed or amount <= 0.0:
		return

	var spec := MaterialLibrary.get_spec(material_type)
	current_health -= amount

	var is_metal: bool = (spec["sound"] == "metal")
	var is_glass: bool = spec["is_glass"]
	if not is_explosion:
		EffectsManager.spawn_impact_burst(hit_pos, hit_normal, spec["debris_color"], is_metal, is_glass, clampf(amount / 45.0, 0.5, 1.35))

	# If structural-locked and seriously damaged or hit hard by blast, knock it loose from the structure
	if is_structural_locked:
		var loosen_thresh := max_health * 0.52
		if current_health <= loosen_thresh or (is_explosion and amount >= max_health * 0.35):
			StructuralSystem.detach_piece(self, hit_pos, clampf(amount / 45.0, 0.4, 2.5))

	if current_health <= 0.0:
		shatter(hit_pos, clampf(amount / 40.0, 0.7, 2.8))
		return

	# Apply physical impulse if free
	if not freeze and impulse.length_squared() > 0.01:
		sleeping = false
		var offset := hit_pos - global_position
		apply_impulse(impulse, offset * 0.5)

	# Visual stress darkening so cracked blocks read clearly
	_update_damage_visual()
	if not is_explosion:
		AudioManager.play_material_hit(spec["sound"], hit_pos, clampf(amount / 60.0, 0.3, 1.0))


func _update_damage_visual() -> void:
	if not is_instance_valid(_mesh_instance):
		return
	var ratio := clampf(current_health / maxf(max_health, 1.0), 0.0, 1.0)
	if ratio > 0.8:
		return
	if _mat_instance == null:
		var base_mat := MaterialLibrary.get_material(material_type)
		_mat_instance = base_mat.duplicate() as StandardMaterial3D
		_mesh_instance.material_override = _mat_instance
	var tint := lerpf(0.48, 1.0, ratio)
	_mat_instance.albedo_color = Color(tint, tint * 0.96, tint * 0.93, _mat_instance.albedo_color.a)


func shatter(blast_origin: Vector3, blast_strength: float = 1.2) -> void:
	if is_destroyed:
		return
	is_destroyed = true

	var spec := MaterialLibrary.get_spec(material_type)
	var vel := Vector3.ZERO if freeze else linear_velocity
	var xform := global_transform
	var bsize := block_size

	if structure_id >= 0 or is_structural_locked:
		StructuralSystem.detach_piece(self, blast_origin, blast_strength)

	GameManager.record_block_destroyed(mass)
	AudioManager.play_material_break(spec["sound"], global_position, clampf(blast_strength * 0.75, 0.45, 1.0))
	EffectsManager.spawn_impact_burst(
		global_position,
		(global_position - blast_origin).normalized() if global_position.distance_squared_to(blast_origin) > 0.01 else Vector3.UP,
		spec["debris_color"],
		spec["sound"] == "metal",
		spec["is_glass"],
		clampf(bsize.length() * 0.45, 0.65, 1.8)
	)

	DebrisManager.spawn_fracture_chunks(xform, bsize, material_type, vel, blast_origin, blast_strength)
	queue_free()
