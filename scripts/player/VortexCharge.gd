class_name VortexCharge
extends RigidBody3D
## Singularity / Implosion Grenade!
## Pulls all nearby rigid bodies, explosive barrels, and weakened structures
## violently inward in a swirling gravitational vortex before blasting them outward!

var arm_delay: float = 0.55
var pull_duration: float = 1.45
var pull_radius: float = 13.5
var blast_radius: float = 9.5

var _state: int = 0 # 0=armed throw, 1=vortex pulling, 2=done
var _timer: float = 0.0
var _shell_mesh: MeshInstance3D
var _aura_mesh: MeshInstance3D
var _light: OmniLight3D


func setup(start_pos: Vector3, throw_vel: Vector3) -> void:
	collision_layer = 16 # Projectiles
	collision_mask = 1 | 2 | 8
	mass = 4.0
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.42
	pm.friction = 0.65
	physics_material_override = pm

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.16
	col.shape = sph
	add_child(col)

	_shell_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	_shell_mesh.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.25, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.62, 0.28, 1.0)
	mat.emission_energy_multiplier = 4.5
	_shell_mesh.material_override = mat
	add_child(_shell_mesh)

	_aura_mesh = MeshInstance3D.new()
	var am := SphereMesh.new()
	am.radius = 0.5
	am.height = 1.0
	_aura_mesh.mesh = am
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(0.58, 0.30, 1.0, 0.22)
	amat.emission_enabled = true
	amat.emission = Color(0.45, 0.82, 1.0)
	amat.emission_energy_multiplier = 2.8
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aura_mesh.material_override = amat
	_aura_mesh.visible = false
	add_child(_aura_mesh)

	_light = OmniLight3D.new()
	_light.light_color = Color(0.65, 0.38, 1.0)
	_light.light_energy = 4.5
	_light.omni_range = 10.0
	add_child(_light)

	global_position = start_pos
	linear_velocity = throw_vel


func _physics_process(delta: float) -> void:
	if _state == 2:
		return
	_timer += delta

	if _state == 0:
		if _timer >= arm_delay:
			_state = 1
			_timer = 0.0
			freeze = true
			_aura_mesh.visible = true
			AudioManager.play_3d("vortex_hum", global_position, 2.5, 0.06, 80)
	elif _state == 1:
		var u := clampf(_timer / pull_duration, 0.0, 1.0)
		var pulse := 1.0 + sin(u * PI * 10.0) * 0.14
		var aura_scale := lerpf(3.2, 0.65, u) * pulse
		_aura_mesh.scale = Vector3.ONE * aura_scale
		_light.light_energy = lerpf(6.0, 16.0, u)
		_apply_vortex_pull(delta, u)

		if _timer >= pull_duration:
			_state = 2
			var pos := global_position
			queue_free()
			StructuralSystem.apply_explosion(pos, blast_radius, 3400.0, 225.0, Color(0.62, 0.32, 1.0))


func _apply_vortex_pull(delta: float, progress: float) -> void:
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var sph := SphereShape3D.new()
	sph.radius = pull_radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sph
	q.transform = Transform3D(Basis.IDENTITY, global_position)
	q.collision_mask = 2 | 8 # Destructibles + Debris
	var hits := space.intersect_shape(q, 80)

	var target_center := global_position + Vector3(0, 1.4, 0)
	for h in hits:
		var body = h["collider"]
		if not is_instance_valid(body) or not (body is RigidBody3D):
			continue
		if body == self:
			continue
		var rb := body as RigidBody3D
		var to_center := target_center - rb.global_position
		var dist := maxf(to_center.length(), 0.35)
		var dir := to_center / dist
		var strength := clampf(1.0 - dist / pull_radius, 0.1, 1.0)

		# Rip loose lightly/moderately built structural pieces near the core!
		if rb is DestructiblePiece and rb.is_structural_locked and dist < 6.5 and progress > 0.35:
			if rb.mass < 2400.0:
				StructuralSystem.detach_piece(rb, target_center, 0.8)

		if not rb.freeze:
			rb.sleeping = false
			var swirl := dir.cross(Vector3.UP) * 8.5
			var pull_accel := dir * (28.0 + 26.0 * progress) * strength + swirl * strength
			rb.apply_central_force(pull_accel * minf(rb.mass, 900.0))
