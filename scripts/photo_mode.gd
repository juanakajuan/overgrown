class_name PhotoMode
extends CanvasLayer
## Free/orbital photo camera, 4 cozy visual filter presets, Hide UI toggle, and PNG snapshots.

signal entered
signal exited
signal snapshot_saved(path: String)

const PRESETS: Array[Dictionary] = [
	{
		id = &"natural",
		label = "Natural",
		exposure_mul = 1.0,
		brightness = 1.0,
		contrast_mul = 1.0,
		saturation_mul = 1.0,
		glow = false,
		glow_intensity = 0.0,
		glow_strength = 0.0,
		glow_bloom = 0.0,
		glow_threshold = 1.0,
		tint = Color(1.0, 1.0, 1.0, 0.0),
		vignette = 0.0,
	},
	{
		id = &"warm_film",
		label = "Warm Film",
		exposure_mul = 1.03,
		brightness = 1.03,
		contrast_mul = 1.12,
		saturation_mul = 0.96,
		glow = true,
		glow_intensity = 0.35,
		glow_strength = 0.65,
		glow_bloom = 0.14,
		glow_threshold = 0.95,
		tint = Color(1.0, 0.78, 0.48, 0.13),
		vignette = 0.28,
	},
	{
		id = &"golden_bloom",
		label = "Golden Bloom",
		exposure_mul = 1.10,
		brightness = 1.05,
		contrast_mul = 1.04,
		saturation_mul = 1.18,
		glow = true,
		glow_intensity = 0.85,
		glow_strength = 0.95,
		glow_bloom = 0.32,
		glow_threshold = 0.72,
		tint = Color(1.0, 0.86, 0.52, 0.11),
		vignette = 0.16,
	},
	{
		id = &"crisp_pastel",
		label = "Crisp Pastel",
		exposure_mul = 1.07,
		brightness = 1.08,
		contrast_mul = 0.92,
		saturation_mul = 0.86,
		glow = true,
		glow_intensity = 0.28,
		glow_strength = 0.55,
		glow_bloom = 0.12,
		glow_threshold = 0.90,
		tint = Color(0.86, 0.96, 1.0, 0.10),
		vignette = 0.10,
	},
]

const PHOTOS_DIR := "user://photos"

var main: Node3D
var active := false
var ui_hidden := false
var preset_index := 0
var last_saved_path := ""
var snapshot_count := 0

var _target := Vector3.ZERO
var _yaw := 0.0
var _pitch := -0.45
var _distance := 4.5
var _dragging := false
var _panning := false
var _capturing := false
var _prev_hud_visible := true
var _env_backup: Dictionary = {}
var _attr_backup: Dictionary = {}

var _root: Control
var _grade_tint: ColorRect
var _vignette_rect: ColorRect
var _flash_rect: ColorRect
var _chrome: Control
var _preset_buttons: Array[Button] = []
var _hide_btn: Button
var _snap_btn: Button
var _exit_btn: Button
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween


func _ready() -> void:
	main = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 15
	visible = false
	_build_ui()


