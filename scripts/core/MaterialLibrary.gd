extends Node
## Procedural PBR Material & Physical Properties Library for Project Aftermath.
## Generates crisp tileable albedo + normal/roughness textures at startup so every
## destructible surface looks tactile with zero external binary asset dependencies.

enum MatType {
	CONCRETE,
	REINFORCED_CONCRETE,
	BRICK,
	WOOD,
	DARK_WOOD,
	GLASS,
	STEEL,
	PAINTED_STEEL_YELLOW,
	PAINTED_STEEL_BLUE,
	EXPLOSIVE_RED,
	PROPANE_BLUE,
	ASPHALT,
	GRASS_GROUND,
	HAZARD_CONCRETE,
	IRON_BALL,
}

# Dictionary[int, Dictionary] of physical properties
var specs: Dictionary = {}
# Dictionary[int, StandardMaterial3D]
var materials: Dictionary = {}
# Dictionary[int, PhysicsMaterial]
var physics_materials: Dictionary = {}
# Prebuilt utility materials
var scorch_material: StandardMaterial3D
var beam_physgun_material: StandardMaterial3D
var beam_tether_material: StandardMaterial3D
var ghost_valid_material: StandardMaterial3D


func _ready() -> void:
	_init_specs()
	_build_all_materials()
	_build_utility_materials()


