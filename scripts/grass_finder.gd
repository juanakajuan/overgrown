class_name GrassFinder
extends Node3D
## Colorblind-safe Grass Finder pulse: expanding ground ring from the mower,
## skyward soft beacon beam + ground ring at the nearest uncut grass cluster,
## and targeting data for the HUD directional arrow.

signal pulsed(target: Vector2, distance_m: float)
signal cleared

const PULSE_DURATION := 6.5
const RING_DURATION := 1.45
const RING_MAX_RADIUS := 14.5
const RETARGET_INTERVAL := 0.25

# Colorblind-safe high-contrast sky-cyan + crisp white palette (clear against grass, gold, and water).
const RING_COLOR := Color(0.28, 0.90, 1.0, 0.92)
const BEAM_COLOR := Color(0.36, 0.92, 1.0, 0.56)
const CORE_COLOR := Color(0.95, 0.99, 1.0, 0.85)

var active := false
var target := Vector2.INF
var distance_m := 0.0

var _headless := false
var _pulse_left := 0.0
var _ring_elapsed := 0.0
var _retarget_cd := 0.0
var _time := 0.0

var _wave_node: MeshInstance3D
var _wave_mat: StandardMaterial3D
var _beacon_root: Node3D
var _target_ring: MeshInstance3D
var _target_ring_mat: StandardMaterial3D
var _contrast_halo: MeshInstance3D
var _contrast_halo_mat: StandardMaterial3D
var _beam_outer_node: MeshInstance3D
var _beam_core_node: MeshInstance3D
var _beam_outer_mat: StandardMaterial3D
var _beam_core_mat: StandardMaterial3D
var _beacon_diamond: MeshInstance3D
var _diamond_mat: StandardMaterial3D
var _beacon_particles: GPUParticles3D


func _ready() -> void:
	_headless = DisplayServer.get_name() == "headless"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if not _headless:
		_build_visuals()


## Finds the nearest genuinely uncut grass cluster on Front Lawn, Orchard, or Pond.
## Reuses Lawn's bin grid, verifies cells, repairs stale bins, and avoids water/obstacle centroids.
static func find_nearest_uncut(lawn: Lawn, from: Vector2) -> Vector2:
	if lawn == null or lawn.cut_cells >= lawn.mowable_cells:
		return Vector2.INF
	var candidates: Array[Array] = []
	for by in Lawn.GUIDE_BINS:
		for bx in Lawn.GUIDE_BINS:
			var idx := by * Lawn.GUIDE_BINS + bx
			if lawn._uncut_bins[idx] <= 0: continue
			candidates.append([lawn._bin_center(bx, by).distance_squared_to(from), bx, by])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for cand in candidates:
		var bx: int = cand[1]
		var by: int = cand[2]
		var pt := _verified_bin_target(lawn, bx, by)
		if pt.is_finite():
			return pt
		# Repair stale bin count so future queries stay fast and accurate.
		lawn._uncut_bins[by * Lawn.GUIDE_BINS + bx] = 0
	# Fallback full-grid scan if bins drifted while uncut cells remain.
	return _fallback_scan(lawn, from)


static func _verified_bin_target(lawn: Lawn, bx: int, by: int) -> Vector2:
	var step := lawn.half * 2.0 / Lawn.GUIDE_BINS
	var half_map := lawn.map_size * 0.5
	var x0 := maxi(lawn.first, floori((-lawn.half + bx * step + half_map) / lawn.cell))
	var x1 := mini(Lawn.RES - lawn.first - 1, ceili((-lawn.half + (bx + 1) * step + half_map) / lawn.cell))
	var y0 := maxi(lawn.first, floori((-lawn.half + by * step + half_map) / lawn.cell))
	var y1 := mini(Lawn.RES - lawn.first - 1, ceili((-lawn.half + (by + 1) * step + half_map) / lawn.cell))
	var target_bin := by * Lawn.GUIDE_BINS + bx
	var sum := Vector2.ZERO
	var count := 0
	var sample_pts: Array[Vector2] = []
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if lawn._cell_bin(x, y) != target_bin: continue
			var i := (y * Lawn.RES + x) * 4
			if lawn.cut_data[i] < 200 and lawn.field_data[i + 3] > 127:
				var p := Vector2((x + 0.5) * lawn.cell - half_map, (y + 0.5) * lawn.cell - half_map)
				if absf(p.x) >= lawn.mowable or absf(p.y) >= lawn.mowable: continue
				if Game.is_pond() and (Pond.is_water(p) or Pond.on_crossing(p)): continue
				sum += p
				count += 1
				if sample_pts.size() < 64:
					sample_pts.append(p)
	if count == 0:
		return Vector2.INF
	var centroid := sum / float(count)
	if lawn.is_uncut(centroid) and (not Game.is_pond() or not Pond.is_water(centroid)):
		return centroid
	# Centroid fell on cut grass, an obstacle, or pond water; snap to closest uncut cell in cluster.
	var best := sample_pts[0]
	var best_d := best.distance_squared_to(centroid)
	for p in sample_pts:
		var d := p.distance_squared_to(centroid)
		if d < best_d:
			best_d = d
			best = p
	return best


