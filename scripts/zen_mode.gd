class_name ZenMode
extends CanvasLayer
## Endless, zero-pressure Zen / Sandbox Free-Mow Mode.
## Owns Zen session state, 3 lawn templates, hedge collision/props, and the collapsible live toolbar.

signal template_changed(id: StringName)
signal regrown

const TEMPLATES: Array[Dictionary] = [
	{
		id = &"meadow",
		name = "Giant Meadow",
		half = 18.0,
		map_size = 42.0,
		dock = Vector2(0.0, 15.2),
		seed = 211,
		flower_mult = 4,
		obstacles = [
			Vector3(-13.5, -13.0, 0.72),
			Vector3(13.8, -12.5, 0.72),
			Vector3(-14.2, 8.5, 0.85),
			Vector3(14.0, 9.2, 0.85),
		],
	},
	{
		id = &"maze",
		name = "Hedge Maze",
		half = 16.0,
		map_size = 38.0,
		dock = Vector2(0.0, 13.4),
		seed = 223,
		flower_mult = 1,
		obstacles = [],
	},
	{
		id = &"stripes",
		name = "Stripe Canvas",
		half = 15.0,
		map_size = 36.0,
		dock = Vector2(0.0, 12.6),
		seed = 239,
		flower_mult = 0,
		obstacles = [],
	},
]

const PRESETS: Array[Dictionary] = [
	{id = &"cozy", label = "Cozy", cut_scale = 1.0, speed_scale = 1.0},
	{id = &"wide", label = "Wide", cut_scale = 1.85, speed_scale = 1.35},
	{id = &"turbo", label = "Turbo", cut_scale = 2.45, speed_scale = 2.05},
]

## Axis-aligned manicured hedge walls in XZ space (Rect2(min_x, min_z, width, depth)).
## All lanes are >= 4.0 m wide for cozy, snag-free mowing and turning.
const MAZE_HEDGES: Array[Rect2] = [
	# Outer garden ring with wide N/S/E/W entries
	Rect2(-11.2, 9.5, 8.8, 1.1),
	Rect2(2.4, 9.5, 8.8, 1.1),
	Rect2(-11.2, -10.6, 8.8, 1.1),
	Rect2(2.4, -10.6, 8.8, 1.1),
	Rect2(-11.2, -10.6, 1.1, 8.4),
	Rect2(-11.2, 2.2, 1.1, 8.4),
	Rect2(10.1, -10.6, 1.1, 8.4),
	Rect2(10.1, 2.2, 1.1, 8.4),
	# Inner courtyard enclosure with N/S entries
	Rect2(-5.5, -5.0, 1.1, 10.0),
	Rect2(4.4, -5.0, 1.1, 10.0),
	Rect2(-5.5, -5.5, 3.3, 1.1),
	Rect2(2.2, -5.5, 3.3, 1.1),
	Rect2(-5.5, 4.4, 3.3, 1.1),
	Rect2(2.2, 4.4, 3.3, 1.1),
]

var main: Node3D
var active := false
var template_id: StringName = &"meadow"
var preset_index := 0
var weather_index := 0
var golden_value := 0.15
var toolbar_open := true

var _saved_persist := true
var _saved_weather_override := -1
var _saved_golden_override := -1.0
var _root: Control
var _panel: PanelContainer
var _collapsed_btn: Button
var _template_btns: Dictionary[StringName, Button] = {}
var _weather_btns: Array[Button] = []
var _preset_btns: Array[Button] = []
var _golden_slider: HSlider
var _golden_label: Label
var _regrow_btn: Button
var _photo_btn: Button
var _title_btn: Button
var _collapse_btn: Button
var _syncing := false


static func template_def(id: StringName) -> Dictionary:
	for t in TEMPLATES:
		if t.id == id:
			return t
	return TEMPLATES[0]


static func template_name(id: StringName) -> String:
	return str(template_def(id).name)


static func is_valid_template(id: StringName) -> bool:
	for t in TEMPLATES:
		if t.id == id:
			return true
	return false


static func flower_multiplier(id: StringName) -> int:
	return int(template_def(id).flower_mult)


static func configure_lawn(lawn: Lawn) -> void:
	var def := template_def(lawn.zen_template)
	lawn.half = float(def.half)
	lawn.map_size = float(def.map_size)
	lawn.dock = def.dock
	lawn.obstacles.assign(def.obstacles)
	lawn._noise.seed = int(def.seed)


