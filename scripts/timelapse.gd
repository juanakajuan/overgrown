class_name Timelapse
extends CanvasLayer
## Records compact mowing strokes per lawn and replays 0% -> 97% restoration from an overhead showcase angle.

signal started
signal finished

const DURATION := 4.5
const MAX_STROKES := 2400

var main: Node3D
var active := false
var auto_play := true
var progress := 0.0
var completed := false

var _elapsed := 0.0
var _strokes: Array[Dictionary] = []
var _stroke_cursor := 0
var _saved_cut_data := PackedByteArray()
var _saved_cut_cells := 0
var _saved_uncut_bins := PackedInt32Array()
var _saved_mower_pos := Vector2.ZERO
var _saved_mower_heading := 0.0
var _saved_hud_visible := true
var _saved_dof_far := false
var _saved_dof_near := false
var _saved_exposure := 1.0
var _last_record_pos: Dictionary[String, Vector2] = {}

var _root: Control
var _title_label: Label
var _pct_label: Label
var _bar: Hud.Bar
var _replay_btn: Button
var _skip_btn: Button


func _ready() -> void:
	main = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 16
	visible = false
	_build_ui()


func _build_ui() -> void:
	var hud: Hud = main.hud
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var dock := PanelContainer.new()
	dock.add_theme_stylebox_override("panel", hud._box(Hud.PAPER, 26, Vector2(26, 16), 24))
	dock.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hud._pin(dock, _root, Vector2(0.5, 1), Vector2(-390, -116), Vector2(780, 86))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	dock.add_child(row)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	row.add_child(left)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	left.add_child(head)
	_title_label = hud._label("Lawn Timelapse", hud._display, 24, Hud.INK)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title_label)
	_pct_label = hud._label("0%", hud._strong, 20, Hud.LEAF)
	head.add_child(_pct_label)

	_bar = Hud.Bar.new()
	_bar.color = Hud.LEAF
	_bar.custom_minimum_size = Vector2(360, 14)
	left.add_child(_bar)

	_replay_btn = _make_btn("Replay", hud._strong, 17, Hud.PAPER_DIM, Hud.INK)
	_replay_btn.custom_minimum_size = Vector2(114, 46)
	_replay_btn.pressed.connect(func() -> void:
		Sfx.play("click", -16, 1.1)
		restart())
	row.add_child(_replay_btn)

	_skip_btn = _make_btn("Skip", hud._display, 20, Hud.CORAL, Hud.PAPER)
	_skip_btn.custom_minimum_size = Vector2(114, 46)
	_skip_btn.pressed.connect(stop)
	row.add_child(_skip_btn)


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
	b.add_theme_stylebox_override("normal", hud._box(bg, 18, Vector2(16, 8)))
	b.add_theme_stylebox_override("hover", hud._box(bg.lightened(0.09), 18, Vector2(16, 8)))
	b.add_theme_stylebox_override("pressed", hud._box(bg.darkened(0.10), 18, Vector2(16, 8)))
	return b


# ---------------------------------------------------------------- stroke recording

func record_stroke(lawn_id: String, center: Vector2, radius: float, direction: Vector2) -> void:
	if active: return
	var min_step := maxf(0.18, radius * 0.45)
	if _last_record_pos.has(lawn_id) and _last_record_pos[lawn_id].distance_squared_to(center) < min_step * min_step:
		return
	_last_record_pos[lawn_id] = center
	var arr: Array = Game.timelapse_strokes.get(lawn_id, [])
	# Compact 5-int tuple: [x*100, z*100, r*100, dx*100, dz*100]
	arr.append([
		roundi(center.x * 100.0),
		roundi(center.y * 100.0),
		maxi(15, roundi(radius * 100.0)),
		clampi(roundi(direction.x * 100.0), -100, 100),
		clampi(roundi(direction.y * 100.0), -100, 100),
	])
	if arr.size() > MAX_STROKES:
		# Thin every second sample in the older half to stay bounded and lightweight.
		var thinned: Array = []
		var half := arr.size() / 2
		for i in arr.size():
			if i >= half or (i % 2) == 0:
				thinned.append(arr[i])
		arr = thinned
	Game.timelapse_strokes[lawn_id] = arr


func stroke_count(lawn_id: String) -> int:
	var arr: Variant = Game.timelapse_strokes.get(lawn_id, [])
	return (arr as Array).size() if arr is Array else 0


func clear_lawn(lawn_id: String) -> void:
	Game.timelapse_strokes[lawn_id] = []
	_last_record_pos.erase(lawn_id)


