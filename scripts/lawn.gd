class_name Lawn
extends Node3D
## Everything that grows: a field map (what grows where), a cut map (what has been
## mown, and in which direction), the blades, and the flowers standing among them.

signal flower_cut(at: Vector3, color: Color)
signal cut_stroke(center: Vector2, radius: float, direction: Vector2)

const SIZE := 30.0        ## metres covered by the maps, centred on the origin (front lawn)
const RES := 512
const CELL := SIZE / RES
const HALF := 12.0        ## the fence line (front lawn)
const MOWABLE := HALF - 0.3  ## grass inside this counts and pays; the rest is trim
const FIRST := int((SIZE / 2 - MOWABLE) / CELL)   ## first mowable row and column
const ORCHARD_HALF := 20.0   ## expanded 40x40 m Orchard fence line
const ORCHARD_SIZE := 46.0   ## metres covered by Orchard maps (3 m margin per side)
const MAX_HEIGHT := 0.6
const CHUNK := 3.0
const BLADES_PER_ROW := [40, 54, 64]        ## per chunk edge; coverage is a jittered square grid
const DOCK := Vector2(0.0, 9.6)
const FRONT_GATE := Vector2(-5.0, -11.0)
const ORCHARD_GATE := Vector2(0.0, 19.0)
const ORCHARD_NORTH_GATE := Vector2(0.0, -19.0)
const GUIDE_BINS := 24
const PASS_GAP_TICKS := 18   ## physics ticks off a cell before the next overgrowth pass counts
const WEEDS_TOUGH := 140     ## >= 2 passes in Orchard
const BRAMBLE_TOUGH := 195   ## >= 3 passes in Orchard

## x, z, radius: things that stand on the lawn. No grass under them, nothing drives through.
const OBSTACLES: Array[Vector3] = [
	Vector3(6.4, -6.2, 0.62),    # jacaranda
	Vector3(-7.6, 1.6, 1.25),    # picnic table (two circles)
	Vector3(-6.6, 2.5, 1.10),
	Vector3(-7.8, -7.4, 0.85),   # mossy rock (NW)
	Vector3(-9.9, 11.2, 0.58),   # mossy rock (SW)
	Vector3(8.6, 4.4, 0.78),     # stump
	Vector3(10.7, 9.6, 0.50),    # barrel
	Vector3(11.2, 8.6, 0.32),    # bucket next to barrel
	Vector3(3.1, 11.0, 0.32),    # street lamp
	Vector3(-3.4, 11.4, 0.52),   # planter
]

## Front Lawn treasure shelves on the ground — collide only once the treasure has been found.
const TREASURE_OBSTACLES: Dictionary[StringName, Vector3] = {
	&"gnome": Vector3(-1.45, 10.5, 0.24),
	&"chest": Vector3(1.75, 10.6, 0.46),
}

const FRUIT_TREES: Array[Vector3] = [
	Vector3(-13.5, 11.0, 0.55), Vector3(-5.5, 11.0, 0.55), Vector3(5.5, 11.0, 0.55), Vector3(13.5, 11.0, 0.55),
	Vector3(-13.5, 0.0, 0.55),  Vector3(-5.5, 0.0, 0.55),  Vector3(5.5, 0.0, 0.55),  Vector3(13.5, 0.0, 0.55),
	Vector3(-13.5, -11.0, 0.55), Vector3(-5.5, -11.0, 0.55), Vector3(5.5, -11.0, 0.55), Vector3(13.5, -11.0, 0.55),
]
var half := HALF
var map_size := SIZE
var cell := CELL
var mowable := MOWABLE
var first := FIRST
var dock := DOCK
var obstacles: Array[Vector3] = OBSTACLES
var pond: Pond
var greenhouse: Greenhouse
var vineyard: Vineyard
var estate: GrandEstate
var zen_template: StringName = &""
var _flower_nodes: Array[Node] = []

const FLOWERS: Array[Dictionary] = [
	{path = "res://assets/models/dandelion_01/dandelion_01.gltf", height = 0.36, count = 90, color = Color(1.0, 0.78, 0.1), clumps = 7},
	{path = "res://assets/models/flower_ursinia/flower_ursinia.gltf", height = 0.40, count = 90, color = Color(1.0, 0.55, 0.08), clumps = 5},
	{path = "res://assets/models/periwinkle_plant/periwinkle_plant.gltf", height = 0.46, count = 70, color = Color(0.55, 0.42, 1.0), clumps = 5},
	{path = "res://assets/models/flower_empodium/flower_empodium.gltf", height = 0.40, count = 70, color = Color(1.0, 0.85, 0.2), clumps = 5},
]

var cut_data := PackedByteArray()     ## RGBA: cut, direction x, direction z, route flags
var field_data := PackedByteArray()   ## RGBA: height, toughness, tint, density
var mowable_cells := 0
var cut_cells := 0
var routes := LawnRoutes.new()

var _cut_image: Image
var _cut_tex: ImageTexture
var _dirty := false
var _cut_upload_cd := 0.0
var _pushers_dirty := false
var _materials: Array[ShaderMaterial] = []
var _pushers: Array[Vector4] = [Vector4(0, -9, 0, 0.01), Vector4(0, -9, 0, 0.01), Vector4(0, -9, 0, 0.01), Vector4(0, -9, 0, 0.01)]
var _flowers: Dictionary[Vector2i, Array] = {}   ## 1 m bins of [position, multimesh, index, color]
var _noise := FastNoiseLite.new()
var _uncut_bins := PackedInt32Array()
var _last_touch := PackedInt32Array()
var _cut_tick := 0