func _init_specs() -> void:
	specs[MatType.CONCRETE] = {
		"name": "Concrete",
		"density": 2200.0,
		"health": 115.0,
		"bond_strength": 1.35,
		"friction": 0.82,
		"bounce": 0.08,
		"sound": "concrete",
		"debris_color": Color(0.62, 0.63, 0.61),
		"is_glass": false,
		"is_flammable": false,
		"fracture_pieces": 4,
	}
	specs[MatType.REINFORCED_CONCRETE] = {
		"name": "Reinforced Concrete",
		"density": 2500.0,
		"health": 195.0,
		"bond_strength": 2.1,
		"friction": 0.85,
		"bounce": 0.06,
		"sound": "concrete",
		"debris_color": Color(0.47, 0.49, 0.51),
		"is_glass": false,
		"is_flammable": false,
		"fracture_pieces": 4,
	}
	specs[MatType.BRICK] = {
		"name": "Brick Masonry",
		"density": 1850.0,
		"health": 80.0,
		"bond_strength": 1.0,
		"friction": 0.86,
		"bounce": 0.07,
		"sound": "brick",
		"debris_color": Color(0.65, 0.29, 0.21),
		"is_glass": false,
		"is_flammable": false,
		"fracture_pieces": 5,
	}
	specs[MatType.WOOD] = {
		"name": "Timber",
		"density": 650.0,
		"health": 46.0,
		"bond_strength": 0.72,
		"friction": 0.72,
		"bounce": 0.14,
		"sound": "wood",
		"debris_color": Color(0.64, 0.46, 0.27),
		"is_glass": false,
		"is_flammable": true,
		"fracture_pieces": 4,
	}
	specs[MatType.DARK_WOOD] = {
		"name": "Heavy Timber",
		"density": 780.0,
		"health": 62.0,
		"bond_strength": 0.9,
		"friction": 0.75,
		"bounce": 0.12,
		"sound": "wood",
		"debris_color": Color(0.39, 0.26, 0.16),
		"is_glass": false,
		"is_flammable": true,
		"fracture_pieces": 4,
	}
	specs[MatType.GLASS] = {
		"name": "Tempered Glass",
		"density": 2400.0,
		"health": 14.0,
		"bond_strength": 0.35,
		"friction": 0.3,
		"bounce": 0.18,
		"sound": "glass",
		"debris_color": Color(0.72, 0.90, 0.96, 0.65),
		"is_glass": true,
		"is_flammable": false,
		"fracture_pieces": 7,
	}
	specs[MatType.STEEL] = {
		"name": "Structural Steel",
		"density": 3800.0,
		"health": 270.0,
		"bond_strength": 2.8,
		"friction": 0.55,
		"bounce": 0.16,
		"sound": "metal",
		"debris_color": Color(0.34, 0.38, 0.43),
		"is_glass": false,
		"is_flammable": false,
		"fracture_pieces": 3,
	}
	specs[MatType.PAINTED_STEEL_YELLOW] = {
		"name": "Industrial Steel",
		"density": 3400.0,
		"health": 230.0,
		"bond_strength": 2.4,
		"friction": 0.58,
		"bounce": 0.16,
		"sound": "metal",
		"debris_color": Color(0.86, 0.62, 0.14),
		"is_glass": false,
		"is_flammable": false,
		"fracture_pieces": 3,
	}
	specs[MatType.PAINTED_STEEL_BLUE] = {
		"name": "Container Steel",
		"density": 3200.0,
		"health": 210.0,
		"bond_strength": 2.2,
		"friction": 0.58,
		"bounce": 0.15,
		"sound": "metal",
		"debris_color": Color(0.18, 0.39, 0.58),
		"is_glass": false,
		"is_flammable": false,
		"fracture_pieces": 3,
	}
	specs[MatType.EXPLOSIVE_RED] = {
		"name": "Fuel Drum",
		"density": 950.0,
		"health": 26.0,
		"bond_strength": 0.4,
		"friction": 0.65,
		"bounce": 0.15,
		"sound": "metal",
		"debris_color": Color(0.76, 0.15, 0.12),
		"is_glass": false,
		"is_flammable": true,
		"fracture_pieces": 4,
	}
	specs[MatType.PROPANE_BLUE] = {
		"name": "Propane Cylinder",
		"density": 1100.0,
		"health": 22.0,
		"bond_strength": 0.4,
		"friction": 0.55,
		"bounce": 0.22,
		"sound": "metal",
		"debris_color": Color(0.16, 0.54, 0.82),
		"is_glass": false,
		"is_flammable": true,
		"fracture_pieces": 3,
	}
	specs[MatType.ASPHALT] = {
		"name": "Asphalt",
		"density": 2300.0,
		"health": 9999.0,
		"bond_strength": 10.0,
		"friction": 0.92,
		"bounce": 0.04,
		"sound": "concrete",
		"debris_color": Color(0.24, 0.25, 0.27),
		"is_glass": false,
		"is_flammable": false,
		"fracture_pieces": 3,
	}
	specs[MatType.GRASS_GROUND] = {
		"name": "Coastal Earth",
		"density": 1800.0,
		"health": 9999.0,
		"bond_strength": 10.0,
		"friction": 0.9,
		"bounce": 0.02,
		"sound": "concrete",
		"debris_color": Color(0.32, 0.42, 0.26),
		"is_glass": false,
		"is_flammable": false,
		"fracture_pieces": 3,
	}
	specs[MatType.HAZARD_CONCRETE] = {
		"name": "Hazard Concrete",
		"density": 2300.0,
		"health": 150.0,
		"bond_strength": 1.6,
		"friction": 0.85,
		"bounce": 0.06,
		"sound": "concrete",
		"debris_color": Color(0.75, 0.68, 0.28),
		"is_glass": false,
		"is_flammable": false,
		"fracture_pieces": 4,
	}
	specs[MatType.IRON_BALL] = {
		"name": "Wrecking Ball",
		"density": 7400.0,
		"health": 850.0,
		"bond_strength": 4.0,
		"friction": 0.48,
		"bounce": 0.24,
		"sound": "metal",
		"debris_color": Color(0.22, 0.24, 0.27),
		"is_glass": false,
		"is_flammable": false,
		"fracture_pieces": 3,
	}

	for key in specs.keys():
		var pm := PhysicsMaterial.new()
		pm.friction = specs[key]["friction"]
		pm.bounce = specs[key]["bounce"]
		physics_materials[key] = pm


func get_spec(mat_type: int) -> Dictionary:
	return specs.get(mat_type, specs[MatType.CONCRETE])


func get_material(mat_type: int) -> StandardMaterial3D:
	return materials.get(mat_type, materials[MatType.CONCRETE])


func get_physics_material(mat_type: int) -> PhysicsMaterial:
	return physics_materials.get(mat_type, physics_materials[MatType.CONCRETE])