# ---------------------------------------------------------------- playback

func play() -> void:
	if active or main.lawn == null: return
	if main.photo_mode and main.photo_mode.active:
		main.photo_mode.exit()
	active = true
	completed = false
	_elapsed = 0.0
	progress = 0.0
	_stroke_cursor = 0

	var lawn: Lawn = main.lawn
	_saved_cut_data = lawn.cut_data.duplicate()
	_saved_cut_cells = lawn.cut_cells
	_saved_uncut_bins = lawn._uncut_bins.duplicate()
	_saved_mower_pos = main.mower.ground()
	_saved_mower_heading = main.mower._heading
	_saved_hud_visible = main.hud.visible
	_saved_dof_far = main._attributes.dof_blur_far_enabled
	_saved_dof_near = main._attributes.dof_blur_near_enabled
	_saved_exposure = main._attributes.exposure_multiplier

	main._attributes.dof_blur_far_enabled = false
	main._attributes.dof_blur_near_enabled = false
	main._attributes.exposure_multiplier = 1.0

	_strokes = _build_playback_strokes(lawn)
	_title_label.text = "%s  ·  Timelapse" % Game.lawn_title(Game.lawn_id)
	_skip_btn.text = "Skip"
	main.hud.visible = false
	get_tree().paused = true
	visible = true

	_reset_canvas(lawn)
	_update_overhead_camera(0.0)
	_update_ui()
	Sfx.play("power_up", -12)
	started.emit()


func restart() -> void:
	if not active: return
	completed = false
	_elapsed = 0.0
	progress = 0.0
	_stroke_cursor = 0
	_skip_btn.text = "Skip"
	_reset_canvas(main.lawn)
	_update_ui()


func seek_fraction(frac: float) -> void:
	if not active: return
	var target := clampf(frac, 0.0, 1.0)
	_elapsed = target * DURATION
	progress = target
	_reset_canvas(main.lawn)
	_stroke_cursor = 0
	var count := int(round(target * _strokes.size()))
	_apply_strokes_up_to(count)
	if target >= 1.0:
		_finish_frame()
	else:
		completed = false
		_skip_btn.text = "Skip"
		main.lawn.flush_cut_texture()
	_update_overhead_camera(_elapsed)
	_update_ui()


func stop() -> void:
	if not active: return
	active = false
	visible = false
	var lawn: Lawn = main.lawn
	if lawn and not _saved_cut_data.is_empty():
		lawn.cut_data = _saved_cut_data.duplicate()
		lawn.cut_cells = _saved_cut_cells
		lawn._uncut_bins = _saved_uncut_bins.duplicate()
		lawn.flush_cut_texture()
	main.mower.place(_saved_mower_pos, _saved_mower_heading)
	main._attributes.dof_blur_far_enabled = _saved_dof_far
	main._attributes.dof_blur_near_enabled = _saved_dof_near
	main._attributes.exposure_multiplier = _saved_exposure
	main.hud.visible = _saved_hud_visible
	main._snap_camera()
	main._move_camera(0.0)
	get_tree().paused = false
	Sfx.play("click", -14, 1.0)
	finished.emit()


func _build_playback_strokes(lawn: Lawn) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var recorded: Variant = Game.timelapse_strokes.get(Game.lawn_id, [])
	if recorded is Array and (recorded as Array).size() >= 16:
		for item in recorded:
			if item is Array and (item as Array).size() >= 5:
				out.append({
					pos = Vector2(float(item[0]) / 100.0, float(item[1]) / 100.0),
					radius = maxf(0.28, float(item[2]) / 100.0),
					dir = Vector2(float(item[3]) / 100.0, float(item[4]) / 100.0).normalized(),
				})
		if out.size() >= 16:
			return out
	# Synthetic boustrophedon mowing path covering cut cells (for preview / legacy saves).
	var stripe_r := maxf(0.65, lawn.half * 0.065)
	var step := stripe_r * 1.45
	var y := lawn.mowable - stripe_r * 0.5
	var row_idx := 0
	while y >= -lawn.mowable:
		var dir_x := 1.0 if (row_idx % 2) == 0 else -1.0
		var x := -lawn.mowable if dir_x > 0.0 else lawn.mowable
		while (dir_x > 0.0 and x <= lawn.mowable) or (dir_x < 0.0 and x >= -lawn.mowable):
			var p := Vector2(x, y)
			var idx := lawn._index(p)
			if _saved_cut_data.size() > idx and _saved_cut_data[idx] >= 200:
				out.append({pos = p, radius = stripe_r * 1.25, dir = Vector2(dir_x, 0.0)})
			x += dir_x * step * 0.85
		y -= step
		row_idx += 1
	if out.is_empty():
		out.append({pos = lawn.dock, radius = 0.8, dir = Vector2.UP})
	return out


