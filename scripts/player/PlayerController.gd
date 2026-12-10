class_name PlayerController
extends CharacterBody3D
## First-Person Sandbox Player Controller with desktop & mobile landscape controls,
## trauma-based explosion camera shake, rigid-body interaction, and tool integration.

const WALK_SPEED := 7.2
const SPRINT_SPEED := 12.2
const CROUCH_SPEED := 4.0
const JUMP_VELOCITY := 6.8
const GRAVITY := 14.5

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var viewmodel: ToolViewmodel = $Head/Camera3D/ToolViewmodel
@onready var tool_system: ToolSystem = $ToolSystem

var yaw: float = 0.0
var pitch: float = 0.0
var _trauma: float = 0.0
var _shake_time: float = 0.0
var _head_base_y: float = 1.62
var _crouch_lerp: float = 0.0

# Mobile touch input state
var _mobile_move := Vector2.ZERO
var _mobile_sprint: bool = false
var _mobile_jump_queued: bool = false


func _ready() -> void:
	collision_layer = 4 # Layer 3: Player
	collision_mask = 1 | 2 # Collide with WorldStatic + Destructibles (walk smoothly over tiny Debris!)
	GameManager.player_node = self
	GameManager.screen_shake_requested.connect(_on_screen_shake)
	tool_system.setup(self, camera, viewmodel)
	yaw = rotation.y


func reset_spawn(pos: Vector3, look_yaw: float = 0.0) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	yaw = look_yaw
	pitch = -0.06
	rotation.y = yaw
	head.rotation.x = pitch
	_trauma = 0.0
	tool_system.clear_world_gadgets()


func set_mobile_move(move_vec: Vector2, sprint: bool) -> void:
	_mobile_move = move_vec
	_mobile_sprint = sprint


func add_look_delta(delta_xy: Vector2, is_touch: bool = false) -> void:
	var sens := GameManager.touch_sensitivity if is_touch else GameManager.mouse_sensitivity
	yaw -= delta_xy.x * sens
	pitch = clampf(pitch - delta_xy.y * sens, deg_to_rad(-84.0), deg_to_rad(84.0))
	rotation.y = yaw
	head.rotation.x = pitch
	if is_instance_valid(viewmodel):
		viewmodel.add_sway(delta_xy * (0.008 if is_touch else 0.005))


func trigger_mobile_jump() -> void:
	_mobile_jump_queued = true


func apply_knockback(impulse_vel: Vector3) -> void:
	velocity += impulse_vel


func _on_screen_shake(trauma_amt: float, origin: Vector3) -> void:
	var dist := global_position.distance_to(origin)
	var atten := clampf(1.0 - (dist / 42.0), 0.12, 1.0)
	_trauma = minf(_trauma + trauma_amt * atten, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if not GameManager.is_playing or GameManager.is_paused or GameManager.is_spawn_menu_open:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		add_look_delta(event.relative, false)

	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			if is_instance_valid(tool_system.held_body):
				tool_system.adjust_hold_distance(1.1)
			else:
				tool_system.cycle_tool(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			if is_instance_valid(tool_system.held_body):
				tool_system.adjust_hold_distance(-1.1)
			else:
				tool_system.cycle_tool(1)
		elif event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if event.pressed:
				tool_system.trigger_primary_pressed()
			else:
				tool_system.trigger_primary_released()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			tool_system.trigger_secondary_pressed()

	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_7:
			tool_system.select_tool(event.keycode - KEY_1)
		elif event.is_action_pressed("freeze_object"):
			tool_system.toggle_freeze_held()
		elif event.is_action_pressed("slow_motion"):
			GameManager.toggle_slow_motion()


func _physics_process(delta: float) -> void:
	if not GameManager.is_playing or GameManager.is_paused:
		return

	# Gravity
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	# Jump
	var want_jump := (not GameManager.is_spawn_menu_open and Input.is_action_just_pressed("jump")) or _mobile_jump_queued
	_mobile_jump_queued = false
	if want_jump and is_on_floor():
		velocity.y = JUMP_VELOCITY

	# Crouch
	var crouching := (not GameManager.is_spawn_menu_open and Input.is_action_pressed("crouch"))
	_crouch_lerp = lerpf(_crouch_lerp, 1.0 if crouching else 0.0, minf(delta * 12.0, 1.0))

	# Movement input (merge desktop WASD + mobile joystick)
	var input_dir := Vector2.ZERO
	if not GameManager.is_spawn_menu_open:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	if _mobile_move.length_squared() > 0.01:
		input_dir = _mobile_move

	var sprinting := ((not GameManager.is_spawn_menu_open and Input.is_action_pressed("sprint")) or _mobile_sprint) and not crouching
	var speed := CROUCH_SPEED if crouching else (SPRINT_SPEED if sprinting else WALK_SPEED)

	var move_dir := (global_transform.basis * Vector3(input_dir.x, 0.0, input_dir.y))
	if move_dir.length_squared() > 1.0:
		move_dir = move_dir.normalized()

	var accel := 14.0 if is_on_floor() else 4.5
	velocity.x = lerpf(velocity.x, move_dir.x * speed, minf(delta * accel, 1.0))
	velocity.z = lerpf(velocity.z, move_dir.z * speed, minf(delta * accel, 1.0))

	# Rotate held prop with R key
	if not GameManager.is_spawn_menu_open and Input.is_action_pressed("rotate_object"):
		tool_system.rotate_held(1.0)

	move_and_slide()

	# Push light/medium loose physics props smoothly when walking into them
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider is RigidBody3D and not collider.freeze:
			var push_dir := -col.get_normal()
			push_dir.y = 0.08
			if collider.mass < 350.0:
				collider.sleeping = false
				collider.apply_central_impulse(push_dir.normalized() * clampf(velocity.length() * 6.5, 4.0, 55.0))

	# Safety respawn if player somehow falls into ocean/void
	if global_position.y < -12.0:
		global_position = Vector3(0.0, 2.0, 18.0)
		velocity = Vector3.ZERO

	# Head position + Trauma Camera Shake
	var target_y := lerpf(_head_base_y, 1.02, _crouch_lerp)
	_shake_time += delta * 42.0
	var shake := _trauma * _trauma
	_trauma = maxf(0.0, _trauma - delta * 1.45)

	head.position = Vector3(
		sin(_shake_time * 1.3) * 0.14 * shake,
		target_y + cos(_shake_time * 1.7) * 0.14 * shake,
		0.0
	)
	camera.rotation = Vector3(
		sin(_shake_time * 2.1) * 0.055 * shake,
		cos(_shake_time * 1.9) * 0.045 * shake,
		sin(_shake_time * 1.5) * 0.075 * shake
	)

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if is_instance_valid(viewmodel):
		viewmodel.update_motion(delta, horiz_speed, is_on_floor())
