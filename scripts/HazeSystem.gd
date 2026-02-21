extends ColorRect
class_name HazeSystem

## Motion-driven haze: rises quickly from look motion, clears slowly when still.

@export_range(0.0, 1.0, 0.01) var max_intensity_cap: float = 0.7
@export_range(0.0, 8.0, 0.01) var build_rate: float = 3.3
@export_range(1.0, 40.0, 0.1) var clear_time: float = 15.0
@export var tint_color: Color = Color(0.9, 0.88, 0.86, 0.82)
@export_range(1.0, 40.0, 0.1) var noise_scale: float = 8.5
@export_range(0.0, 2.0, 0.01) var grain_amount: float = 0.5
@export_range(0.0, 1200.0, 1.0) var motion_threshold: float = 1.5
@export_range(0.0, 3.0, 0.05) var still_delay: float = 0.25

var impaired_enabled: bool = true
var current_intensity: float = 0.0
var motion_visibility: float = 1.0

var _still_timer: float = 0.0
var _mask_texture: ImageTexture
var _mask_image: Image
var _shader_material: ShaderMaterial

func _ready() -> void:
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 1.0
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color.TRANSPARENT

	_shader_material = ShaderMaterial.new()
	_shader_material.shader = load("res://shaders/haze_overlay.gdshader")
	material = _shader_material

	_create_default_mask(512)
	_apply_uniforms()

func set_impaired_enabled(enabled: bool) -> void:
	impaired_enabled = enabled
	visible = enabled
	if not enabled:
		current_intensity = 0.0
		motion_visibility = 0.0
		_apply_uniforms()

func feed_motion(look_speed: float, delta: float) -> void:
	if not impaired_enabled:
		return

	if look_speed > motion_threshold:
		_still_timer = 0.0
		var speed_factor := clampf(look_speed / 260.0, 0.25, 2.5)
		current_intensity = min(max_intensity_cap, current_intensity + build_rate * speed_factor * delta)
		var build_norm: float = (build_rate / maxf(0.0001, max_intensity_cap)) * speed_factor
		motion_visibility = min(1.0, motion_visibility + build_norm * delta)
	else:
		_still_timer += delta
		if _still_timer >= still_delay:
			var clear_rate: float = max_intensity_cap / maxf(0.1, clear_time)
			current_intensity = max(0.0, current_intensity - clear_rate * delta)
			var clear_norm: float = 1.0 / maxf(0.1, clear_time)
			motion_visibility = max(0.0, motion_visibility - clear_norm * delta)

	_apply_uniforms()

func set_preview_mask(enabled: bool) -> void:
	if _shader_material:
		_shader_material.set_shader_parameter("preview_mask", enabled)

func set_mask_image(image: Image) -> void:
	if image == null:
		return
	_mask_image = image.duplicate()
	if _mask_image.get_format() != Image.FORMAT_RGBA8:
		_mask_image.convert(Image.FORMAT_RGBA8)
	if _mask_texture == null:
		_mask_texture = ImageTexture.create_from_image(_mask_image)
	else:
		_mask_texture.update(_mask_image)
	_apply_uniforms()

func get_mask_image_copy() -> Image:
	if _mask_image == null:
		_create_default_mask(512)
	return _mask_image.duplicate()

func set_settings(data: Dictionary) -> void:
	max_intensity_cap = float(data.get("max_intensity_cap", max_intensity_cap))
	build_rate = float(data.get("build_rate", build_rate))
	clear_time = float(data.get("clear_time", clear_time))
	tint_color = data.get("tint_color", tint_color)
	noise_scale = float(data.get("noise_scale", noise_scale))
	grain_amount = float(data.get("grain_amount", grain_amount))
	_apply_uniforms()

func get_settings() -> Dictionary:
	return {
		"max_intensity_cap": max_intensity_cap,
		"build_rate": build_rate,
		"clear_time": clear_time,
		"tint_color": tint_color,
		"noise_scale": noise_scale,
		"grain_amount": grain_amount,
	}

func _create_default_mask(size_px: int) -> void:
	_mask_image = Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	_mask_image.fill(Color(1, 1, 1, 1))
	_mask_texture = ImageTexture.create_from_image(_mask_image)

func _apply_uniforms() -> void:
	if _shader_material == null:
		return
	_shader_material.set_shader_parameter("intensity", clampf(current_intensity, 0.0, max_intensity_cap))
	_shader_material.set_shader_parameter("tint_color", tint_color)
	_shader_material.set_shader_parameter("noise_scale", noise_scale)
	_shader_material.set_shader_parameter("grain_amount", grain_amount)
	if _mask_texture:
		_shader_material.set_shader_parameter("mask_tex", _mask_texture)

func set_vision_mask_params(left_center: Vector2, right_center: Vector2, left_radius: Vector2, right_radius: Vector2) -> void:
	if _shader_material == null:
		return
	_shader_material.set_shader_parameter("left_center", left_center)
	_shader_material.set_shader_parameter("right_center", right_center)
	_shader_material.set_shader_parameter("left_radius", left_radius)
	_shader_material.set_shader_parameter("right_radius", right_radius)

func get_motion_visibility_factor() -> float:
	return clampf(motion_visibility, 0.0, 1.0)