func _reset_canvas(lawn: Lawn) -> void:
	var blank := PackedInt32Array()
	blank.resize(Lawn.RES * Lawn.RES)
	blank.fill(0x00808000)
	var bytes := blank.to_byte_array()
	# Preserve route flags in alpha byte.
	if _saved_cut_data.size() == bytes.size():
		for i in range(3, bytes.size(), 4):
			bytes[i] = _saved_cut_data[i]
	lawn.cut_data = bytes
	lawn.flush_cut_texture()


func _apply_strokes_up_to(target_idx: int) -> void:
	var lawn: Lawn = main.lawn
	var limit := mini(target_idx, _strokes.size())
	while _stroke_cursor < limit:
		var s := _strokes[_stroke_cursor]
		_stamp_disc(lawn, s.pos, s.radius, s.dir)
		_stroke_cursor += 1
	if limit > 0:
		var last := _strokes[limit - 1]
		var dir: Vector2 = last.dir
		var heading := atan2(dir.x, -dir.y) if dir.length_squared() > 0.01 else 0.0
		main.mower.place(last.pos, heading)


func _stamp_disc(lawn: Lawn, center: Vector2, radius: float, direction: Vector2) -> void:
	var r := radius / lawn.cell
	var cx := (center.x + lawn.map_size * 0.5) / lawn.cell - 0.5
	var cy := (center.y + lawn.map_size * 0.5) / lawn.cell - 0.5
	var lo := int((lawn.map_size * 0.5 - lawn.half + 0.05) / lawn.cell)
	var hi := Lawn.RES - 1 - lo
	var dx := clampi(int(direction.x * 127.0) + 128, 0, 255)
	var dy := clampi(int(direction.y * 127.0) + 128, 0, 255)
	var r_sq := r * r
	var y_lo := maxi(ceili(cy - r), lo)
	var y_hi := mini(floori(cy + r), hi)
	var x_lo := maxi(ceili(cx - r), lo)
	var x_hi := mini(floori(cx + r), hi)
	for y in range(y_lo, y_hi + 1):
		var dy_f := y - cy
		var dy_sq := dy_f * dy_f
		var row := y * Lawn.RES
		for x in range(x_lo, x_hi + 1):
			var dx_f := x - cx
			var d_sq := dx_f * dx_f + dy_sq
			if d_sq >= r_sq: continue
			var i := (row + x) * 4
			if lawn.cut_data[i] < 255:
				lawn.cut_data[i] = 255
				lawn.cut_data[i + 1] = dx
				lawn.cut_data[i + 2] = dy


func _finish_frame() -> void:
	completed = true
	progress = 1.0
	_skip_btn.text = "Done"
	if main.lawn and not _saved_cut_data.is_empty():
		main.lawn.cut_data = _saved_cut_data.duplicate()
		main.lawn.flush_cut_texture()


func _update_overhead_camera(t: float) -> void:
	var h: float = float(main.lawn.half) if main.lawn else 12.0
	var sway: float = sin(t * 0.55) * h * 0.14
	var cam_pos := Vector3(sway, h * 1.92, h * 1.08)
	var look_at := Vector3(0.0, 0.0, 0.4)
	main.camera.fov = 44.0
	main.camera.look_at_from_position(cam_pos, look_at)


func _update_ui() -> void:
	var target_pct := clampf(float(_saved_cut_cells) / maxf(1.0, float(main.lawn.mowable_cells)), 0.0, 1.0)
	var shown_pct := target_pct * progress
	_pct_label.text = "%d%%" % roundi(shown_pct * 100.0)
	_bar.value = progress
	_bar._shown = progress
	_bar.queue_redraw()


func _process(dt: float) -> void:
	if not active: return
	_elapsed += dt
	_update_overhead_camera(_elapsed)
	if not completed:
		progress = clampf(_elapsed / DURATION, 0.0, 1.0)
		var target_idx := int(round(progress * _strokes.size()))
		if target_idx > _stroke_cursor:
			_apply_strokes_up_to(target_idx)
			main.lawn.flush_cut_texture()
		if progress >= 1.0:
			_finish_frame()
		_update_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not active: return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER]:
			stop()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_R:
			restart()
			get_viewport().set_input_as_handled()
