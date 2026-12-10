class_name StructureBuilder
extends RefCounted
## Builds the open sandbox compound landmarks and handles GMod-style spawning of
## individual physics props and full destructible prefab structures.

const M = MaterialLibrary.MatType


static func build_sandbox_compound(parent: Node3D) -> void:
	# 1. Central Signal Watchtower (3-story mixed concrete/brick/glass/steel)
	build_watchtower(parent, Vector3(0.0, 0.0, -20.0))

	# 2. Timber & Glass Industrial Warehouse (West)
	build_warehouse(parent, Vector3(-24.0, 0.0, -4.0))

	# 3. Brick Masonry Overpass & Cargo Rig (East)
	build_overpass_bridge(parent, Vector3(24.0, 0.0, -6.0))

	# 4. Fuel Depot & Chain-Reaction Domino Alley (Southeast)
	build_domino_chain_yard(parent, Vector3(17.0, 0.0, 15.0))

	# 5. Elevated Steel Water Tower (Southwest)
	build_water_tower(parent, Vector3(-21.0, 0.0, 17.0))

	# 6. Starter Proving Pad Toys right in front of player spawn
	_build_starter_pad_props(parent, Vector3(0.0, 0.0, 4.0))


static func _add_block(
	parent: Node3D,
	pos: Vector3,
	size: Vector3,
	mat_type: int,
	sid: int = -1,
	anchored: bool = false,
	rot_deg: Vector3 = Vector3.ZERO,
	shape_kind: String = "box",
	health_mult: float = 1.0
) -> DestructiblePiece:
	var p := DestructiblePiece.new()
	p.setup(mat_type, size, shape_kind, anchored, sid, health_mult)
	p.position = pos
	p.rotation_degrees = rot_deg
	parent.add_child(p)
	return p


static func _add_explosive(parent: Node3D, pos: Vector3, kind: int, rot_deg: Vector3 = Vector3.ZERO) -> ExplosiveObject:
	var ex := ExplosiveObject.new()
	ex.setup(kind)
	ex.position = pos
	ex.rotation_degrees = rot_deg
	parent.add_child(ex)
	return ex


