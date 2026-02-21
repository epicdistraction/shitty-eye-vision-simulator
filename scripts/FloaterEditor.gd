extends Control
class_name FloaterEditor

signal templates_updated(templates: Array)
signal randomize_requested
signal closed

const TEMPLATE_FILE := "user://floater_templates.json"
const PAINT_CANVAS_SCRIPT := preload("res://scripts/PaintCanvas.gd")

var templates: Array = []
var current_index: int = 0

var panel: PanelContainer
var template_select: OptionButton
var name_edit: LineEdit
var count_spin: SpinBox
var blurry_check: CheckBox
var status_label: Label
var brush_size_slider: HSlider
var brush_soft_slider: HSlider
var brush_opacity_slider: HSlider
var brush_button: Button
var eraser_button: Button
var canvas

var _sync_guard: bool = false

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
	if templates.is_empty():
		_add_template("Template 1")
		_select_template(0)

func open_editor(initial_templates: Array) -> void:
	if not initial_templates.is_empty():
		templates = _clone_templates(initial_templates)
		if templates.is_empty():
			_add_template("Template 1")
	_refresh_selector()
	_select_template(clampi(current_index, 0, max(0, templates.size() - 1)))
	visible = true

func set_templates_data(initial_templates: Array) -> void:
	templates = _clone_templates(initial_templates)
	if templates.is_empty():
		_add_template("Template 1")
	_refresh_selector()
	_select_template(clampi(current_index, 0, max(0, templates.size() - 1)))
	emit_signal("templates_updated", get_templates())

func close_editor() -> void:
	visible = false
	emit_signal("closed")

func get_templates() -> Array:
	return _clone_templates(templates)

func _build_ui() -> void:
	var dimmer := ColorRect.new()
	dimmer.color = Color(0.02, 0.02, 0.02, 0.72)
	dimmer.anchor_right = 1.0
	dimmer.anchor_bottom = 1.0
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dimmer)

	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(980, 640)
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -490
	panel.offset_top = -320
	panel.offset_right = 490
	panel.offset_bottom = 320
	add_child(panel)

	var root := VBoxContainer.new()
	panel.add_child(root)

	var title := Label.new()
	title.text = "Floater Editor (Draw templates used by the simulator)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	root.add_child(title)

	var row_a := HBoxContainer.new()
	root.add_child(row_a)

	template_select = OptionButton.new()
	template_select.custom_minimum_size = Vector2(220, 0)
	template_select.tooltip_text = "Select template"
	template_select.item_selected.connect(_on_template_selected)
	row_a.add_child(template_select)

	var add_button := Button.new()
	add_button.text = "Add"
	add_button.pressed.connect(func() -> void:
		_add_template("Template %d" % (templates.size() + 1))
		_select_template(templates.size() - 1)
	)
	row_a.add_child(add_button)

	var remove_button := Button.new()
	remove_button.text = "Remove"
	remove_button.pressed.connect(_remove_current_template)
	row_a.add_child(remove_button)

	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Template name"
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text_submitted.connect(func(_text: String) -> void:
		_apply_metadata_from_ui()
	)
	name_edit.focus_exited.connect(_apply_metadata_from_ui)
	row_a.add_child(name_edit)

	var row_b := HBoxContainer.new()
	root.add_child(row_b)

	var small_button := Button.new()
	small_button.text = "Assign to Small"
	small_button.tooltip_text = "Use this template as small sharp class"
	small_button.pressed.connect(func() -> void:
		_set_class_for_current("small")
	)
	row_b.add_child(small_button)

	var large_button := Button.new()
	large_button.text = "Assign to Large"
	large_button.tooltip_text = "Use this template as large blurry class"
	large_button.pressed.connect(func() -> void:
		_set_class_for_current("large")
	)
	row_b.add_child(large_button)

	blurry_check = CheckBox.new()
	blurry_check.text = "Blurry"
	blurry_check.tooltip_text = "If disabled, template is rendered sharp"
	blurry_check.toggled.connect(func(_v: bool) -> void:
		_apply_metadata_from_ui()
	)
	row_b.add_child(blurry_check)

	var count_label := Label.new()
	count_label.text = "Weight"
	row_b.add_child(count_label)

	count_spin = SpinBox.new()
	count_spin.min_value = 1
	count_spin.max_value = 500
	count_spin.step = 1
	count_spin.value_changed.connect(func(_v: float) -> void:
		_apply_metadata_from_ui()
	)
	row_b.add_child(count_spin)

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

	brush_size_slider = _make_slider(row_tools, "Size", 2.0, 120.0, 1.0, 26.0, func(v: float) -> void:
		canvas.brush_size = v
	)
	brush_soft_slider = _make_slider(row_tools, "Soft", 0.0, 1.0, 0.01, 0.65, func(v: float) -> void:
		canvas.brush_softness = v
	)
	brush_opacity_slider = _make_slider(row_tools, "Opacity", 0.01, 1.0, 0.01, 0.65, func(v: float) -> void:
		canvas.brush_opacity = v
	)

	canvas = PAINT_CANVAS_SCRIPT.new()
	canvas.custom_minimum_size = Vector2(880, 440)
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.image_changed.connect(_on_canvas_changed)
	root.add_child(canvas)

	var row_bottom := HBoxContainer.new()
	root.add_child(row_bottom)

	var clear_button := Button.new()
	clear_button.text = "Clear"
	clear_button.pressed.connect(func() -> void:
		canvas.clear_image()
	)
	row_bottom.add_child(clear_button)

	var randomize_button := Button.new()
	randomize_button.text = "Randomize Instances"
	randomize_button.pressed.connect(func() -> void:
		emit_signal("randomize_requested")
	)
	row_bottom.add_child(randomize_button)

	var save_button := Button.new()
	save_button.text = "Save Templates"
	save_button.pressed.connect(_save_templates)
	row_bottom.add_child(save_button)

	var load_button := Button.new()
	load_button.text = "Load Templates"
	load_button.pressed.connect(_load_templates)
	row_bottom.add_child(load_button)

	var close_button := Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(close_editor)
	row_bottom.add_child(close_button)

	status_label = Label.new()
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row_bottom.add_child(status_label)

