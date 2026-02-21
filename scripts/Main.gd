extends Node3D

const DEFAULT_PRESET_PATH := "res://presets/default_preset.json"
const USER_PRESET_PATH := "user://simulation_preset.json"
const CONFIG_PRESET_SCRIPT := preload("res://scripts/ConfigPreset.gd")
const FLOATER_EDITOR_SCRIPT := preload("res://scripts/FloaterEditor.gd")
const HAZE_EDITOR_SCRIPT := preload("res://scripts/HazeEditor.gd")

@onready var terrain = $TerrainGenerator
@onready var scatter = $DesertScatter
@onready var player = $Player
@onready var sun: DirectionalLight3D = $Sun
@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var vision_overlay = $VisionOverlay
@onready var ui_layer: CanvasLayer = $UILayer

var mode_label: Label
var status_label: Label
var look_motion_label: Label
var control_panel: PanelContainer
var controls: Dictionary = {}
var _ui_syncing: bool = false
var _panel_open: bool = false

var floater_editor
var haze_editor

func _ready() -> void:
	_ensure_input_map()
	_setup_environment()

	scatter.set_terrain(terrain)
	player.set_terrain(terrain)
	player.look_motion.connect(_on_player_look_motion)

	_build_ui()
	_build_editors()

	_regenerate_world(terrain.current_seed)

	if FileAccess.file_exists(DEFAULT_PRESET_PATH):
		_load_preset(DEFAULT_PRESET_PATH)
	else:
		_sync_controls_from_state()

	_set_impaired_enabled(vision_overlay.impaired_enabled)
	_set_panel_open(false)
	_status("Press R to show panel. Press T to toggle vision mode. Esc toggles mouse capture.")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_panel"):
		_set_panel_open(not _panel_open)
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("toggle_vision"):
		_set_impaired_enabled(not vision_overlay.impaired_enabled)
		var toggle: CheckBox = controls.get("impaired_toggle", null)
		if toggle:
			toggle.button_pressed = vision_overlay.impaired_enabled
		get_viewport().set_input_as_handled()

func _on_player_look_motion(look_delta: Vector2, look_speed: float) -> void:
	vision_overlay.feed_look_motion(look_delta, look_speed, get_physics_process_delta_time())
	if look_motion_label:
		var mouse_state := "Captured" if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else "Free"
		look_motion_label.text = "Look Motion: Δ(%.1f, %.1f)  Speed: %.1f px/s  Mouse: %s" % [
			look_delta.x, look_delta.y, look_speed, mouse_state
		]

func _ensure_input_map() -> void:
	_ensure_action_key("move_forward", KEY_W)
	_ensure_action_key("move_back", KEY_S)
	_ensure_action_key("move_left", KEY_A)
	_ensure_action_key("move_right", KEY_D)
	_ensure_action_key("sprint", KEY_SHIFT)
	_ensure_action_key("toggle_vision", KEY_T)
	_ensure_action_key("toggle_panel", KEY_R)

func _ensure_action_key(action: StringName, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)

	for event in InputMap.action_get_events(action):
		if event is InputEventKey and event.keycode == key:
			return

	var key_event := InputEventKey.new()
	key_event.keycode = key
	InputMap.action_add_event(action, key_event)

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = false

	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.35, 0.55, 0.86)
	sky_mat.sky_horizon_color = Color(0.84, 0.79, 0.62)
	sky_mat.ground_horizon_color = Color(0.86, 0.72, 0.48)
	sky_mat.ground_bottom_color = Color(0.78, 0.55, 0.38)
	sky.sky_material = sky_mat
	env.sky = sky
	world_environment.environment = env

	sun.light_energy = 1.7
	sun.light_color = Color(1.0, 0.97, 0.92)
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-44.0, -20.0, 0.0)

func _build_editors() -> void:
	floater_editor = FLOATER_EDITOR_SCRIPT.new()
	ui_layer.add_child(floater_editor)
	floater_editor.templates_updated.connect(_on_floater_templates_changed)
	floater_editor.randomize_requested.connect(func() -> void:
		vision_overlay.floater_system.randomize_instances()
	)

	haze_editor = HAZE_EDITOR_SCRIPT.new()
	ui_layer.add_child(haze_editor)
	haze_editor.mask_changed.connect(func(img: Image) -> void:
		vision_overlay.haze_system.set_mask_image(img)
	)
	haze_editor.preview_toggled.connect(func(enabled: bool) -> void:
		vision_overlay.haze_system.set_preview_mask(enabled)
	)

