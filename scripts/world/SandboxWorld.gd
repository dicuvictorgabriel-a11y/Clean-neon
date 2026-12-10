class_name SandboxWorld
extends Node3D
## Open Coastal Industrial Proving Grounds Environment for Project Aftermath.
## Manages procedural sky, 3 dynamic lighting presets, yard floodlights,
## static terrain/seawall/ocean, title orbit camera, and instant structure rebuilds.

var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var sky_mat: ProceduralSkyMaterial
var yard_lights: Array[OmniLight3D] = []
var lamp_mats: Array[StandardMaterial3D] = []

var static_root: Node3D
var dynamic_root: Node3D
var debris_root: Node3D
var effects_root: Node3D

var title_camera: Camera3D
var _orbit_angle: float = 0.55


func _ready() -> void:
	static_root = Node3D.new()
	static_root.name = "StaticEnvironment"
	add_child(static_root)

	dynamic_root = Node3D.new()
	dynamic_root.name = "DynamicStructures"
	add_child(dynamic_root)

	debris_root = Node3D.new()
	debris_root.name = "DebrisContainer"
	add_child(debris_root)

	effects_root = Node3D.new()
	effects_root.name = "EffectsContainer"
	add_child(effects_root)

	GameManager.set_world_containers(self, dynamic_root, debris_root, effects_root)
	GameManager.lighting_preset_changed.connect(apply_lighting_preset)
	GameManager.quality_changed.connect(_on_quality_changed)

	_build_sky_and_sun()
	_build_static_environment()
	_build_title_camera()
	apply_lighting_preset(GameManager.lighting_preset)
	_on_quality_changed(GameManager.quality_level)
	rebuild_structures()


func _process(delta: float) -> void:
	if is_instance_valid(title_camera) and title_camera.current:
		_orbit_angle += delta * 0.14
		var r := 34.0
		title_camera.global_position = Vector3(cos(_orbit_angle) * r, 15.5 + sin(_orbit_angle * 0.6) * 2.5, sin(_orbit_angle) * r - 4.0)
		title_camera.look_at(Vector3(0.0, 4.5, -6.0), Vector3.UP)


func set_title_camera_active(active: bool) -> void:
	if is_instance_valid(title_camera):
		title_camera.current = active


func rebuild_structures() -> void:
	StructuralSystem.clear_all()
	DebrisManager.clear_all_debris()
	EffectsManager.clear_all()
	for child in dynamic_root.get_children():
		child.queue_free()

	# Defer one frame if children existed, or build directly into fresh container
	var fresh := Node3D.new()
	fresh.name = "DynamicStructures"
	dynamic_root.name = "DynamicStructures_Old"
	dynamic_root.queue_free()
	dynamic_root = fresh
	add_child(dynamic_root)
	GameManager.dynamic_root = dynamic_root

	StructureBuilder.build_sandbox_compound(dynamic_root)


func _build_title_camera() -> void:
	title_camera = Camera3D.new()
	title_camera.fov = 62.0
	title_camera.far = 360.0
	add_child(title_camera)
	title_camera.global_position = Vector3(28.0, 16.0, 26.0)
	title_camera.look_at(Vector3(0.0, 4.5, -6.0), Vector3.UP)
	title_camera.current = true


func _build_sky_and_sun() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.glow_enabled = true
	env.glow_intensity = 0.58
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.25
	env.fog_enabled = true
	env.fog_density = 0.0028
	env.fog_sky_affect = 0.32
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_max_distance = 115.0
	sun_light.shadow_bias = 0.04
	sun_light.shadow_normal_bias = 1.2
	add_child(sun_light)


