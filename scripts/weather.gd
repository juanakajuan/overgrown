class_name Weather
extends Node3D
## Dynamic weather states, golden-hour lighting progression, HUD indicator, and world effects.

enum State { CLEAR, DEW, RAIN }

const NAMES: Array[String] = ["Clear", "Morning Dew", "Gentle Rain"]
const IDS: Array[String] = ["clear", "dew", "rain"]

const DEW_COIN_BONUS := 1.15
const DEW_FLOW_BONUS := 1.20
const RAIN_DRAG_MODIFIER := 0.86
const GOLDEN_START := 0.55

const PROFILES: Array[Dictionary] = [
	{ # CLEAR / Sunbeams
		pitch = -34.0, yaw_offset = 0.0,
		light_color = Color(1.0, 0.90, 0.72), light_energy = 2.85,
		bg_energy = 0.76, ambient = 1.60, exposure = 1.34,
		fog_color = Color(0.95, 0.86, 0.70), fog_energy = 0.46,
		fog_begin = 14.0, fog_end = 76.0, fog_density = 0.68, fog_scatter = 0.36,
		contrast = 1.08, saturation = 1.18,
	},
	{ # MORNING DEW
		pitch = -24.0, yaw_offset = -10.0,
		light_color = Color(0.84, 0.92, 1.0), light_energy = 2.30,
		bg_energy = 0.66, ambient = 1.48, exposure = 1.26,
		fog_color = Color(0.74, 0.86, 0.95), fog_energy = 0.48,
		fog_begin = 11.0, fog_end = 64.0, fog_density = 0.86, fog_scatter = 0.28,
		contrast = 1.05, saturation = 1.10,
	},
	{ # GENTLE RAIN
		pitch = -42.0, yaw_offset = 8.0,
		light_color = Color(0.70, 0.78, 0.88), light_energy = 1.18,
		bg_energy = 0.42, ambient = 1.14, exposure = 1.14,
		fog_color = Color(0.56, 0.64, 0.72), fog_energy = 0.50,
		fog_begin = 9.0, fog_end = 54.0, fog_density = 1.14, fog_scatter = 0.08,
		contrast = 1.04, saturation = 0.84,
	},
]

var state: State = State.CLEAR
var override_state := -1         ## -1 = auto cycle across trips, 0..2 = forced State
var golden_override := -1.0      ## -1.0 = auto from lawn progress, 0..1 = forced golden hour
var golden_progress := 0.0       ## current effective golden-hour factor (0..1)
var rain_intensity := 0.0        ## smoothed 0..1 rain strength

var _headless := false
var _time := 0.0
var _blend_weights := Vector3(1.0, 0.0, 0.0)
var _sunbeams: Node3D
var _beam_mats: Array[StandardMaterial3D] = []
var _dew_particles: GPUParticles3D
var _dew_mm: MultiMesh
var _dew_node: MultiMeshInstance3D
var _dew_spots: Array[Vector3] = []
var _dew_refresh_cd := 0.0
var _rain_particles: GPUParticles3D
var _rain_splashes: GPUParticles3D
var _hud_pill: PanelContainer
var _hud_icon: WeatherIcon
var _hud_label: Label


