extends Control
class_name HazeEditor

signal mask_changed(mask_image: Image)
signal preview_toggled(enabled: bool)
signal closed

const MASK_FILE := "user://haze_mask.png"
const PAINT_CANVAS_SCRIPT := preload("res://scripts/PaintCanvas.gd")

var panel: PanelContainer
var canvas
var status_label: Label
var preview_check: CheckBox
var brush_button: Button
var eraser_button: Button

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 1.0
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	_build_ui()

func open_editor(existing_mask: Image) -> void:
	if existing_mask != null:
		canvas.set_image(existing_mask)
	visible = true

func close_editor() -> void:
	visible = false
	emit_signal("preview_toggled", false)
	emit_signal("closed")

func _build_ui() -> void:
	var dimmer := ColorRect.new()
	dimmer.color = Color(0.01, 0.01, 0.01, 0.72)
	dimmer.anchor_right = 1.0
	dimmer.anchor_bottom = 1.0
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dimmer)

	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(900, 620)
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -450
	panel.offset_top = -310
	panel.offset_right = 450
	panel.offset_bottom = 310
	add_child(panel)

	var root := VBoxContainer.new()
	panel.add_child(root)

	var title := Label.new()
	title.text = "Haze Editor (Paint density mask for haze accumulation)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	root.add_child(title)

	var row_tools := HBoxContainer.new()
	root.add_child(row_tools)

	brush_button = Button.new()
	brush_button.text = "Brush"
	brush_button.toggle_mode = true
	brush_button.button_pressed = true
	brush_button.pressed.connect(func() -> void:
		_set_erase_mode(false)
	)
	row_tools.add_child(brush_button)

	eraser_button = Button.new()
	eraser_button.text = "Eraser"
	eraser_button.toggle_mode = true
	eraser_button.pressed.connect(func() -> void:
		_set_erase_mode(true)
	)
	row_tools.add_child(eraser_button)

	_make_slider(row_tools, "Size", 2.0, 180.0, 1.0, 32.0, func(v: float) -> void:
		canvas.brush_size = v
	)
	_make_slider(row_tools, "Soft", 0.0, 1.0, 0.01, 0.75, func(v: float) -> void:
		canvas.brush_softness = v
	)
	_make_slider(row_tools, "Opacity", 0.01, 1.0, 0.01, 0.45, func(v: float) -> void:
		canvas.brush_opacity = v
	)

	preview_check = CheckBox.new()
	preview_check.text = "Preview In Game"
	preview_check.tooltip_text = "Show mask overlay tint in runtime haze shader"
	preview_check.toggled.connect(func(v: bool) -> void:
		emit_signal("preview_toggled", v)
	)
	row_tools.add_child(preview_check)

	canvas = PAINT_CANVAS_SCRIPT.new()
	canvas.custom_minimum_size = Vector2(820, 460)
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.image_changed.connect(func() -> void:
		emit_signal("mask_changed", canvas.get_image_copy())
	)
	root.add_child(canvas)

	var row_bottom := HBoxContainer.new()
	root.add_child(row_bottom)

	var clear_button := Button.new()
	clear_button.text = "Clear"
	clear_button.pressed.connect(func() -> void:
		canvas.clear_image()
	)
	row_bottom.add_child(clear_button)

	var save_button := Button.new()
	save_button.text = "Save Mask"
	save_button.pressed.connect(_save_mask)
	row_bottom.add_child(save_button)

	var load_button := Button.new()
	load_button.text = "Load Mask"
	load_button.pressed.connect(_load_mask)
	row_bottom.add_child(load_button)

	var close_button := Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(close_editor)
	row_bottom.add_child(close_button)

	status_label = Label.new()
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row_bottom.add_child(status_label)

func _make_slider(parent: HBoxContainer, label_text: String, min_v: float, max_v: float, step: float, initial: float, on_change: Callable) -> void:
	var wrapper := VBoxContainer.new()
	wrapper.custom_minimum_size = Vector2(120, 0)
	parent.add_child(wrapper)

	var label := Label.new()
	label.text = label_text
	wrapper.add_child(label)

	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.value = initial
	slider.value_changed.connect(func(v: float) -> void:
		on_change.call(v)
	)
	wrapper.add_child(slider)

func _set_erase_mode(enabled: bool) -> void:
	canvas.erase_mode = enabled
	brush_button.button_pressed = not enabled
	eraser_button.button_pressed = enabled

func _save_mask() -> void:
	var img: Image = canvas.get_image_copy()
	var err: int = img.save_png(MASK_FILE)
	if err == OK:
		_status("Mask saved")
	else:
		_status("Save failed: %s" % err)

func _load_mask() -> void:
	if not FileAccess.file_exists(MASK_FILE):
		_status("No saved haze mask")
		return
	var img := Image.new()
	var err: int = img.load(MASK_FILE)
	if err != OK:
		_status("Load failed: %s" % err)
		return
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	canvas.set_image(img)
	emit_signal("mask_changed", canvas.get_image_copy())
	_status("Mask loaded")

func _status(text: String) -> void:
	status_label.text = text