func _build_all_materials() -> void:
	materials[MatType.CONCRETE] = _make_concrete_mat(Color(0.48, 0.50, 0.50), 0.88, 11)
	materials[MatType.REINFORCED_CONCRETE] = _make_concrete_mat(Color(0.35, 0.38, 0.41), 0.82, 29)
	materials[MatType.BRICK] = _make_brick_mat()
	materials[MatType.WOOD] = _make_wood_mat(Color(0.62, 0.43, 0.24), Color(0.42, 0.27, 0.14), 41)
	materials[MatType.DARK_WOOD] = _make_wood_mat(Color(0.36, 0.24, 0.14), Color(0.22, 0.13, 0.07), 53)
	materials[MatType.GLASS] = _make_glass_mat()
	materials[MatType.STEEL] = _make_steel_mat(Color(0.32, 0.36, 0.42), 0.78, 0.36, 67)
	materials[MatType.PAINTED_STEEL_YELLOW] = _make_steel_mat(Color(0.84, 0.58, 0.12), 0.38, 0.42, 71)
	materials[MatType.PAINTED_STEEL_BLUE] = _make_steel_mat(Color(0.16, 0.38, 0.58), 0.42, 0.44, 79)
	materials[MatType.EXPLOSIVE_RED] = _make_drum_mat(Color(0.78, 0.14, 0.10), Color(0.95, 0.76, 0.12))
	materials[MatType.PROPANE_BLUE] = _make_drum_mat(Color(0.14, 0.54, 0.84), Color(0.92, 0.94, 0.96))
	materials[MatType.ASPHALT] = _make_concrete_mat(Color(0.20, 0.21, 0.23), 0.95, 97)
	materials[MatType.GRASS_GROUND] = _make_concrete_mat(Color(0.19, 0.26, 0.20), 0.96, 109)
	materials[MatType.HAZARD_CONCRETE] = _make_hazard_mat()
	materials[MatType.IRON_BALL] = _make_steel_mat(Color(0.18, 0.20, 0.24), 0.88, 0.26, 131)


func _tex_size() -> int:
	return 64 if OS.has_feature("web") else 128


func _make_concrete_mat(base_col: Color, rough: float, seed_val: int) -> StandardMaterial3D:
	var size := _tex_size()
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.08 * (128.0 / float(size))
	noise.fractal_octaves = 3 if OS.has_feature("web") else 4

	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var bump := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var n := noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var speckle := float((x * 37 + y * 91 + seed_val * 13) % 29) / 29.0
			var seam := 1.0
			if x == 0 or y == 0 or x == 64 or y == 64:
				seam = 0.82
			var v := (0.86 + n * 0.22 + (speckle - 0.5) * 0.08) * seam
			var c := Color(
				clampf(base_col.r * v, 0.0, 1.0),
				clampf(base_col.g * v, 0.0, 1.0),
				clampf(base_col.b * v, 0.0, 1.0),
				1.0
			)
			img.set_pixel(x, y, c)
			var h := clampf(n * seam, 0.0, 1.0)
			bump.set_pixel(x, y, Color(h, h, h))

	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.roughness = rough
	mat.metallic = 0.04
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	bump.bump_map_to_normal_map(1.8)
	bump.generate_mipmaps()
	mat.normal_enabled = true
	mat.normal_texture = ImageTexture.create_from_image(bump)
	mat.normal_scale = 0.75
	return mat


func _make_brick_mat() -> StandardMaterial3D:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var bump := Image.create(size, size, false, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed = 202
	noise.frequency = 0.14

	var brick_h := 16
	var brick_w := 32
	var mortar := 2

	for y in size:
		var row := int(y / brick_h)
		var local_y := y % brick_h
		var offset_x := (row % 2) * (brick_w / 2)
		for x in size:
			var shifted_x := (x + offset_x) % size
			var col_idx := int(shifted_x / brick_w)
			var local_x := shifted_x % brick_w
			var is_mortar := local_y < mortar or local_x < mortar
			var n := noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			if is_mortar:
				var m := 0.72 + n * 0.12
				img.set_pixel(x, y, Color(m, m * 0.97, m * 0.91))
				bump.set_pixel(x, y, Color(0.18, 0.18, 0.18))
			else:
				var tint := float(((row * 19 + col_idx * 37) % 11) - 5) * 0.025
				var r := clampf(0.68 + tint + (n - 0.5) * 0.12, 0.0, 1.0)
				var g := clampf(0.30 + tint * 0.5 + (n - 0.5) * 0.08, 0.0, 1.0)
				var b := clampf(0.22 + tint * 0.4 + (n - 0.5) * 0.06, 0.0, 1.0)
				img.set_pixel(x, y, Color(r, g, b))
				var h := 0.72 + n * 0.25
				bump.set_pixel(x, y, Color(h, h, h))

	img.generate_mipmaps()
	bump.bump_map_to_normal_map(2.4)
	bump.generate_mipmaps()

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.normal_enabled = true
	mat.normal_texture = ImageTexture.create_from_image(bump)
	mat.normal_scale = 0.95
	mat.roughness = 0.88
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.55, 0.55, 0.55)
	return mat