func _build_ui() -> void:
	var hud: Hud = main.hud
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_grade_tint = ColorRect.new()
	_grade_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_grade_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grade_tint.color = Color(1, 1, 1, 0)
	_root.add_child(_grade_tint)

	_vignette_rect = ColorRect.new()
	_vignette_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v_mat := ShaderMaterial.new()
	var v_shader := Shader.new()
	v_shader.code = """
shader_type canvas_item;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 uv = UV - vec2(0.5);
	float d = length(uv * vec2(1.15, 1.0));
	float vig = smoothstep(0.38, 0.88, d) * strength;
	COLOR = vec4(0.09, 0.07, 0.04, vig);
}
"""
	v_mat.shader = v_shader
	_vignette_rect.material = v_mat
	_root.add_child(_vignette_rect)

	_chrome = Control.new()
	_chrome.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_chrome)

	var top_bar := PanelContainer.new()
	top_bar.add_theme_stylebox_override("panel", hud._box(Hud.NIGHT, 18, Vector2(20, 10)))
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._pin(top_bar, _chrome, Vector2(0, 0), Vector2(36, 26), Vector2(690, 46))
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(top_row)
	top_row.add_child(hud._label("Photo Mode", hud._display, 22, Hud.GOLD))
	top_row.add_child(hud._label("Drag: Orbit  ·  WASD/QE: Move  ·  Scroll: Zoom  ·  H: Hide UI  ·  Space: Snap", hud._strong, 14, Hud.PAPER))

	var dock := PanelContainer.new()
	dock.add_theme_stylebox_override("panel", hud._box(Hud.PAPER, 26, Vector2(22, 14), 24))
	dock.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hud._pin(dock, _chrome, Vector2(0.5, 1), Vector2(-470, -104), Vector2(940, 74))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	dock.add_child(row)

	_preset_buttons.clear()
	for i in PRESETS.size():
		var p := PRESETS[i]
		var btn := _make_btn(str(p.label), hud._strong, 16, Hud.PAPER_DIM, Hud.INK)
		btn.custom_minimum_size = Vector2(120, 44)
		var idx := i
		btn.pressed.connect(func() -> void:
			Sfx.play("click", -16, 1.15)
			set_preset(idx))
		row.add_child(btn)
		_preset_buttons.append(btn)

	var sep := VSeparator.new()
	row.add_child(sep)

	_hide_btn = _make_btn("Hide UI (H)", hud._strong, 15, Hud.PAPER_DIM, Hud.INK)
	_hide_btn.custom_minimum_size = Vector2(118, 44)
	_hide_btn.pressed.connect(func() -> void:
		Sfx.play("click", -16, 1.05)
		set_ui_hidden(not ui_hidden))
	row.add_child(_hide_btn)

	_snap_btn = _make_btn("Snapshot", hud._display, 19, Hud.CORAL, Hud.PAPER)
	_snap_btn.custom_minimum_size = Vector2(138, 44)
	_snap_btn.pressed.connect(take_snapshot)
	row.add_child(_snap_btn)

	_exit_btn = _make_btn("Exit", hud._strong, 16, Hud.INK, Hud.PAPER)
	_exit_btn.custom_minimum_size = Vector2(82, 44)
	_exit_btn.pressed.connect(exit)
	row.add_child(_exit_btn)

	_toast_panel = PanelContainer.new()
	_toast_panel.add_theme_stylebox_override("panel", hud._box(Hud.PAPER, 20, Vector2(22, 10), 18))
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hud._pin(_toast_panel, _root, Vector2(0.5, 0), Vector2(-260, 28), Vector2(520, 44))
	_toast_label = hud._label("", hud._strong, 16, Hud.INK)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast_label)
	_toast_panel.modulate.a = 0.0

	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(1.0, 0.99, 0.95, 0.0)
	_root.add_child(_flash_rect)

	_refresh_preset_buttons()


func _make_btn(text: String, font: Font, size: int, bg: Color, fg: Color) -> Button:
	var hud: Hud = main.hud
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", size)
	for s: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(s, fg)
	b.add_theme_stylebox_override("normal", hud._box(bg, 16, Vector2(14, 8)))
	b.add_theme_stylebox_override("hover", hud._box(bg.lightened(0.09), 16, Vector2(14, 8)))
	b.add_theme_stylebox_override("pressed", hud._box(bg.darkened(0.10), 16, Vector2(14, 8)))
	return b