static func build_watchtower(parent: Node3D, base: Vector3) -> void:
	var sid := StructuralSystem.begin_structure()
	var w := 6.6
	var half := w * 0.5
	var floor_h := 3.6

	# --- GROUND FLOOR (Y = 0 to 3.6) ---
	# 4 heavy reinforced concrete corner pillars (anchored)
	var corners := [
		Vector3(-half, 0, -half),
		Vector3(half, 0, -half),
		Vector3(-half, 0, half),
		Vector3(half, 0, half),
	]
	for c in corners:
		_add_block(parent, base + c + Vector3(0, floor_h * 0.5, 0), Vector3(0.85, floor_h, 0.85), M.REINFORCED_CONCRETE, sid, true)

	# Brick infill side walls (leave front & back archway open so player can walk inside!)
	_add_block(parent, base + Vector3(-half, 1.55, 0), Vector3(0.45, 3.1, 4.6), M.BRICK, sid, true)
	_add_block(parent, base + Vector3(half, 1.55, 0), Vector3(0.45, 3.1, 4.6), M.BRICK, sid, true)
	# Rear partial brick walls with central window
	_add_block(parent, base + Vector3(-1.7, 1.55, -half), Vector3(2.0, 3.1, 0.45), M.BRICK, sid, true)
	_add_block(parent, base + Vector3(1.7, 1.55, -half), Vector3(2.0, 3.1, 0.45), M.BRICK, sid, true)
	_add_block(parent, base + Vector3(0, 1.8, -half), Vector3(1.5, 2.2, 0.14), M.GLASS, sid, false)

	# --- 2ND FLOOR SLAB (4 modular slabs so partial collapse works!) ---
	var y1 := floor_h + 0.25
	var slab_offsets := [
		Vector3(-1.85, y1, -1.85),
		Vector3(1.85, y1, -1.85),
		Vector3(-1.85, y1, 1.85),
		Vector3(1.85, y1, 1.85),
	]
	for so in slab_offsets:
		_add_block(parent, base + so, Vector3(3.7, 0.5, 3.7), M.CONCRETE, sid, false)

	# --- 2ND FLOOR (Y = 4.1 to 7.5) ---
	var y2_base := y1 + 0.25
	var h2 := 3.3
	for c in corners:
		_add_block(parent, base + c + Vector3(0, y2_base + h2 * 0.5, 0), Vector3(0.75, h2, 0.75), M.CONCRETE, sid, false)

	# Brick lower parapet + wide panoramic glass observation windows on all 4 sides
	var wall_y_low := y2_base + 0.65
	var glass_y := y2_base + 2.15
	_add_block(parent, base + Vector3(0, wall_y_low, half), Vector3(5.6, 1.3, 0.4), M.BRICK, sid, false)
	_add_block(parent, base + Vector3(0, glass_y, half), Vector3(5.6, 1.8, 0.14), M.GLASS, sid, false)
	_add_block(parent, base + Vector3(0, wall_y_low, -half), Vector3(5.6, 1.3, 0.4), M.BRICK, sid, false)
	_add_block(parent, base + Vector3(0, glass_y, -half), Vector3(5.6, 1.8, 0.14), M.GLASS, sid, false)
	_add_block(parent, base + Vector3(-half, wall_y_low, 0), Vector3(0.4, 1.3, 5.6), M.BRICK, sid, false)
	_add_block(parent, base + Vector3(-half, glass_y, 0), Vector3(0.14, 1.8, 5.6), M.GLASS, sid, false)
	_add_block(parent, base + Vector3(half, wall_y_low, 0), Vector3(0.4, 1.3, 5.6), M.BRICK, sid, false)
	_add_block(parent, base + Vector3(half, glass_y, 0), Vector3(0.14, 1.8, 5.6), M.GLASS, sid, false)

	# --- 3RD FLOOR SLAB ---
	var y3_slab := y2_base + h2 + 0.22
	for so in slab_offsets:
		_add_block(parent, base + Vector3(so.x, y3_slab, so.z), Vector3(3.65, 0.44, 3.65), M.CONCRETE, sid, false)

	# --- 3RD FLOOR STEEL CONTROL ROOM & CRANE JIB ---
	var y3_base := y3_slab + 0.22
	var h3 := 2.9
	var c_in := 2.6
	for cx in [-c_in, c_in]:
		for cz in [-c_in, c_in]:
			_add_block(parent, base + Vector3(cx, y3_base + h3 * 0.5, cz), Vector3(0.42, h3, 0.42), M.PAINTED_STEEL_YELLOW, sid, false)

	# Glass control deck walls
	_add_block(parent, base + Vector3(0, y3_base + 1.4, c_in), Vector3(4.6, 2.5, 0.12), M.GLASS, sid, false)
	_add_block(parent, base + Vector3(0, y3_base + 1.4, -c_in), Vector3(4.6, 2.5, 0.12), M.GLASS, sid, false)
	_add_block(parent, base + Vector3(-c_in, y3_base + 1.4, 0), Vector3(0.12, 2.5, 4.6), M.GLASS, sid, false)
	_add_block(parent, base + Vector3(c_in, y3_base + 1.4, 0), Vector3(0.12, 2.5, 4.6), M.GLASS, sid, false)

	# Timber roof & yellow steel signal antenna / crane arm
	var roof_y := y3_base + h3 + 0.2
	_add_block(parent, base + Vector3(-1.4, roof_y, 0), Vector3(2.9, 0.36, 5.8), M.DARK_WOOD, sid, false)
	_add_block(parent, base + Vector3(1.4, roof_y, 0), Vector3(2.9, 0.36, 5.8), M.DARK_WOOD, sid, false)
	_add_block(parent, base + Vector3(0, roof_y + 1.35, 0), Vector3(0.36, 2.4, 0.36), M.PAINTED_STEEL_YELLOW, sid, false)
	_add_block(parent, base + Vector3(1.8, roof_y + 2.35, 0), Vector3(5.2, 0.32, 0.32), M.PAINTED_STEEL_YELLOW, sid, false)

	StructuralSystem.finalize_structure(sid)

	# Explosive barrels & supplies inside ground & 2nd floor for juicy chain collapses
	_add_explosive(parent, base + Vector3(-2.1, 0.6, 1.9), ExplosiveObject.ExplosiveKind.FUEL_BARREL)
	_add_explosive(parent, base + Vector3(2.1, 0.6, 1.9), ExplosiveObject.ExplosiveKind.FUEL_BARREL)
	_add_explosive(parent, base + Vector3(0.0, 0.6, -1.6), ExplosiveObject.ExplosiveKind.PROPANE_TANK)
	_add_explosive(parent, base + Vector3(0.0, y2_base + 0.62, 0.0), ExplosiveObject.ExplosiveKind.FUEL_BARREL)
	_add_block(parent, base + Vector3(-1.4, y2_base + 0.55, -1.2), Vector3(1.0, 1.0, 1.0), M.WOOD)
	_add_block(parent, base + Vector3(1.4, y2_base + 0.55, 1.2), Vector3(1.0, 1.0, 1.0), M.WOOD)


