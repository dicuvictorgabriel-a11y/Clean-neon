extends Node
## Structural Integrity Graph & Dynamic Collapse Solver (Autoload).
## Builds an automatic 3D adjacency graph for every structure. When pillars, walls,
## or supports are broken or ripped loose, runs BFS connectivity from grounded anchors
## AND evaluates cantilever overhang / load-bearing stress so unsupported upper stories
## organically tilt, shear, and collapse in true rigid-body physics.

const ADJACENCY_MARGIN := 0.14

var _next_structure_id: int = 1
# Dictionary[int, Dictionary] -> { "pieces": Array[DestructiblePiece], "adj": Dictionary[DestructiblePiece, Array] }
var _structures: Dictionary = {}
var _dirty_structures: Dictionary = {} # Set of structure IDs to solve on next physics tick
var _pending_overloads: Array[Dictionary] = []


func _physics_process(delta: float) -> void:
	if not _dirty_structures.is_empty():
		var ids := _dirty_structures.keys()
		_dirty_structures.clear()
		for sid in ids:
			_solve_structure(int(sid))

	# Progressive stress fracture timers for overloaded supports (dramatic creak -> snap!)
	if not _pending_overloads.is_empty():
		var i := _pending_overloads.size() - 1
		while i >= 0:
			var item: Dictionary = _pending_overloads[i]
			item["timer"] = float(item["timer"]) - delta
			if float(item["timer"]) <= 0.0:
				var piece: DestructiblePiece = item["piece"]
				var dmg: float = item["damage"]
				_pending_overloads.remove_at(i)
				if is_instance_valid(piece) and not piece.is_destroyed and piece.is_structural_locked:
					piece.apply_damage(dmg, piece.global_position, Vector3.UP, Vector3.ZERO, false)
			i -= 1


func clear_all() -> void:
	_structures.clear()
	_dirty_structures.clear()
	_pending_overloads.clear()
	_next_structure_id = 1


func begin_structure() -> int:
	var sid := _next_structure_id
	_next_structure_id += 1
	_structures[sid] = {
		"pieces": [],
		"adj": {},
	}
	return sid


func register_piece(piece: DestructiblePiece, structure_id: int, is_anchored: bool) -> void:
	if not _structures.has(structure_id):
		_structures[structure_id] = {"pieces": [], "adj": {}}
	var st: Dictionary = _structures[structure_id]
	st["pieces"].append(piece)
	st["adj"][piece] = []
	piece.structure_id = structure_id
	piece.is_anchored = is_anchored
	piece.lock_to_structure()


func finalize_structure(structure_id: int) -> void:
	if not _structures.has(structure_id):
		return
	var st: Dictionary = _structures[structure_id]
	var pieces: Array = st["pieces"]
	var adj: Dictionary = st["adj"]
	var n := pieces.size()
	if n <= 1:
		return

	# Precompute expanded world AABBs for fast O(N^2) bond detection (structures are 10-80 pieces)
	var boxes: Array[AABB] = []
	boxes.resize(n)
	for i in n:
		var p: DestructiblePiece = pieces[i]
		boxes[i] = p.get_world_aabb().grow(ADJACENCY_MARGIN)

	for i in n:
		var pi: DestructiblePiece = pieces[i]
		var bi: AABB = boxes[i]
		for j in range(i + 1, n):
			if bi.intersects(boxes[j]):
				var pj: DestructiblePiece = pieces[j]
				adj[pi].append(pj)
				adj[pj].append(pi)


func detach_piece(piece: DestructiblePiece, _blast_origin: Vector3 = Vector3.ZERO, _blast_strength: float = 0.0) -> void:
	var sid := piece.structure_id
	if sid < 0 or not _structures.has(sid):
		piece.release_from_structure()
		return

	var st: Dictionary = _structures[sid]
	var adj: Dictionary = st["adj"]
	if adj.has(piece):
		var neighbors: Array = adj[piece]
		for nb in neighbors:
			if is_instance_valid(nb) and adj.has(nb):
				adj[nb].erase(piece)
		adj.erase(piece)
	st["pieces"].erase(piece)
	piece.release_from_structure()
	_dirty_structures[sid] = true