static func _fallback_scan(lawn: Lawn, from: Vector2) -> Vector2:
	var half_map := lawn.map_size * 0.5
	var best := Vector2.INF
	var best_d := INF
	var max_edge := Lawn.RES - lawn.first
	for y in range(lawn.first, max_edge, 2):
		for x in range(lawn.first, max_edge, 2):
			var i := (y * Lawn.RES + x) * 4
			if lawn.cut_data[i] >= 200 or lawn.field_data[i + 3] <= 127: continue
			var p := Vector2((x + 0.5) * lawn.cell - half_map, (y + 0.5) * lawn.cell - half_map)
			if absf(p.x) >= lawn.mowable or absf(p.y) >= lawn.mowable: continue
			if Game.is_pond() and (Pond.is_water(p) or Pond.on_crossing(p)): continue
			var d := p.distance_squared_to(from)
			if d < best_d:
				best_d = d
				best = p
	return best


## Emits a pulse from the mower toward the nearest uncut grass cluster.
## Returns true if an uncut target was found.
func trigger(lawn: Lawn, origin: Vector2) -> bool:
	var found := find_nearest_uncut(lawn, origin)
	if not found.is_finite():
		clear()
		return false
	active = true
	target = found
	distance_m = origin.distance_to(found)
	_pulse_left = PULSE_DURATION
	_ring_elapsed = 0.0
	_retarget_cd = RETARGET_INTERVAL
	if not _headless:
		_wave_node.position = Vector3(origin.x, 0.09, origin.y)
		_wave_node.scale = Vector3(0.45, 1.0, 0.45)
		_wave_node.visible = true
		_beacon_root.position = Vector3(found.x, 0.0, found.y)
		_beacon_root.visible = true
		_beacon_particles.emitting = true
	pulsed.emit(target, distance_m)
	return true


func clear() -> void:
	var was_active := active
	active = false
	target = Vector2.INF
	distance_m = 0.0
	_pulse_left = 0.0
	if not _headless:
		if _wave_node: _wave_node.visible = false
		if _beacon_root: _beacon_root.visible = false
		if _beacon_particles: _beacon_particles.emitting = false
	if was_active:
		cleared.emit()


func is_active() -> bool:
	return active and target.is_finite()


func is_high_contrast() -> bool:
	return Accessibility.high_contrast_finder()


func tick(dt: float, lawn: Lawn, mower_pos: Vector2, mowing: bool) -> void:
	_time += dt
	if not active:
		return
	if not mowing or lawn == null or lawn.cut_cells >= lawn.mowable_cells:
		clear()
		return
	_pulse_left -= dt
	if _pulse_left <= 0.0:
		clear()
		return
	_ring_elapsed += dt
	_retarget_cd -= dt
	if _retarget_cd <= 0.0 or not lawn.is_uncut(target):
		_retarget_cd = RETARGET_INTERVAL
		var refreshed := find_nearest_uncut(lawn, mower_pos)
		if not refreshed.is_finite():
			clear()
			return
		target = refreshed
	distance_m = mower_pos.distance_to(target)
	if not _headless:
		_update_visuals()