func _refresh_preset_buttons() -> void:
	var hud: Hud = main.hud
	for i in _preset_buttons.size():
		var b := _preset_buttons[i]
		var selected := i == preset_index
		var bg := Hud.LEAF if selected else Hud.PAPER_DIM
		var fg := Hud.PAPER if selected else Hud.INK
		b.add_theme_stylebox_override("normal", hud._box(bg, 16, Vector2(14, 8)))
		b.add_theme_stylebox_override("hover", hud._box(bg.lightened(0.08), 16, Vector2(14, 8)))
		b.add_theme_stylebox_override("pressed", hud._box(bg.darkened(0.10), 16, Vector2(14, 8)))
		for s: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(s, fg)


func enter() -> void:
	if active: return
	if main.state not in [main.State.MOWING, main.State.DOCKED]: return
	if main.timelapse and main.timelapse.active: return
	active = true
	ui_hidden = false
	_dragging = false
	_panning = false
	_prev_hud_visible = main.hud.visible
	main.hud.visible = false
	get_tree().paused = true
	_backup_environment()
	_init_camera()
	_chrome.visible = true
	_toast_panel.modulate.a = 0.0
	visible = true
	apply_preset(preset_index)
	_apply_camera()
	Sfx.play("click", -14, 1.2)
	entered.emit()


func exit() -> void:
	if not active: return
	active = false
	ui_hidden = false
	_dragging = false
	_panning = false
	visible = false
	_restore_environment()
	main.hud.visible = _prev_hud_visible
	main._snap_camera()
	main._move_camera(0.0)
	if main.weather:
		main.weather.update(0.0, main.garden, main.lawn, main._cam_look)
	get_tree().paused = false
	Sfx.play("click", -16, 0.95)
	exited.emit()


func toggle() -> void:
	if active: exit()
	else: enter()


func set_ui_hidden(hidden: bool) -> void:
	ui_hidden = hidden
	if _chrome: _chrome.visible = not hidden


func set_preset(index: int) -> void:
	preset_index = clampi(index, 0, PRESETS.size() - 1)
	_refresh_preset_buttons()
	if active:
		apply_preset(preset_index)


func set_preset_by_id(id: StringName) -> bool:
	for i in PRESETS.size():
		if PRESETS[i].id == id:
			set_preset(i)
			return true
	return false


func current_preset() -> Dictionary:
	return PRESETS[preset_index]


func _backup_environment() -> void:
	_env_backup.clear()
	_attr_backup.clear()
	var env: Environment = main.garden.environment if main.garden else null
	if env:
		_env_backup = {
			tonemap_exposure = env.tonemap_exposure,
			adjustment_enabled = env.adjustment_enabled,
			adjustment_brightness = env.adjustment_brightness,
			adjustment_contrast = env.adjustment_contrast,
			adjustment_saturation = env.adjustment_saturation,
			glow_enabled = env.glow_enabled,
			glow_intensity = env.glow_intensity,
			glow_strength = env.glow_strength,
			glow_bloom = env.glow_bloom,
			glow_hdr_threshold = env.glow_hdr_threshold,
		}
	var attrs: CameraAttributesPractical = main._attributes
	if attrs:
		_attr_backup = {
			dof_far = attrs.dof_blur_far_enabled,
			dof_near = attrs.dof_blur_near_enabled,
			exposure_mul = attrs.exposure_multiplier,
		}
		attrs.dof_blur_far_enabled = false
		attrs.dof_blur_near_enabled = false
		attrs.exposure_multiplier = 1.0