static var _fields: Dictionary[String, PackedByteArray] = {}   ## field_data by Game.lawn_id; fixed seeds, never written
static var _field_meta: Dictionary[String, Dictionary] = {}   ## cached mowable_cells & initial _uncut_bins per lawn_id
static var _blade_near_sets: Dictionary[int, Array] = {}
static var _blade_far_sets: Array[MultiMesh] = []
static var _blade_seed_set: MultiMesh
static var _meadow_grid: MultiMesh

var _near_chunks: Dictionary[MultiMeshInstance3D, int] = {}
var _meadow_material: ShaderMaterial
var _meadow: Array[MultiMeshInstance3D] = []
var _shadow_focus := Vector3.INF
var _grass_shadows := false
var _near_material: ShaderMaterial
var _ground_material: ShaderMaterial


static func at_gate(x: float) -> bool:
	return absf(x) < 1.8 if (Game.orchard or Game.is_pond() or Game.is_greenhouse() or Game.is_vineyard() or Game.is_estate()) else absf(x - FRONT_GATE.x) < 0.9


static func path_x(z: float) -> float:
	if Game.is_greenhouse() or Game.is_vineyard() or Game.is_estate():
		return 0.0
	if Game.is_pond():
		return Pond.path_x(z)
	if Game.orchard:
		# Ease three shallow bends into the straight entrance and far fence.
		var dock_z := ORCHARD_HALF - 2.4
		var t := clampf((dock_z - z) / (dock_z + ORCHARD_HALF + 0.25), 0.0, 1.0) * PI
		return 1.8 * sin(t) * sin(3.0 * t)
	return 4.5 * sin((9.6 - z) * 0.22)


static func path_scale(z: float) -> float:
	if Game.is_greenhouse() or Game.is_vineyard() or Game.is_estate():
		return 1.0
	var slope := (path_x(z + 0.1) - path_x(z - 0.1)) / 0.2 if (Game.orchard or Game.is_pond()) else 4.5 * 0.22 * cos((9.6 - z) * 0.22)
	return sqrt(1.0 + slope * slope)


static func path_distance(p: Vector2) -> float:
	if Game.is_estate():
		return maxf(0.0, GrandEstate.walkway_sdf(p) + 0.65)
	if Game.is_greenhouse():
		return maxf(0.0, Greenhouse.walkway_sdf(p) + 0.65)
	if Game.is_vineyard():
		return maxf(0.0, Vineyard.stone_sdf(p) + 0.65)
	return absf(p.x - path_x(p.y)) / path_scale(p.y)


func is_zen() -> bool: return zen_template != &""


func _cache_key() -> String:
	return "zen_" + String(zen_template) if is_zen() else Game.lawn_id


func zen_collide(at: Vector2, radius: float) -> Vector2:
	return ZenMode.collide_point(zen_template, at, radius) if is_zen() else at


func add_treasure_obstacle(id: StringName) -> void:
	if Game.lawn_id != "front" or is_zen(): return
	if not TREASURE_OBSTACLES.has(id): return
	var o: Vector3 = TREASURE_OBSTACLES[id]
	if o not in obstacles:
		obstacles.append(o)


func regrow_all() -> void:
	var blank := PackedInt32Array()
	blank.resize(RES * RES)
	blank.fill(0x00808000)
	cut_data = blank.to_byte_array()
	cut_cells = 0
	var meta: Dictionary = _field_meta.get(_cache_key(), {})
	if meta.has("bins"):
		_uncut_bins = (meta.bins as PackedInt32Array).duplicate()
	_last_touch.fill(-1000)
	_dirty = true
	flush_cut_texture()
	if DisplayServer.get_name() != "headless":
		for n in _flower_nodes:
			if is_instance_valid(n): n.queue_free()
		_flower_nodes.clear()
		_flowers.clear()
		_build_flowers()


func setup(saved_mask: PackedByteArray, percent := 0) -> void:
	if is_zen():
		ZenMode.configure_lawn(self)
	elif Game.is_estate():
		half = GrandEstate.HALF
		map_size = GrandEstate.SIZE
		dock = GrandEstate.DOCK
		obstacles = GrandEstate.OBSTACLES.duplicate()
		_noise.seed = 163
	elif Game.is_vineyard():
		half = Vineyard.HALF
		map_size = Vineyard.SIZE
		dock = Vineyard.DOCK
		obstacles = Vineyard.OBSTACLES.duplicate()
		_noise.seed = 149
	elif Game.is_greenhouse():
		half = Greenhouse.HALF
		map_size = Greenhouse.SIZE
		dock = Greenhouse.DOCK
		obstacles = Greenhouse.OBSTACLES.duplicate()
		_noise.seed = 103
	elif Game.is_pond():
		half = Pond.HALF
		map_size = Pond.SIZE
		dock = Pond.DOCK
		obstacles = Pond.OBSTACLES.duplicate()
		_noise.seed = 67
	elif Game.orchard:
		half = ORCHARD_HALF
		map_size = ORCHARD_SIZE
		dock = Vector2(-0.9, half - 2.4)
		var shelf_z := half - 1.4
		obstacles = FRUIT_TREES.duplicate()
		obstacles.append_array([Vector3(-2, shelf_z, 0.5), Vector3(2, shelf_z, 0.5),
			Vector3(-2.85, shelf_z, 0.45), Vector3(1.1, shelf_z, 0.3)])
		_noise.seed = 37
	else:
		half = HALF
		map_size = SIZE
		dock = DOCK
		obstacles = OBSTACLES.duplicate()
		_noise.seed = 11
	cell = map_size / RES
	mowable = half - 0.3
	first = int((map_size / 2.0 - mowable) / cell)
	_noise.frequency = 0.11
	_noise.fractal_octaves = 3
	_build_maps(saved_mask, percent)
	if Game.lawn_id == "front" and not is_zen():
		for id: StringName in TREASURE_OBSTACLES:
			if id in Game.found:
				add_treasure_obstacle(id)
	if DisplayServer.get_name() == "headless": return
	var noise_tex := NoiseTexture2D.new()
	noise_tex.seamless = true
	noise_tex.generate_mipmaps = true
	noise_tex.noise = FastNoiseLite.new()
	(noise_tex.noise as FastNoiseLite).frequency = 0.012
	var field_tex := ImageTexture.create_from_image(Image.create_from_data(RES, RES, false, Image.FORMAT_RGBA8, field_data))
	_build_ground(field_tex, noise_tex)
	_build_blades(field_tex, noise_tex)
	_build_flowers()