## Returns Vector4(height, toughness, tint, density) in 0..1 for a Zen template cell.
static func field_sample(id: StringName, p: Vector2, noise: FastNoiseLite, half: float, dock: Vector2) -> Vector4:
	var n := noise.get_noise_2d(p.x, p.y)
	var tint := clampf(0.5 + 0.85 * noise.get_noise_2d(p.x * 3.0 - 40.0, p.y * 3.0), 0.0, 1.0)
	var dock_clear := smoothstep(1.02, 1.35, ((p - dock) / Vector2(0.95, 1.05)).length())
	var height := 0.45
	var tough := 0.12
	var density := dock_clear

	match id:
		&"meadow":
			var soft_wave := 0.5 + 0.5 * noise.get_noise_2d(p.x * 0.45 + 15.0, p.y * 0.45 - 10.0)
			height = clampf(0.38 + 0.16 * soft_wave + 0.08 * n, 0.30, 0.62)
			tough = clampf(0.08 + 0.18 * soft_wave, 0.05, 0.28)
			for o in template_def(&"meadow").obstacles:
				var ov: Vector3 = o
				density *= smoothstep(ov.z * 0.72, ov.z * 1.05, p.distance_to(Vector2(ov.x, ov.y)))
		&"maze":
			height = clampf(0.42 + 0.08 * n, 0.34, 0.52)
			tough = 0.10
			var hedge_d := _maze_hedge_sdf(p)
			if hedge_d <= 0.06:
				density = 0.0
			else:
				density *= smoothstep(0.06, 0.34, hedge_d)
		&"stripes":
			height = 0.46
			tough = 0.05
			tint = 0.52 + 0.06 * n
			# Keep turf crisp right up to the fence border
			var edge_margin := half - maxf(absf(p.x), absf(p.y))
			density *= smoothstep(0.0, 0.15, edge_margin)

	return Vector4(height, tough, tint, clampf(density, 0.0, 1.0))


static func _maze_hedge_sdf(p: Vector2) -> float:
	var best := INF
	for r in MAZE_HEDGES:
		var c := r.get_center()
		var half_ext := r.size * 0.5
		var q := (p - c).abs() - half_ext
		var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0)
		if d < best:
			best = d
	return best


static func collide_point(id: StringName, at: Vector2, body_radius: float) -> Vector2:
	if id != &"maze":
		return at
	var out := at
	var pad := body_radius * 0.85 + 0.08
	for r in MAZE_HEDGES:
		var min_x := r.position.x - pad
		var max_x := r.end.x + pad
		var min_z := r.position.y - pad
		var max_z := r.end.y + pad
		if out.x > min_x and out.x < max_x and out.y > min_z and out.y < max_z:
			var dl := out.x - min_x
			var dr := max_x - out.x
			var dt := out.y - min_z
			var db := max_z - out.y
			var m := minf(minf(dl, dr), minf(dt, db))
			if m == dl: out.x = min_x
			elif m == dr: out.x = max_x
			elif m == dt: out.y = min_z
			else: out.y = max_z
	return out


## Spawns template-specific 3D scenery inside Garden (skipped in headless mode).
static func build_props(garden: Garden, lawn: Lawn) -> void:
	if DisplayServer.get_name() == "headless":
		return
	match lawn.zen_template:
		&"meadow":
			for spot: Vector2 in [Vector2(-13.5, -13.0), Vector2(13.8, -12.5)]:
				garden._tree(Vector3(spot.x, 0.0, spot.y), spot.x * 19.0, 0.44, true)
				var petals := Effects.falling_petals()
				petals.position = Vector3(spot.x, 3.5, spot.y)
				garden.add_child(petals)
			Props.spawn_part("rock_moss_set_01", 3, garden, Vector3(-14.2, -0.20, 8.5), 25, 0.78)
			Props.spawn_part("rock_moss_set_01", 2, garden, Vector3(14.0, -0.18, 9.2), 130, 0.72)
			Props.spawn("wooden_lantern_01", garden, Vector3(-1.8, 0.0, lawn.dock.y + 0.5), 15, 0.95)
			Props.spawn("wooden_lantern_01", garden, Vector3(1.8, 0.0, lawn.dock.y + 0.5), 195, 0.95)
		&"maze":
			_build_maze_hedges(garden)
			for corner: Vector2 in [Vector2(-1.75, 4.95), Vector2(1.75, 4.95), Vector2(-1.75, -4.95), Vector2(1.75, -4.95)]:
				Props.spawn("wooden_lantern_01", garden, Vector3(corner.x, 0.0, corner.y), corner.x * 30.0, 0.95)
				var lamp := OmniLight3D.new()
				lamp.position = Vector3(corner.x, 0.65, corner.y)
				lamp.light_color = Color(1.0, 0.72, 0.36)
				lamp.light_energy = 0.85
				lamp.omni_range = 3.2
				garden.add_child(lamp)
		&"stripes":
			# Crisp corner lanterns just outside the fence corners so the entire canvas stays open.
			var c := lawn.half + 0.85
			for pt: Vector2 in [Vector2(-c, -c), Vector2(c, -c), Vector2(-c, c), Vector2(c, c)]:
				Props.spawn("wooden_lantern_01", garden, Vector3(pt.x, 0.0, pt.y), pt.x * 15.0, 1.05)