func _restore_environment() -> void:
	var env: Environment = main.garden.environment if main.garden else null
	if env and not _env_backup.is_empty():
		env.tonemap_exposure = _env_backup.tonemap_exposure
		env.adjustment_enabled = _env_backup.adjustment_enabled
		env.adjustment_brightness = _env_backup.adjustment_brightness
		env.adjustment_contrast = _env_backup.adjustment_contrast
		env.adjustment_saturation = _env_backup.adjustment_saturation
		env.glow_enabled = _env_backup.glow_enabled
		env.glow_intensity = _env_backup.glow_intensity
		env.glow_strength = _env_backup.glow_strength
		env.glow_bloom = _env_backup.glow_bloom
		env.glow_hdr_threshold = _env_backup.glow_hdr_threshold
	var attrs: CameraAttributesPractical = main._attributes
	if attrs and not _attr_backup.is_empty():
		attrs.dof_blur_far_enabled = _attr_backup.dof_far
		attrs.dof_blur_near_enabled = _attr_backup.dof_near
		attrs.exposure_multiplier = _attr_backup.exposure_mul
	if _grade_tint: _grade_tint.color = Color(1, 1, 1, 0)
	if _vignette_rect and _vignette_rect.material:
		(_vignette_rect.material as ShaderMaterial).set_shader_parameter(&"strength", 0.0)


func apply_preset(index: int) -> void:
	var p := PRESETS[clampi(index, 0, PRESETS.size() - 1)]
	var env: Environment = main.garden.environment if main.garden else null
	if env and not _env_backup.is_empty():
		env.tonemap_exposure = float(_env_backup.tonemap_exposure) * float(p.exposure_mul)
		env.adjustment_enabled = true
		env.adjustment_brightness = float(p.brightness)
		env.adjustment_contrast = float(_env_backup.adjustment_contrast) * float(p.contrast_mul)
		env.adjustment_saturation = float(_env_backup.adjustment_saturation) * float(p.saturation_mul)
		env.glow_enabled = bool(p.glow)
		env.glow_intensity = float(p.glow_intensity)
		env.glow_strength = float(p.glow_strength)
		env.glow_bloom = float(p.glow_bloom)
		env.glow_hdr_threshold = float(p.glow_threshold)
	if _grade_tint:
		_grade_tint.color = p.tint
	if _vignette_rect and _vignette_rect.material:
		(_vignette_rect.material as ShaderMaterial).set_shader_parameter(&"strength", float(p.vignette))


func _init_camera() -> void:
	var cam: Camera3D = main.camera
	var m_pos: Vector3 = main.mower.position + Vector3(0.0, 0.35, 0.0)
	_target = m_pos
	var offset := cam.position - _target
	_distance = clampf(offset.length(), 1.8, 22.0)
	if offset.length_squared() < 0.01:
		offset = Vector3(0.0, 2.8, 4.2)
		_distance = offset.length()
	_yaw = atan2(offset.x, offset.z)
	_pitch = clampf(asin(clampf(offset.y / _distance, -0.95, 0.95)), 0.10, 1.38)
	cam.fov = 42.0


func _apply_camera() -> void:
	var cam: Camera3D = main.camera
	var horiz := cos(_pitch) * _distance
	var pos := _target + Vector3(sin(_yaw) * horiz, sin(_pitch) * _distance, cos(_yaw) * horiz)
	pos.y = maxf(0.28, pos.y)
	cam.look_at_from_position(pos, _target)


func set_camera_orbit(target: Vector3, yaw: float, pitch: float, distance: float) -> void:
	_target = target
	_yaw = yaw
	_pitch = clampf(pitch, 0.08, 1.42)
	_distance = clampf(distance, 1.4, 28.0)
	if active:
		_apply_camera()


func take_snapshot() -> String:
	if not active or _capturing: return ""
	_capturing = true
	var abs_dir := ProjectSettings.globalize_path(PHOTOS_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var stamp := Time.get_datetime_string_from_system(false, false).replace(":", "-").replace("T", "_")
	snapshot_count += 1
	var filename := "overgrown_%s_%02d.png" % [stamp, snapshot_count]
	var user_path := PHOTOS_DIR.path_join(filename)
	var abs_path := ProjectSettings.globalize_path(user_path)

	var was_chrome := _chrome.visible
	var was_toast := _toast_panel.visible
	_chrome.visible = false
	_toast_panel.visible = false

	var img: Image
	if DisplayServer.get_name() == "headless":
		img = Image.create(64, 36, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.36, 0.54, 0.24, 1.0))
	else:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		img = get_viewport().get_texture().get_image()

	var err := img.save_png(abs_path)
	_chrome.visible = was_chrome and not ui_hidden
	_toast_panel.visible = was_toast
	_capturing = false

	if err == OK:
		last_saved_path = abs_path
		_play_shutter_flash()
		_show_toast("Saved  ·  photos/%s" % filename)
		Sfx.play("click", -6, 1.35)
		snapshot_saved.emit(abs_path)
		return abs_path
	_show_toast("Snapshot failed (%s)" % error_string(err))
	return ""


