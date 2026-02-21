extends Control
class_name PaintCanvas

signal image_changed

@export_range(128, 2048, 1) var texture_size: int = 512

var brush_size: float = 26.0
var brush_softness: float = 0.65
var brush_opacity: float = 0.65
var erase_mode: bool = false

var _image: Image
var _texture: ImageTexture
var _is_drawing: bool = false
var _last_point := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_initialize_image(texture_size)

func _initialize_image(size: int) -> void:
	texture_size = max(32, size)
	_image = Image.create(texture_size, texture_size, false, Image.FORMAT_RGBA8)
	_image.fill(Color(0, 0, 0, 0))
	_texture = ImageTexture.create_from_image(_image)
	queue_redraw()

func clear_image() -> void:
	if _image == null:
		return
	_image.fill(Color(0, 0, 0, 0))
	_texture.update(_image)
	queue_redraw()
	emit_signal("image_changed")

func set_image(image: Image) -> void:
	if image == null:
		return
	if image.get_width() != texture_size or image.get_height() != texture_size:
		image.resize(texture_size, texture_size, Image.INTERPOLATE_LANCZOS)
	_image = image.duplicate()
	if _image.get_format() != Image.FORMAT_RGBA8:
		_image.convert(Image.FORMAT_RGBA8)
	if _texture == null:
		_texture = ImageTexture.create_from_image(_image)
	else:
		_texture.update(_image)
	queue_redraw()
	emit_signal("image_changed")

func get_image_copy() -> Image:
	if _image == null:
		_initialize_image(texture_size)
	return _image.duplicate()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_is_drawing = true
			_last_point = _to_image_point(event.position)
			_paint_dab(_last_point)
		else:
			_is_drawing = false
		accept_event()
		return

	if event is InputEventMouseMotion and _is_drawing:
		var next := _to_image_point(event.position)
		_paint_segment(_last_point, next)
		_last_point = next
		accept_event()

func _to_image_point(local_position: Vector2) -> Vector2:
	if size.x <= 0.0 or size.y <= 0.0:
		return Vector2.ZERO
	var uv := Vector2(
		clampf(local_position.x / size.x, 0.0, 1.0),
		clampf(local_position.y / size.y, 0.0, 1.0)
	)
	return uv * float(texture_size - 1)

func _paint_segment(from_px: Vector2, to_px: Vector2) -> void:
	var dist := from_px.distance_to(to_px)
	var step: float = maxf(1.0, brush_size * 0.28)
	var steps := int(ceil(dist / step))
	for i in range(steps + 1):
		var t: float = float(i) / float(maxi(steps, 1))
		_paint_dab(from_px.lerp(to_px, t))

func _paint_dab(center_px: Vector2) -> void:
	if _image == null:
		return

	var radius: float = maxf(1.0, brush_size * 0.5)
	var left := int(max(0.0, floor(center_px.x - radius - 1.0)))
	var right := int(min(float(texture_size - 1), ceil(center_px.x + radius + 1.0)))
	var top := int(max(0.0, floor(center_px.y - radius - 1.0)))
	var bottom := int(min(float(texture_size - 1), ceil(center_px.y + radius + 1.0)))

	for y in range(top, bottom + 1):
		for x in range(left, right + 1):
			var p := Vector2(float(x), float(y))
			var d := center_px.distance_to(p)
			if d > radius:
				continue

			var nd: float = d / radius
			var hardness := 1.0 - brush_softness
			var soft_start := clampf(hardness, 0.0, 1.0)
			var falloff := 1.0
			if nd > soft_start:
				falloff = 1.0 - ((nd - soft_start) / maxf(0.001, 1.0 - soft_start))
			falloff = clampf(falloff, 0.0, 1.0)

			var strength := brush_opacity * falloff
			if strength <= 0.001:
				continue

			var c := _image.get_pixel(x, y)
			if erase_mode:
				c.a = max(0.0, c.a - strength)
			else:
				c.a = clampf(c.a + strength * (1.0 - c.a), 0.0, 1.0)
				c.r = 1.0
				c.g = 1.0
				c.b = 1.0
			_image.set_pixel(x, y, c)

	_texture.update(_image)
	queue_redraw()
	emit_signal("image_changed")

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.12, 0.13, 1.0), true)
	if _texture != null:
		draw_texture_rect(_texture, Rect2(Vector2.ZERO, size), false, Color.WHITE)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.8, 0.8, 0.85, 0.35), false, 1.0)