static func _build_maze_hedges(garden: Garden) -> void:
	var hedge_mat := StandardMaterial3D.new()
	hedge_mat.albedo_color = Color("244a1d")
	hedge_mat.roughness = 0.88
	hedge_mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX

	var shrub_parts := Props.meshes("res://assets/models/shrub_02/shrub_02.gltf")
	var shrub_lists: Array[Array] = []
	for _p in shrub_parts:
		shrub_lists.append([])
	var rng := RandomNumberGenerator.new()
	rng.seed = 909

	for r in MAZE_HEDGES:
		var box := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(maxf(0.4, r.size.x - 0.32), 0.76, maxf(0.4, r.size.y - 0.32))
		box.mesh = mesh
		box.material_override = hedge_mat
		var center := r.get_center()
		box.position = Vector3(center.x, 0.38, center.y)
		box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		box.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		garden.add_child(box)

		# Layer lush leafy shrub foliage enveloping the hedge spine for organic manicured texture.
		var horizontal := r.size.x >= r.size.y
		var length := r.size.x if horizontal else r.size.y
		var steps := maxi(3, int(round(length / 0.75)))
		for i in steps:
			var t := (float(i) + 0.5) / float(steps)
			var px := lerpf(r.position.x + 0.35, r.end.x - 0.35, t) if horizontal else center.x
			var pz := center.y if horizontal else lerpf(r.position.y + 0.35, r.end.y - 0.35, t)
			var part := rng.randi() % shrub_parts.size()
			var p: Dictionary = shrub_parts[part]
			var s := rng.randf_range(1.18, 1.42)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.98, s)) * (p.basis as Basis)
			shrub_lists[part].append(Transform3D(b, Vector3(px + rng.randf_range(-0.12, 0.12), 0.0, pz + rng.randf_range(-0.12, 0.12))))

	for part in shrub_parts.size():
		if shrub_lists[part].is_empty(): continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = shrub_parts[part].mesh
		mm.instance_count = shrub_lists[part].size()
		for i in shrub_lists[part].size():
			mm.set_instance_transform(i, shrub_lists[part][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		garden.add_child(node)


## Paints crisp alternating stripes and a central checkerboard for preview/demo shots.
static func paint_demo_stripes(lawn: Lawn) -> void:
	if lawn == null: return
	var strip_w := 2.4
	for y in range(lawn.first, Lawn.RES - lawn.first):
		var z := (y + 0.5) * lawn.cell - lawn.map_size * 0.5
		for x in range(lawn.first, Lawn.RES - lawn.first):
			var px := (x + 0.5) * lawn.cell - lawn.map_size * 0.5
			var i := (y * Lawn.RES + x) * 4
			if lawn.field_data[i + 3] <= 127: continue
			# Leave a neat uncut border on the far north & east so the contrast pops
			if z < -lawn.half + 3.2: continue
			var col_idx := int(floor((px + lawn.half) / strip_w))
			var row_idx := int(floor((z + lawn.half) / strip_w))
			var in_checker := absf(px) < 7.2 and absf(z) < 7.2
			var dir: Vector2
			if in_checker:
				dir = Vector2(0.0, -1.0) if ((col_idx + row_idx) % 2 == 0) else Vector2(1.0, 0.0)
			else:
				dir = Vector2(0.0, -1.0) if (col_idx % 2 == 0) else Vector2(0.0, 1.0)
			if lawn.cut_data[i] < 200:
				lawn.cut_cells += 1
				lawn._uncut_bins[lawn._cell_bin(x, y)] -= 1
			lawn.cut_data[i] = 255
			lawn.cut_data[i + 1] = int(dir.x * 127.0) + 128
			lawn.cut_data[i + 2] = int(dir.y * 127.0) + 128
	lawn.flush_cut_texture()


# ---------------------------------------------------------------- lifecycle

func _ready() -> void:
	main = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 12
	visible = false
	_build_ui()
	get_viewport().size_changed.connect(_fit_bar)
	if main.photo_mode:
		main.photo_mode.entered.connect(_on_photo_entered)
		main.photo_mode.exited.connect(_on_photo_exited)


func _process(_dt: float) -> void:
	if _root and active:
		_root.visible = not (main.hud.is_settings_open() or (main.photo_mode and main.photo_mode.active))


func enter(initial_template: StringName = &"meadow") -> void:
	if not is_valid_template(initial_template):
		initial_template = &"meadow"
	if not active:
		_saved_persist = Game.persist
		if main.weather:
			_saved_weather_override = main.weather.override_state
			_saved_golden_override = main.weather.golden_override
	active = true
	Game.persist = false
	template_id = initial_template
	preset_index = 0
	weather_index = 0
	golden_value = 0.15
	toolbar_open = true

	# Clear campaign buddies and runtime lawn state without touching disk.
	for b in main.buddies:
		b.free()
	main.buddies.clear()
	if main.grass_finder:
		main.grass_finder.clear()
	Game.lawn_id = "front"
	Game.masks["front"] = PackedByteArray()

	main._build_lawn()
	main.mower.place(main.lawn.dock, 0.0)
	_apply_preset(preset_index)
	main._battery = 1.0
	main.mower.charge = 1.0
	main.mower.active = true
	main._pending = 0.0
	main._grace = 0.0
	main.flow = 0.0
	Sfx.reset_flow()
	Sfx.muffle(false)
	main.state = main.State.MOWING

	if main.weather:
		main.weather.set_override(weather_index)
		main.weather.set_golden_override(golden_value)
		main.weather.update(0.0, main.garden, main.lawn, main._cam_look)

	main.hud.hide_title()
	main.hud.show_play(false)
	main.hud.set_zen_mode(true, template_name(template_id))
	main.hud.hide_onboarding_hint()
	Music.play_lawn("front")
	Music.set_docked(false)
	main._snap_camera()
	main._move_camera(0.0)
	visible = true
	_sync_ui()
	_fit_bar()


func exit() -> void:
	if not active:
		return
	active = false
	visible = false
	if main.mower:
		main.mower.cut_scale = 1.0
		main.mower.speed_scale = 1.0
	if main.weather:
		main.weather.set_override(_saved_weather_override)
		main.weather.set_golden_override(_saved_golden_override)
	main.hud.set_zen_mode(false)
	Game.persist = _saved_persist
	if Game.persist:
		Game.load_game()
	else:
		Game.clear_state()
	main._build_lawn()
	main.mower.place(main.WAKE_SPOT if Game.lawn_id == "front" else main.lawn.dock, PI * 0.90 if Game.lawn_id == "front" else 0.0)
	for i in Game.levels[&"buddy"]:
		main._add_buddy()
	for b in main.buddies:
		b.active = false
	if main.weather:
		main.weather.update(0.0, main.garden, main.lawn, main._cam_look)


func select_template(id: StringName) -> void:
	if not active or not is_valid_template(id):
		return
	if template_id == id and main.lawn and main.lawn.zen_template == id:
		return
	template_id = id
	Game.masks["front"] = PackedByteArray()
	main._build_lawn()
	main.mower.place(main.lawn.dock, 0.0)
	_apply_preset(preset_index)
	main.mower.active = true
	main._battery = 1.0
	main.mower.charge = 1.0
	main.hud.set_zen_mode(true, template_name(template_id))
	main._snap_camera()
	main._move_camera(0.0)
	if main.weather:
		main.weather.update(0.0, main.garden, main.lawn, main._cam_look)
	_sync_ui()
	Sfx.play("click", -14, 1.15)
	template_changed.emit(id)


func set_weather(idx: int) -> void:
	weather_index = clampi(idx, 0, Weather.NAMES.size() - 1)
	if active and main.weather:
		main.weather.set_override(weather_index)
		main.weather.update(0.0, main.garden, main.lawn, main._cam_look)
	_sync_ui()


func set_golden(val: float) -> void:
	golden_value = clampf(val, 0.0, 1.0)
	if active and main.weather:
		main.weather.set_golden_override(golden_value)
		main.weather.update(0.0, main.garden, main.lawn, main._cam_look)
	_sync_ui()


func set_preset(idx: int) -> void:
	preset_index = clampi(idx, 0, PRESETS.size() - 1)
	if active:
		_apply_preset(preset_index)
	_sync_ui()


func set_preset_by_id(id: StringName) -> bool:
	for i in PRESETS.size():
		if PRESETS[i].id == id:
			set_preset(i)
			return true
	return false


func _apply_preset(idx: int) -> void:
	var p := PRESETS[clampi(idx, 0, PRESETS.size() - 1)]
	if main and main.mower:
		main.mower.cut_scale = float(p.cut_scale)
		main.mower.speed_scale = float(p.speed_scale)


func regrow_grass() -> void:
	if not active or main.lawn == null:
		return
	main.lawn.regrow_all()
	Sfx.play("find", -12, 1.25)
	if main.mower:
		main.mower.cheer()
		Effects.burst(main, main.mower.position + Vector3.UP * 0.25, Ui.EMERALD, false)
	regrown.emit()


func set_toolbar_open(open: bool) -> void:
	toolbar_open = open
	if _panel:
		_panel.visible = open
	if _collapsed_btn:
		_collapsed_btn.visible = not open
	_fit_bar()


func toggle_toolbar() -> void:
	if not active:
		return
	set_toolbar_open(not toolbar_open)
	Sfx.play("click", -16, 1.15 if toolbar_open else 0.95)


func _on_photo_entered() -> void:
	if active:
		visible = false


func _on_photo_exited() -> void:
	if active:
		visible = true


# ---------------------------------------------------------------- UI

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Collapsed pill button (bottom-center)
	_collapsed_btn = Ui.button("Zen Tools  [Z]", Ui.strong, Ui.SMALL, Ui.NIGHT_SOLID, Ui.PAPER, Ui.R_CARD, Vector2(18, 9))
	_collapsed_btn.anchor_left = 0.5
	_collapsed_btn.anchor_right = 0.5
	_collapsed_btn.anchor_top = 1.0
	_collapsed_btn.anchor_bottom = 1.0
	_collapsed_btn.offset_left = -84
	_collapsed_btn.offset_right = 84
	_collapsed_btn.offset_top = -54
	_collapsed_btn.offset_bottom = -16
	_collapsed_btn.visible = false
	_collapsed_btn.pressed.connect(func() -> void:
		Sfx.play("click", -16, 1.15)
		set_toolbar_open(true))
	_root.add_child(_collapsed_btn)

	# Expanded compact 2-row warm-paper toolbar (bottom-center)
	_panel = PanelContainer.new()
	var box_style := Ui.box(Ui.PAPER, Ui.R_PANEL, Vector2(22, 14), 24)
	box_style.set_border_width_all(2)
	box_style.border_color = Color(Ui.LEAF, 0.35)
	_panel.add_theme_stylebox_override("panel", box_style)
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_left = -590
	_panel.offset_right = 590
	_panel.offset_top = -132
	_panel.offset_bottom = -14
	_root.add_child(_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_panel.add_child(col)

	# Row 1: Zen badge | Templates | Weather | Hide [Z]
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 10)
	row1.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row1)

	var badge := Ui.label("ZEN", Ui.display, Ui.TEXT, Ui.PAPER)
	badge.add_theme_stylebox_override("normal", Ui.box(Ui.LEAF, Ui.R_TAG, Vector2(12, 4)))
	row1.add_child(badge)

	row1.add_child(Ui.label("Lawn", Ui.strong, Ui.CAPTION, Ui.INK_SOFT))
	for t in TEMPLATES:
		var tid: StringName = t.id
		var b := Ui.button(str(t.name), Ui.strong, Ui.CAPTION, Ui.PAPER_DIM, Ui.INK, Ui.R_CONTROL, Vector2(12, 6))
		b.pressed.connect(func() -> void: select_template(tid))
		row1.add_child(b)
		_template_btns[tid] = b

	row1.add_child(VSeparator.new())
	row1.add_child(Ui.label("Weather", Ui.strong, Ui.CAPTION, Ui.INK_SOFT))
	for i in Weather.NAMES.size():
		var idx := i
		var b := Ui.button(Weather.NAMES[i], Ui.strong, Ui.CAPTION, Ui.PAPER_DIM, Ui.INK, Ui.R_CONTROL, Vector2(12, 6))
		b.pressed.connect(func() -> void:
			Sfx.play("click", -16, 1.1)
			set_weather(idx))
		row1.add_child(b)
		_weather_btns.append(b)

	var spacer1 := Control.new()
	spacer1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(spacer1)

	_collapse_btn = Ui.button("Hide [Z]", Ui.strong, Ui.CAPTION, Ui.PAPER_DIM, Ui.INK_SOFT, Ui.R_CONTROL, Vector2(12, 6))
	_collapse_btn.pressed.connect(func() -> void:
		Sfx.play("click", -16, 0.95)
		set_toolbar_open(false))
	row1.add_child(_collapse_btn)

	# Row 2: Golden Hour slider | Mower Preset | Regrow | Photo Mode | Return to Title
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row2)

	row2.add_child(Ui.label("Golden Hour", Ui.strong, Ui.CAPTION, Ui.INK_SOFT))
	_golden_slider = HSlider.new()
	_golden_slider.min_value = 0
	_golden_slider.max_value = 100
	_golden_slider.step = 1
	_golden_slider.custom_minimum_size = Vector2(140, 20)
	_golden_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_golden_slider.add_theme_stylebox_override("slider", Ui.box(Color("c9bea7"), 4, Vector2(0, 4)))
	_golden_slider.add_theme_stylebox_override("grabber_area", Ui.box(Ui.GOLD.darkened(0.15), 4, Vector2(0, 4)))
	_golden_slider.value_changed.connect(func(v: float) -> void:
		if not _syncing:
			set_golden(v / 100.0))
	row2.add_child(_golden_slider)

	_golden_label = Ui.label("15%", Ui.strong, Ui.CAPTION, Ui.INK)
	_golden_label.custom_minimum_size.x = 38
	row2.add_child(_golden_label)

	row2.add_child(VSeparator.new())
	row2.add_child(Ui.label("Mower", Ui.strong, Ui.CAPTION, Ui.INK_SOFT))
	for i in PRESETS.size():
		var idx := i
		var b := Ui.button(str(PRESETS[i].label), Ui.strong, Ui.CAPTION, Ui.PAPER_DIM, Ui.INK, Ui.R_CONTROL, Vector2(12, 6))
		b.pressed.connect(func() -> void:
			Sfx.play("click", -16, 1.12)
			set_preset(idx))
		row2.add_child(b)
		_preset_btns.append(b)

	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(spacer2)

	_regrow_btn = Ui.button("Regrow Grass", Ui.strong, Ui.CAPTION, Ui.LEAF, Ui.PAPER, Ui.R_CONTROL, Vector2(14, 7))
	_regrow_btn.pressed.connect(regrow_grass)
	row2.add_child(_regrow_btn)

	_photo_btn = Ui.button("Photo Mode", Ui.strong, Ui.CAPTION, Ui.GOLD, Ui.INK, Ui.R_CONTROL, Vector2(14, 7))
	_photo_btn.pressed.connect(func() -> void:
		Sfx.play("click", -16, 1.15)
		if main.photo_mode: main.photo_mode.enter())
	row2.add_child(_photo_btn)

	_title_btn = Ui.button("Return to Title", Ui.strong, Ui.CAPTION, Ui.CORAL, Ui.PAPER, Ui.R_CONTROL, Vector2(14, 7))
	_title_btn.pressed.connect(func() -> void:
		Sfx.play("click", -16, 0.95)
		main.return_to_title())
	row2.add_child(_title_btn)

	_panel.resized.connect(_fit_bar)
	_sync_ui()