class WeatherIcon extends Control:
	var state: int = Weather.State.CLEAR
	var golden := 0.0

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.28
		if state == Weather.State.CLEAR:
			var col := Color("ffd069").lerp(Color("ff9242"), golden)
			draw_circle(c, r, col)
			for i in 8:
				var a := i * TAU / 8.0
				var dir := Vector2(cos(a), sin(a))
				draw_line(c + dir * (r + 2.0), c + dir * (r + 4.8), col, 1.8, true)
		elif state == Weather.State.DEW:
			var col := Color("8be6ff").lerp(Color("ffd68a"), golden * 0.55)
			var drop := PackedVector2Array([
				c + Vector2(0, -r - 3.2),
				c + Vector2(r * 0.95, r * 0.25),
				c + Vector2(0, r + 2.2),
				c + Vector2(-r * 0.95, r * 0.25),
			])
			draw_colored_polygon(drop, col)
			var sp := c + Vector2(r + 2.5, -r - 1.0)
			draw_line(sp + Vector2(-3, 0), sp + Vector2(3, 0), Color.WHITE, 1.4, true)
			draw_line(sp + Vector2(0, -3), sp + Vector2(0, 3), Color.WHITE, 1.4, true)
		else:
			var col := Color("b4cbe0").lerp(Color("e6c29e"), golden * 0.35)
			draw_circle(c + Vector2(-3.5, -1.5), r * 0.85, col)
			draw_circle(c + Vector2(2.5, -2.5), r * 0.95, col)
			draw_circle(c + Vector2(5.5, -0.5), r * 0.65, col)
			var drop_col := Color("7ec8f5")
			for dx: float in [-4.0, 0.5, 5.0]:
				draw_line(c + Vector2(dx, 3.0), c + Vector2(dx - 1.5, 7.5), drop_col, 1.6, true)


func _ready() -> void:
	_headless = DisplayServer.get_name() == "headless"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if not _headless:
		_build_visuals()


func sync_trip(runs: int) -> void:
	if override_state >= 0:
		state = clampi(override_state, 0, State.size() - 1) as State
	else:
		state = posmod(runs, State.size()) as State
	_snap_weights()
	_update_hud()


func set_override(idx: int) -> void:
	override_state = clampi(idx, -1, State.size() - 1)
	if override_state >= 0:
		state = override_state as State
	else:
		state = posmod(Game.runs, State.size()) as State
	_snap_weights()
	_update_hud()


func set_golden_override(val: float) -> void:
	golden_override = -1.0 if val < 0.0 else clampf(val, 0.0, 1.0)
	_update_hud()


func state_name() -> String:
	return NAMES[state]


func state_id() -> String:
	return IDS[state]


func coin_multiplier() -> float:
	return DEW_COIN_BONUS if state == State.DEW else 1.0


func flow_multiplier() -> float:
	return DEW_FLOW_BONUS if state == State.DEW else 1.0


func drag_modifier() -> float:
	return RAIN_DRAG_MODIFIER if state == State.RAIN else 1.0


func compute_golden(progress: float) -> float:
	if golden_override >= 0.0:
		return golden_override
	return smoothstep(GOLDEN_START, Game.GOAL, clampf(progress, 0.0, 1.0))


func attach_hud(hud: Hud) -> void:
	if _hud_pill: return
	_hud_pill = PanelContainer.new()
	_hud_pill.add_theme_stylebox_override("panel", Ui.box(Ui.NIGHT, Ui.R_CONTROL, Vector2(12, 4)))
	_hud_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._pin(_hud_pill, hud._play, Vector2(1, 0), Vector2(-244, 84), Vector2(200, 32))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_pill.add_child(row)
	_hud_icon = WeatherIcon.new()
	_hud_icon.custom_minimum_size = Vector2(22, 22)
	_hud_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_hud_icon)
	_hud_label = Ui.label("Clear", Ui.strong, Ui.SMALL, Ui.PAPER)
	_hud_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_hud_label)
	_update_hud()


func hud_text() -> String:
	return _hud_label.text if _hud_label else state_name()


func hud_visible() -> bool:
	return _hud_pill != null and _hud_pill.visible


func _snap_weights() -> void:
	_blend_weights = Vector3(
		1.0 if state == State.CLEAR else 0.0,
		1.0 if state == State.DEW else 0.0,
		1.0 if state == State.RAIN else 0.0
	)
	rain_intensity = _blend_weights.z


func _update_hud() -> void:
	if not _hud_label: return
	var suffix := (" · " + Accessibility.t("Golden")) if golden_progress >= 0.45 else ""
	_hud_label.text = Accessibility.t(state_name()) + suffix
	if _hud_icon:
		_hud_icon.state = state
		_hud_icon.golden = golden_progress
		_hud_icon.queue_redraw()


