extends Control
class_name FloaterSystem

## Screen-space floater simulation with momentum + easing vertical settle.

@export var small_count: int = 220
@export var large_count: int = 26

@export var small_size_range: Vector2 = Vector2(3.0, 11.0)
@export var large_size_range: Vector2 = Vector2(28.0, 95.0)

@export_range(0.0, 1.0, 0.01) var small_opacity: float = 0.74
@export_range(0.0, 1.0, 0.01) var large_opacity: float = 0.34

@export_range(0.0, 2.0, 0.01) var small_response: float = 0.26
@export_range(0.0, 2.0, 0.01) var large_response: float = 0.15

@export_range(0.0, 20.0, 0.05) var small_damping: float = 4.4
@export_range(0.0, 20.0, 0.05) var large_damping: float = 2.8

@export_range(0.0, 80.0, 0.1) var small_settle_speed: float = 9.0
@export_range(0.0, 80.0, 0.1) var large_settle_speed: float = 5.6
@export_range(0.0, 8.0, 0.01) var small_settle_decay: float = 1.45
@export_range(0.0, 8.0, 0.01) var large_settle_decay: float = 0.85

var impaired_enabled: bool = true

var _small_instances: Array = []
var _large_instances: Array = []
var _small_templates: Array = []
var _large_templates: Array = []

var _default_small_texture: Texture2D
var _default_large_texture: Texture2D
var _rng := RandomNumberGenerator.new()
var _mask_material: ShaderMaterial
var _visibility_factor: float = 1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mask_material = ShaderMaterial.new()
	_mask_material.shader = load("res://shaders/floater_mask.gdshader")
	material = _mask_material
	_default_small_texture = _create_round_texture(64, 0.12)
	_default_large_texture = _create_round_texture(128, 0.92)
	_randomize_with_seed(Time.get_ticks_usec())

func set_impaired_enabled(enabled: bool) -> void:
	impaired_enabled = enabled
	visible = enabled
	if not enabled:
		_visibility_factor = 0.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_randomize_with_seed(_rng.randi())

func _process(delta: float) -> void:
	if not impaired_enabled:
		return

	_simulate_group(_small_instances, delta, small_damping, small_settle_decay)
	_simulate_group(_large_instances, delta, large_damping, large_settle_decay)
	queue_redraw()

func _simulate_group(instances: Array, delta: float, damping_value: float, settle_decay_value: float) -> void:
	var drag := exp(-max(0.0, damping_value) * delta)
	var settle_drag := exp(-max(0.0, settle_decay_value) * delta)
	var vp := _viewport_size()

	for i in range(instances.size()):
		var inst: Dictionary = instances[i]
		inst["pos"] = inst["pos"] + inst["vel"] * delta
		inst["vel"] = inst["vel"] * drag

		# Ease-out settling: vertical drift decays exponentially toward zero.
		var p: Vector2 = inst["pos"]
		p.y += float(inst["settle_v"]) * delta
		inst["pos"] = p
		inst["settle_v"] = float(inst["settle_v"]) * settle_drag

		_wrap_instance(inst, vp)
		instances[i] = inst

func _wrap_instance(inst: Dictionary, vp: Vector2) -> void:
	var size_value := float(inst["size"])
	var margin: float = maxf(8.0, size_value * 0.6)
	var p: Vector2 = inst["pos"]
	if p.x < -margin:
		p.x = vp.x + margin
	elif p.x > vp.x + margin:
		p.x = -margin

	if p.y < -margin:
		p.y = vp.y + margin
	elif p.y > vp.y + margin:
		p.y = -margin
	inst["pos"] = p

func feed_look_delta(look_delta: Vector2) -> void:
	if look_delta == Vector2.ZERO or not impaired_enabled:
		return

	# Velocity is in px/sec, so scale look input into meaningful impulse units.
	# Large floaters define one drift direction; small floaters are forced opposite.
	var large_impulse := look_delta * large_response * 16.0
	var small_impulse := -look_delta * small_response * 24.0

	_apply_impulse(_small_instances, small_impulse, small_settle_speed)
	_apply_impulse(_large_instances, large_impulse, large_settle_speed)

func _apply_impulse(instances: Array, impulse: Vector2, settle_boost: float) -> void:
	for i in range(instances.size()):
		var inst: Dictionary = instances[i]
		inst["vel"] = inst["vel"] + impulse * float(inst["response_scale"])
		inst["settle_v"] = min(float(inst["settle_v"]) + settle_boost * 0.04, settle_boost)
		instances[i] = inst

func randomize_instances() -> void:
	_randomize_with_seed(_rng.randi())

func _randomize_with_seed(seed_value: int) -> void:
	_rng.seed = seed_value
	var vp := _viewport_size()
	_small_instances.clear()
	_large_instances.clear()

	for i in range(max(0, small_count)):
		_small_instances.append(_make_instance("small", vp))

	for i in range(max(0, large_count)):
		_large_instances.append(_make_instance("large", vp))

	queue_redraw()