func progress() -> float: return float(cut_cells) / mowable_cells


# ---------------------------------------------------------------- maps

func _build_maps(saved: PackedByteArray, percent := 0) -> void:
	var key := _cache_key()
	if not _fields.has(key):
		var grown := _grow_field()
		_fields[key] = grown
		var bins := PackedInt32Array()
		bins.resize(GUIDE_BINS * GUIDE_BINS)
		bins.fill(0)
		var mowable_count := 0
		for y in range(first, RES - first):
			for x in range(first, RES - first):
				if grown[(y * RES + x) * 4 + 3] <= 127: continue
				mowable_count += 1
				bins[_cell_bin(x, y)] += 1
		_field_meta[key] = {mowable = mowable_count, bins = bins}
	field_data = _fields[key]
	var meta: Dictionary = _field_meta[key]
	_last_touch.resize(RES * RES)
	_last_touch.fill(-1000)
	_cut_tick = 0
	var restore := saved.size() == RES * RES * 4
	if restore:
		cut_data = saved
		_uncut_bins.resize(GUIDE_BINS * GUIDE_BINS)
		_uncut_bins.fill(0)
		mowable_cells = meta.mowable
		for y in range(first, RES - first):
			for x in range(first, RES - first):
				var i := (y * RES + x) * 4
				if field_data[i + 3] <= 127: continue
				if cut_data[i] >= 200: cut_cells += 1
				else: _uncut_bins[_cell_bin(x, y)] += 1
	else:
		var blank := PackedInt32Array()
		blank.resize(RES * RES)
		blank.fill(0x00808000)   # bytes 0, 128, 128, 0: uncut, no direction, no flags
		cut_data = blank.to_byte_array()
		mowable_cells = meta.mowable
		_uncut_bins = (meta.bins as PackedInt32Array).duplicate()
	if percent > 0 and not restore: _preview_stripes(percent)
	add_child(routes)
	if Game.lawn_id == "front" and not is_zen(): routes.setup(self)
	if DisplayServer.get_name() != "headless":
		_cut_image = Image.create_from_data(RES, RES, false, Image.FORMAT_RGBA8, cut_data)
		_cut_tex = ImageTexture.create_from_image(_cut_image)