func _build_ui() -> void:
	mode_label = Label.new()
	mode_label.anchor_left = 0.0
	mode_label.anchor_top = 0.0
	mode_label.anchor_right = 0.0
	mode_label.anchor_bottom = 0.0
	mode_label.offset_left = 12.0
	mode_label.offset_top = 12.0
	mode_label.offset_right = 420.0
	mode_label.offset_bottom = 42.0
	mode_label.add_theme_font_size_override("font_size", 20)
	ui_layer.add_child(mode_label)

	control_panel = PanelContainer.new()
	control_panel.anchor_left = 1.0
	control_panel.anchor_top = 0.0
	control_panel.anchor_right = 1.0
	control_panel.anchor_bottom = 1.0
	control_panel.offset_left = -390.0
	control_panel.offset_top = 8.0
	control_panel.offset_right = -8.0
	control_panel.offset_bottom = -8.0
	ui_layer.add_child(control_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	control_panel.add_child(scroll)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(root)

	var title := Label.new()
	title.text = "Vision Impairment Simulator"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 17)
	root.add_child(title)

	var disclaimer := Label.new()
	disclaimer.text = "Visual technical demo only. Not medical software."
	disclaimer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	disclaimer.modulate = Color(1, 0.85, 0.55)
	root.add_child(disclaimer)

	_add_section_header(root, "General")
	controls["impaired_toggle"] = _add_checkbox(root, "Impaired Vision Enabled", true, func(v: bool) -> void:
		_set_impaired_enabled(v)
	)
	look_motion_label = Label.new()
	look_motion_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	look_motion_label.text = "Look Motion: Δ(0.0, 0.0)  Speed: 0.0 px/s  Mouse: Free"
	root.add_child(look_motion_label)

	controls["terrain_seed"] = _add_spin(root, "Terrain Seed", 1, 999999, 1, terrain.current_seed, func(_v: float) -> void:
		pass
	)
	var regen_btn := Button.new()
	regen_btn.text = "Regenerate Desert"
	regen_btn.tooltip_text = "Regenerate procedural terrain and vegetation from seed"
	regen_btn.pressed.connect(func() -> void:
		_regenerate_world(int((controls["terrain_seed"] as SpinBox).value))
	)
	root.add_child(regen_btn)

	_add_section_header(root, "Asymmetric Field")
	controls["left_width"] = _add_slider(root, "Left Width", 0.1, 1.2, 0.01, vision_overlay.left_width, func(v: float) -> void:
		vision_overlay.left_width = v
		vision_overlay._apply_shader_settings()
	)
	controls["left_height"] = _add_slider(root, "Left Height", 0.1, 1.2, 0.01, vision_overlay.left_height, func(v: float) -> void:
		vision_overlay.left_height = v
		vision_overlay._apply_shader_settings()
	)
	controls["right_width"] = _add_slider(root, "Right Width", 0.1, 1.2, 0.01, vision_overlay.right_width, func(v: float) -> void:
		vision_overlay.right_width = v
		vision_overlay._apply_shader_settings()
	)
	controls["right_height"] = _add_slider(root, "Right Height", 0.1, 1.2, 0.01, vision_overlay.right_height, func(v: float) -> void:
		vision_overlay.right_height = v
		vision_overlay._apply_shader_settings()
	)
	controls["left_offset_x"] = _add_slider(root, "Left Offset X", -0.4, 0.4, 0.005, vision_overlay.left_offset_x, func(v: float) -> void:
		vision_overlay.left_offset_x = v
		vision_overlay._apply_shader_settings()
	)
	controls["left_offset_y"] = _add_slider(root, "Left Offset Y", -0.4, 0.4, 0.005, vision_overlay.left_offset_y, func(v: float) -> void:
		vision_overlay.left_offset_y = v
		vision_overlay._apply_shader_settings()
	)
	controls["right_offset_x"] = _add_slider(root, "Right Offset X", -0.4, 0.4, 0.005, vision_overlay.right_offset_x, func(v: float) -> void:
		vision_overlay.right_offset_x = v
		vision_overlay._apply_shader_settings()
	)
	controls["right_offset_y"] = _add_slider(root, "Right Offset Y", -0.4, 0.4, 0.005, vision_overlay.right_offset_y, func(v: float) -> void:
		vision_overlay.right_offset_y = v
		vision_overlay._apply_shader_settings()
	)

	_add_section_header(root, "Shimmer + Distortion")
	controls["shimmer_intensity"] = _add_slider(root, "Blue Shimmer Intensity", 0.0, 2.0, 0.01, vision_overlay.shimmer_intensity, func(v: float) -> void:
		vision_overlay.shimmer_intensity = v
		vision_overlay._apply_shader_settings()
	)
	controls["shimmer_speed"] = _add_slider(root, "Blue Shimmer Speed", 0.1, 12.0, 0.01, vision_overlay.shimmer_speed, func(v: float) -> void:
		vision_overlay.shimmer_speed = v
		vision_overlay._apply_shader_settings()
	)
	controls["dist_amp"] = _add_slider(root, "Distortion Amplitude", 0.0, 0.02, 0.0001, vision_overlay.distortion_amplitude, func(v: float) -> void:
		vision_overlay.distortion_amplitude = v
		vision_overlay._apply_shader_settings()
	)
	controls["dist_freq"] = _add_slider(root, "Distortion Frequency", 1.0, 160.0, 0.1, vision_overlay.distortion_frequency, func(v: float) -> void:
		vision_overlay.distortion_frequency = v
		vision_overlay._apply_shader_settings()
	)

	_add_section_header(root, "Floaters")
	var fs = vision_overlay.floater_system
	controls["small_count"] = _add_spin(root, "Small Count", 0, 1200, 1, fs.small_count, func(v: float) -> void:
		fs.small_count = int(v)
		fs.randomize_instances()
	)
	controls["large_count"] = _add_spin(root, "Large Count", 0, 300, 1, fs.large_count, func(v: float) -> void:
		fs.large_count = int(v)
		fs.randomize_instances()
	)
	controls["small_size_min"] = _add_slider(root, "Small Size Min", 1.0, 40.0, 0.1, fs.small_size_range.x, func(v: float) -> void:
		fs.small_size_range.x = v
		fs.randomize_instances()
	)
	controls["small_size_max"] = _add_slider(root, "Small Size Max", 2.0, 60.0, 0.1, fs.small_size_range.y, func(v: float) -> void:
		fs.small_size_range.y = v
		fs.randomize_instances()
	)
	controls["large_size_min"] = _add_slider(root, "Large Size Min", 8.0, 180.0, 0.5, fs.large_size_range.x, func(v: float) -> void:
		fs.large_size_range.x = v
		fs.randomize_instances()
	)
	controls["large_size_max"] = _add_slider(root, "Large Size Max", 12.0, 260.0, 0.5, fs.large_size_range.y, func(v: float) -> void:
		fs.large_size_range.y = v
		fs.randomize_instances()
	)
	controls["small_opacity"] = _add_slider(root, "Small Opacity", 0.0, 1.0, 0.01, fs.small_opacity, func(v: float) -> void:
		fs.small_opacity = v
	)
	controls["large_opacity"] = _add_slider(root, "Large Opacity", 0.0, 1.0, 0.01, fs.large_opacity, func(v: float) -> void:
		fs.large_opacity = v
	)
	controls["small_response"] = _add_slider(root, "Small Motion Response", 0.0, 2.0, 0.01, fs.small_response, func(v: float) -> void:
		fs.small_response = v
	)
	controls["large_response"] = _add_slider(root, "Large Motion Response", 0.0, 2.0, 0.01, fs.large_response, func(v: float) -> void:
		fs.large_response = v
	)
	controls["small_damping"] = _add_slider(root, "Small Damping", 0.0, 20.0, 0.05, fs.small_damping, func(v: float) -> void:
		fs.small_damping = v
	)
	controls["large_damping"] = _add_slider(root, "Large Damping", 0.0, 20.0, 0.05, fs.large_damping, func(v: float) -> void:
		fs.large_damping = v
	)
	controls["small_settle_speed"] = _add_slider(root, "Small Settle Speed", 0.0, 80.0, 0.1, fs.small_settle_speed, func(v: float) -> void:
		fs.small_settle_speed = v
	)
	controls["large_settle_speed"] = _add_slider(root, "Large Settle Speed", 0.0, 80.0, 0.1, fs.large_settle_speed, func(v: float) -> void:
		fs.large_settle_speed = v
	)
	controls["small_settle_decay"] = _add_slider(root, "Small Settle Decay", 0.0, 8.0, 0.01, fs.small_settle_decay, func(v: float) -> void:
		fs.small_settle_decay = v
	)
	controls["large_settle_decay"] = _add_slider(root, "Large Settle Decay", 0.0, 8.0, 0.01, fs.large_settle_decay, func(v: float) -> void:
		fs.large_settle_decay = v
	)

	var floater_editor_btn := Button.new()
	floater_editor_btn.text = "Open Floater Editor"
	floater_editor_btn.pressed.connect(func() -> void:
		floater_editor.open_editor(vision_overlay.floater_system.get_templates())
	)
	root.add_child(floater_editor_btn)

	_add_section_header(root, "Motion Haze")
	var hs = vision_overlay.haze_system
	controls["haze_cap"] = _add_slider(root, "Max Haze Cap", 0.0, 1.0, 0.01, hs.max_intensity_cap, func(v: float) -> void:
		hs.max_intensity_cap = v
		hs.set_settings(hs.get_settings())
	)
	controls["haze_build"] = _add_slider(root, "Build Rate", 0.0, 8.0, 0.01, hs.build_rate, func(v: float) -> void:
		hs.build_rate = v
		hs.set_settings(hs.get_settings())
	)
	controls["haze_clear"] = _add_slider(root, "Clear Time", 1.0, 40.0, 0.1, hs.clear_time, func(v: float) -> void:
		hs.clear_time = v
		hs.set_settings(hs.get_settings())
	)
	controls["haze_noise"] = _add_slider(root, "Noise Scale", 1.0, 40.0, 0.1, hs.noise_scale, func(v: float) -> void:
		hs.noise_scale = v
		hs.set_settings(hs.get_settings())
	)
	controls["haze_grain"] = _add_slider(root, "Grain Amount", 0.0, 2.0, 0.01, hs.grain_amount, func(v: float) -> void:
		hs.grain_amount = v
		hs.set_settings(hs.get_settings())
	)
	controls["haze_tint"] = _add_color_picker(root, "Haze Tint", hs.tint_color, func(c: Color) -> void:
		hs.tint_color = c
		hs.set_settings(hs.get_settings())
	)

	var haze_editor_btn := Button.new()
	haze_editor_btn.text = "Open Haze Editor"
	haze_editor_btn.pressed.connect(func() -> void:
		haze_editor.open_editor(vision_overlay.haze_system.get_mask_image_copy())
	)
	root.add_child(haze_editor_btn)

	_add_section_header(root, "Presets")
	var preset_row := HBoxContainer.new()
	root.add_child(preset_row)

	var save_btn := Button.new()
	save_btn.text = "Save Preset"
	save_btn.tooltip_text = "Save current full simulation config to user://"
	save_btn.pressed.connect(func() -> void:
		_save_preset(USER_PRESET_PATH)
	)
	preset_row.add_child(save_btn)

	var load_btn := Button.new()
	load_btn.text = "Load Preset"
	load_btn.tooltip_text = "Load user preset from user://"
	load_btn.pressed.connect(func() -> void:
		_load_preset(USER_PRESET_PATH)
	)
	preset_row.add_child(load_btn)

	var load_default_btn := Button.new()
	load_default_btn.text = "Load Default"
	load_default_btn.pressed.connect(func() -> void:
		_load_preset(DEFAULT_PRESET_PATH)
	)
	preset_row.add_child(load_default_btn)

	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(status_label)