func _update_visuals() -> void:
	# 1. Expanding ground sonar ring from mower.
	if _ring_elapsed < RING_DURATION:
		var t := clampf(_ring_elapsed / RING_DURATION, 0.0, 1.0)
		var ease_t := 1.0 - pow(1.0 - t, 2.4)
		var radius := lerpf(0.45, RING_MAX_RADIUS, ease_t)
		_wave_node.scale = Vector3(radius, 1.0, radius)
		var fade := sin(minf(t * 4.0, 1.0) * PI * 0.5) * pow(1.0 - t, 1.35)
		_wave_mat.albedo_color = Color(RING_COLOR.r, RING_COLOR.g, RING_COLOR.b, RING_COLOR.a * fade)
		_wave_node.visible = true
	else:
		_wave_node.visible = false

	# 2. Beacon beam + ground halo at the target cluster.
	_beacon_root.position = Vector3(target.x, 0.0, target.y)
	var hc := Accessibility.high_contrast_finder()
	var rm := Accessibility.reduced_motion()
	var life_fade := clampf(_pulse_left / 0.85, 0.0, 1.0)
	var pulse := 0.55 if rm else (0.5 + 0.5 * sin(_time * 4.8))
	var ring_s := (0.72 + pulse * 0.22) * (1.38 if hc else 1.0)
	_target_ring.scale = Vector3(ring_s, 1.0, ring_s)
	_target_ring_mat.albedo_color = Color(RING_COLOR.r, RING_COLOR.g, RING_COLOR.b, (0.96 if hc else (0.55 + 0.35 * pulse)) * life_fade)
	if _contrast_halo:
		_contrast_halo.visible = hc
		_contrast_halo.scale = Vector3(ring_s * 1.24, 1.0, ring_s * 1.24)
		_contrast_halo_mat.albedo_color = Color(0.03, 0.05, 0.08, 0.88 * life_fade)
	if _beam_outer_node:
		_beam_outer_node.scale = Vector3(1.85, 1.15, 1.0) if hc else Vector3.ONE
	if _beam_core_node:
		_beam_core_node.scale = Vector3(2.15, 1.15, 1.0) if hc else Vector3.ONE
	_beam_outer_mat.albedo_color = Color(BEAM_COLOR.r, BEAM_COLOR.g, BEAM_COLOR.b, (0.78 if hc else (0.38 + 0.18 * pulse)) * life_fade)
	_beam_core_mat.albedo_color = Color(CORE_COLOR.r, CORE_COLOR.g, CORE_COLOR.b, (0.96 if hc else (0.58 + 0.24 * pulse)) * life_fade)
	_beacon_diamond.position.y = 1.62 if rm else (1.55 + sin(_time * 3.8) * 0.18)
	_beacon_diamond.rotation.y = _time * (0.35 if rm else 1.9)
	_beacon_diamond.scale = Vector3.ONE * ((1.45 if hc else 0.88) + 0.14 * pulse) * life_fade
	if _diamond_mat:
		_diamond_mat.emission_energy_multiplier = 3.8 if hc else 2.4
	if _beacon_particles:
		_beacon_particles.amount_ratio = Accessibility.particle_scale()