static func build_warehouse(parent: Node3D, base: Vector3) -> void:
	var sid := StructuralSystem.begin_structure()
	var len_z := 12.0
	var wid_x := 8.8
	var h := 4.8

	# Steel perimeter columns (6 columns, anchored)
	for x in [-wid_x * 0.5, wid_x * 0.5]:
		for z in [-len_z * 0.5, 0.0, len_z * 0.5]:
			_add_block(parent, base + Vector3(x, h * 0.5, z), Vector3(0.45, h, 0.45), M.STEEL, sid, true)

	# Timber lower walls + large glass clerestory windows along West/East sides
	for z_seg in [-3.0, 3.0]:
		# West side
		_add_block(parent, base + Vector3(-wid_x * 0.5, 1.2, z_seg), Vector3(0.32, 2.4, 5.4), M.WOOD, sid, true)
		_add_block(parent, base + Vector3(-wid_x * 0.5, 3.55, z_seg), Vector3(0.14, 2.2, 5.4), M.GLASS, sid, false)
		# East side (facing center yard: big glass bays!)
		_add_block(parent, base + Vector3(wid_x * 0.5, 0.9, z_seg), Vector3(0.32, 1.8, 5.4), M.WOOD, sid, true)
		_add_block(parent, base + Vector3(wid_x * 0.5, 3.25, z_seg), Vector3(0.14, 2.8, 5.4), M.GLASS, sid, false)

	# Back wall (North) timber + glass; Front (South) wide open warehouse bay!
	_add_block(parent, base + Vector3(-2.3, 2.3, -len_z * 0.5), Vector3(4.0, 4.6, 0.32), M.WOOD, sid, true)
	_add_block(parent, base + Vector3(2.3, 2.3, -len_z * 0.5), Vector3(4.0, 4.6, 0.32), M.WOOD, sid, true)

	# Steel roof cross-beams
	for z in [-len_z * 0.5, 0.0, len_z * 0.5]:
		_add_block(parent, base + Vector3(0, h + 0.2, z), Vector3(wid_x + 0.5, 0.42, 0.42), M.STEEL, sid, false)

	# Sloped/flat modular timber & skylight roof panels
	for z_seg in [-3.0, 3.0]:
		_add_block(parent, base + Vector3(-2.4, h + 0.55, z_seg), Vector3(4.4, 0.28, 5.8), M.DARK_WOOD, sid, false)
		_add_block(parent, base + Vector3(2.4, h + 0.55, z_seg), Vector3(4.4, 0.28, 5.8), M.DARK_WOOD, sid, false)

	StructuralSystem.finalize_structure(sid)

	# Interior stacked crates & explosive fuel + propane rockets
	for row in 3:
		for col in range(3 - row):
			var cx := -1.8 + float(col) * 1.15 + float(row) * 0.55
			var cy := 0.55 + float(row) * 1.05
			_add_block(parent, base + Vector3(cx, cy, -2.5), Vector3(1.0, 1.0, 1.0), M.WOOD)
	_add_explosive(parent, base + Vector3(1.8, 0.6, -2.0), ExplosiveObject.ExplosiveKind.FUEL_BARREL)
	_add_explosive(parent, base + Vector3(2.5, 0.6, -1.2), ExplosiveObject.ExplosiveKind.PROPANE_TANK)
	_add_explosive(parent, base + Vector3(-1.5, 0.6, 2.6), ExplosiveObject.ExplosiveKind.PROPANE_TANK)
	_add_explosive(parent, base + Vector3(0.8, 0.6, 2.2), ExplosiveObject.ExplosiveKind.FUEL_BARREL)