func _make_wood_mat(light_col: Color, dark_col: Color, seed_val: int) -> StandardMaterial3D:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var bump := Image.create(size, size, false, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.frequency = 0.06

	for y in size:
		var plank_seam := 0.75 if (y % 32) < 2 else 1.0
		var plank_id := int(y / 32)
		for x in size:
			var n := noise.get_noise_2d(float(x) * 0.22, float(y) * 1.4 + plank_id * 17.0)
			var grain := sin((float(y) * 0.65 + n * 10.0)) * 0.5 + 0.5
			var c := dark_col.lerp(light_col, grain * 0.75 + 0.2) * plank_seam
			c.a = 1.0
			img.set_pixel(x, y, c)
			var h := (0.45 + grain * 0.4) * plank_seam
			bump.set_pixel(x, y, Color(h, h, h))

	img.generate_mipmaps()
	bump.bump_map_to_normal_map(1.6)
	bump.generate_mipmaps()

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.normal_enabled = true
	mat.normal_texture = ImageTexture.create_from_image(bump)
	mat.normal_scale = 0.65
	mat.roughness = 0.76
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
	return mat


func _make_steel_mat(base_col: Color, metal: float, rough: float, seed_val: int) -> StandardMaterial3D:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.frequency = 0.12

	for y in size:
		for x in size:
			var streak := noise.get_noise_2d(float(x) * 0.15, float(y) * 1.2) * 0.1
			var rivet := 1.0
			if (x % 32 == 4 or x % 32 == 28) and (y % 32 == 4 or y % 32 == 28):
				rivet = 0.76
			var v := (0.94 + streak) * rivet
			img.set_pixel(x, y, Color(
				clampf(base_col.r * v, 0.0, 1.0),
				clampf(base_col.g * v, 0.0, 1.0),
				clampf(base_col.b * v, 0.0, 1.0),
				1.0
			))

	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.metallic = metal
	mat.roughness = rough
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
	return mat


func _make_drum_mat(body_col: Color, stripe_col: Color) -> StandardMaterial3D:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		var is_stripe := (y > 48 and y < 78)
		var is_rib := (y == 32 or y == 33 or y == 94 or y == 95)
		for x in size:
			var c := body_col
			if is_stripe:
				var diag := ((x + y) / 10) % 2 == 0
				c = stripe_col if diag else body_col * 0.35
			elif is_rib:
				c = body_col * 0.65
			c.a = 1.0
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.metallic = 0.55
	mat.roughness = 0.38
	return mat


func _make_hazard_mat() -> StandardMaterial3D:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var stripe := ((x + y) / 16) % 2 == 0
			var c := Color(0.86, 0.68, 0.14) if stripe else Color(0.16, 0.17, 0.19)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.roughness = 0.72
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
	return mat


func _make_glass_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.68, 0.87, 0.95, 0.36)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.06
	mat.metallic = 0.12
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.rim_enabled = true
	mat.rim = 0.65
	mat.rim_tint = 0.4
	return mat


func _build_utility_materials() -> void:
	# Radial soft scorch disk
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size * 0.5, size * 0.5)
	for y in size:
		for x in size:
			var dist := Vector2(x, y).distance_to(center) / (size * 0.5)
			var alpha := clampf(pow(maxf(0.0, 1.0 - dist), 1.8) * 0.82, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.05, 0.04, 0.04, alpha))
	scorch_material = StandardMaterial3D.new()
	scorch_material.albedo_texture = ImageTexture.create_from_image(img)
	scorch_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	scorch_material.roughness = 0.98
	scorch_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL

	beam_physgun_material = StandardMaterial3D.new()
	beam_physgun_material.albedo_color = Color(0.25, 0.88, 1.0, 0.85)
	beam_physgun_material.emission_enabled = true
	beam_physgun_material.emission = Color(0.2, 0.85, 1.0)
	beam_physgun_material.emission_energy_multiplier = 3.5
	beam_physgun_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_physgun_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	beam_tether_material = StandardMaterial3D.new()
	beam_tether_material.albedo_color = Color(1.0, 0.75, 0.18, 0.92)
	beam_tether_material.emission_enabled = true
	beam_tether_material.emission = Color(1.0, 0.65, 0.15)
	beam_tether_material.emission_energy_multiplier = 2.4
	beam_tether_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	ghost_valid_material = StandardMaterial3D.new()
	ghost_valid_material.albedo_color = Color(0.22, 0.92, 0.55, 0.35)
	ghost_valid_material.emission_enabled = true
	ghost_valid_material.emission = Color(0.18, 0.88, 0.5)
	ghost_valid_material.emission_energy_multiplier = 1.2
	ghost_valid_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_valid_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
