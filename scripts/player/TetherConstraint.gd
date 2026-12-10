class_name TetherConstraint
extends Node3D
## Physical GMod-style elastic/taut cable tether connecting two bodies (or a body to the world).
## Enables hanging wrecking ball pendulums, rigging traps, and pulling down structures!

var body_a: Node3D = null
var local_a: Vector3 = Vector3.ZERO
var world_a: Vector3 = Vector3.ZERO

var body_b: Node3D = null
var local_b: Vector3 = Vector3.ZERO
var world_b: Vector3 = Vector3.ZERO

var rest_length: float = 2.0
var stiffness: float = 34.0
var damping: float = 4.2

var _cable_mesh: MeshInstance3D
var _anchor_a_mesh: MeshInstance3D
var _anchor_b_mesh: MeshInstance3D


func setup(p_body_a: Node3D, p_world_a: Vector3, p_body_b: Node3D, p_world_b: Vector3) -> void:
	body_a = p_body_a
	world_a = p_world_a
	if is_instance_valid(body_a):
		local_a = body_a.to_local(p_world_a)

	body_b = p_body_b
	world_b = p_world_b
	if is_instance_valid(body_b):
		local_b = body_b.to_local(p_world_b)

	rest_length = maxf(0.45, p_world_a.distance_to(p_world_b) * 0.94)
	_build_visual()
	_update_visual(p_world_a, p_world_b)
	AudioManager.play_3d("tether_snap", (p_world_a + p_world_b) * 0.5, 0.0, 0.1, 30)


func _build_visual() -> void:
	_cable_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.032
	cyl.bottom_radius = 0.032
	cyl.height = 1.0
	cyl.radial_segments = 8
	_cable_mesh.mesh = cyl
	_cable_mesh.material_override = MaterialLibrary.beam_tether_material
	_cable_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cable_mesh)

	var sph := SphereMesh.new()
	sph.radius = 0.075
	sph.height = 0.15
	_anchor_a_mesh = MeshInstance3D.new()
	_anchor_a_mesh.mesh = sph
	_anchor_a_mesh.material_override = MaterialLibrary.beam_tether_material
	add_child(_anchor_a_mesh)

	_anchor_b_mesh = MeshInstance3D.new()
	_anchor_b_mesh.mesh = sph
	_anchor_b_mesh.material_override = MaterialLibrary.beam_tether_material
	add_child(_anchor_b_mesh)


func _physics_process(_delta: float) -> void:
	if body_a != null and not is_instance_valid(body_a):
		queue_free()
		return
	if body_b != null and not is_instance_valid(body_b):
		queue_free()
		return

	var pa := body_a.to_global(local_a) if is_instance_valid(body_a) else world_a
	var pb := body_b.to_global(local_b) if is_instance_valid(body_b) else world_b

	var diff := pb - pa
	var dist := diff.length()
	if dist > 0.01:
		_update_visual(pa, pb)
		if dist > rest_length:
			var dir := diff / dist
			var stretch := dist - rest_length
			var ra := body_a as RigidBody3D
			var rb := body_b as RigidBody3D
			var dyn_a := (ra != null and not ra.freeze)
			var dyn_b := (rb != null and not rb.freeze)

			var va := ra.linear_velocity if dyn_a else Vector3.ZERO
			var vb := rb.linear_velocity if dyn_b else Vector3.ZERO
			var rel_v := (vb - va).dot(dir)

			var eff_mass := 100.0
			if dyn_a and dyn_b:
				eff_mass = (ra.mass * rb.mass) / maxf(ra.mass + rb.mass, 1.0)
			elif dyn_a:
				eff_mass = ra.mass
			elif dyn_b:
				eff_mass = rb.mass
			eff_mass = clampf(eff_mass, 12.0, 1200.0)

			var force_mag := maxf(0.0, (stretch * stiffness + rel_v * damping) * eff_mass)
			var force_vec := dir * minf(force_mag, 42000.0)

			if dyn_a:
				ra.sleeping = false
				ra.apply_force(force_vec, pa - ra.global_position)
			if dyn_b:
				rb.sleeping = false
				rb.apply_force(-force_vec, pb - rb.global_position)

			# Extreme cable tension can even snap a structural piece loose!
			if stretch > 4.5:
				if body_a is DestructiblePiece and body_a.is_structural_locked:
					StructuralSystem.detach_piece(body_a, pa, 1.0)
				if body_b is DestructiblePiece and body_b.is_structural_locked:
					StructuralSystem.detach_piece(body_b, pb, 1.0)


func _update_visual(pa: Vector3, pb: Vector3) -> void:
	_anchor_a_mesh.global_position = pa
	_anchor_b_mesh.global_position = pb
	var mid := (pa + pb) * 0.5
	var dist := maxf(pa.distance_to(pb), 0.01)
	_cable_mesh.global_position = mid
	var up := (pb - pa).normalized()
	var ref := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.92 else Vector3.RIGHT
	var x := ref.cross(up).normalized()
	var z := up.cross(x).normalized()
	_cable_mesh.global_transform.basis = Basis(x, up, z) * Basis.from_scale(Vector3(1.0, dist, 1.0))