func _grow_field() -> PackedByteArray:
	var field := PackedByteArray()
	field.resize(RES * RES * 4)
	for y in RES:
		var z := (y + 0.5) * cell - map_size / 2.0
		var center := path_x(z)
		var width := path_scale(z)
		var on_path := (z >= 4.8 and z <= half + 0.25) if Game.is_pond() else (z >= -half - 0.25 if Game.orchard else z < 9.7)
		for x in RES:
			var p := Vector2((x + 0.5) * cell - map_size / 2.0, z)
			var i := (y * RES + x) * 4
			if is_zen():
				var zf := ZenMode.field_sample(zen_template, p, _noise, half, dock)
				field[i] = int(clampf(zf.x, 0.0, 1.0) * 255)
				field[i + 1] = int(clampf(zf.y, 0.0, 1.0) * 255)
				field[i + 2] = int(clampf(zf.z, 0.0, 1.0) * 255)
				field[i + 3] = roundi(clampf(zf.w, 0.0, 1.0) * 255)
				continue
			var n := _noise.get_noise_2d(p.x, p.y)
			var far := smoothstep(4.0, half + 5.0, p.distance_to(dock))
			var tough := clampf(smoothstep(0.30, 0.85, far * 0.95 + n * 0.75), 0.0, 1.0)
			var height := 0.40 + 0.13 * _noise.get_noise_2d(p.x * 2.3 + 60, p.y * 2.3) + 0.26 * tough
			if Game.orchard:
				var weeds := smoothstep(0.02, 0.60, n * 0.85 + 0.40 * absf(sin(p.x * 0.55)) + far * 0.35)
				tough = maxf(tough, clampf(0.42 + weeds * 0.58, 0.0, 1.0))
				height += 0.28 * weeds
			elif Game.is_pond():
				var grown_pond := Pond.field_growth(p, n, tough, height)
				tough = grown_pond.x
				height = grown_pond.y
			elif Game.is_greenhouse():
				var grown_gh := Greenhouse.field_growth(p, n, tough, height)
				tough = grown_gh.x
				height = grown_gh.y
			elif Game.is_estate():
				var grown_es := GrandEstate.field_growth(p, n, tough, height)
				tough = grown_es.x
				height = grown_es.y
			elif Game.is_vineyard():
				var grown_vy := Vineyard.field_growth(p, n, tough, height)
				tough = grown_vy.x
				height = grown_vy.y
			var density := smoothstep(0.52, 0.80, absf(p.x - center) / width + 0.12 * _noise.get_noise_2d(p.x * 9, p.y * 9)) if on_path else 1.0
			density *= smoothstep(1.02, 1.35, ((p - dock) / Vector2(0.95, 1.05)).length())
			if Game.is_estate():
				if GrandEstate.is_on_walkway(p) or GrandEstate.is_parterre(p) or GrandEstate.is_fountain(p):
					density = 0.0
				else:
					density = smoothstep(0.05, 0.35, GrandEstate.walkway_sdf(p)) * smoothstep(0.08, 0.36, GrandEstate.parterre_sdf(p)) * smoothstep(1.02, 1.35, ((p - dock) / Vector2(0.95, 1.05)).length())
			elif Game.is_vineyard():
				if Vineyard.is_on_stone(p) or Vineyard.is_wall(p):
					density = 0.0
				else:
					density = smoothstep(0.05, 0.35, Vineyard.stone_sdf(p)) * smoothstep(0.08, 0.34, Vineyard.wall_sdf(p)) * smoothstep(1.02, 1.35, ((p - dock) / Vector2(0.95, 1.05)).length())
			elif Game.is_greenhouse():
				if Greenhouse.is_on_walkway(p) or Greenhouse.is_planter(p):
					density = 0.0
				else:
					density = smoothstep(0.05, 0.35, Greenhouse.walkway_sdf(p)) * smoothstep(0.08, 0.36, Greenhouse.planter_sdf(p)) * smoothstep(1.02, 1.35, ((p - dock) / Vector2(0.95, 1.05)).length())
			elif Game.is_pond():
				if Pond.is_water(p) or Pond.on_crossing(p):
					density = 0.0
				else:
					density *= smoothstep(0.15, 0.40, Pond.water_sdf(p))
			for o in obstacles:
				density *= smoothstep(o.z * 0.72, o.z * 1.02, p.distance_to(Vector2(o.x, o.y)))
			field[i] = int(clampf(height, 0, 1) * 255)
			field[i + 1] = int(tough * 255)
			field[i + 2] = int(clampf(0.5 + 0.9 * _noise.get_noise_2d(p.x * 3 - 40, p.y * 3), 0, 1) * 255)
			field[i + 3] = roundi(density * 255)
	return field


## Fill from the dock northward, before routes, flowers and props read the map.
func _preview_stripes(percent: int) -> void:
	var target := ceili(mowable_cells * percent / 100.0)
	for y in range(RES - first - 1, first - 1, -1):
		for x in range(first, RES - first):
			if cut_cells >= target: return
			var i := (y * RES + x) * 4
			cut_data[i] = 255
			cut_data[i + 2] = 255 if (x / 16) % 2 else 1
			if field_data[i + 3] > 127:
				cut_cells += 1
				_uncut_bins[_cell_bin(x, y)] -= 1


func _index(p: Vector2) -> int:
	var x := clampi(int((p.x + map_size / 2.0) / cell), 0, RES - 1)
	var y := clampi(int((p.y + map_size / 2.0) / cell), 0, RES - 1)
	return (y * RES + x) * 4


func is_uncut(p: Vector2) -> bool:
	var i := _index(p)
	return cut_data[i] < 200 and field_data[i + 3] > 127 and absf(p.x) < mowable and absf(p.y) < mowable


func required_passes_at(p: Vector2) -> int:
	return _required_passes(_index(p))


func _required_passes(i: int) -> int:
	if Game.orchard:
		var t := field_data[i + 1]
		if t >= BRAMBLE_TOUGH: return 3
		if t >= WEEDS_TOUGH: return 2
		return 1
	if Game.is_pond():
		return Pond.required_passes(field_data[i + 1])
	if Game.is_greenhouse():
		return Greenhouse.required_passes(field_data[i + 1])
	if Game.is_vineyard():
		return Vineyard.required_passes(field_data[i + 1])
	if Game.is_estate():
		return GrandEstate.required_passes(field_data[i + 1])
	return 1


func _cell_bin(x: int, y: int) -> int:
	var step := half * 2.0
	var bx := clampi(int((((x + 0.5) * cell - map_size / 2.0) + half) / step * GUIDE_BINS), 0, GUIDE_BINS - 1)
	var by := clampi(int((((y + 0.5) * cell - map_size / 2.0) + half) / step * GUIDE_BINS), 0, GUIDE_BINS - 1)
	return by * GUIDE_BINS + bx


func _bin_center(bx: int, by: int) -> Vector2:
	var step := half * 2.0 / GUIDE_BINS
	return Vector2(-half + (bx + 0.5) * step, -half + (by + 0.5) * step)