func _solve_structure(structure_id: int) -> void:
	if not _structures.has(structure_id):
		return
	var st: Dictionary = _structures[structure_id]
	var pieces: Array = st["pieces"]
	var adj: Dictionary = st["adj"]

	# Prune freed/destroyed entries
	var clean_pieces: Array = []
	for p in pieces:
		if is_instance_valid(p) and not p.is_destroyed and p.is_structural_locked:
			clean_pieces.append(p)
	st["pieces"] = clean_pieces
	if clean_pieces.is_empty():
		_structures.erase(structure_id)
		return

	# 1. BFS from all anchored foundation pieces
	var visited: Dictionary = {}
	var queue: Array = []
	for p in clean_pieces:
		if p.is_anchored:
			visited[p] = true
			queue.append(p)

	var head := 0
	while head < queue.size():
		var curr: DestructiblePiece = queue[head]
		head += 1
		var nbs: Array = adj.get(curr, [])
		for nb in nbs:
			if is_instance_valid(nb) and not nb.is_destroyed and nb.is_structural_locked and not visited.has(nb):
				visited[nb] = true
				queue.append(nb)

	# 2. Any unvisited piece has LOST ground support -> collapse into live physics!
	var collapsed: Array[DestructiblePiece] = []
	for p in clean_pieces:
		if not visited.has(p):
			collapsed.append(p)

	if not collapsed.is_empty():
		var collapse_center := Vector3.ZERO
		var total_mass := 0.0
		for cp in collapsed:
			collapse_center += cp.global_position
			total_mass += cp.mass
		collapse_center /= float(collapsed.size())

		AudioManager.play_3d("collapse_creak", collapse_center, 2.5, 0.14, 140)
		if total_mass > 1200.0:
			GameManager.request_screen_shake(clampf(total_mass / 9000.0, 0.15, 0.65), collapse_center)
		GameManager.record_collapse_mass(total_mass)

		for cp in collapsed:
			if adj.has(cp):
				for nb in adj[cp]:
					if is_instance_valid(nb) and adj.has(nb):
						adj[nb].erase(cp)
				adj.erase(cp)
			clean_pieces.erase(cp)
			# Small downward + outward tumble kick so severed chunks start falling immediately
			var out := (cp.global_position - collapse_center)
			out.y = -0.6
			cp.release_from_structure(out.normalized() * cp.mass * 0.45)

	# 3. Cantilever Overhang & Load-Bearing Overload Check on remaining connected components
	if clean_pieces.size() >= 3:
		_check_cantilever_overload(clean_pieces, adj)