static func build_overpass_bridge(parent: Node3D, base: Vector3) -> void:
	var sid := StructuralSystem.begin_structure()
	var pier_h := 4.4
	var span_z := 5.2

	# 4 sturdy brick bridge piers (2 North, 2 South)
	for x in [-2.6, 2.6]:
		for z in [-span_z, span_z]:
			_add_block(parent, base + Vector3(x, pier_h * 0.5, z), Vector3(1.15, pier_h, 1.15), M.BRICK, sid, true)
		# Lower brick cross-tie at pier top
	_add_block(parent, base + Vector3(0, pier_h - 0.45, -span_z), Vector3(4.2, 0.9, 0.95), M.BRICK, sid, false)
	_add_block(parent, base + Vector3(0, pier_h - 0.45, span_z), Vector3(4.2, 0.9, 0.95), M.BRICK, sid, false)

	# 3 Concrete bridge deck spans
	var deck_y := pier_h + 0.3
	_add_block(parent, base + Vector3(0, deck_y, -4.6), Vector3(6.6, 0.55, 4.4), M.CONCRETE, sid, false)
	_add_block(parent, base + Vector3(0, deck_y, 0.0), Vector3(6.6, 0.55, 4.8), M.REINFORCED_CONCRETE, sid, false)
	_add_block(parent, base + Vector3(0, deck_y, 4.6), Vector3(6.6, 0.55, 4.4), M.CONCRETE, sid, false)

	# Hazard jersey guardrails along sides of deck
	for z_seg in [-4.0, 0.0, 4.0]:
		_add_block(parent, base + Vector3(-3.0, deck_y + 0.65, z_seg), Vector3(0.45, 0.75, 3.8), M.HAZARD_CONCRETE, sid, false)
		_add_block(parent, base + Vector3(3.0, deck_y + 0.65, z_seg), Vector3(0.45, 0.75, 3.8), M.HAZARD_CONCRETE, sid, false)

	StructuralSystem.finalize_structure(sid)

	# Fuel barrels tucked directly under the bridge piers!
	_add_explosive(parent, base + Vector3(-1.3, 0.6, -4.2), ExplosiveObject.ExplosiveKind.FUEL_BARREL)
	_add_explosive(parent, base + Vector3(1.3, 0.6, -4.2), ExplosiveObject.ExplosiveKind.FUEL_BARREL)
	_add_explosive(parent, base + Vector3(0.0, 0.6, 0.0), ExplosiveObject.ExplosiveKind.PROPANE_TANK)

	# Heavy cargo load & barrels perched on top of the bridge deck
	var top_y := deck_y + 0.35
	_add_block(parent, base + Vector3(0.0, top_y + 0.7, 0.0), Vector3(2.4, 1.4, 4.2), M.PAINTED_STEEL_BLUE)
	_add_block(parent, base + Vector3(0.0, top_y + 2.0, -0.6), Vector3(1.8, 1.1, 2.0), M.WOOD)
	_add_explosive(parent, base + Vector3(0.0, top_y + 2.0, 1.1), ExplosiveObject.ExplosiveKind.FUEL_BARREL)
	_add_explosive(parent, base + Vector3(-1.7, top_y + 0.6, 2.8), ExplosiveObject.ExplosiveKind.FUEL_BARREL)
	_add_explosive(parent, base + Vector3(1.7, top_y + 0.6, -2.8), ExplosiveObject.ExplosiveKind.PROPANE_TANK)