func _make_slider(parent: HBoxContainer, label_text: String, min_v: float, max_v: float, step: float, initial: float, on_change: Callable) -> HSlider:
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
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(v: float) -> void:
		on_change.call(v)
	)
	wrapper.add_child(slider)
	return slider

func _add_template(template_name: String) -> void:
	var img := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	templates.append({
		"name": template_name,
		"assigned_class": "small",
		"blurry": false,
		"count": 60,
		"image": img,
		"texture": ImageTexture.create_from_image(img),
	})
	_refresh_selector()
	emit_signal("templates_updated", get_templates())

func _remove_current_template() -> void:
	if templates.size() <= 1:
		return
	templates.remove_at(current_index)
	current_index = clampi(current_index, 0, templates.size() - 1)
	_refresh_selector()
	_select_template(current_index)
	emit_signal("templates_updated", get_templates())

func _refresh_selector() -> void:
	template_select.clear()
	for t in templates:
		template_select.add_item(String(t.get("name", "Template")))
	template_select.select(current_index)

func _select_template(index: int) -> void:
	if templates.is_empty():
		return
	current_index = clampi(index, 0, templates.size() - 1)
	template_select.select(current_index)
	_sync_guard = true
	var t: Dictionary = templates[current_index]
	name_edit.text = String(t.get("name", "Template"))
	count_spin.value = float(t.get("count", 1))
	blurry_check.button_pressed = bool(t.get("blurry", false))
	canvas.set_image(t.get("image", Image.create(512, 512, false, Image.FORMAT_RGBA8)))
	_sync_guard = false
	_status("Editing: %s (%s)" % [name_edit.text, String(t.get("assigned_class", "small"))])

func _on_template_selected(index: int) -> void:
	_apply_metadata_from_ui()
	_select_template(index)

