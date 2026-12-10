extends Node
## Global state manager for Project Aftermath.
## Tracks game mode, slow-motion time dilation, graphics quality, touch controls,
## lighting presets, and sandbox destruction statistics.

signal slow_motion_changed(enabled: bool, scale: float)
signal quality_changed(level: int)
signal lighting_preset_changed(preset: int)
signal touch_controls_changed(enabled: bool)
signal stats_updated(blocks_destroyed: int, mass_collapsed_tons: float, explosions: int)
signal screen_shake_requested(trauma: float, origin: Vector3)
signal notification_requested(text: String, color: Color)
signal world_reset_requested()
signal clear_debris_requested()

enum QualityLevel { LOW_MOBILE = 0, MEDIUM = 1, HIGH = 2 }
enum LightingPreset { GOLDEN_HOUR = 0, OVERCAST_STORM = 1, NIGHT_NEON = 2 }

const SLOW_MO_SCALE := 0.25

var is_playing: bool = false
var is_paused: bool = false
var is_spawn_menu_open: bool = false

var slow_motion_enabled: bool = false
var quality_level: int = QualityLevel.HIGH
var lighting_preset: int = LightingPreset.GOLDEN_HOUR
var touch_controls_enabled: bool = false

var mouse_sensitivity: float = 0.0022
var touch_sensitivity: float = 0.0045
var master_volume: float = 0.85

# Destruction stats
var blocks_destroyed: int = 0
var mass_collapsed_kg: float = 0.0
var explosions_triggered: int = 0

# Dynamic container node in the current sandbox world for spawned entities/VFX/debris
var world_root: Node3D = null
var dynamic_root: Node3D = null
var debris_root: Node3D = null
var effects_root: Node3D = null
var player_node: Node3D = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var is_mobile_web := OS.has_feature("web_android") or OS.has_feature("web_ios")
	var is_native_mobile := OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	touch_controls_enabled = DisplayServer.is_touchscreen_available() or is_mobile_web or is_native_mobile
	if is_mobile_web or is_native_mobile:
		quality_level = QualityLevel.LOW_MOBILE
	elif OS.has_feature("web"):
		quality_level = QualityLevel.MEDIUM
	else:
		quality_level = QualityLevel.HIGH


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not touch_controls_enabled:
		set_touch_controls(true)


func set_world_containers(world: Node3D, dyn: Node3D, deb: Node3D, fx: Node3D) -> void:
	world_root = world
	dynamic_root = dyn
	debris_root = deb
	effects_root = fx


func get_max_debris_count() -> int:
	match quality_level:
		QualityLevel.LOW_MOBILE:
			return 75
		QualityLevel.MEDIUM:
			return 130
		_:
			return 200


func get_particle_multiplier() -> float:
	match quality_level:
		QualityLevel.LOW_MOBILE:
			return 0.55
		QualityLevel.MEDIUM:
			return 0.8
		_:
			return 1.0


func toggle_slow_motion() -> void:
	set_slow_motion(not slow_motion_enabled)


func set_slow_motion(enabled: bool) -> void:
	if slow_motion_enabled == enabled:
		return
	slow_motion_enabled = enabled
	var target_scale := SLOW_MO_SCALE if enabled else 1.0
	Engine.time_scale = target_scale
	slow_motion_changed.emit(enabled, target_scale)
	if enabled:
		notify("SLOW MOTION  0.25x", Color(0.45, 0.85, 1.0))
	else:
		notify("REAL TIME  1.0x", Color(0.85, 0.9, 0.95))


func set_quality(level: int) -> void:
	quality_level = clampi(level, QualityLevel.LOW_MOBILE, QualityLevel.HIGH)
	quality_changed.emit(quality_level)
	var names := ["Mobile / Performance", "Balanced", "Ultra / High"]
	notify("Graphics: " + names[quality_level], Color(0.95, 0.82, 0.4))


func cycle_lighting_preset() -> void:
	set_lighting_preset((lighting_preset + 1) % 3)


func set_lighting_preset(preset: int) -> void:
	lighting_preset = clampi(preset, 0, 2)
	lighting_preset_changed.emit(lighting_preset)
	var names := ["Golden Hour", "Storm Overcast", "Midnight Floodlights"]
	notify("Lighting: " + names[lighting_preset], Color(1.0, 0.78, 0.42))


func set_touch_controls(enabled: bool) -> void:
	touch_controls_enabled = enabled
	touch_controls_changed.emit(enabled)
	update_mouse_mode()


func update_mouse_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not is_playing or is_paused or is_spawn_menu_open or touch_controls_enabled:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func record_block_destroyed(mass_kg: float) -> void:
	blocks_destroyed += 1
	mass_collapsed_kg += maxf(mass_kg, 0.0)
	stats_updated.emit(blocks_destroyed, mass_collapsed_kg / 1000.0, explosions_triggered)


func record_collapse_mass(mass_kg: float) -> void:
	mass_collapsed_kg += maxf(mass_kg, 0.0)
	stats_updated.emit(blocks_destroyed, mass_collapsed_kg / 1000.0, explosions_triggered)


func record_explosion() -> void:
	explosions_triggered += 1
	stats_updated.emit(blocks_destroyed, mass_collapsed_kg / 1000.0, explosions_triggered)


func reset_stats() -> void:
	blocks_destroyed = 0
	mass_collapsed_kg = 0.0
	explosions_triggered = 0
	stats_updated.emit(0, 0.0, 0)


func request_screen_shake(trauma: float, origin: Vector3) -> void:
	screen_shake_requested.emit(trauma, origin)


func notify(text: String, color: Color = Color(0.95, 0.95, 0.95)) -> void:
	notification_requested.emit(text, color)


func request_world_reset() -> void:
	set_slow_motion(false)
	reset_stats()
	world_reset_requested.emit()


func request_clear_debris() -> void:
	clear_debris_requested.emit()