static func build_domino_chain_yard(parent: Node3D, base: Vector3) -> void:
	# Line of 9 free-standing heavy brick/concrete domino slabs!
	for i in 9:
		var z_off := float(i) * 1.45 - 6.0
		var mat := M.BRICK if (i % 2 == 0) else M.CONCRETE
		_add_block(parent, base + Vector3(0.0, 1.6, z_off), Vector3(1.8, 3.2, 0.36), mat, -1, false, Vector3.ZERO, "box", 1.5)

	# At the end of the dominoes: explosive barrel + propane cluster inside a blue steel container frame!
	var end_pos := base + Vector3(0.0, 0.0, 7.6)
	var sid := StructuralSystem.begin_structure()
	_add_block(parent, end_pos + Vector3(-2.4, 1.6, 0.0), Vector3(0.32, 3.2, 5.2), M.PAINTED_STEEL_BLUE, sid, true)
	_add_block(parent, end_pos + Vector3(2.4, 1.6, 0.0), Vector3(0.32, 3.2, 5.2), M.PAINTED_STEEL_BLUE, sid, true)
	_add_block(parent, end_pos + Vector3(0.0, 1.6, 2.5), Vector3(4.6, 3.2, 0.32), M.PAINTED_STEEL_BLUE, sid, true)
	_add_block(parent, end_pos + Vector3(0.0, 3.35, 0.0), Vector3(5.2, 0.32, 5.4), M.PAINTED_STEEL_BLUE, sid, false)
	StructuralSystem.finalize_structure(sid)

	# Explosive barrels inside the container bay
	_add_explosive(parent, end_pos + Vector3(0.0, 0.6, -1.1), ExplosiveObject.ExplosiveKind.FUEL_BARREL)
	_add_explosive(parent, end_pos + Vector3(-0.9, 0.6, 0.1), ExplosiveObject.ExplosiveKind.FUEL_BARREL)
	_add_explosive(parent, end_pos + Vector3(0.9, 0.6, 0.1), ExplosiveObject.ExplosiveKind.FUEL_BARREL)
	_add_explosive(parent, end_pos + Vector3(0.0, 0.6, 1.2), ExplosiveObject.ExplosiveKind.PROPANE_TANK)
	_add_explosive(parent, end_pos + Vector3(0.0, 1.75, 0.1), ExplosiveObject.ExplosiveKind.FUEL_BARREL)


static func build_water_tower(parent: Node3D, base: Vector3) -> void:
	var sid := StructuralSystem.begin_structure()
	var leg_h := 7.2
	var leg_r := 2.1

	# 4 tall steel support legs (anchored)
	for lx in [-leg_r, leg_r]:
		for lz in [-leg_r, leg_r]:
			_add_block(parent, base + Vector3(lx, leg_h * 0.5, lz), Vector3(0.45, leg_h, 0.45), M.STEEL, sid, true)

	# Mid-level horizontal tie beams
	var mid_y := leg_h * 0.5
	_add_block(parent, base + Vector3(0, mid_y, -leg_r), Vector3(leg_r * 2.0, 0.32, 0.32), M.STEEL, sid, false)
	_add_block(parent, base + Vector3(0, mid_y, leg_r), Vector3(leg_r * 2.0, 0.32, 0.32), M.STEEL, sid, false)
	_add_block(parent, base + Vector3(-leg_r, mid_y, 0), Vector3(0.32, 0.32, leg_r * 2.0), M.STEEL, sid, false)
	_add_block(parent, base + Vector3(leg_r, mid_y, 0), Vector3(0.32, 0.32, leg_r * 2.0), M.STEEL, sid, false)

	# Platform slab & massive elevated industrial tank
	var plat_y := leg_h + 0.25
	_add_block(parent, base + Vector3(0, plat_y, 0), Vector3(5.4, 0.5, 5.4), M.REINFORCED_CONCRETE, sid, false)

	var tank_y := plat_y + 2.15
	# Modular tank walls + heavy steel core + cap
	_add_block(parent, base + Vector3(0, tank_y, 0), Vector3(4.2, 3.8, 4.2), M.PAINTED_STEEL_YELLOW, sid, false, Vector3.ZERO, "cylinder")
	_add_block(parent, base + Vector3(0, tank_y + 2.1, 0), Vector3(4.6, 0.4, 4.6), M.STEEL, sid, false, Vector3.ZERO, "cylinder")

	StructuralSystem.finalize_structure(sid)

	# Explosive barrels at leg bases
	_add_explosive(parent, base + Vector3(1.5, 0.6, -1.5), ExplosiveObject.ExplosiveKind.FUEL_BARREL)
	_add_explosive(parent, base + Vector3(-1.5, 0.6, 1.5), ExplosiveObject.ExplosiveKind.PROPANE_TANK)