func _set_class_for_current(class_id: String) -> void:
	if templates.is_empty():
		return
	var t: Dictionary = templates[current_index]
	t["assigned_class"] = class_id
	templates[current_index] = t
	_status("Assigned '%s' to %s" % [String(t.get("name", "Template")), class_id])
	emit_signal("templates_updated", get_templates())

func _set_erase_mode(enabled: bool) -> void:
	canvas.erase_mode = enabled
	brush_button.button_pressed = not enabled
	eraser_button.button_pressed = enabled

func _apply_metadata_from_ui() -> void:
	if _sync_guard or templates.is_empty():
		return
	var t: Dictionary = templates[current_index]
	t["name"] = name_edit.text.strip_edges() if not name_edit.text.strip_edges().is_empty() else "Template %d" % (current_index + 1)
	t["count"] = int(count_spin.value)
	t["blurry"] = blurry_check.button_pressed
	templates[current_index] = t
	_refresh_selector()
	template_select.select(current_index)
	emit_signal("templates_updated", get_templates())

func _on_canvas_changed() -> void:
	if _sync_guard or templates.is_empty():
		return
	var t: Dictionary = templates[current_index]
	var img: Image = canvas.get_image_copy()
	t["image"] = img
	t["texture"] = ImageTexture.create_from_image(img)
	templates[current_index] = t
	emit_signal("templates_updated", get_templates())

func _save_templates() -> void:
	_apply_metadata_from_ui()
	var out: Array = []
	for t in templates:
		var img: Image = t.get("image", null)
		if img == null:
			continue
		var png: PackedByteArray = img.save_png_to_buffer()
		out.append({
			"name": String(t.get("name", "Template")),
			"assigned_class": String(t.get("assigned_class", "small")),
			"blurry": bool(t.get("blurry", false)),
			"count": int(t.get("count", 1)),
			"image_b64": Marshalls.raw_to_base64(png),
		})

	var file := FileAccess.open(TEMPLATE_FILE, FileAccess.WRITE)
	if file == null:
		_status("Save failed: %s" % FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify({"templates": out}, "\t"))
	file.close()
	_status("Saved %d templates" % out.size())

func _load_templates() -> void:
	if not FileAccess.file_exists(TEMPLATE_FILE):
		_status("No saved template file found")
		return
	var file := FileAccess.open(TEMPLATE_FILE, FileAccess.READ)
	if file == null:
		_status("Load failed: %s" % FileAccess.get_open_error())
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		_status("Template file is invalid")
		return
	var loaded: Array = parsed.get("templates", [])
	if loaded.is_empty():
		_status("Template file has no templates")
		return

	templates.clear()
	for item in loaded:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var raw := Marshalls.base64_to_raw(String(item.get("image_b64", "")))
		if raw.is_empty():
			continue
		var img := Image.new()
		if img.load_png_from_buffer(raw) != OK:
			continue
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		templates.append({
			"name": String(item.get("name", "Template")),
			"assigned_class": String(item.get("assigned_class", "small")),
			"blurry": bool(item.get("blurry", false)),
			"count": int(item.get("count", 1)),
			"image": img,
			"texture": ImageTexture.create_from_image(img),
		})

	if templates.is_empty():
		_add_template("Template 1")

	_refresh_selector()
	_select_template(0)
	emit_signal("templates_updated", get_templates())
	_status("Loaded %d templates" % templates.size())

func _clone_templates(source: Array) -> Array:
	var cloned: Array = []
	for entry in source:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var img: Image = entry.get("image", null)
		if img == null:
			continue
		var dup := img.duplicate()
		cloned.append({
			"name": String(entry.get("name", "Template")),
			"assigned_class": String(entry.get("assigned_class", "small")),
			"blurry": bool(entry.get("blurry", false)),
			"count": int(entry.get("count", 1)),
			"image": dup,
			"texture": ImageTexture.create_from_image(dup),
		})
	return cloned

func _status(text: String) -> void:
	status_label.text = text
