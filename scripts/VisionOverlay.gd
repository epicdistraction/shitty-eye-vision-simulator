extends CanvasLayer
class_name VisionOverlay

const FLOATER_SYSTEM_SCRIPT := preload("res://scripts/FloaterSystem.gd")
const HAZE_SYSTEM_SCRIPT := preload("res://scripts/HazeSystem.gd")

@export var impaired_enabled: bool = true

@export_range(0.1, 1.2, 0.01) var left_width: float = 0.46
@export_range(0.1, 1.2, 0.01) var left_height: float = 0.36
@export_range(0.1, 1.2, 0.01) var right_width: float = 0.62
@export_range(0.1, 1.2, 0.01) var right_height: float = 0.50
@export_range(-0.4, 0.4, 0.005) var left_offset_x: float = -0.08
@export_range(-0.4, 0.4, 0.005) var left_offset_y: float = 0.02
@export_range(-0.4, 0.4, 0.005) var right_offset_x: float = 0.10
@export_range(-0.4, 0.4, 0.005) var right_offset_y: float = 0.00

@export_range(0.0, 2.0, 0.01) var shimmer_intensity: float = 0.45
@export_range(0.1, 12.0, 0.01) var shimmer_speed: float = 2.2
@export_range(0.0, 0.02, 0.0001) var distortion_amplitude: float = 0.003
@export_range(1.0, 160.0, 0.1) var distortion_frequency: float = 40.0

var post_rect: ColorRect
var post_material: ShaderMaterial
var floater_system
var haze_system
var floater_fade_paused: bool = false

func _ready() -> void:
	layer = 5

	post_rect = ColorRect.new()
	post_rect.name = "VisionMask"
	post_rect.anchor_left = 0.0
	post_rect.anchor_top = 0.0
	post_rect.anchor_right = 1.0
	post_rect.anchor_bottom = 1.0
	post_rect.offset_left = 0.0
	post_rect.offset_top = 0.0
	post_rect.offset_right = 0.0
	post_rect.offset_bottom = 0.0
	post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_rect.color = Color.WHITE

	post_material = ShaderMaterial.new()
	post_material.shader = load("res://shaders/vision_mask.gdshader")
	post_rect.material = post_material
	add_child(post_rect)

	haze_system = HAZE_SYSTEM_SCRIPT.new()
	haze_system.name = "HazeSystem"
	add_child(haze_system)

	floater_system = FLOATER_SYSTEM_SCRIPT.new()
	floater_system.name = "FloaterSystem"
	floater_system.anchor_left = 0.0
	floater_system.anchor_top = 0.0
	floater_system.anchor_right = 1.0
	floater_system.anchor_bottom = 1.0
	floater_system.offset_left = 0.0
	floater_system.offset_top = 0.0
	floater_system.offset_right = 0.0
	floater_system.offset_bottom = 0.0
	add_child(floater_system)

	_apply_shader_settings()
	set_impaired_enabled(impaired_enabled)

func set_impaired_enabled(enabled: bool) -> void:
	impaired_enabled = enabled
	if post_material:
		post_material.set_shader_parameter("impaired_enabled", impaired_enabled)
	if floater_system:
		floater_system.set_impaired_enabled(enabled)
	if haze_system:
		haze_system.set_impaired_enabled(enabled)

func feed_look_motion(look_delta: Vector2, look_speed: float, delta: float) -> void:
	if floater_system:
		floater_system.feed_look_delta(look_delta)
	if haze_system:
		haze_system.feed_motion(look_speed, delta)
	if floater_system and haze_system and not floater_fade_paused:
		floater_system.set_visibility_factor(haze_system.get_motion_visibility_factor())

func set_floater_fade_paused(paused: bool) -> void:
	floater_fade_paused = paused
	if not floater_system:
		return
	if floater_fade_paused:
		floater_system.set_visibility_factor(1.0)
	elif haze_system:
		floater_system.set_visibility_factor(haze_system.get_motion_visibility_factor())

func set_mask_settings(data: Dictionary) -> void:
	left_width = float(data.get("left_width", left_width))
	left_height = float(data.get("left_height", left_height))
	right_width = float(data.get("right_width", right_width))
	right_height = float(data.get("right_height", right_height))
	left_offset_x = float(data.get("left_offset_x", left_offset_x))
	left_offset_y = float(data.get("left_offset_y", left_offset_y))
	right_offset_x = float(data.get("right_offset_x", right_offset_x))
	right_offset_y = float(data.get("right_offset_y", right_offset_y))
	shimmer_intensity = float(data.get("shimmer_intensity", shimmer_intensity))
	shimmer_speed = float(data.get("shimmer_speed", shimmer_speed))
	distortion_amplitude = float(data.get("distortion_amplitude", distortion_amplitude))
	distortion_frequency = float(data.get("distortion_frequency", distortion_frequency))
	_apply_shader_settings()

func get_mask_settings() -> Dictionary:
	return {
		"left_width": left_width,
		"left_height": left_height,
		"right_width": right_width,
		"right_height": right_height,
		"left_offset_x": left_offset_x,
		"left_offset_y": left_offset_y,
		"right_offset_x": right_offset_x,
		"right_offset_y": right_offset_y,
		"shimmer_intensity": shimmer_intensity,
		"shimmer_speed": shimmer_speed,
		"distortion_amplitude": distortion_amplitude,
		"distortion_frequency": distortion_frequency,
	}

func _apply_shader_settings() -> void:
	if post_material == null:
		return

	var left_radius := Vector2(max(0.02, left_width * 0.5), max(0.02, left_height * 0.5))
	var right_radius := Vector2(max(0.02, right_width * 0.5), max(0.02, right_height * 0.5))
	var left_center := Vector2(0.5 + left_offset_x, 0.5 + left_offset_y)
	var right_center := Vector2(0.5 + right_offset_x, 0.5 + right_offset_y)
	post_material.set_shader_parameter("left_radius", left_radius)
	post_material.set_shader_parameter("right_radius", right_radius)
	post_material.set_shader_parameter("left_center", left_center)
	post_material.set_shader_parameter("right_center", right_center)
	post_material.set_shader_parameter("shimmer_intensity", shimmer_intensity)
	post_material.set_shader_parameter("shimmer_speed", shimmer_speed)
	post_material.set_shader_parameter("distortion_amplitude", distortion_amplitude)
	post_material.set_shader_parameter("distortion_frequency", distortion_frequency)
	if floater_system:
		floater_system.set_vision_mask_params(left_center, right_center, left_radius, right_radius)
	if haze_system:
		haze_system.set_vision_mask_params(left_center, right_center, left_radius, right_radius)