func _bin_centroid(bx: int, by: int) -> Vector2:
	var step := half * 2.0 / GUIDE_BINS
	var x0 := maxi(first, floori((-half + bx * step + map_size / 2.0) / cell))
	var x1 := mini(RES - first - 1, ceili((-half + (bx + 1) * step + map_size / 2.0) / cell))
	var y0 := maxi(first, floori((-half + by * step + map_size / 2.0) / cell))
	var y1 := mini(RES - first - 1, ceili((-half + (by + 1) * step + map_size / 2.0) / cell))
	var target := by * GUIDE_BINS + bx
	var sum := Vector2.ZERO
	var count := 0
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if _cell_bin(x, y) != target: continue
			var i := (y * RES + x) * 4
			if cut_data[i] < 200 and field_data[i + 3] > 127:
				sum += Vector2((x + 0.5) * cell - map_size / 2.0, (y + 0.5) * cell - map_size / 2.0)
				count += 1
	return sum / count if count > 0 else _bin_center(bx, by)


func nearest_uncut(from: Vector2) -> Vector2:
	var best_d := INF
	var best_bx := -1
	var best_by := -1
	for by in GUIDE_BINS:
		for bx in GUIDE_BINS:
			if _uncut_bins[by * GUIDE_BINS + bx] <= 0: continue
			var d := _bin_center(bx, by).distance_squared_to(from)
			if d < best_d:
				best_d = d
				best_bx = bx
				best_by = by
	return _bin_centroid(best_bx, best_by) if best_bx >= 0 else Vector2.INF


func uncut_patches(from: Vector2, max_count := 6, min_spacing := 1.8) -> Array[Vector2]:
	var bins: Array[Array] = []
	for by in GUIDE_BINS:
		for bx in GUIDE_BINS:
			if _uncut_bins[by * GUIDE_BINS + bx] <= 0: continue
			bins.append([_bin_center(bx, by).distance_squared_to(from), bx, by])
	bins.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out: Array[Vector2] = []
	var min_sq := min_spacing * min_spacing
	for b in bins:
		if out.size() >= max_count: break
		var p := _bin_centroid(b[1], b[2])
		var far := true
		for other in out:
			if p.distance_squared_to(other) < min_sq:
				far = false
				break
		if far: out.append(p)
	return out


func _physics_process(_dt: float) -> void:
	_cut_tick += 1


## Mows a disc. Returns (fresh square metres, average toughness, fresh golden square metres).
func cut(center: Vector2, radius: float, direction: Vector2, power := 1) -> Vector3:
	var gold_cells := 0
	var cleared := 0
	var work_frac := 0.0
	var tough_sum := 0.0
	var r := radius / cell
	var cx := (center.x + map_size / 2.0) / cell - 0.5
	var cy := (center.y + map_size / 2.0) / cell - 0.5
	var lo := int((map_size / 2.0 - half + 0.05) / cell)
	var hi := RES - 1 - lo
	var dx := int(direction.x * 127) + 128
	var dy := int(direction.y * 127) + 128
	var r_sq := r * r
	var y_lo := maxi(ceili(cy - r), lo)
	var y_hi := mini(floori(cy + r), hi)
	var x_lo := maxi(ceili(cx - r), lo)
	var x_hi := mini(floori(cx + r), hi)
	var is_orchard := Game.orchard
	var is_pond := Game.is_pond()
	var is_greenhouse := Game.is_greenhouse()
	var is_vineyard := Game.is_vineyard()
	var is_estate := Game.is_estate()
	var inv_step := GUIDE_BINS / (half * 2.0)
	var half_map := map_size * 0.5
	var max_edge := RES - first
	for y in range(y_lo, y_hi + 1):
		var dy_f := y - cy
		var dy_sq := dy_f * dy_f
		var row := y * RES
		var by := clampi(int((((y + 0.5) * cell - half_map) + half) * inv_step), 0, GUIDE_BINS - 1) * GUIDE_BINS
		var y_mow := y >= first and y < max_edge
		for x in range(x_lo, x_hi + 1):
			var dx_f := x - cx
			var d_sq := dx_f * dx_f + dy_sq
			if d_sq >= r_sq: continue
			var amount := r - sqrt(d_sq)
			var cell_idx := row + x
			var i := cell_idx * 4
			var before := cut_data[i]
			var after := before
			var req := 1
			if is_orchard:
				var t := field_data[i + 1]
				if t >= BRAMBLE_TOUGH: req = 3
				elif t >= WEEDS_TOUGH: req = 2
			elif is_pond:
				req = Pond.required_passes(field_data[i + 1])
			elif is_greenhouse:
				req = Greenhouse.required_passes(field_data[i + 1])
			elif is_vineyard:
				req = Vineyard.required_passes(field_data[i + 1])
			elif is_estate:
				req = GrandEstate.required_passes(field_data[i + 1])
			if req <= power:
				after = maxi(before, int(minf(amount, 1.0) * 255))
			elif before < 200 and amount >= 0.5:
				if _cut_tick - _last_touch[cell_idx] >= PASS_GAP_TICKS:
					var step := ceili(255.0 / req) * power
					after = mini(255, before + step)
				_last_touch[cell_idx] = _cut_tick
			var delta := after - before
			if delta > 0 and y_mow and x >= first and x < max_edge and field_data[i + 3] > 127:
				var cleared_now := before < 200 and after >= 200
				if req <= power:
					if cleared_now:
						work_frac += 1.0
						tough_sum += field_data[i + 1]
						cleared += 1
						if cut_data[i + 3] & 128: gold_cells += 1
						var bx := clampi(int((((x + 0.5) * cell - half_map) + half) * inv_step), 0, GUIDE_BINS - 1)
						_uncut_bins[by + bx] -= 1
				else:
					var frac := float(delta) / 255.0
					work_frac += frac
					tough_sum += field_data[i + 1] * frac
					if cleared_now:
						cleared += 1
						if cut_data[i + 3] & 128: gold_cells += 1
						var bx := clampi(int((((x + 0.5) * cell - half_map) + half) * inv_step), 0, GUIDE_BINS - 1)
						_uncut_bins[by + bx] -= 1
			cut_data[i] = after
			if amount > 1.5 and after >= 200:
				cut_data[i + 1] = dx
				cut_data[i + 2] = dy
	_dirty = true
	cut_cells += cleared
	if cleared > 0: cut_stroke.emit(center, radius, direction)
	if not _flowers.is_empty(): _cut_flowers(center, radius)
	return Vector3(work_frac * cell * cell, tough_sum / 255.0 / work_frac if work_frac > 0 else 0.0, gold_cells * cell * cell)


