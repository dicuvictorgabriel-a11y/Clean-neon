class_name C4Charge
extends Node3D
## Sticky remote-detonated C4 demolition pack.
## Stays attached to static OR moving/falling destructible surfaces and
## detonates in a crisp staggered sequence when triggered.

var attached_body: Node3D = null
var local_offset: Transform3D = Transform3D.IDENTITY
var blast_radius: float = 8.6
var blast_force: float = 2900.0
var blast_damage: float = 250.0

var _led_mat: StandardMaterial3D
var _blink_timer: float = 0.0
var _detonate_countdown: float = -1.0
var _detonated: bool = false


func setup(hit_pos: Vector3, hit_normal: Vector3, target_body: Node3D = null) -> void:
	_build_visual()
	var n := hit_normal.normalized()
	var up := Vector3.UP if absf(n.dot(Vector3.UP)) < 0.92 else Vector3.FORWARD
	var x := up.cross(n).normalized()
	var z := n.cross(x).normalized()
	var b := Basis(x, n, z)
	global_transform = Transform3D(b, hit_pos + n * 0.06)

	if is_instance_valid(target_body):
		attached_body = target_body
		local_offset = target_body.global_transform.affine_inverse() * global_transform

	AudioManager.play_3d("c4_plant", hit_pos, 0.0, 0.06, 20)


func _build_visual() -> void:
	var pack := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.28, 0.10, 0.20)
	pack.mesh = box
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.24, 0.27, 0.24)
	pmat.roughness = 0.72
	pack.material_override = pmat
	add_child(pack)

	var strap := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(0.10, 0.11, 0.21)
	strap.mesh = sbox
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.75, 0.62, 0.22)
	smat.roughness = 0.6
	strap.material_override = smat
	add_child(strap)

	var led := MeshInstance3D.new()
	var lmesh := SphereMesh.new()
	lmesh.radius = 0.036
	lmesh.height = 0.072
	led.mesh = lmesh
	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = Color(1.0, 0.15, 0.12)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(1.0, 0.12, 0.08)
	_led_mat.emission_energy_multiplier = 5.5
	_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	led.material_override = _led_mat
	led.position = Vector3(0.08, 0.06, 0.0)
	add_child(led)


func trigger_detonate(delay: float = 0.0) -> void:
	if _detonated:
		return
	if delay <= 0.005:
		_detonate_now()
	else:
		_detonate_countdown = delay


func _physics_process(delta: float) -> void:
	if _detonated:
		return
	if attached_body != null:
		if is_instance_valid(attached_body):
			global_transform = attached_body.global_transform * local_offset
		else:
			attached_body = null

	_blink_timer += delta
	var period := 0.12 if _detonate_countdown >= 0.0 else 0.75
	var on := fmod(_blink_timer, period) < period * 0.45
	if _led_mat:
		_led_mat.emission_energy_multiplier = 7.5 if on else 0.4

	if _detonate_countdown >= 0.0:
		_detonate_countdown -= delta
		if _detonate_countdown <= 0.0:
			_detonate_now()


func _detonate_now() -> void:
	if _detonated:
		return
	_detonated = true
	var pos := global_position
	queue_free()
	StructuralSystem.apply_explosion(pos, blast_radius, blast_force, blast_damage)
