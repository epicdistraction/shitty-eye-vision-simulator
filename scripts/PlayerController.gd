extends Node3D
class_name PlayerController

signal look_motion(delta_pixels: Vector2, look_speed: float)

@export_range(0.5, 30.0, 0.1) var move_speed: float = 8.5
@export_range(1.0, 5.0, 0.1) var sprint_multiplier: float = 1.75
@export_range(1.0, 40.0, 0.1) var acceleration: float = 12.0
@export_range(0.001, 0.02, 0.0005) var mouse_sensitivity: float = 0.0042
@export_range(10.0, 89.0, 0.5) var pitch_limit_degrees: float = 82.0
@export_range(0.5, 5.0, 0.1) var eye_height: float = 1.7
@export_range(1.0, 30.0, 0.1) var ground_snap_speed: float = 9.0

@onready var camera: Camera3D = %Camera3D

var _terrain = null
var _yaw: float = 0.0
var _pitch: float = 0.0
var _look_accumulator := Vector2.ZERO
var _velocity := Vector3.ZERO
var _pov_enabled: bool = true

func _ready() -> void:
	_yaw = rotation.y
	_pitch = camera.rotation.x
	# Web builds require a user gesture before pointer lock is allowed.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func set_terrain(terrain) -> void:
	_terrain = terrain

func set_pov_enabled(enabled: bool) -> void:
	_pov_enabled = enabled
	if not _pov_enabled:
		_look_accumulator = Vector2.ZERO

func _input(event: InputEvent) -> void:
	if not _pov_enabled:
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look_accumulator += event.relative
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	_apply_look(delta)
	_apply_movement(delta)
	_apply_ground_snap(delta)

	var look_speed: float = _look_accumulator.length() / maxf(delta, 0.0001)
	emit_signal("look_motion", _look_accumulator, look_speed)
	_look_accumulator = Vector2.ZERO

func _apply_look(_delta: float) -> void:
	if _look_accumulator == Vector2.ZERO:
		return

	_yaw -= _look_accumulator.x * mouse_sensitivity
	_pitch = clamp(_pitch - _look_accumulator.y * mouse_sensitivity, deg_to_rad(-pitch_limit_degrees), deg_to_rad(pitch_limit_degrees))
	rotation.y = _yaw
	camera.rotation.x = _pitch

func _apply_movement(delta: float) -> void:
	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var local := Vector3(input_vec.x, 0.0, input_vec.y)
	var direction := (global_transform.basis * local).normalized()

	var speed := move_speed
	if Input.is_action_pressed("sprint"):
		speed *= sprint_multiplier

	var target_vel := direction * speed
	var t: float = clampf(acceleration * delta, 0.0, 1.0)
	_velocity.x = lerp(_velocity.x, target_vel.x, t)
	_velocity.z = lerp(_velocity.z, target_vel.z, t)
	global_position += _velocity * delta

func _apply_ground_snap(delta: float) -> void:
	if _terrain == null:
		return
	var desired_y: float = float(_terrain.get_height_at(global_position.x, global_position.z)) + eye_height
	global_position.y = lerp(global_position.y, desired_y, clampf(ground_snap_speed * delta, 0.0, 1.0))