func _make_instance(class_id: String, vp: Vector2) -> Dictionary:
	var template: Dictionary
	if class_id == "small":
		template = _pick_template(_small_templates)
	else:
		template = _pick_template(_large_templates)

	var size_range := small_size_range if class_id == "small" else large_size_range
	var opacity := small_opacity if class_id == "small" else large_opacity
	var settle_speed := small_settle_speed if class_id == "small" else large_settle_speed

	var tex: Texture2D = template.get("texture", null)
	if tex == null:
		tex = _default_small_texture if class_id == "small" else _default_large_texture

	return {
		"pos": Vector2(_rng.randf_range(0.0, vp.x), _rng.randf_range(0.0, vp.y)),
		"vel": Vector2.ZERO,
		"size": _rng.randf_range(min(size_range.x, size_range.y), max(size_range.x, size_range.y)),
		"opacity": clampf(opacity, 0.0, 1.0),
		"texture": tex,
		"blurry": bool(template.get("blurry", class_id == "large")),
		"response_scale": _rng.randf_range(0.8, 1.2),
		"settle_v": _rng.randf_range(settle_speed * 0.2, settle_speed),
		"class_name": class_id,
	}

func _pick_template(templates: Array) -> Dictionary:
	if templates.is_empty():
		return {}

	var total_weight := 0.0
	for t in templates:
		total_weight += max(1.0, float(t.get("count", 1)))

	var roll := _rng.randf_range(0.0, total_weight)
	var cursor := 0.0
	for t in templates:
		cursor += max(1.0, float(t.get("count", 1)))
		if roll <= cursor:
			return t

	return templates.back()

func set_templates(templates: Array) -> void:
	_small_templates.clear()
	_large_templates.clear()

	for t in templates:
		var class_id := String(t.get("assigned_class", "small"))
		if class_id == "large":
			_large_templates.append(t)
		else:
			_small_templates.append(t)

	_randomize_with_seed(_rng.randi())

func get_templates() -> Array:
	return _small_templates + _large_templates

func set_settings(data: Dictionary) -> void:
	small_count = int(data.get("small_count", small_count))
	large_count = int(data.get("large_count", large_count))
	small_size_range = data.get("small_size_range", small_size_range)
	large_size_range = data.get("large_size_range", large_size_range)
	small_opacity = float(data.get("small_opacity", small_opacity))
	large_opacity = float(data.get("large_opacity", large_opacity))
	small_response = float(data.get("small_response", small_response))
	large_response = float(data.get("large_response", large_response))
	small_damping = float(data.get("small_damping", small_damping))
	large_damping = float(data.get("large_damping", large_damping))
	small_settle_speed = float(data.get("small_settle_speed", small_settle_speed))
	large_settle_speed = float(data.get("large_settle_speed", large_settle_speed))
	small_settle_decay = float(data.get("small_settle_decay", small_settle_decay))
	large_settle_decay = float(data.get("large_settle_decay", large_settle_decay))
	_randomize_with_seed(_rng.randi())

func get_settings() -> Dictionary:
	return {
		"small_count": small_count,
		"large_count": large_count,
		"small_size_range": small_size_range,
		"large_size_range": large_size_range,
		"small_opacity": small_opacity,
		"large_opacity": large_opacity,
		"small_response": small_response,
		"large_response": large_response,
		"small_damping": small_damping,
		"large_damping": large_damping,
		"small_settle_speed": small_settle_speed,
		"large_settle_speed": large_settle_speed,
		"small_settle_decay": small_settle_decay,
		"large_settle_decay": large_settle_decay,
	}

func set_vision_mask_params(left_center: Vector2, right_center: Vector2, left_radius: Vector2, right_radius: Vector2) -> void:
	if _mask_material == null:
		return
	_mask_material.set_shader_parameter("left_center", left_center)
	_mask_material.set_shader_parameter("right_center", right_center)
	_mask_material.set_shader_parameter("left_radius", left_radius)
	_mask_material.set_shader_parameter("right_radius", right_radius)

func set_visibility_factor(value: float) -> void:
	_visibility_factor = clampf(value, 0.0, 1.0)

func _draw() -> void:
	if not impaired_enabled:
		return

	for inst in _large_instances:
		_draw_instance(inst)
	for inst in _small_instances:
		_draw_instance(inst)

func _draw_instance(inst: Dictionary) -> void:
	var size_px: float = maxf(1.0, float(inst.get("size", 1.0)))
	var pos: Vector2 = inst.get("pos", Vector2.ZERO)

	var alpha := float(inst.get("opacity", 1.0)) * _visibility_factor
	if String(inst.get("class_name", "small")) == "small":
		var dot_color := Color(0.06, 0.06, 0.06, alpha)
		var radius := maxf(0.8, size_px * 0.45)
		draw_circle(pos, radius, dot_color)
		return

	var tex: Texture2D = inst.get("texture", null)
	if tex == null:
		return
	var rect := Rect2(pos - Vector2.ONE * size_px * 0.5, Vector2.ONE * size_px)
	var tint := Color(0.12, 0.10, 0.10, alpha)

	draw_texture_rect(tex, rect, false, tint)

func _viewport_size() -> Vector2:
	if size.x > 1.0 and size.y > 1.0:
		return size
	return get_viewport_rect().size

func _create_round_texture(px: int, softness: float) -> Texture2D:
	var image := Image.create(px, px, false, Image.FORMAT_RGBA8)
	var center := Vector2(px - 1, px - 1) * 0.5
	var radius := float(px) * 0.5

	for y in range(px):
		for x in range(px):
			var d := Vector2(float(x), float(y)).distance_to(center) / radius
			if d > 1.0:
				image.set_pixel(x, y, Color(1, 1, 1, 0))
				continue

			var hard := clampf(1.0 - softness, 0.0, 1.0)
			var alpha := 1.0
			if d > hard:
				alpha = 1.0 - ((d - hard) / max(0.001, 1.0 - hard))
			alpha = clampf(alpha, 0.0, 1.0)
			image.set_pixel(x, y, Color(1, 1, 1, alpha))

	return ImageTexture.create_from_image(image)