func _check_cantilever_overload(pieces: Array, adj: Dictionary) -> void:
	# Partition into connected components
	var seen: Dictionary = {}
	for start_p in pieces:
		if seen.has(start_p):
			continue
		var comp: Array[DestructiblePiece] = []
		var anchors: Array[DestructiblePiece] = []
		var q: Array = [start_p]
		seen[start_p] = true
		var h := 0
		while h < q.size():
			var c: DestructiblePiece = q[h]
			h += 1
			comp.append(c)
			if c.is_anchored:
				anchors.append(c)
			for nb in adj.get(c, []):
				if is_instance_valid(nb) and not seen.has(nb) and nb.is_structural_locked:
					seen[nb] = true
					q.append(nb)

		if comp.size() < 4 or anchors.is_empty():
			continue

		# Compute support footprint & capacity vs elevated load
		var upper_mass := 0.0
		var upper_com := Vector3.ZERO
		var anchor_min := Vector3(INF, INF, INF)
		var anchor_max := Vector3(-INF, -INF, -INF)
		var support_capacity := 0.0

		for a in anchors:
			var aabb := a.get_world_aabb()
			anchor_min = anchor_min.min(aabb.position)
			anchor_max = anchor_max.max(aabb.end)
			var spec := MaterialLibrary.get_spec(a.material_type)
			support_capacity += float(spec["bond_strength"]) * 2600.0 * clampf(a.current_health / maxf(a.max_health, 1.0), 0.25, 1.0)

		for p in comp:
			if not p.is_anchored:
				upper_mass += p.mass
				upper_com += p.global_position * p.mass

		if upper_mass < 350.0:
			continue
		upper_com /= upper_mass

		# Horizontal distance from elevated center of mass to anchor bounding box
		var clamped_x := clampf(upper_com.x, anchor_min.x, anchor_max.x)
		var clamped_z := clampf(upper_com.z, anchor_min.z, anchor_max.z)
		var overhang := Vector2(upper_com.x - clamped_x, upper_com.z - clamped_z).length()

		var is_overloaded := (upper_mass > support_capacity * 1.15) or (overhang > 1.55 and upper_mass > 1200.0)
		if is_overloaded:
			# Pick the most stressed anchor (closest to overhang or weakest) and schedule shear snap!
			var weakest: DestructiblePiece = anchors[0]
			var best_score := -INF
			for a in anchors:
				var dist_to_com := Vector2(a.global_position.x - upper_com.x, a.global_position.z - upper_com.z).length()
				var score := dist_to_com - (a.current_health / maxf(a.max_health, 1.0)) * 2.0
				if score > best_score:
					best_score = score
					weakest = a

			var already_queued := false
			for po in _pending_overloads:
				if po["piece"] == weakest:
					already_queued = true
					break
			if not already_queued:
				AudioManager.play_3d("collapse_creak", weakest.global_position, 1.5, 0.1, 180)
				EffectsManager.spawn_impact_burst(weakest.global_position, Vector3.UP, Color(0.65, 0.63, 0.6), false, false, 0.9)
				_pending_overloads.append({
					"piece": weakest,
					"timer": 0.28,
					"damage": weakest.max_health * 0.72
				})


func apply_explosion(
	origin: Vector3,
	radius: float = 7.5,
	impulse_force: float = 2200.0,
	base_damage: float = 175.0,
	color_override: Color = Color(1.0, 0.55, 0.15)
) -> void:
	EffectsManager.spawn_explosion(origin, radius, clampf(radius / 6.5, 0.7, 1.8), color_override)

	var world_node := GameManager.world_root if is_instance_valid(GameManager.world_root) else get_tree().current_scene as Node3D
	if not is_instance_valid(world_node):
		return
	var space := world_node.get_world_3d().direct_space_state
	if space == null:
		return

	var sphere := SphereShape3D.new()
	sphere.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, origin)
	query.collision_mask = 2 | 4 | 8 # Destructibles + Player + Debris
	var results := space.intersect_shape(query, 96)

	for hit in results:
		var body = hit["collider"]
		if not is_instance_valid(body):
			continue
		var target_pos: Vector3 = body.global_position
		var diff := target_pos - origin
		var dist := diff.length()
		if dist > radius:
			continue

		var falloff := clampf(1.0 - (dist / radius), 0.0, 1.0)
		var dmg_falloff := pow(falloff, 1.15)
		var dir := (diff.normalized() if dist > 0.08 else Vector3.UP)
		var blast_dir := (dir + Vector3(0.0, 0.42, 0.0)).normalized()

		if body is DestructiblePiece:
			var dmg := base_damage * dmg_falloff
			var imp := blast_dir * impulse_force * falloff * clampf(body.mass / 350.0, 0.45, 2.6)
			body.apply_damage(dmg, target_pos, -dir, imp, true)
		elif body.has_method("on_explosion_hit"):
			body.on_explosion_hit(origin, base_damage * dmg_falloff, blast_dir * impulse_force * falloff)
		elif body is RigidBody3D:
			body.sleeping = false
			body.apply_central_impulse(blast_dir * impulse_force * 0.25 * falloff)
		elif body is CharacterBody3D and body.has_method("apply_knockback"):
			body.apply_knockback(blast_dir * 12.5 * falloff)