func _build_visuals() -> void:
	# Angled warm sunbeams for Clear / Sunbeams weather.
	_sunbeams = Node3D.new()
	add_child(_sunbeams)
	var beam_tex := _beam_texture()
	var offsets := [
		Vector3(-4.2, 3.6, -2.5), Vector3(-1.4, 3.9, -0.4),
		Vector3(2.2, 3.7, -3.2), Vector3(4.6, 3.8, 1.2),
		Vector3(-2.8, 3.5, 3.4), Vector3(0.8, 4.0, 2.6),
	]
	for i in offsets.size():
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2.3 + 0.35 * (i % 3), 9.2)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = beam_tex
		mat.albedo_color = Color(1.0, 0.90, 0.65, 0.11)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		q.material = mat
		m.mesh = q
		m.position = offsets[i]
		m.rotation_degrees = Vector3(24.0, -32.0 + (i % 3 - 1) * 14.0, -18.0)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_sunbeams.add_child(m)
		_beam_mats.append(mat)

	# Morning Dew: floating mist sparkles + MultiMesh twinkling dew points strictly on uncut grass.
	_dew_particles = Effects.dew_sparkles()
	_dew_particles.emitting = false
	add_child(_dew_particles)

	_dew_mm = MultiMesh.new()
	_dew_mm.transform_format = MultiMesh.TRANSFORM_3D
	_dew_mm.instance_count = 180
	_dew_mm.visible_instance_count = 0
	var sq := QuadMesh.new()
	sq.size = Vector2(0.085, 0.085)
	var smat := StandardMaterial3D.new()
	smat.albedo_texture = _sparkle_texture()
	smat.albedo_color = Color(0.88, 0.98, 1.0, 0.95) * 1.45
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sq.material = smat
	_dew_mm.mesh = sq
	_dew_node = MultiMeshInstance3D.new()
	_dew_node.multimesh = _dew_mm
	_dew_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dew_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_dew_node)

	# Gentle Rain: falling streaks + fine ground splashes.
	_rain_particles = Effects.rain()
	_rain_particles.emitting = false
	add_child(_rain_particles)
	_rain_splashes = Effects.rain_splashes()
	_rain_splashes.emitting = false
	add_child(_rain_splashes)


func _beam_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	g.colors = PackedColorArray([
		Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.55), Color(1, 1, 1, 1.0),
		Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.0),
	])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 64
	t.height = 128
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.35)
	t.fill_to = Vector2(0.5, 1.0)
	return t


func _sparkle_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.22, 0.55, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.85, 0.98, 1.0, 0.85), Color(0.6, 0.92, 1.0, 0.2), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 32
	t.height = 32
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	return t


func update(dt: float, garden: Garden, lawn: Lawn, anchor: Vector3) -> void:
	_time += dt
	var target_w := Vector3(
		1.0 if state == State.CLEAR else 0.0,
		1.0 if state == State.DEW else 0.0,
		1.0 if state == State.RAIN else 0.0
	)
	var k := 1.0 if dt <= 0.0 else (1.0 - exp(-dt * 2.4))
	_blend_weights = _blend_weights.lerp(target_w, k)
	rain_intensity = clampf(_blend_weights.z, 0.0, 1.0)
	var target_golden := compute_golden(lawn.progress() if lawn else 0.0)
	golden_progress = target_golden if dt <= 0.0 else lerpf(golden_progress, target_golden, 1.0 - exp(-dt * 2.2))

	Sfx.set_weather_rain(rain_intensity)
	_update_hud()
	_apply_lighting(garden)
	if garden and garden.pond and garden.pond.water_material:
		garden.pond.water_material.set_shader_parameter(&"rain_intensity", rain_intensity)
	if _headless: return
	_update_visuals(dt, lawn, anchor)


