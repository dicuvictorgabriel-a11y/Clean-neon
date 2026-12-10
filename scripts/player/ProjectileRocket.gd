class_name ProjectileRocket
extends Node3D
## High-velocity RPG demolition rocket with swept collision, glowing exhaust,
## and massive concussive detonation.

var velocity: Vector3 = Vector3.ZERO
var acceleration: float = 22.0
var max_speed: float = 54.0
var lifetime: float = 6.0
var blast_radius: float = 8.4
var blast_force: float = 2850.0
var blast_damage: float = 235.0
var _smoke_timer: float = 0.0
var _exploded: bool = false


func setup(start_pos: Vector3, dir: Vector3) -> void:
	global_position = start_pos
	var d := dir.normalized()
	velocity = d * 24.0
	look_at(start_pos + d, Vector3.UP)
	_build_visual()


func _build_visual() -> void:
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.06
	cyl.bottom_radius = 0.075
	cyl.height = 0.52
	cyl.radial_segments = 10
	body.mesh = cyl
	body.rotation_degrees.x = 90.0
	body.material_override = MaterialLibrary.get_material(MaterialLibrary.MatType.STEEL)
	add_child(body)

	var warhead := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.005
	cone.bottom_radius = 0.085
	cone.height = 0.24
	warhead.mesh = cone
	warhead.rotation_degrees.x = 90.0
	warhead.position = Vector3(0, 0, -0.34)
	warhead.material_override = MaterialLibrary.get_material(MaterialLibrary.MatType.EXPLOSIVE_RED)
	add_child(warhead)

	var flame := MeshInstance3D.new()
	var fmesh := SphereMesh.new()
	fmesh.radius = 0.11
	fmesh.height = 0.28
	flame.mesh = fmesh
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.85, 0.35)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.55, 0.12)
	fmat.emission_energy_multiplier = 7.5
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.material_override = fmat
	flame.position = Vector3(0, 0, 0.34)
	add_child(flame)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.65, 0.2)
	light.light_energy = 5.0
	light.omni_range = 7.5
	light.position = Vector3(0, 0, 0.3)
	add_child(light)


func _physics_process(delta: float) -> void:
	if _exploded:
		return
	lifetime -= delta
	if lifetime <= 0.0:
		_detonate(global_position)
		return

	var dir := velocity.normalized()
	var spd := minf(velocity.length() + acceleration * delta, max_speed)
	velocity = dir * spd + Vector3(0, -1.6 * delta, 0) # Slight realistic gravity arc

	var next_pos := global_position + velocity * delta
	var space := get_world_3d().direct_space_state
	if space:
		var q := PhysicsRayQueryParameters3D.create(global_position, next_pos, 1 | 2 | 8)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			_detonate(hit["position"] + hit["normal"] * 0.15)
			return

	global_position = next_pos
	if velocity.length_squared() > 0.1:
		look_at(global_position + velocity, Vector3.UP)

	_smoke_timer += delta
	if _smoke_timer >= 0.025:
		_smoke_timer = 0.0
		EffectsManager.spawn_impact_burst(global_position - dir * 0.35, -dir, Color(0.82, 0.80, 0.76), false, false, 0.42)


func _detonate(pos: Vector3) -> void:
	if _exploded:
		return
	_exploded = true
	queue_free()
	StructuralSystem.apply_explosion(pos, blast_radius, blast_force, blast_damage)