func apply_lighting_preset(preset: int) -> void:
	var env := world_env.environment
	var night_lamps_energy := 0.0
	match preset:
		GameManager.LightingPreset.GOLDEN_HOUR:
			sky_mat.sky_top_color = Color(0.14, 0.34, 0.64)
			sky_mat.sky_horizon_color = Color(0.92, 0.60, 0.36)
			sky_mat.ground_bottom_color = Color(0.10, 0.13, 0.16)
			sky_mat.ground_horizon_color = Color(0.68, 0.48, 0.34)
			sky_mat.sun_angle_max = 26.0
			sun_light.rotation_degrees = Vector3(-24.0, -38.0, 0.0)
			sun_light.light_color = Color(1.0, 0.84, 0.64)
			sun_light.light_energy = 1.22
			env.ambient_light_energy = 0.54
			env.fog_light_color = Color(0.76, 0.62, 0.48)
			env.fog_density = 0.0024
			night_lamps_energy = 0.0
		GameManager.LightingPreset.OVERCAST_STORM:
			sky_mat.sky_top_color = Color(0.16, 0.21, 0.28)
			sky_mat.sky_horizon_color = Color(0.40, 0.46, 0.53)
			sky_mat.ground_bottom_color = Color(0.08, 0.10, 0.13)
			sky_mat.ground_horizon_color = Color(0.30, 0.36, 0.42)
			sun_light.rotation_degrees = Vector3(-48.0, 22.0, 0.0)
			sun_light.light_color = Color(0.74, 0.82, 0.92)
			sun_light.light_energy = 0.95
			env.ambient_light_energy = 0.65
			env.fog_light_color = Color(0.40, 0.46, 0.52)
			env.fog_density = 0.0052
			night_lamps_energy = 3.2
		GameManager.LightingPreset.NIGHT_NEON:
			sky_mat.sky_top_color = Color(0.02, 0.04, 0.10)
			sky_mat.sky_horizon_color = Color(0.07, 0.12, 0.22)
			sky_mat.ground_bottom_color = Color(0.01, 0.02, 0.04)
			sky_mat.ground_horizon_color = Color(0.05, 0.09, 0.16)
			sun_light.rotation_degrees = Vector3(-34.0, 145.0, 0.0)
			sun_light.light_color = Color(0.38, 0.54, 0.88)
			sun_light.light_energy = 0.42
			env.ambient_light_energy = 0.36
			env.fog_light_color = Color(0.06, 0.10, 0.18)
			env.fog_density = 0.0042
			night_lamps_energy = 10.5

	for l in yard_lights:
		if is_instance_valid(l):
			l.light_energy = night_lamps_energy
			l.visible = night_lamps_energy > 0.2
	for m in lamp_mats:
		m.emission_energy_multiplier = 6.5 if night_lamps_energy > 2.0 else 0.8


func _on_quality_changed(level: int) -> void:
	if not is_instance_valid(sun_light):
		return
	var vp := get_viewport()
	var is_web := OS.has_feature("web")
	match level:
		GameManager.QualityLevel.LOW_MOBILE:
			sun_light.shadow_enabled = true
			sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun_light.directional_shadow_max_distance = 62.0
			world_env.environment.glow_enabled = false
			if is_instance_valid(vp):
				vp.msaa_3d = Viewport.MSAA_DISABLED
				vp.scaling_3d_scale = 0.72 if is_web else 0.85
		GameManager.QualityLevel.MEDIUM:
			sun_light.shadow_enabled = true
			sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if is_web else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun_light.directional_shadow_max_distance = 85.0 if is_web else 100.0
			world_env.environment.glow_enabled = not is_web
			if is_instance_valid(vp):
				vp.msaa_3d = Viewport.MSAA_DISABLED if is_web else Viewport.MSAA_2X
				vp.scaling_3d_scale = 0.85 if is_web else 1.0
		_:
			sun_light.shadow_enabled = true
			sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			sun_light.directional_shadow_max_distance = 130.0
			world_env.environment.glow_enabled = true
			if is_instance_valid(vp):
				vp.msaa_3d = Viewport.MSAA_2X
				vp.scaling_3d_scale = 1.0