static func _build_starter_pad_props(parent: Node3D, base: Vector3) -> void:
	# Small destructible brick + glass test wall on the right of the starter pad
	var sid := StructuralSystem.begin_structure()
	_add_block(parent, base + Vector3(5.2, 1.1, 0.0), Vector3(1.4, 2.2, 0.42), M.BRICK, sid, true)
	_add_block(parent, base + Vector3(8.2, 1.1, 0.0), Vector3(1.4, 2.2, 0.42), M.BRICK, sid, true)
	_add_block(parent, base + Vector3(6.7, 1.1, 0.0), Vector3(1.6, 2.0, 0.14), M.GLASS, sid, false)
	_add_block(parent, base + Vector3(6.7, 2.45, 0.0), Vector3(4.6, 0.5, 0.55), M.CONCRETE, sid, false)
	StructuralSystem.finalize_structure(sid)

	# Heavy cast-iron wrecking ball ready to grab with PhysGun or tether!
	_add_block(parent, base + Vector3(-5.2, 0.85, 1.2), Vector3(1.45, 1.45, 1.45), M.IRON_BALL, -1, false, Vector3.ZERO, "sphere")

	# Wooden crate pyramid on the left
	_add_block(parent, base + Vector3(-3.2, 0.52, -1.0), Vector3(1.0, 1.0, 1.0), M.WOOD)
	_add_block(parent, base + Vector3(-2.1, 0.52, -1.0), Vector3(1.0, 1.0, 1.0), M.WOOD)
	_add_block(parent, base + Vector3(-2.65, 1.55, -1.0), Vector3(1.0, 1.0, 1.0), M.WOOD)

	# Starter explosive barrels & propane rocket
	_add_explosive(parent, base + Vector3(2.4, 0.6, -1.2), ExplosiveObject.ExplosiveKind.FUEL_BARREL)
	_add_explosive(parent, base + Vector3(3.3, 0.6, -0.6), ExplosiveObject.ExplosiveKind.FUEL_BARREL)
	_add_explosive(parent, base + Vector3(0.2, 0.6, -2.0), ExplosiveObject.ExplosiveKind.PROPANE_TANK)


# --- GMOD-STYLE SPAWN MENU CATALOG & FACTORY ---

static func get_spawn_catalog() -> Array[Dictionary]:
	return [
		# Category: Explosives
		{"id": "fuel_barrel", "name": "Fuel Barrel", "cat": "Explosives", "desc": "Chain-reacting explosive drum", "color": Color(0.92, 0.28, 0.22)},
		{"id": "propane_tank", "name": "Propane Rocket", "cat": "Explosives", "desc": "Ruptures & rockets wildly on hit!", "color": Color(0.24, 0.68, 0.96)},
		{"id": "barrel_pyramid", "name": "Barrel Pyramid (6x)", "cat": "Explosives", "desc": "Stacked chain-reaction cluster", "color": Color(1.0, 0.52, 0.18)},
		# Category: Props
		{"id": "wood_crate", "name": "Wooden Crate", "cat": "Props", "desc": "Light splintering supply crate", "color": Color(0.76, 0.56, 0.34)},
		{"id": "concrete_barrier", "name": "Jersey Barrier", "cat": "Props", "desc": "Heavy hazard concrete block", "color": Color(0.86, 0.72, 0.24)},
		{"id": "wrecking_ball", "name": "Wrecking Ball", "cat": "Props", "desc": "Dense iron demolition sphere", "color": Color(0.45, 0.5, 0.58)},
		{"id": "glass_pane", "name": "Glass Wall", "cat": "Props", "desc": "Shatterable tempered glass sheet", "color": Color(0.62, 0.88, 0.98)},
		{"id": "steel_beam", "name": "Steel I-Beam", "cat": "Props", "desc": "Long structural girder", "color": Color(0.54, 0.6, 0.68)},
		# Category: Prefab Structures
		{"id": "mini_tower", "name": "Brick Pillar Tower", "cat": "Structures", "desc": "2-story collapsible masonry tower", "color": Color(0.82, 0.42, 0.32)},
		{"id": "glass_pavilion", "name": "Glass & Wood Cabin", "cat": "Structures", "desc": "Shatterable timber glasshouse", "color": Color(0.55, 0.82, 0.72)},
		{"id": "domino_line", "name": "Domino Line (7x)", "cat": "Structures", "desc": "Toppling concrete slabs", "color": Color(0.72, 0.74, 0.78)},
		{"id": "concrete_arch", "name": "Concrete Archway", "cat": "Structures", "desc": "Spanning structural arch", "color": Color(0.65, 0.67, 0.70)},
	]