func _build_visuals() -> void:
	# Expanding ground sonar ring (unit outer radius = 1.0, scaled dynamically).
	_wave_node = MeshInstance3D.new()
	_wave_node.mesh = _ring_mesh(0.86, 1.0, 56)
	_wave_mat = StandardMaterial3D.new()
	_wave_mat.albedo_color = RING_COLOR
	_wave_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wave_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_wave_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_wave_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wave_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_wave_node.material_override = _wave_mat
	_wave_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wave_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_wave_node.visible = false
	add_child(_wave_node)

	# Target cluster beacon assembly.
	_beacon_root = Node3D.new()
	_beacon_root.visible = false
	add_child(_beacon_root)

	_target_ring = MeshInstance3D.new()
	_target_ring.mesh = _ring_mesh(0.68, 1.0, 40)
	_target_ring.position = Vector3(0.0, 0.10, 0.0)
	_target_ring_mat = StandardMaterial3D.new()
	_target_ring_mat.albedo_color = RING_COLOR
	_target_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_target_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_target_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_target_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_target_ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_target_ring.material_override = _target_ring_mat
	_target_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_target_ring.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_beacon_root.add_child(_target_ring)

	_contrast_halo = MeshInstance3D.new()
	_contrast_halo.mesh = _ring_mesh(0.56, 1.0, 40)
	_contrast_halo.position = Vector3(0.0, 0.08, 0.0)
	_contrast_halo_mat = StandardMaterial3D.new()
	_contrast_halo_mat.albedo_color = Color(0.03, 0.05, 0.08, 0.88)
	_contrast_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_contrast_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_contrast_halo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_contrast_halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_contrast_halo.material_override = _contrast_halo_mat
	_contrast_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_contrast_halo.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_contrast_halo.visible = false
	_beacon_root.add_child(_contrast_halo)

	# Skyward soft outer beam + bright inner core beam (billboarded around Y).
	var beam_tex := _vertical_beam_texture()
	_beam_outer_mat = _beam_material(beam_tex, BEAM_COLOR)
	_beam_outer_node = MeshInstance3D.new()
	var outer_q := QuadMesh.new()
	outer_q.size = Vector2(1.05, 6.2)
	outer_q.material = _beam_outer_mat
	_beam_outer_node.mesh = outer_q
	_beam_outer_node.position = Vector3(0.0, 3.1, 0.0)
	_beam_outer_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_outer_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_beacon_root.add_child(_beam_outer_node)

	_beam_core_mat = _beam_material(beam_tex, CORE_COLOR)
	_beam_core_node = MeshInstance3D.new()
	var core_q := QuadMesh.new()
	core_q.size = Vector2(0.32, 5.4)
	core_q.material = _beam_core_mat
	_beam_core_node.mesh = core_q
	_beam_core_node.position = Vector3(0.0, 2.7, 0.0)
	_beam_core_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_core_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_beacon_root.add_child(_beam_core_node)

	# Floating crisp diamond marker above the uncut grass.
	_beacon_diamond = MeshInstance3D.new()
	var oct := SphereMesh.new()
	oct.radius = 0.16
	oct.height = 0.44
	oct.radial_segments = 4
	oct.rings = 1
	_diamond_mat = StandardMaterial3D.new()
	_diamond_mat.albedo_color = CORE_COLOR
	_diamond_mat.emission_enabled = true
	_diamond_mat.emission = Color(0.35, 0.92, 1.0)
	_diamond_mat.emission_energy_multiplier = 2.4
	_diamond_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	oct.material = _diamond_mat
	_beacon_diamond.mesh = oct
	_beacon_diamond.position = Vector3(0.0, 1.55, 0.0)
	_beacon_diamond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_diamond.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_beacon_root.add_child(_beacon_diamond)

	# Gentle rising cyan-white motes.
	_beacon_particles = GPUParticles3D.new()
	_beacon_particles.amount = 22
	_beacon_particles.lifetime = 1.6
	_beacon_particles.emitting = false
	_beacon_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 0.42
	pm.emission_ring_inner_radius = 0.12
	pm.emission_ring_height = 0.10
	pm.direction = Vector3.UP
	pm.spread = 8.0
	pm.initial_velocity_min = 0.85
	pm.initial_velocity_max = 1.55
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.65
	pm.scale_max = 1.25
	pm.color = Color(0.75, 0.98, 1.0, 0.9)
	_beacon_particles.process_material = pm
	_beacon_particles.draw_pass_1 = Effects._sprite(0.075, true, 1.1)
	_beacon_root.add_child(_beacon_particles)


func _ring_mesh(inner_r: float, outer_r: float, segments: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in segments + 1:
		var a := float(i) / float(segments) * TAU
		var ca := cos(a)
		var sa := sin(a)
		verts.append(Vector3(ca * inner_r, 0.0, sa * inner_r))
		uvs.append(Vector2(float(i) / float(segments), 0.0))
		verts.append(Vector3(ca * outer_r, 0.0, sa * outer_r))
		uvs.append(Vector2(float(i) / float(segments), 1.0))
		if i < segments:
			var b := i * 2
			idx.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


func _beam_material(tex: Texture2D, color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m


func _vertical_beam_texture() -> ImageTexture:
	var w := 64
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		# y=0 is top of quad, y=h-1 is bottom (ground)
		var v := 1.0 - float(y) / float(h - 1) # 0 at bottom, 1 at top
		var vert := smoothstep(0.0, 0.09, v) * pow(1.0 - v, 1.55)
		for x in w:
			var u := absf((float(x) + 0.5) / float(w) - 0.5) * 2.0 # 0 center, 1 edge
			var horiz := pow(maxf(0.0, 1.0 - u), 2.1)
			var alpha := clampf(vert * horiz, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return ImageTexture.create_from_image(img)