func _play_shutter_flash() -> void:
	_flash_rect.color.a = 0.85
	var t := create_tween()
	t.tween_property(_flash_rect, "color:a", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _show_toast(msg: String) -> void:
	_toast_label.text = msg
	_toast_panel.visible = true
	if _toast_tween: _toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.14)
	_toast_tween.tween_interval(2.8)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.45)


func _process(dt: float) -> void:
	if not active: return
	var move := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	)
	var lift := float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
	if move != Vector2.ZERO or lift != 0.0:
		var speed := clampf(_distance * 1.15, 3.5, 16.0)
		var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
		var back := Vector3(sin(_yaw), 0.0, cos(_yaw))
		var delta := (right * move.x + back * move.y).limit_length(1.0) * speed * dt
		delta.y = lift * speed * 0.65 * dt
		_target += delta
		var lim: float = (float(main.lawn.half) if main.lawn else 12.0) + 6.0
		_target.x = clampf(_target.x, -lim, lim)
		_target.z = clampf(_target.z, -lim, lim)
		_target.y = clampf(_target.y, 0.15, 12.0)
		_apply_camera()


func _unhandled_input(event: InputEvent) -> void:
	if not active: return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE, KEY_P:
				exit()
				get_viewport().set_input_as_handled()
				return
			KEY_H:
				set_ui_hidden(not ui_hidden)
				get_viewport().set_input_as_handled()
				return
			KEY_SPACE:
				take_snapshot()
				get_viewport().set_input_as_handled()
				return
			KEY_1:
				set_preset(0)
				get_viewport().set_input_as_handled()
				return
			KEY_2:
				set_preset(1)
				get_viewport().set_input_as_handled()
				return
			KEY_3:
				set_preset(2)
				get_viewport().set_input_as_handled()
				return
			KEY_4:
				set_preset(3)
				get_viewport().set_input_as_handled()
				return
			KEY_EQUAL, KEY_KP_ADD:
				_distance = clampf(_distance - 0.8, 1.4, 28.0)
				_apply_camera()
				get_viewport().set_input_as_handled()
				return
			KEY_MINUS, KEY_KP_SUBTRACT:
				_distance = clampf(_distance + 0.8, 1.4, 28.0)
				_apply_camera()
				get_viewport().set_input_as_handled()
				return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = event.pressed
			get_viewport().set_input_as_handled()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = clampf(_distance * 0.88, 1.4, 28.0)
			_apply_camera()
			get_viewport().set_input_as_handled()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = clampf(_distance * 1.14, 1.4, 28.0)
			_apply_camera()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if _dragging:
			_yaw -= event.relative.x * 0.0055
			_pitch = clampf(_pitch + event.relative.y * 0.0048, 0.08, 1.42)
			_apply_camera()
			get_viewport().set_input_as_handled()
		elif _panning:
			var scale := _distance * 0.0022
			var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
			var back := Vector3(sin(_yaw), 0.0, cos(_yaw))
			_target -= (right * event.relative.x + back * event.relative.y) * scale
			var lim: float = (float(main.lawn.half) if main.lawn else 12.0) + 6.0
			_target.x = clampf(_target.x, -lim, lim)
			_target.z = clampf(_target.z, -lim, lim)
			_apply_camera()
			get_viewport().set_input_as_handled()