func _add_section_header(parent: VBoxContainer, text: String) -> void:
	var sep := HSeparator.new()
	parent.add_child(sep)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 15)
	parent.add_child(label)

func _add_checkbox(parent: VBoxContainer, text: String, initial: bool, on_change: Callable) -> CheckBox:
	var box := CheckBox.new()
	box.text = text
	box.button_pressed = initial
	box.toggled.connect(func(v: bool) -> void:
		if _ui_syncing:
			return
		on_change.call(v)
	)
	parent.add_child(box)
	return box

func _add_spin(parent: VBoxContainer, label_text: String, min_v: float, max_v: float, step: float, initial: float, on_change: Callable) -> SpinBox:
	var row := HBoxContainer.new()
	parent.add_child(row)

	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(150, 0)
	row.add_child(label)

	var spin := SpinBox.new()
	spin.min_value = min_v
	spin.max_value = max_v
	spin.step = step
	spin.value = initial
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.value_changed.connect(func(v: float) -> void:
		if _ui_syncing:
			return
		on_change.call(v)
	)
	row.add_child(spin)
	return spin

func _add_slider(parent: VBoxContainer, label_text: String, min_v: float, max_v: float, step: float, initial: float, on_change: Callable) -> HSlider:
	var wrapper := VBoxContainer.new()
	parent.add_child(wrapper)

	var top := HBoxContainer.new()
	wrapper.add_child(top)

	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(170, 0)
	top.add_child(label)

	var value_label := Label.new()
	value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(value_label)

	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.value = initial
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(v: float) -> void:
		value_label.text = "%.3f" % v
		if _ui_syncing:
			return
		on_change.call(v)
	)
	wrapper.add_child(slider)
	value_label.text = "%.3f" % initial
	return slider

