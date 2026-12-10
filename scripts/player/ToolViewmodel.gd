class_name ToolViewmodel
extends Node3D
## Procedural 3D first-person tool/weapon viewmodel with walk bob,
## recoil kickback, sledgehammer swing arc, and swap animations.

var _tool_meshes: Array[Node3D] = []
var _active_idx: int = 0
var _muzzle_marker: Node3D

var _base_pos := Vector3(0.32, -0.26, -0.52)
var _bob_time: float = 0.0
var _recoil: float = 0.0
var _swing_t: float = 0.0
var _swap_offset: float = 0.0
var _sway := Vector2.ZERO


func _ready() -> void:
	position = _base_pos
	_muzzle_marker = Node3D.new()
	_muzzle_marker.position = Vector3(0.0, 0.04, -0.55)
	add_child(_muzzle_marker)
	_build_all_tools()
	set_tool(0)


func get_muzzle_world_position() -> Vector3:
	return _muzzle_marker.global_position


func set_tool(idx: int) -> void:
	_active_idx = clampi(idx, 0, _tool_meshes.size() - 1)
	for i in _tool_meshes.size():
		_tool_meshes[i].visible = (i == _active_idx)
	_swap_offset = -0.32


func trigger_recoil(strength: float = 1.0) -> void:
	_recoil = clampf(_recoil + strength * 0.14, 0.0, 0.28)


func trigger_swing() -> void:
	_swing_t = 1.0


func add_sway(delta_look: Vector2) -> void:
	_sway = (_sway + delta_look * 0.08).clamp(Vector2(-0.08, -0.06), Vector2(0.08, 0.06))


func update_motion(delta: float, move_speed: float, on_floor: bool) -> void:
	if on_floor and move_speed > 0.35:
		_bob_time += delta * clampf(move_speed * 1.45, 5.0, 13.0)
	else:
		_bob_time += delta * 1.2

	var bob_x := cos(_bob_time) * (0.016 if (on_floor and move_speed > 0.35) else 0.003)
	var bob_y := absf(sin(_bob_time)) * (0.018 if (on_floor and move_speed > 0.35) else 0.003)

	_recoil = lerpf(_recoil, 0.0, minf(delta * 12.0, 1.0))
	_swap_offset = lerpf(_swap_offset, 0.0, minf(delta * 14.0, 1.0))
	_sway = _sway.lerp(Vector2.ZERO, minf(delta * 10.0, 1.0))

	var swing_rot := Vector3.ZERO
	var swing_pos := Vector3.ZERO
	if _swing_t > 0.0:
		_swing_t = maxf(0.0, _swing_t - delta * 3.6)
		var arc := sin(_swing_t * PI)
		swing_rot = Vector3(-arc * 1.35, arc * 0.45, arc * 0.65)
		swing_pos = Vector3(-arc * 0.24, -arc * 0.08, -arc * 0.22)

	position = _base_pos + Vector3(bob_x - _sway.x, -bob_y + _swap_offset + _sway.y, _recoil) + swing_pos
	rotation = Vector3(_recoil * 1.4, -_sway.x * 1.4, _sway.x * 0.9) + swing_rot