static func spawn_catalog_item(item_id: String, pos: Vector3, yaw_rad: float, parent: Node3D) -> Node3D:
	var rot_deg := Vector3(0.0, rad_to_deg(yaw_rad), 0.0)
	match item_id:
		"fuel_barrel":
			return _add_explosive(parent, pos + Vector3(0, 0.6, 0), ExplosiveObject.ExplosiveKind.FUEL_BARREL, rot_deg)
		"propane_tank":
			return _add_explosive(parent, pos + Vector3(0, 0.58, 0), ExplosiveObject.ExplosiveKind.PROPANE_TANK, rot_deg)
		"barrel_pyramid":
			var b := Basis(Vector3.UP, yaw_rad)
			var first: Node3D = null
			var offsets := [
				Vector3(-0.85, 0.6, 0), Vector3(0.0, 0.6, 0), Vector3(0.85, 0.6, 0),
				Vector3(-0.42, 1.74, 0), Vector3(0.42, 1.74, 0),
				Vector3(0.0, 2.88, 0)
			]
			for off in offsets:
				var e := _add_explosive(parent, pos + b * off, ExplosiveObject.ExplosiveKind.FUEL_BARREL, rot_deg)
				if first == null:
					first = e
			return first
		"wood_crate":
			return _add_block(parent, pos + Vector3(0, 0.55, 0), Vector3(1.05, 1.05, 1.05), M.WOOD, -1, false, rot_deg)
		"concrete_barrier":
			return _add_block(parent, pos + Vector3(0, 0.58, 0), Vector3(2.4, 1.1, 0.75), M.HAZARD_CONCRETE, -1, false, rot_deg)
		"wrecking_ball":
			return _add_block(parent, pos + Vector3(0, 0.8, 0), Vector3(1.4, 1.4, 1.4), M.IRON_BALL, -1, false, rot_deg, "sphere")
		"glass_pane":
			return _add_block(parent, pos + Vector3(0, 1.25, 0), Vector3(2.6, 2.4, 0.14), M.GLASS, -1, false, rot_deg)
		"steel_beam":
			return _add_block(parent, pos + Vector3(0, 0.3, 0), Vector3(4.8, 0.42, 0.42), M.PAINTED_STEEL_YELLOW, -1, false, rot_deg)
		"mini_tower":
			return _spawn_prefab_mini_tower(parent, pos, yaw_rad)
		"glass_pavilion":
			return _spawn_prefab_glass_pavilion(parent, pos, yaw_rad)
		"domino_line":
			var b2 := Basis(Vector3.UP, yaw_rad)
			var first_d: Node3D = null
			for i in 7:
				var d := _add_block(parent, pos + b2 * Vector3(0, 1.45, -float(i) * 1.35), Vector3(1.6, 2.8, 0.34), M.BRICK if i % 2 == 0 else M.CONCRETE, -1, false, rot_deg)
				if first_d == null:
					first_d = d
			return first_d
		"concrete_arch":
			return _spawn_prefab_arch(parent, pos, yaw_rad)
	return null