func _add_color_picker(parent: VBoxContainer, label_text: String, initial: Color, on_change: Callable) -> ColorPickerButton:
	var row := HBoxContainer.new()
	parent.add_child(row)

	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(150, 0)
	row.add_child(label)

	var picker := ColorPickerButton.new()
	picker.color = initial
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.color_changed.connect(func(c: Color) -> void:
		if _ui_syncing:
			return
		on_change.call(c)
	)
	row.add_child(picker)
	return picker

func _set_impaired_enabled(enabled: bool) -> void:
	vision_overlay.set_impaired_enabled(enabled)
	mode_label.text = "Mode: %s" % ("Impaired Vision" if enabled else "Normal Vision")
	mode_label.modulate = Color(0.45, 0.85, 1.0) if enabled else Color(0.8, 1.0, 0.8)

func _set_panel_open(open: bool) -> void:
	_panel_open = open
	if control_panel:
		control_panel.visible = _panel_open

	if _panel_open:
		player.set_pov_enabled(false)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		vision_overlay.set_floater_fade_paused(true)
		_status("Panel open (R to close)")
	else:
		player.set_pov_enabled(true)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		vision_overlay.set_floater_fade_paused(false)
		_status("Panel hidden (R to open)")

func _regenerate_world(seed_value: int) -> void:
	terrain.generate(seed_value)
	scatter.regenerate(seed_value)
	_status("Regenerated desert with seed %d" % seed_value)