## Bends grass away from a moving thing.
func push(slot: int, at: Vector3, radius: float) -> void:
	var next := Vector4(at.x, at.y, at.z, radius)
	if _pushers[slot] != next:
		_pushers[slot] = next
		_pushers_dirty = true


func flush_cut_texture() -> void:
	if _cut_tex == null or _cut_image == null: return
	_dirty = false
	_cut_image.set_data(RES, RES, false, Image.FORMAT_RGBA8, cut_data)
	_cut_tex.update(_cut_image)


func _process(dt: float) -> void:
	if _cut_tex == null: return
	if _grass_shadows: _update_grass_shadows()
	if _cut_upload_cd > 0.0:
		_cut_upload_cd -= dt
	if _dirty and _cut_upload_cd <= 0.0:
		_dirty = false
		_cut_upload_cd = 0.033
		_cut_image.set_data(RES, RES, false, Image.FORMAT_RGBA8, cut_data)
		_cut_tex.update(_cut_image)
	if _pushers_dirty:
		_pushers_dirty = false
		for m in _materials:
			m.set_shader_parameter(&"pushers", _pushers)


# ---------------------------------------------------------------- blades

func _blade_mesh(segments: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in segments + 1:
		var t := float(i) / segments
		for s in [-1.0, 1.0]:
			verts.append(Vector3(s * 0.005, t * 0.4, 0))
			uvs.append(Vector2(s, t))
		if i < segments:
			var b := i * 2
			idx.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_TEX_UV] = uvs
	a[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return mesh


func _blade_multimesh(mesh: Mesh, side: int, rng: RandomNumberGenerator) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	var count := side * side
	mm.instance_count = count
	var buf := PackedFloat32Array()
	buf.resize(count * 16)
	for i in count:
		# jittered grid: even coverage without visible rows
		var px := ((i % side) + rng.randf()) / side * CHUNK - CHUNK / 2
		var pz := ((i / side) + rng.randf()) / side * CHUNK - CHUNK / 2
		var a := rng.randf() * TAU
		var o := i * 16
		buf[o] = cos(a); buf[o + 2] = sin(a); buf[o + 3] = px
		buf[o + 5] = 1.0
		buf[o + 8] = -sin(a); buf[o + 10] = cos(a); buf[o + 11] = pz
		buf[o + 12] = rng.randf(); buf[o + 13] = rng.randf(); buf[o + 14] = rng.randf(); buf[o + 15] = rng.randf()
	mm.buffer = buf
	mm.custom_aabb = AABB(Vector3(-CHUNK / 2 - 0.4, -0.05, -CHUNK / 2 - 0.4), Vector3(CHUNK + 0.8, 0.95, CHUNK + 0.8))
	return mm


func _blade_material(field_tex: Texture2D, noise_tex: Texture2D, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/grass.gdshader")
	m.set_shader_parameter(&"field_tex", field_tex)
	m.set_shader_parameter(&"cut_tex", _cut_tex)
	m.set_shader_parameter(&"noise_tex", noise_tex)
	m.set_shader_parameter(&"map_size", map_size)
	m.set_shader_parameter(&"max_height", MAX_HEIGHT)
	m.set_shader_parameter(&"orchard", Game.orchard)
	m.set_shader_parameter(&"pond", Game.is_pond())
	m.set_shader_parameter(&"greenhouse", Game.is_greenhouse())
	m.set_shader_parameter(&"vineyard", Game.is_vineyard())
	m.set_shader_parameter(&"estate", Game.is_estate())
	for k: StringName in params:
		m.set_shader_parameter(k, params[k])
	_materials.append(m)
	return m


# One shared plant mesh. UV flags let the shader hide the flower separately
# from its clover leaves, and tint petals without changing the pollen disk.
func _meadow_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv2(Vector2.ZERO)
	for ring in 3:
		var count: int = [3, 8, 1][ring]
		var height: float = [0.18, 0.41, 0.415][ring]
		var center := Vector3.UP * height
		var color: Color = [Color(0.028, 0.17, 0.035), Color(0.75, 0.68, 0.5), Color(0.74, 0.24, 0.005)][ring]
		st.set_uv(Vector2(float(ring > 0), float(ring == 1)))
		if ring < 2:
			st.set_uv2(Vector2.ZERO)
			st.set_color(Color(0.045, 0.18, 0.015))
			for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
				var edge := axis * 0.002
				for point in [-edge, edge, center + edge, center + edge, center - edge, -edge]:
					st.add_vertex(point)
		for i in count:
			var direction := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / count)
			var side := direction.cross(Vector3.UP)
			var length: float = [0.046, 0.034, 0.0][ring]
			var width: float = [0.037, 0.013, 0.016][ring]
			var hub := center + direction * length + Vector3.UP * length * 0.32
			var edge: Array[Vector3] = []
			for j in 8:
				var a := TAU * j / 8
				var reach := cos(a) * (length if ring < 2 else width)
				var fold := absf(sin(a)) * width * 0.38
				if ring == 0 and j == 0: reach *= 0.58
				edge.append(hub + direction * reach + side * sin(a) * width + Vector3.UP * (reach * 0.32 + fold))
			for j in 8:
				st.set_uv2(Vector2(0.5, 0.5) if ring == 0 else Vector2.ZERO)
				st.set_color(Color(0.07, 0.24, 0.045) if ring == 0 else color)
				st.add_vertex(hub)
				st.set_color(color)
				for k in [j, (j + 1) % 8]:
					if ring == 0: st.set_uv2(Vector2(0.5, 0.5) + Vector2.from_angle(TAU * k / 8) * 0.5)
					st.add_vertex(edge[k])
	st.generate_normals()
	st.index()
	return st.commit()


func _build_meadow() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 703
	var mat := ShaderMaterial.new()
	_meadow_material = mat
	mat.shader = preload("res://shaders/meadow.gdshader")
	mat.set_shader_parameter(&"layered_wind", Settings.get_value(&"layered_wind"))
	for key in [&"field_tex", &"noise_tex", &"cut_tex", &"map_size"]:
		mat.set_shader_parameter(key, _near_material.get_shader_parameter(key))
	mat.set_shader_parameter(&"pushers", _pushers)
	_materials.append(mat)
	if not _meadow_grid: _meadow_grid = _blade_multimesh(_meadow_mesh(), 10, rng)
	rng.seed = 704
	for chunk in _near_chunks:
		var plants := _chunk(_meadow_grid, mat, chunk.position, rng)
		plants.visibility_range_end = 15.0
		plants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_meadow.append(plants)


func _update_grass_shadows() -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera: return
	var ray := -camera.global_basis.z
	var focus := camera.global_position + ray * clampf(camera.global_position.y / maxf(-ray.y, 0.1), 0.0, 9.0)
	focus.y = 0.0
	if focus.distance_squared_to(_shadow_focus) < 1.0: return
	_shadow_focus = focus
	for chunk in _near_chunks:
		var nearby := chunk.position.distance_squared_to(focus) < 25.0
		chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if nearby else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _apply_grass_detail(quality: int) -> void:
	var detail := mini(quality, 2)
	var meadow := quality == 3
	_near_material.set_shader_parameter(&"meadow", meadow)
	if meadow and _meadow.is_empty(): _build_meadow()
	for plants in _meadow: plants.visible = meadow
	# All chunks share four jittered grids. Swap only their geometry, keeping
	# the cut map, wind and gameplay state intact during live changes.
	if not _blade_near_sets.has(detail):
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var mesh := _blade_mesh(2 + detail)
		var grids: Array[MultiMesh] = []
		for i in 4:
			grids.append(_blade_multimesh(mesh, BLADES_PER_ROW[detail], rng))
		_blade_near_sets[detail] = grids
	_near_material.set_shader_parameter(&"width_scale", [2.25, 1.42, 1.15][detail])
	for chunk in _near_chunks:
		chunk.multimesh = _blade_near_sets[detail][_near_chunks[chunk]]


func _refresh_shadow_quality() -> void:
	_grass_shadows = int(Settings.get_value(&"shadow_quality")) == 3 and bool(Settings.get_value(&"shadows"))
	_shadow_focus = Vector3.INF
	if _grass_shadows:
		_update_grass_shadows()
	else:
		for chunk in _near_chunks: chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _on_setting_changed(key: StringName, value: Variant) -> void:
	if key == &"shadow_quality" or key == &"shadows": _refresh_shadow_quality()
	if key == &"layered_wind":
		_near_material.set_shader_parameter(key, value)
		if _meadow_material: _meadow_material.set_shader_parameter(key, value)
	if key == &"ground_detail":
		_ground_material.set_shader_parameter(key, value)
		_near_material.set_shader_parameter(key, value)
	if key == &"grass_detail": _apply_grass_detail(int(value))
	if key == &"ambient_occlusion": _ground_material.set_shader_parameter(key, value)


func _build_blades(field_tex: Texture2D, noise_tex: Texture2D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	_near_material = _blade_material(field_tex, noise_tex, {
		&"ground_detail": Settings.get_value(&"ground_detail"),
		&"layered_wind": Settings.get_value(&"layered_wind"),
	})
	var far := _blade_material(field_tex, noise_tex, {&"width_scale": 4.5})
	var seeds := _blade_material(field_tex, noise_tex, {&"seed_heads": true, &"width_scale": 1.2})
	if _blade_far_sets.is_empty():
		for i in 4:
			_blade_far_sets.append(_blade_multimesh(_blade_mesh(2), 18, rng))
		_blade_seed_set = _blade_multimesh(_blade_mesh(4), 16, rng)
	rng.seed = 42
	var limit := half + 12.0
	var n := int(ceil(limit / CHUNK))
	for gz in range(-n, n):
		for gx in range(-n, n):
			var at := Vector3((gx + 0.5) * CHUNK, 0, (gz + 0.5) * CHUNK)
			var inside := absf(at.x) < half + 1.6 and absf(at.z) < half + 1.6
			if at.z > limit or absf(at.x) > limit: continue
			var grid := rng.randi() % 4
			var mm: MultiMesh = null if inside else _blade_far_sets[grid]
			var blades := _chunk(mm, _near_material if inside else far, at, rng)
			if inside: _near_chunks[blades] = grid
			blades.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if not inside: continue
			var seed_chunk := _chunk(_blade_seed_set, seeds, at, rng)
			seed_chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_apply_grass_detail(int(Settings.get_value(&"grass_detail")))
	_refresh_shadow_quality()
	Settings.changed.connect(_on_setting_changed)


func _chunk(mm: MultiMesh, mat: Material, at: Vector3, rng: RandomNumberGenerator) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.position = at
	node.rotation.y = rng.randi() % 4 * PI / 2
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(node)
	return node


func _build_ground(field_tex: Texture2D, noise_tex: Texture2D) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/ground.gdshader")
	_ground_material = m
	_materials.append(m)
	m.set_shader_parameter(&"ground_detail", Settings.get_value(&"ground_detail"))
	m.set_shader_parameter(&"ambient_occlusion", Settings.get_value(&"ambient_occlusion"))
	m.set_shader_parameter(&"orchard", Game.orchard)
	m.set_shader_parameter(&"pond", Game.is_pond())
	m.set_shader_parameter(&"greenhouse", Game.is_greenhouse())
	m.set_shader_parameter(&"vineyard", Game.is_vineyard())
	m.set_shader_parameter(&"estate", Game.is_estate())
	m.set_shader_parameter(&"zen", is_zen())
	m.set_shader_parameter(&"dock", dock)
	m.set_shader_parameter(&"map_size", map_size)
	m.set_shader_parameter(&"lawn_half", half)
	m.set_shader_parameter(&"field_tex", field_tex)
	m.set_shader_parameter(&"cut_tex", _cut_tex)
	m.set_shader_parameter(&"noise_tex", noise_tex)
	for k in {soil = "leafy_grass", stone = "cobblestone_floor_08"}:
		var id: String = {soil = "leafy_grass", stone = "cobblestone_floor_08"}[k]
		for s in {d = "diff", n = "nor", r = "arm"}:
			var suffix: String = {d = "diff", n = "nor", r = "arm"}[s]
			m.set_shader_parameter("%s_%s" % [k, s], load("res://assets/textures/%s/%s_%s.jpg" % [id, id, suffix]))
	var plane := PlaneMesh.new()
	plane.size = Vector2(160, 160)
	var node := MeshInstance3D.new()
	node.mesh = plane
	node.material_override = m
	add_child(node)


# ---------------------------------------------------------------- flowers

func _build_flowers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for kind in FLOWERS:
		var mult := ZenMode.flower_multiplier(zen_template) if is_zen() else (3 if (Game.orchard or Game.is_pond() or Game.is_greenhouse() or Game.is_vineyard() or Game.is_estate()) else 1)
		if mult <= 0: continue
		var parts := Props.meshes(kind.path)
		var lists: Array[Array] = []
		for p in parts: lists.append([])
		for c in kind.clumps * mult:
			var center := Vector2(rng.randf_range(-half + 1.0, half - 1.0), rng.randf_range(-half + 1.0, half - 2.0))
			for i in kind.count / kind.clumps:
				var at := center + Vector2.from_angle(rng.randf() * TAU) * absf(rng.randfn(0, 0.95))
				if not is_uncut(at) or (not is_zen() and path_distance(at) < 0.75): continue
				var part := rng.randi() % parts.size()
				var size: Vector3 = parts[part].size
				var s: float = kind.height * rng.randf_range(0.8, 1.15) / maxf(size.y, size.x * 0.75)
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s) * (parts[part].basis as Basis)
				lists[part].append(Transform3D(b, Vector3(at.x, 0, at.y)))
		for p in parts.size():
			if lists[p].is_empty(): continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = parts[p].mesh
			mm.instance_count = lists[p].size()
			for i in lists[p].size():
				var t: Transform3D = lists[p][i]
				mm.set_instance_transform(i, t)
				var bin := Vector2i(floori(t.origin.x), floori(t.origin.z))
				if not _flowers.has(bin): _flowers[bin] = []
				_flowers[bin].append([Vector2(t.origin.x, t.origin.z), mm, i, kind.color])
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			add_child(node)
			_flower_nodes.append(node)


func _cut_flowers(center: Vector2, radius: float) -> void:
	for bx in range(floori(center.x - radius), floori(center.x + radius) + 1):
		for bz in range(floori(center.y - radius), floori(center.y + radius) + 1):
			var bin: Array = _flowers.get(Vector2i(bx, bz), [])
			for i in range(bin.size() - 1, -1, -1):
				if center.distance_to(bin[i][0]) < radius:
					(bin[i][1] as MultiMesh).set_instance_transform(bin[i][2], Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -5, 0)))
					flower_cut.emit(Vector3(bin[i][0].x, 0.25, bin[i][0].y), bin[i][3])
					bin.remove_at(i)