func _make_part(size: Vector3, pos: Vector3, col: Color, metallic: float = 0.35, rough: float = 0.45, emissive: bool = false, shape: String = "box", rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if shape == "cylinder":
		var c := CylinderMesh.new()
		c.top_radius = size.x * 0.5
		c.bottom_radius = size.x * 0.5
		c.height = size.y
		c.radial_segments = 12
		mi.mesh = c
	elif shape == "sphere":
		var s := SphereMesh.new()
		s.radius = size.x * 0.5
		s.height = size.x
		mi.mesh = s
	else:
		var b := BoxMesh.new()
		b.size = size
		mi.mesh = b

	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.metallic = metallic
	mat.roughness = rough
	if emissive:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 4.2
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_all_tools() -> void:
	# 0: Physics Gun (Cyan Gravity Beam Emitter)
	var t0 := Node3D.new()
	t0.add_child(_make_part(Vector3(0.11, 0.12, 0.48), Vector3(0, 0, -0.1), Color(0.18, 0.21, 0.26), 0.7, 0.35))
	t0.add_child(_make_part(Vector3(0.06, 0.06, 0.24), Vector3(0, 0.02, -0.38), Color(0.22, 0.88, 1.0), 0.2, 0.2, true))
	t0.add_child(_make_part(Vector3(0.03, 0.03, 0.26), Vector3(-0.07, 0.04, -0.4), Color(0.32, 0.36, 0.42), 0.8, 0.3))
	t0.add_child(_make_part(Vector3(0.03, 0.03, 0.26), Vector3(0.07, 0.04, -0.4), Color(0.32, 0.36, 0.42), 0.8, 0.3))
	t0.add_child(_make_part(Vector3(0.03, 0.03, 0.26), Vector3(0.0, -0.05, -0.4), Color(0.32, 0.36, 0.42), 0.8, 0.3))
	add_child(t0)
	_tool_meshes.append(t0)

	# 1: Demolition Sledgehammer
	var t1 := Node3D.new()
	t1.add_child(_make_part(Vector3(0.045, 0.68, 0.045), Vector3(0.05, -0.04, -0.18), Color(0.56, 0.38, 0.21), 0.05, 0.8, false, "cylinder", Vector3(-18, 0, 12)))
	t1.add_child(_make_part(Vector3(0.26, 0.13, 0.14), Vector3(0.0, 0.26, -0.28), Color(0.28, 0.31, 0.36), 0.85, 0.35, false, "box", Vector3(-18, 0, 12)))
	t1.add_child(_make_part(Vector3(0.28, 0.04, 0.15), Vector3(0.0, 0.26, -0.28), Color(0.92, 0.56, 0.12), 0.4, 0.45, false, "box", Vector3(-18, 0, 12)))
	add_child(t1)
	_tool_meshes.append(t1)

	# 2: Breaching Shotgun
	var t2 := Node3D.new()
	t2.add_child(_make_part(Vector3(0.075, 0.10, 0.40), Vector3(0, 0.0, 0.0), Color(0.16, 0.17, 0.19), 0.65, 0.42))
	t2.add_child(_make_part(Vector3(0.045, 0.58, 0.045), Vector3(0, 0.035, -0.38), Color(0.25, 0.27, 0.31), 0.85, 0.28, false, "cylinder", Vector3(90, 0, 0)))
	t2.add_child(_make_part(Vector3(0.055, 0.20, 0.055), Vector3(0, -0.025, -0.34), Color(0.54, 0.34, 0.18), 0.1, 0.72, false, "cylinder", Vector3(90, 0, 0)))
	add_child(t2)
	_tool_meshes.append(t2)

	# 3: C4 Remote Detonator + Charge
	var t3 := Node3D.new()
	t3.add_child(_make_part(Vector3(0.16, 0.10, 0.22), Vector3(0.0, -0.02, -0.12), Color(0.25, 0.28, 0.24), 0.2, 0.72))
	t3.add_child(_make_part(Vector3(0.06, 0.11, 0.23), Vector3(0.0, -0.02, -0.12), Color(0.84, 0.66, 0.18), 0.3, 0.55))
	t3.add_child(_make_part(Vector3(0.035, 0.035, 0.035), Vector3(0.05, 0.04, -0.16), Color(1.0, 0.15, 0.12), 0.1, 0.2, true, "sphere"))
	add_child(t3)
	_tool_meshes.append(t3)

	# 4: Rocket Launcher (RPG)
	var t4 := Node3D.new()
	t4.add_child(_make_part(Vector3(0.14, 0.86, 0.14), Vector3(0.04, 0.04, -0.18), Color(0.28, 0.33, 0.24), 0.55, 0.52, false, "cylinder", Vector3(90, 0, 0)))
	t4.add_child(_make_part(Vector3(0.16, 0.12, 0.16), Vector3(0.04, 0.04, -0.58), Color(0.82, 0.18, 0.12), 0.4, 0.45, false, "cylinder", Vector3(90, 0, 0)))
	t4.add_child(_make_part(Vector3(0.17, 0.06, 0.17), Vector3(0.04, 0.04, -0.45), Color(0.92, 0.72, 0.15), 0.4, 0.45, false, "cylinder", Vector3(90, 0, 0)))
	add_child(t4)
	_tool_meshes.append(t4)

	# 5: Tether / Cable Gun
	var t5 := Node3D.new()
	t5.add_child(_make_part(Vector3(0.09, 0.11, 0.42), Vector3(0, 0, -0.12), Color(0.86, 0.56, 0.14), 0.55, 0.38))
	t5.add_child(_make_part(Vector3(0.07, 0.22, 0.07), Vector3(0, 0.02, -0.38), Color(1.0, 0.74, 0.18), 0.3, 0.25, true, "cylinder", Vector3(90, 0, 0)))
	add_child(t5)
	_tool_meshes.append(t5)

	# 6: Vortex Singularity Bomb
	var t6 := Node3D.new()
	t6.add_child(_make_part(Vector3(0.15, 0.15, 0.15), Vector3(0.0, 0.0, -0.18), Color(0.58, 0.28, 1.0), 0.3, 0.15, true, "sphere"))
	t6.add_child(_make_part(Vector3(0.21, 0.03, 0.21), Vector3(0.0, 0.0, -0.18), Color(0.22, 0.24, 0.30), 0.85, 0.25, false, "cylinder", Vector3(25, 0, 35)))
	add_child(t6)
	_tool_meshes.append(t6)