func _save_preset(path: String) -> void:
	var preset := _capture_preset()
	var err: int = CONFIG_PRESET_SCRIPT.save_to_file(path, preset)
	if err == OK:
		_status("Saved preset to %s" % path)
	else:
		_status("Preset save failed: %s" % err)

func _load_preset(path: String) -> void:
	if not FileAccess.file_exists(path):
		_status("Preset not found: %s" % path)
		return
	var preset: Dictionary = CONFIG_PRESET_SCRIPT.load_from_file(path)
	if preset.is_empty():
		_status("Preset invalid: %s" % path)
		return
	_apply_preset(preset)
	_status("Loaded preset from %s" % path)

func _capture_preset() -> Dictionary:
	var preset := {
		"seed": int((controls["terrain_seed"] as SpinBox).value),
		"impaired_enabled": vision_overlay.impaired_enabled,
		"mask": vision_overlay.get_mask_settings(),
		"floaters": vision_overlay.floater_system.get_settings(),
		"haze": vision_overlay.haze_system.get_settings(),
		"templates": _serialize_templates(vision_overlay.floater_system.get_templates()),
		"haze_mask_b64": _encode_image_to_b64(vision_overlay.haze_system.get_mask_image_copy()),
	}
	return preset

func _apply_preset(preset: Dictionary) -> void:
	if preset.has("seed"):
		var seed := int(preset["seed"])
		(controls["terrain_seed"] as SpinBox).value = seed
		_regenerate_world(seed)

	if preset.has("mask") and typeof(preset["mask"]) == TYPE_DICTIONARY:
		vision_overlay.set_mask_settings(preset["mask"])
	if preset.has("floaters") and typeof(preset["floaters"]) == TYPE_DICTIONARY:
		vision_overlay.floater_system.set_settings(preset["floaters"])
	if preset.has("haze") and typeof(preset["haze"]) == TYPE_DICTIONARY:
		vision_overlay.haze_system.set_settings(preset["haze"])

	if preset.has("templates") and typeof(preset["templates"]) == TYPE_ARRAY:
		var templates := _deserialize_templates(preset["templates"])
		vision_overlay.floater_system.set_templates(templates)
		if floater_editor:
			floater_editor.set_templates_data(templates)

	if preset.has("haze_mask_b64"):
		var mask := _decode_image_from_b64(String(preset["haze_mask_b64"]))
		if mask != null:
			vision_overlay.haze_system.set_mask_image(mask)

	if preset.has("impaired_enabled"):
		_set_impaired_enabled(bool(preset["impaired_enabled"]))

	_sync_controls_from_state()