static func _spawn_prefab_mini_tower(parent: Node3D, base: Vector3, yaw_rad: float) -> Node3D:
	var sid := StructuralSystem.begin_structure()
	var b := Basis(Vector3.UP, yaw_rad)
	var rdeg := Vector3(0, rad_to_deg(yaw_rad), 0)
	var first: Node3D = null
	var half := 1.65
	# Ground floor pillars
	for lx in [-half, half]:
		for lz in [-half, half]:
			var p := _add_block(parent, base + b * Vector3(lx, 1.4, lz), Vector3(0.65, 2.8, 0.65), M.BRICK, sid, true, rdeg)
			if first == null:
				first = p
	# Mid slab
	_add_block(parent, base + b * Vector3(0, 3.02, 0), Vector3(4.1, 0.44, 4.1), M.CONCRETE, sid, false, rdeg)
	# 2nd floor pillars + glass
	for lx in [-half, half]:
		for lz in [-half, half]:
			_add_block(parent, base + b * Vector3(lx, 4.55, lz), Vector3(0.55, 2.6, 0.55), M.BRICK, sid, false, rdeg)
	_add_block(parent, base + b * Vector3(0, 4.55, half), Vector3(2.6, 2.3, 0.14), M.GLASS, sid, false, rdeg)
	_add_block(parent, base + b * Vector3(0, 4.55, -half), Vector3(2.6, 2.3, 0.14), M.GLASS, sid, false, rdeg)
	# Roof slab
	_add_block(parent, base + b * Vector3(0, 6.08, 0), Vector3(4.2, 0.44, 4.2), M.DARK_WOOD, sid, false, rdeg)
	StructuralSystem.finalize_structure(sid)
	return first


static func _spawn_prefab_glass_pavilion(parent: Node3D, base: Vector3, yaw_rad: float) -> Node3D:
	var sid := StructuralSystem.begin_structure()
	var b := Basis(Vector3.UP, yaw_rad)
	var rdeg := Vector3(0, rad_to_deg(yaw_rad), 0)
	var first := _add_block(parent, base + b * Vector3(-2.1, 1.5, -2.1), Vector3(0.38, 3.0, 0.38), M.DARK_WOOD, sid, true, rdeg)
	_add_block(parent, base + b * Vector3(2.1, 1.5, -2.1), Vector3(0.38, 3.0, 0.38), M.DARK_WOOD, sid, true, rdeg)
	_add_block(parent, base + b * Vector3(-2.1, 1.5, 2.1), Vector3(0.38, 3.0, 0.38), M.DARK_WOOD, sid, true, rdeg)
	_add_block(parent, base + b * Vector3(2.1, 1.5, 2.1), Vector3(0.38, 3.0, 0.38), M.DARK_WOOD, sid, true, rdeg)
	_add_block(parent, base + b * Vector3(0, 1.5, -2.1), Vector3(3.8, 2.8, 0.14), M.GLASS, sid, false, rdeg)
	_add_block(parent, base + b * Vector3(0, 1.5, 2.1), Vector3(3.8, 2.8, 0.14), M.GLASS, sid, false, rdeg)
	_add_block(parent, base + b * Vector3(-2.1, 1.5, 0), Vector3(0.14, 2.8, 3.8), M.GLASS, sid, false, rdeg)
	_add_block(parent, base + b * Vector3(2.1, 1.5, 0), Vector3(0.14, 2.8, 3.8), M.GLASS, sid, false, rdeg)
	_add_block(parent, base + b * Vector3(0, 3.2, 0), Vector3(4.8, 0.38, 4.8), M.WOOD, sid, false, rdeg)
	StructuralSystem.finalize_structure(sid)
	return first


static func _spawn_prefab_arch(parent: Node3D, base: Vector3, yaw_rad: float) -> Node3D:
	var sid := StructuralSystem.begin_structure()
	var b := Basis(Vector3.UP, yaw_rad)
	var rdeg := Vector3(0, rad_to_deg(yaw_rad), 0)
	var first := _add_block(parent, base + b * Vector3(-2.1, 1.7, 0), Vector3(0.9, 3.4, 1.2), M.CONCRETE, sid, true, rdeg)
	_add_block(parent, base + b * Vector3(2.1, 1.7, 0), Vector3(0.9, 3.4, 1.2), M.CONCRETE, sid, true, rdeg)
	_add_block(parent, base + b * Vector3(0, 3.75, 0), Vector3(5.6, 0.7, 1.3), M.REINFORCED_CONCRETE, sid, false, rdeg)
	StructuralSystem.finalize_structure(sid)
	return first