func _apply_lighting(garden: Garden) -> void:
	if garden == null or garden.sun == null or garden.environment == null:
		return
	var w := _blend_weights
	var sum := maxf(w.x + w.y + w.z, 0.0001)
	w /= sum
	var p0 := PROFILES[0]
	var p1 := PROFILES[1]
	var p2 := PROFILES[2]

	var pitch: float = p0.pitch * w.x + p1.pitch * w.y + p2.pitch * w.z
	var yaw_off: float = p0.yaw_offset * w.x + p1.yaw_offset * w.y + p2.yaw_offset * w.z
	var lcol: Color = p0.light_color * w.x + p1.light_color * w.y + p2.light_color * w.z
	var lenergy: float = p0.light_energy * w.x + p1.light_energy * w.y + p2.light_energy * w.z
	var bg: float = p0.bg_energy * w.x + p1.bg_energy * w.y + p2.bg_energy * w.z
	var amb: float = p0.ambient * w.x + p1.ambient * w.y + p2.ambient * w.z
	var exp_: float = p0.exposure * w.x + p1.exposure * w.y + p2.exposure * w.z
	var fcol: Color = p0.fog_color * w.x + p1.fog_color * w.y + p2.fog_color * w.z
	var fenergy: float = p0.fog_energy * w.x + p1.fog_energy * w.y + p2.fog_energy * w.z
	var fbegin: float = p0.fog_begin * w.x + p1.fog_begin * w.y + p2.fog_begin * w.z
	var fend: float = p0.fog_end * w.x + p1.fog_end * w.y + p2.fog_end * w.z
	var fdens: float = p0.fog_density * w.x + p1.fog_density * w.y + p2.fog_density * w.z
	var fscat: float = p0.fog_scatter * w.x + p1.fog_scatter * w.y + p2.fog_scatter * w.z
	var contrast: float = p0.contrast * w.x + p1.contrast * w.y + p2.contrast * w.z
	var sat: float = p0.saturation * w.x + p1.saturation * w.y + p2.saturation * w.z

	# Smooth golden-hour progression as lawn approaches 97% completion.
	var g := golden_progress
	var g_rain_damp := 1.0 - 0.35 * rain_intensity
	pitch = lerpf(pitch, -11.5, g)
	yaw_off = lerpf(yaw_off, 18.0, g)
	lcol = lcol.lerp(Color(1.0, 0.58, 0.24), g * g_rain_damp)
	lenergy = lerpf(lenergy, lerpf(2.45, 1.40, rain_intensity), g)
	bg = lerpf(bg, lerpf(0.62, 0.44, rain_intensity), g)
	amb = lerpf(amb, lerpf(1.38, 1.08, rain_intensity), g)
	exp_ = lerpf(exp_, lerpf(1.30, 1.16, rain_intensity), g)
	fcol = fcol.lerp(Color(1.0, 0.60, 0.28), g * g_rain_damp)
	fenergy = lerpf(fenergy, 0.72, g * g_rain_damp)
	fscat = lerpf(fscat, 0.68, g * g_rain_damp)
	sat = lerpf(sat, lerpf(1.28, 0.96, rain_intensity), g)

	if garden.environment.glow_enabled:
		var sunlit := w.x + 0.5 * w.y
		lcol = lcol.lerp(Color(1.0, 0.76, 0.46), sunlit * 0.55 * (1.0 - g))
		lenergy *= 1.0 + 0.13 * sunlit
		amb *= 1.0 - 0.18 * sunlit
		fbegin *= 0.55
		fend *= 0.72
		fscat += 0.22 * sunlit

	var sun_yaw := Garden.SUN_YAW + yaw_off
	garden.sun.rotation_degrees = Vector3(pitch, sun_yaw, 0.0)
	garden.sun.light_color = lcol
	garden.sun.light_energy = lenergy

	var e := garden.environment
	e.sky_rotation.y = deg_to_rad(sun_yaw - garden.sky_sun_yaw)
	e.background_energy_multiplier = bg
	e.ambient_light_energy = amb
	e.tonemap_exposure = exp_
	e.fog_light_color = fcol
	e.fog_light_energy = fenergy
	e.fog_depth_begin = fbegin
	e.fog_depth_end = fend
	e.fog_density = fdens
	e.fog_sun_scatter = fscat
	e.adjustment_contrast = contrast
	e.adjustment_saturation = sat