func _sync_ui() -> void:
	_syncing = true
	for tid in _template_btns:
		Ui.style_choice(_template_btns[tid], tid == template_id, Ui.PAPER_DIM, Vector2(12, 6))
	for i in _weather_btns.size():
		Ui.style_choice(_weather_btns[i], i == weather_index, Ui.PAPER_DIM, Vector2(12, 6))
	for i in _preset_btns.size():
		Ui.style_choice(_preset_btns[i], i == preset_index, Ui.PAPER_DIM, Vector2(12, 6))
	if _golden_slider:
		_golden_slider.value = roundf(golden_value * 100.0)
	if _golden_label:
		_golden_label.text = "%d%%" % roundi(golden_value * 100.0)
	if _panel:
		_panel.visible = toolbar_open
	if _collapsed_btn:
		_collapsed_btn.visible = not toolbar_open
	_syncing = false


func _fit_bar() -> void:
	if _panel == null or _panel.size.x <= 0.0:
		return
	var vp := get_viewport().get_visible_rect().size
	var avail_w := maxf(320.0, vp.x - 48.0)
	var s := minf(1.0, avail_w / _panel.size.x)
	_panel.pivot_offset = Vector2(_panel.size.x * 0.5, _panel.size.y)
	_panel.scale = Vector2.ONE * s