func _sync_controls_from_state() -> void:
	_ui_syncing = true
	(controls["impaired_toggle"] as CheckBox).button_pressed = vision_overlay.impaired_enabled

	(controls["left_width"] as HSlider).value = vision_overlay.left_width
	(controls["left_height"] as HSlider).value = vision_overlay.left_height
	(controls["right_width"] as HSlider).value = vision_overlay.right_width
	(controls["right_height"] as HSlider).value = vision_overlay.right_height
	(controls["left_offset_x"] as HSlider).value = vision_overlay.left_offset_x
	(controls["left_offset_y"] as HSlider).value = vision_overlay.left_offset_y
	(controls["right_offset_x"] as HSlider).value = vision_overlay.right_offset_x
	(controls["right_offset_y"] as HSlider).value = vision_overlay.right_offset_y
	(controls["shimmer_intensity"] as HSlider).value = vision_overlay.shimmer_intensity
	(controls["shimmer_speed"] as HSlider).value = vision_overlay.shimmer_speed
	(controls["dist_amp"] as HSlider).value = vision_overlay.distortion_amplitude
	(controls["dist_freq"] as HSlider).value = vision_overlay.distortion_frequency

	var fs = vision_overlay.floater_system
	(controls["small_count"] as SpinBox).value = fs.small_count
	(controls["large_count"] as SpinBox).value = fs.large_count
	(controls["small_size_min"] as HSlider).value = fs.small_size_range.x
	(controls["small_size_max"] as HSlider).value = fs.small_size_range.y
	(controls["large_size_min"] as HSlider).value = fs.large_size_range.x
	(controls["large_size_max"] as HSlider).value = fs.large_size_range.y
	(controls["small_opacity"] as HSlider).value = fs.small_opacity
	(controls["large_opacity"] as HSlider).value = fs.large_opacity
	(controls["small_response"] as HSlider).value = fs.small_response
	(controls["large_response"] as HSlider).value = fs.large_response
	(controls["small_damping"] as HSlider).value = fs.small_damping
	(controls["large_damping"] as HSlider).value = fs.large_damping
	(controls["small_settle_speed"] as HSlider).value = fs.small_settle_speed
	(controls["large_settle_speed"] as HSlider).value = fs.large_settle_speed
	(controls["small_settle_decay"] as HSlider).value = fs.small_settle_decay
	(controls["large_settle_decay"] as HSlider).value = fs.large_settle_decay

	var hs = vision_overlay.haze_system
	(controls["haze_cap"] as HSlider).value = hs.max_intensity_cap
	(controls["haze_build"] as HSlider).value = hs.build_rate
	(controls["haze_clear"] as HSlider).value = hs.clear_time
	(controls["haze_noise"] as HSlider).value = hs.noise_scale
	(controls["haze_grain"] as HSlider).value = hs.grain_amount
	(controls["haze_tint"] as ColorPickerButton).color = hs.tint_color

	_ui_syncing = false

func _serialize_templates(templates: Array) -> Array:
	var out: Array = []
	for t in templates:
		if typeof(t) != TYPE_DICTIONARY:
			continue
		var img: Image = t.get("image", null)
		if img == null:
			continue
		out.append({
			"name": String(t.get("name", "Template")),
			"assigned_class": String(t.get("assigned_class", "small")),
			"blurry": bool(t.get("blurry", false)),
			"count": int(t.get("count", 1)),
			"image_b64": _encode_image_to_b64(img),
		})
	return out

func _deserialize_templates(serialized: Array) -> Array:
	var out: Array = []
	for item in serialized:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var img := _decode_image_from_b64(String(item.get("image_b64", "")))
		if img == null:
			continue
		out.append({
			"name": String(item.get("name", "Template")),
			"assigned_class": String(item.get("assigned_class", "small")),
			"blurry": bool(item.get("blurry", false)),
			"count": int(item.get("count", 1)),
			"image": img,
			"texture": ImageTexture.create_from_image(img),
		})
	return out

func _encode_image_to_b64(image: Image) -> String:
	if image == null:
		return ""
	var png := image.save_png_to_buffer()
	if png.is_empty():
		return ""
	return Marshalls.raw_to_base64(png)

func _decode_image_from_b64(payload: String) -> Image:
	if payload.is_empty():
		return null
	var raw := Marshalls.base64_to_raw(payload)
	if raw.is_empty():
		return null
	var img := Image.new()
	if img.load_png_from_buffer(raw) != OK:
		return null
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img

func _on_floater_templates_changed(updated_templates: Array) -> void:
	vision_overlay.floater_system.set_templates(updated_templates)

func _status(text: String) -> void:
	if status_label:
		status_label.text = text