func _update_visuals(dt: float, lawn: Lawn, anchor: Vector3) -> void:
	var focus := Vector3(anchor.x, 0.0, anchor.z)

	# 1. Clear sunbeams
	if _sunbeams:
		var beam_strength := _blend_weights.x * (1.0 - 0.15 * rain_intensity)
		_sunbeams.visible = beam_strength > 0.04
		if _sunbeams.visible:
			_sunbeams.position = focus
			var beam_col := Color(1.0, 0.92, 0.68).lerp(Color(1.0, 0.66, 0.30), golden_progress)
			for i in _beam_mats.size():
				var pulse := 0.78 + 0.22 * sin(_time * 0.75 + i * 1.4)
				var alpha := (0.10 + 0.05 * golden_progress) * beam_strength * pulse
				_beam_mats[i].albedo_color = Color(beam_col.r, beam_col.g, beam_col.b, alpha)

	# 2. Morning Dew sparkles on uncut grass
	var density := Accessibility.particle_scale()
	var dew_on := _blend_weights.y > 0.15
	if _dew_particles:
		_dew_particles.position = focus
		_dew_particles.emitting = dew_on
		_dew_particles.visible = dew_on
		_dew_particles.amount_ratio = density
	if _dew_node:
		_dew_node.visible = dew_on and lawn != null
		if _dew_node.visible:
			_dew_refresh_cd -= dt
			if _dew_refresh_cd <= 0.0 or _dew_spots.is_empty():
				_dew_refresh_cd = 0.25
				_refresh_dew_spots(lawn, Vector2(focus.x, focus.z))
			var max_dew := maxi(1, roundi(float(_dew_mm.instance_count) * density))
			var count := mini(_dew_spots.size(), max_dew)
			_dew_mm.visible_instance_count = count
			for i in count:
				var p := _dew_spots[i]
				var twinkle := 0.72 if Accessibility.reduced_motion() else (0.35 + 0.65 * pow(0.5 + 0.5 * sin(_time * 3.8 + i * 2.37), 2.0))
				var s := twinkle * _blend_weights.y
				_dew_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), p))

	# 3. Gentle Rain streaks & splashes
	var rain_on := rain_intensity > 0.15
	if _rain_particles:
		_rain_particles.position = focus
		_rain_particles.emitting = rain_on
		_rain_particles.visible = rain_on
		_rain_particles.amount_ratio = clampf(rain_intensity * density, 0.0, 1.0)
	if _rain_splashes:
		_rain_splashes.position = focus
		_rain_splashes.emitting = rain_on
		_rain_splashes.visible = rain_on
		_rain_splashes.amount_ratio = clampf(rain_intensity * density, 0.0, 1.0)


func _refresh_dew_spots(lawn: Lawn, center: Vector2) -> void:
	_dew_spots.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 407 + int(floor(center.x * 0.5)) * 31 + int(floor(center.y * 0.5)) * 17
	var lim := lawn.half - 0.6
	for _i in 420:
		if _dew_spots.size() >= _dew_mm.instance_count: break
		var p := Vector2(
			clampf(center.x + rng.randf_range(-8.5, 8.5), -lim, lim),
			clampf(center.y + rng.randf_range(-8.5, 8.5), -lim, lim)
		)
		if lawn.is_uncut(p):
			_dew_spots.append(Vector3(p.x, rng.randf_range(0.18, 0.34), p.y))