func _add_static_box(pos: Vector3, size: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	sb.add_child(col)

	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	sb.add_child(mi)

	sb.position = pos
	sb.rotation_degrees = rot_deg
	static_root.add_child(sb)
	return sb


func _build_static_environment() -> void:
	# 1. Main Industrial Yard Asphalt Ground Slab (120m x 120m, top at Y = 0.0)
	_add_static_box(Vector3(0.0, -0.5, 0.0), Vector3(120.0, 1.0, 120.0), MaterialLibrary.get_material(MaterialLibrary.MatType.ASPHALT))

	# 2. Central Concrete Proving Pad visual inlay (slightly raised 0.015m)
	var pad_mesh := MeshInstance3D.new()
	var pad_box := BoxMesh.new()
	pad_box.size = Vector3(22.0, 0.03, 18.0)
	pad_mesh.mesh = pad_box
	pad_mesh.material_override = MaterialLibrary.get_material(MaterialLibrary.MatType.CONCRETE)
	pad_mesh.position = Vector3(0.0, 0.01, 4.0)
	static_root.add_child(pad_mesh)

	# Hazard perimeter trim around proving pad
	var haz_mat := MaterialLibrary.get_material(MaterialLibrary.MatType.HAZARD_CONCRETE)
	for z_edge in [-5.1, 13.1]:
		var strip := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(22.6, 0.04, 0.35)
		strip.mesh = bm
		strip.material_override = haz_mat
		strip.position = Vector3(0.0, 0.015, z_edge)
		static_root.add_child(strip)
	for x_edge in [-11.15, 11.15]:
		var strip2 := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(0.35, 0.04, 18.6)
		strip2.mesh = bm2
		strip2.material_override = haz_mat
		strip2.position = Vector3(x_edge, 0.015, 4.0)
		static_root.add_child(strip2)

	# 3. Coastal Concrete Seawall Perimeter (keeps vehicles/debris/player in the 116m compound)
	var wall_mat := MaterialLibrary.get_material(MaterialLibrary.MatType.REINFORCED_CONCRETE)
	_add_static_box(Vector3(0.0, 1.2, -59.0), Vector3(120.0, 2.6, 2.0), wall_mat)
	_add_static_box(Vector3(0.0, 1.2, 59.0), Vector3(120.0, 2.6, 2.0), wall_mat)
	_add_static_box(Vector3(-59.0, 1.2, 0.0), Vector3(2.0, 2.6, 120.0), wall_mat)
	_add_static_box(Vector3(59.0, 1.2, 0.0), Vector3(2.0, 2.6, 120.0), wall_mat)

	# 4. Reflective Ocean Horizon surrounding the industrial island
	var ocean := MeshInstance3D.new()
	var oplane := PlaneMesh.new()
	oplane.size = Vector2(720.0, 720.0)
	ocean.mesh = oplane
	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color(0.08, 0.21, 0.32)
	omat.roughness = 0.14
	omat.metallic = 0.32
	ocean.material_override = omat
	ocean.position = Vector3(0.0, -2.4, 0.0)
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	static_root.add_child(ocean)

	# 5. Distant Coastal Mountain Peaks & Headlands for natural horizon depth
	var peak_mat := StandardMaterial3D.new()
	peak_mat.albedo_color = Color(0.18, 0.23, 0.24)
	peak_mat.roughness = 0.96
	var peaks := [
		{"pos": Vector3(-135, 3, -155), "r": 64.0, "h": 28.0},
		{"pos": Vector3(-75, 1, -185), "r": 58.0, "h": 22.0},
		{"pos": Vector3(85, 4, -175), "r": 70.0, "h": 32.0},
		{"pos": Vector3(150, 2, -120), "r": 60.0, "h": 24.0},
		{"pos": Vector3(-165, 2, 55), "r": 66.0, "h": 24.0},
		{"pos": Vector3(165, 3, 45), "r": 62.0, "h": 26.0},
	]
	for pk in peaks:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = float(pk["r"]) * 0.14
		cm.bottom_radius = float(pk["r"])
		cm.height = float(pk["h"])
		cm.radial_segments = 7
		mi.mesh = cm
		mi.material_override = peak_mat
		mi.position = pk["pos"]
		mi.scale = Vector3(1.25, 1.0, 0.85)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		static_root.add_child(mi)

	# 6. Tall Yard Floodlight Towers (brighten automatically in Storm & Midnight presets!)
	var pole_positions := [
		Vector3(-14.0, 0.0, -14.0),
		Vector3(14.0, 0.0, -14.0),
		Vector3(-15.0, 0.0, 14.0),
		Vector3(15.0, 0.0, 14.0),
	]
	var steel_mat := MaterialLibrary.get_material(MaterialLibrary.MatType.STEEL)
	for pp in pole_positions:
		_add_static_box(pp + Vector3(0, 6.0, 0), Vector3(0.32, 12.0, 0.32), steel_mat)
		var head := MeshInstance3D.new()
		var hbox := BoxMesh.new()
		hbox.size = Vector3(1.1, 0.32, 0.65)
		head.mesh = hbox
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color(1.0, 0.88, 0.65)
		lmat.emission_enabled = true
		lmat.emission = Color(1.0, 0.78, 0.42)
		lmat.emission_energy_multiplier = 2.0
		head.material_override = lmat
		head.position = pp + Vector3(0, 12.0, 0)
		static_root.add_child(head)
		lamp_mats.append(lmat)

		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.82, 0.52)
		light.light_energy = 1.0
		light.omni_range = 36.0
		light.shadow_enabled = false
		light.position = pp + Vector3(0, 11.4, 0)
		static_root.add_child(light)
		yard_lights.append(light)
