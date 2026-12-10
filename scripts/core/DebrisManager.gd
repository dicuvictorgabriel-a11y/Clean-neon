extends Node
## Debris Lifecycle, Fracture Subdivision & Performance Budget Manager.
## Converts shattered structural blocks into physically simulated tumbling chunks
## while enforcing a smooth frame-rate budget across desktop and mobile.

var _debris_list: Array[RigidBody3D] = []
var _shrinking: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 9001
	GameManager.clear_debris_requested.connect(clear_all_debris)


func _process(delta: float) -> void:
	var i := _shrinking.size() - 1
	while i >= 0:
		var item: Dictionary = _shrinking[i]
		var body: RigidBody3D = item["body"]
		if not is_instance_valid(body):
			_shrinking.remove_at(i)
			i -= 1
			continue
		item["t"] = float(item["t"]) + delta
		var u := clampf(float(item["t"]) / 0.45, 0.0, 1.0)
		var vis: Node3D = item["vis"]
		if is_instance_valid(vis):
			vis.scale = Vector3.ONE * maxf(0.01, 1.0 - u)
		if u >= 1.0:
			body.queue_free()
			_shrinking.remove_at(i)
		i -= 1


func get_debris_count() -> int:
	# Prune invalid refs lazily
	var i := _debris_list.size() - 1
	while i >= 0:
		if not is_instance_valid(_debris_list[i]):
			_debris_list.remove_at(i)
		i -= 1
	return _debris_list.size()


func spawn_fracture_chunks(
	world_xform: Transform3D,
	box_size: Vector3,
	mat_type: int,
	base_velocity: Vector3,
	blast_origin: Vector3,
	blast_strength: float
) -> void:
	var parent: Node3D = GameManager.debris_root if is_instance_valid(GameManager.debris_root) else get_tree().current_scene as Node3D
	if not is_instance_valid(parent):
		return

	var spec := MaterialLibrary.get_spec(mat_type)
	var is_glass: bool = spec["is_glass"]
	var desired_count: int = int(spec["fracture_pieces"])
	var budget := GameManager.get_max_debris_count()
	if GameManager.quality_level == GameManager.QualityLevel.LOW_MOBILE:
		desired_count = maxi(2, desired_count - 2)

	# Subdivide along the two largest dimensions of the fractured box
	var dims := [
		{"axis": 0, "len": box_size.x},
		{"axis": 1, "len": box_size.y},
		{"axis": 2, "len": box_size.z},
	]
	dims.sort_custom(func(a, b): return a["len"] > b["len"])
	var splits := Vector3i(1, 1, 1)
	splits[dims[0]["axis"]] = 2
	if desired_count >= 4 and dims[1]["len"] > 0.35:
		splits[dims[1]["axis"]] = 2
	if is_glass and dims[0]["len"] > 1.0:
		splits[dims[0]["axis"]] = 3

	var sub_size := Vector3(
		box_size.x / float(splits.x),
		box_size.y / float(splits.y),
		box_size.z / float(splits.z)
	)
	var mat := MaterialLibrary.get_material(mat_type)
	var phys_mat := MaterialLibrary.get_physics_material(mat_type)
	var density: float = spec["density"]

	var spawned := 0
	for ix in splits.x:
		for iy in splits.y:
			for iz in splits.z:
				if spawned >= desired_count:
					break
				spawned += 1

				var local_offset := Vector3(
					(float(ix) + 0.5) / float(splits.x) - 0.5,
					(float(iy) + 0.5) / float(splits.y) - 0.5,
					(float(iz) + 0.5) / float(splits.z) - 0.5
				) * box_size

				var jitter_scale := Vector3(
					_rng.randf_range(0.76, 0.94),
					_rng.randf_range(0.76, 0.94),
					_rng.randf_range(0.76, 0.94)
				)
				var chunk_size := (sub_size * jitter_scale).clamp(Vector3(0.12, 0.10, 0.12), Vector3(1.6, 1.6, 1.6))

				var chunk := RigidBody3D.new()
				chunk.collision_layer = 8 # Layer 4: Debris
				chunk.collision_mask = 1 | 2 | 8 # World + Destructibles + Debris (doesn't snag player feet)
				chunk.physics_material_override = phys_mat
				chunk.can_sleep = true
				chunk.linear_damp = 0.25
				chunk.angular_damp = 0.35
				var vol := chunk_size.x * chunk_size.y * chunk_size.z
				chunk.mass = clampf(vol * density * 0.45, 2.5, 420.0)

				var col := CollisionShape3D.new()
				var shape := BoxShape3D.new()
				shape.size = chunk_size
				col.shape = shape
				chunk.add_child(col)

				var mi := MeshInstance3D.new()
				var mesh := BoxMesh.new()
				mesh.size = chunk_size
				mi.mesh = mesh
				mi.material_override = mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if is_glass else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				chunk.add_child(mi)
				chunk.set_meta("visual_mesh", mi)
				chunk.set_meta("is_debris", true)

				parent.add_child(chunk)
				chunk.global_transform = Transform3D(world_xform.basis, world_xform * local_offset)

				var out_dir := (chunk.global_position - blast_origin)
				if out_dir.length_squared() < 0.04:
					out_dir = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.3, 1.2), _rng.randf_range(-1, 1))
				out_dir = out_dir.normalized()

				var kick := out_dir * _rng.randf_range(2.2, 6.5) * clampf(blast_strength, 0.5, 2.8)
				kick.y += _rng.randf_range(1.2, 4.0)
				chunk.linear_velocity = base_velocity + kick
				chunk.angular_velocity = Vector3(
					_rng.randf_range(-8.0, 8.0),
					_rng.randf_range(-8.0, 8.0),
					_rng.randf_range(-8.0, 8.0)
				)
				_debris_list.append(chunk)

	_enforce_budget(budget)


func register_debris(body: RigidBody3D) -> void:
	_debris_list.append(body)
	_enforce_budget(GameManager.get_max_debris_count())


func _enforce_budget(budget: int) -> void:
	while _debris_list.size() > budget:
		# Prefer recycling the oldest sleeping chunk first
		var victim_idx := 0
		for i in mini(_debris_list.size(), 24):
			var cand: RigidBody3D = _debris_list[i]
			if not is_instance_valid(cand):
				victim_idx = i
				break
			if cand.sleeping:
				victim_idx = i
				break
		var victim: RigidBody3D = _debris_list[victim_idx]
		_debris_list.remove_at(victim_idx)
		if is_instance_valid(victim):
			victim.collision_layer = 0
			victim.collision_mask = 0
			victim.freeze = true
			var vis: Node3D = victim.get_meta("visual_mesh", null)
			_shrinking.append({"body": victim, "vis": vis, "t": 0.0})


func clear_all_debris() -> void:
	for b in _debris_list:
		if is_instance_valid(b):
			b.queue_free()
	_debris_list.clear()
	for s in _shrinking:
		var b2: RigidBody3D = s["body"]
		if is_instance_valid(b2):
			b2.queue_free()
	_shrinking.clear()
	GameManager.notify("Debris Cleared", Color(0.75, 0.9, 1.0))
