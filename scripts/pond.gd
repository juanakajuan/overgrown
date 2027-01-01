class_name Pond
extends Node3D
## Lawn 3: The Pond. Water SDF, wooden bridges, stepping stones, tall reeds,
## pond treasures, and wetland restoration (lily pads, lotus blooms, frogs, dragonflies).

const HALF := 24.0
const SIZE := 54.0
const DOCK := Vector2(-1.2, 21.6)
const SOUTH_GATE := Vector2(0.0, 23.0)
const NORTH_GATE := Vector2(0.0, -23.0)
const SHALLOW_BAND := 2.6
const WATER_MARGIN := 0.28
const BRIDGE_RAIL_INSET := 0.06
const BRIDGE_RAIL_RADIUS := 0.32
const REED_CONTACT := 0.54
const REED_CLEAR_SECONDS := 0.55
const SEDGE_TOUGH := 155
const MARSH_TOUGH := 188
const BOG_TOUGH := 218

const FINDS: Array[Dictionary] = [
	{id = &"pond_duck", model = "rubber_duck_toy", name = "Admiral Quack", line = "Claimed the whole pond while nobody was looking.", reward = 1200, spot = Vector2(-15.5, 9.5), shelf = Vector3(-2.6, 0.0, 22.5), yaw = 35.0, size = 1.15},
	{id = &"pond_lantern", model = "wooden_lantern_01", name = "The Pier Lantern", line = "Kept the frogs up past their bedtime.", reward = 1800, spot = Vector2(16.0, 9.0), shelf = Vector3(1.8, 0.0, 22.5), yaw = 190.0, size = 1.05},
	{id = &"pond_bucket", model = "wooden_bucket_02", name = "Tackle Bucket", line = "Still smells faintly of minnows.", reward = 2600, spot = Vector2(15.5, -14.5), shelf = Vector3(-3.45, 0.0, 22.5), yaw = 25.0, size = 0.9},
	{id = &"pond_chest", model = "treasure_chest", name = "Sunken Coffer", line = "Fished up from the reeds. Still dry inside.", reward = 3800, spot = Vector2(-15.8, -15.5), shelf = Vector3(2.8, 0.0, 22.5), yaw = 175.0, size = 0.78},
]

const TREES: Array[Vector2] = [
	Vector2(-9.5, -17.0), Vector2(10.0, -16.5),
	Vector2(-11.0, 14.5), Vector2(10.8, 15.2),
	Vector2(-19.0, 5.2), Vector2(19.2, -4.5),
]

const OBSTACLES: Array[Vector3] = [
	Vector3(-18.2, 14.5, 0.90),   # mossy boulder SW
	Vector3(18.4, 14.0, 0.82),    # tree stump SE
	Vector3(-18.8, -10.5, 0.90),  # mossy boulder NW
	Vector3(18.6, -9.8, 0.86),    # mossy boulder NE
	Vector3(-9.5, -17.0, 0.65),   # weeping tree NW
	Vector3(10.0, -16.5, 0.65),   # weeping tree NE
	Vector3(-11.0, 14.5, 0.65),   # weeping tree SW
	Vector3(10.8, 15.2, 0.65),    # weeping tree SE
	Vector3(-19.0, 5.2, 0.65),    # weeping tree W
	Vector3(19.2, -4.5, 0.65),    # weeping tree E
	Vector3(-2.6, 22.5, 0.40),    # shelf: duck
	Vector3(1.8, 22.5, 0.45),     # shelf: lantern
	Vector3(-3.45, 22.5, 0.45),   # shelf: bucket
	Vector3(2.8, 22.5, 0.50),     # shelf: chest
	Vector3(0.95, 22.5, 0.35),    # trophy pedestal
]

## Crossing rectangles (x0, z0, width, height) where the mower drives dry over water.
const BRIDGES: Array[Rect2] = [
	Rect2(-1.35, -7.4, 2.7, 12.4),  # central main bridge
	Rect2(13.5, -1.5, 2.5, 5.2),    # east footbridge
]
const STEPPING_STONES := Rect2(-16.2, -4.0, 2.4, 5.0)  # west stepping stones

var reeds: Dictionary[Vector2, Node3D] = {}
var water_material: ShaderMaterial
var _reed_work: Dictionary[Vector2, float] = {}
var _cleared_reeds := 0
var _lawn: Lawn
var _time := 0.0
var _pads: MultiMesh
var _pad_spots: Array[Transform3D] = []
var _lotus: MultiMesh
var _lotus_spots: Array[Transform3D] = []
var _frogs: MultiMesh
var _frog_spots: Array[Vector3] = []
var _frog_basis := Basis.IDENTITY
var _dragonflies: MultiMesh
var _df_haunts: Array[Vector2] = []
var _df_basis := Basis.IDENTITY
var _surface := SurfaceTool.new()
var _faces: PackedVector3Array


static func _sd_ellipse(p: Vector2, c: Vector2, r: Vector2) -> float:
	var q := (p - c) / r
	return (q.length() - 1.0) * minf(r.x, r.y)


static func _sd_capsule(p: Vector2, a: Vector2, b: Vector2, r: float) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) - r


static func _smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)


## Signed distance to water (< 0 = water, 0 = shoreline, 0..SHALLOW_BAND = damp marsh).
static func water_sdf(p: Vector2) -> float:
	var main_pond := _sd_ellipse(p, Vector2(0.0, -1.0), Vector2(7.8, 5.2))
	var west_ch := _sd_capsule(p, Vector2(-25.5, -1.6), Vector2(-7.0, -1.0), 1.45)
	var east_ch := _sd_capsule(p, Vector2(7.0, 0.8), Vector2(25.5, 1.8), 1.45)
	var d := _smin(main_pond, west_ch, 1.4)
	d = _smin(d, east_ch, 1.4)
	return d + 0.22 * sin(p.x * 0.55) * cos(p.y * 0.55)


## Exact (x, z, radius) of each stepping stone so visuals, elevation, and collision match 1:1.
static func _stone_discs() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var r := STEPPING_STONES
	var cx := r.position.x + r.size.x * 0.5
	for i in 7:
		var t := (i + 0.5) / 7.0
		var z := lerpf(r.position.y + 0.25, r.position.y + r.size.y - 0.25, t)
		var x := cx + sin(i * 1.9) * 0.22
		var rad := 0.62 + 0.08 * sin(i * 2.7)
		out.append(Vector3(x, z, rad))
	return out


## Signed distance to the stepping stone union (< 0 inside stones).
static func _sd_stones(p: Vector2) -> float:
	var best := INF
	for s in _stone_discs():
		best = minf(best, p.distance_to(Vector2(s.x, s.y)) - s.z)
	return best


static func _sd_box(p: Vector2, center: Vector2, half_extents: Vector2) -> float:
	var q := (p - center).abs() - half_extents
	return q.maxf(0.0).length() + minf(maxf(q.x, q.y), 0.0)


static func _on_bridge(p: Vector2) -> bool:
	for b in BRIDGES:
		if b.has_point(p): return true
	return false


static func on_crossing(p: Vector2) -> bool:
	return _on_bridge(p) or _sd_stones(p) <= 0.05


## Unified walkable SDF: > 0 on dry land, bridges, and stepping stones; < 0 in water or bridge rails.
static func walkable_sdf(p: Vector2) -> float:
	var land := water_sdf(p) - WATER_MARGIN
	# Stepping stones: seamless union with dry land, tightened slightly over water so wheels stay on stone.
	var stones := -(_sd_stones(p) + 0.16)
	var walkable := maxf(land, stones)
	# Bridge decks: drivable between rails; rails are smooth capsules so corners never catch.
	var rail_clear := INF
	for b in BRIDGES:
		var center := b.get_center()
		var half_ext := b.size * 0.5
		var deck := -_sd_box(p, center, Vector2(half_ext.x - (BRIDGE_RAIL_INSET + BRIDGE_RAIL_RADIUS), half_ext.y))
		walkable = maxf(walkable, deck)
		for side: float in [-1.0, 1.0]:
			var rx := center.x + side * (half_ext.x - BRIDGE_RAIL_INSET)
			var rail := _sd_capsule(p, Vector2(rx, b.position.y + 0.15), Vector2(rx, b.end.y - 0.15), BRIDGE_RAIL_RADIUS)
			rail_clear = minf(rail_clear, rail)
	return minf(walkable, rail_clear)


static func _bridge_top(rect: Rect2, z: float) -> float:
	var t := clampf((z - rect.position.y) / rect.size.y, 0.0, 1.0)
	var ramp := smoothstep(0.0, 0.08, t) * smoothstep(1.0, 0.92, t)
	return ramp * (0.07 + sin(t * PI) * 0.08)


## Ground elevation for the mower: bridges and stepping stones lift the robot above water.
static func surface_height(p: Vector2) -> float:
	for b in BRIDGES:
		if b.has_point(p): return _bridge_top(b, p.y)
	var sd := _sd_stones(p)
	if sd < 0.25:
		return smoothstep(0.25, -0.05, sd) * 0.08
	return 0.0


static func is_water(p: Vector2) -> bool:
	return water_sdf(p) < 0.0


static func is_blocked_water(p: Vector2) -> bool:
	return walkable_sdf(p) < 0.0


static func is_shallow(p: Vector2) -> bool:
	var d := water_sdf(p)
	return d >= 0.0 and d < SHALLOW_BAND and not on_crossing(p)


## Steers buddies and autopilot over bridges/stepping stones when water lies between from and to.
static func waypoint(from: Vector2, to: Vector2) -> Vector2:
	var blocked := false
	for i in range(1, 10):
		if is_blocked_water(from.lerp(to, i / 10.0)):
			blocked = true
			break
	if not blocked: return to
	var water_y_from := clampf(from.x * 0.08, -1.4, 1.4)
	var water_y_to := clampf(to.x * 0.08, -1.4, 1.4)
	if (from.y > water_y_from) == (to.y > water_y_to) and not on_crossing(from):
		return Vector2((from.x + to.x) * 0.5, 6.2 if from.y > water_y_from else -8.2)
	var best_rect := BRIDGES[0]
	var best_d := INF
	for r: Rect2 in [BRIDGES[0], BRIDGES[1], STEPPING_STONES]:
		var d: float = r.get_center().distance_squared_to(from)
		if d < best_d:
			best_d = d
			best_rect = r
	var cx := best_rect.position.x + best_rect.size.x * 0.5
	var south := Vector2(cx, best_rect.position.y + best_rect.size.y + 0.75)
	var north := Vector2(cx, best_rect.position.y - 0.75)
	if best_rect.has_point(from):
		return north if to.y < from.y else south
	var near := south if from.distance_squared_to(south) < from.distance_squared_to(north) else north
	var far := north if near == south else south
	if from.distance_to(near) < 1.0:
		return far
	# If approaching the central bridge from the flank, clear the pond curve first.
	if best_rect == BRIDGES[0]:
		for i in range(1, 6):
			if is_blocked_water(from.lerp(near, i / 6.0)):
				return Vector2(from.x * 0.5, near.y + (1.2 if near == south else -1.2))
	return near


static func path_x(z: float) -> float:
	if z > 4.9:
		var t := clampf((z - 4.9) / (HALF - 4.9), 0.0, 1.0)
		return sin(t * PI) * 0.8
	return 0.0


static func battery_load(at: Vector2) -> float:
	var wet := 1.88 if is_shallow(at) else 1.65
	return maxf(1.32, wet - 0.08 * Game.levels[&"reed_cutter"])


static func required_passes(tough_byte: int) -> int:
	if tough_byte >= BOG_TOUGH: return 12
	if tough_byte >= MARSH_TOUGH: return 9
	if tough_byte >= SEDGE_TOUGH: return 6
	return 1


static func field_growth(p: Vector2, n: float, tough: float, height: float) -> Vector2:
	var marsh := smoothstep(-0.08, 0.55, n * 0.9 + 0.38 * absf(cos(p.y * 0.42 + p.x * 0.15)))
	var bog := smoothstep(0.18, 0.70, n * 0.85 + 0.35 * sin(p.x * 0.35) * cos(p.y * 0.35))
	tough = maxf(tough, clampf(0.54 + marsh * 0.34 + bog * 0.18, 0.0, 1.0))
	height += 0.20 * marsh + 0.16 * bog
	if is_shallow(p):
		tough = maxf(tough, 0.84)
		height += 0.18
	return Vector2(tough, height)


func setup(lawn: Lawn) -> void:
	_lawn = lawn
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_water()
	_build_bridges()
	_build_stepping_stones()
	_build_shore_props()
	_build_reeds(lawn)
	_build_restoration()
	_process(0.0)


func _build_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(SIZE, SIZE)
	plane.subdivide_width = 48
	plane.subdivide_depth = 48
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/water.gdshader")
	var noise := NoiseTexture2D.new()
	noise.seamless = true
	noise.generate_mipmaps = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.028
	noise.noise = fn
	mat.set_shader_parameter(&"noise_tex", noise)
	water_material = mat
	var mesh := MeshInstance3D.new()
	mesh.mesh = plane
	mesh.material_override = mat
	mesh.position.y = 0.035
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


static var _reed_grass: Dictionary = {}
static var _reed_fern: Dictionary = {}
static var _reed_cattail: Dictionary = {}


func _wood_mat(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = load("res://assets/textures/weathered_planks/weathered_planks_diff.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/textures/weathered_planks/weathered_planks_nor.jpg")
	m.normal_scale = 0.85
	var arm: Texture2D = load("res://assets/textures/weathered_planks/weathered_planks_arm.jpg")
	m.ao_enabled = true
	m.ao_texture = arm
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness_texture = arm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.roughness = 0.92
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.75, 0.75, 0.75)
	return m


func _build_bridges() -> void:
	if DisplayServer.get_name() == "headless": return
	var plank_mat := _wood_mat(Color("d8c3a8"))
	var rail_mat := _wood_mat(Color("a68b6d"))
	for rect in BRIDGES:
		var cx := rect.position.x + rect.size.x * 0.5
		var z0 := rect.position.y
		var z1 := rect.position.y + rect.size.y
		var plank_count := int(rect.size.y / 0.34)
		for i in plank_count:
			var t := (i + 0.5) / plank_count
			var z := lerpf(z0, z1, t)
			var top_y := _bridge_top(rect, z)
			var plank := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(rect.size.x - 0.12, 0.06, 0.28)
			plank.mesh = box
			plank.material_override = plank_mat
			plank.position = Vector3(cx, top_y - 0.03, z)
			add_child(plank)
		for side: float in [-1.0, 1.0]:
			var sx: float = cx + side * (rect.size.x * 0.5 - 0.06)
			var beam := MeshInstance3D.new()
			var bmesh := BoxMesh.new()
			bmesh.size = Vector3(0.08, 0.09, rect.size.y)
			beam.mesh = bmesh
			beam.material_override = rail_mat
			beam.position = Vector3(sx, 0.09, (z0 + z1) * 0.5)
			add_child(beam)
			var handrail := MeshInstance3D.new()
			var hmesh := BoxMesh.new()
			hmesh.size = Vector3(0.07, 0.06, rect.size.y - 0.3)
			handrail.mesh = hmesh
			handrail.material_override = rail_mat
			handrail.position = Vector3(sx, 0.46, (z0 + z1) * 0.5)
			add_child(handrail)
			var posts := maxi(3, int(rect.size.y / 2.2) + 1)
			for p in posts:
				var pt := float(p) / (posts - 1)
				var pz := lerpf(z0 + 0.2, z1 - 0.2, pt)
				var post := MeshInstance3D.new()
				var pmesh := CylinderMesh.new()
				pmesh.top_radius = 0.055
				pmesh.bottom_radius = 0.065
				pmesh.height = 0.52
				post.mesh = pmesh
				post.material_override = rail_mat
				post.position = Vector3(sx, 0.24, pz)
				add_child(post)


func _build_stepping_stones() -> void:
	if DisplayServer.get_name() == "headless": return
	var rocks := Props.meshes("res://assets/models/rock_moss_set_02/rock_moss_set_02.gltf")
	var flat_parts := [0, 1, 2, 4]
	var discs := _stone_discs()
	for i in discs.size():
		var s := discs[i]
		var p: Dictionary = rocks[flat_parts[i % flat_parts.size()]]
		var sz: Vector3 = p.size
		var horiz := (s.z * 2.15) / maxf(sz.x, sz.z)
		var vert := 0.14 / maxf(sz.y, 0.1)
		var slab := MeshInstance3D.new()
		slab.mesh = p.mesh
		var b := Basis(Vector3.UP, i * 0.85).scaled(Vector3(horiz, vert, horiz)) * (p.basis as Basis)
		slab.transform = Transform3D(b, Vector3(s.x, -0.045, s.y))
		add_child(slab)


func _build_shore_props() -> void:
	if DisplayServer.get_name() == "headless": return
	Props.spawn_part("rock_moss_set_02", 4, self, Vector3(-18.2, -0.14, 14.5), 25, 0.82)
	Props.spawn("tree_stump_01", self, Vector3(18.4, -0.03, 14.0), 65, 0.95)
	Props.spawn_part("rock_moss_set_01", 2, self, Vector3(-18.8, -0.20, -10.5), 115, 0.76)
	Props.spawn_part("rock_moss_set_02", 1, self, Vector3(18.6, -0.12, -9.8), 210, 0.92)


func _reed_clump() -> Node3D:
	var clump := Node3D.new()
	if DisplayServer.get_name() == "headless":
		return clump
	if _reed_grass.is_empty():
		_reed_grass = Props.meshes("res://assets/models/grass_medium_02/grass_medium_02.gltf")[4]
		_reed_fern = Props.meshes("res://assets/models/fern_02/fern_02.gltf")[3]
		_reed_cattail = Props.meshes("res://assets/models/cattail_reed/cattail_reed.glb")[0]
	var tuft := MeshInstance3D.new()
	tuft.mesh = _reed_grass.mesh
	tuft.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(1.75, 2.25, 1.75)) * (_reed_grass.basis as Basis), Vector3.ZERO)
	clump.add_child(tuft)
	var base := MeshInstance3D.new()
	base.mesh = _reed_fern.mesh
	base.transform = Transform3D(Basis(Vector3.UP, 0.9).scaled(Vector3.ONE * 0.82) * (_reed_fern.basis as Basis), Vector3.ZERO)
	clump.add_child(base)
	for i in 3:
		var a := i * TAU / 3.0 + 0.4
		var rad := 0.11 + 0.05 * (i % 2)
		var s := 0.86 + 0.18 * sin(i * 2.1 + 0.5)
		var reed := MeshInstance3D.new()
		reed.mesh = _reed_cattail.mesh
		var rot := Basis(Vector3.UP, a + i * 1.1) * Basis.from_euler(Vector3(sin(a) * 0.08, 0, -cos(a) * 0.08))
		reed.transform = Transform3D(rot.scaled(Vector3.ONE * s) * (_reed_cattail.basis as Basis), Vector3(cos(a) * rad, 0.0, sin(a) * rad))
		clump.add_child(reed)
	return clump


func _build_reeds(lawn: Lawn) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var spots: Array[Vector2] = []
	for attempt in 640:
		if spots.size() >= 54: break
		var p := Vector2(rng.randf_range(-HALF + 1.4, HALF - 1.4), rng.randf_range(-HALF + 1.4, HALF - 2.0))
		var d := water_sdf(p)
		if d < 0.22 or d > SHALLOW_BAND - 0.15 or on_crossing(p): continue
		if p.distance_to(DOCK) < 2.8: continue
		var near_crossing := false
		for r: Rect2 in [BRIDGES[0], BRIDGES[1], STEPPING_STONES]:
			if r.grow(1.1).has_point(p):
				near_crossing = true
				break
		if near_crossing: continue
		var ok := true
		for s in spots:
			if s.distance_to(p) < 2.0:
				ok = false
				break
		for o in OBSTACLES:
			if p.distance_to(Vector2(o.x, o.y)) < o.z + 0.9:
				ok = false
				break
		for f in FINDS:
			if p.distance_to(f.spot) < 1.4:
				ok = false
				break
		if not ok: continue
		spots.append(p)
		if lawn.is_uncut(p):
			var clump := _reed_clump()
			clump.position = Vector3(p.x, 0, p.y)
			clump.rotation.y = rng.randf() * TAU
			add_child(clump)
			reeds[p] = clump
			_reed_work[p] = 0.0


## Smoothly slides along water banks, stepping stones, and bridge rails using one unified SDF.
func collide(mower: Mower, at: Vector2, dt: float) -> Vector2:
	var eps := 0.08
	for _iter in 3:
		var d := walkable_sdf(at)
		if d >= 0.0: break
		var gx := walkable_sdf(at + Vector2(eps, 0.0)) - walkable_sdf(at - Vector2(eps, 0.0))
		var gz := walkable_sdf(at + Vector2(0.0, eps)) - walkable_sdf(at - Vector2(0.0, eps))
		var grad := Vector2(gx, gz)
		if grad.length_squared() <= 0.000001:
			at = mower.ground()
			break
		at += grad.normalized() * minf(-d + 0.002, 0.25)
	for center: Vector2 in reeds.keys():
		var away := at - center
		if away.length_squared() >= REED_CONTACT * REED_CONTACT: continue
		var clump := reeds[center]
		var cutter := not mower.is_buddy and Game.levels[&"reed_cutter"] > 0
		if cutter:
			return at
		if mower.active and mower.want.dot(away) < -0.05:
			var work: float = _reed_work.get(center, 0.0) + dt / REED_CLEAR_SECONDS
			_reed_work[center] = work
			clump.scale.y = 1.0 - 0.55 * minf(work, 1.0)
			if work >= 1.0:
				_clear_reed(center)
				mower.lawn.cut(center, 0.3, mower.forward())
				_cleared_reeds += 1
				return at
		return center + away.normalized() * REED_CONTACT
	return at


func _clear_reed(p: Vector2) -> void:
	if not reeds.has(p): return
	var clump := reeds[p]
	reeds.erase(p)
	_reed_work.erase(p)
	var t := create_tween()
	t.tween_property(clump, "position:y", 0.55, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(clump, "scale", Vector3.ZERO, 0.22)
	t.tween_callback(Effects.reed_debris.bind(self, clump.position + Vector3.UP * 0.45))
	t.tween_callback(clump.queue_free)


func hint(mower: Mower) -> String:
	var at := mower.ground()
	for center in reeds:
		if at.distance_squared_to(center) < 1.5:
			return "Reed Cutter slicing reeds" if Game.levels[&"reed_cutter"] > 0 else "Tall reeds · buy Reed Cutter at dock"
	if is_shallow(at) and Game.levels[&"reed_cutter"] == 0:
		return "Marshy shallows · Reed Cutter speeds you up"
	if _lawn and mower.fresh() > 0.05:
		var req := _lawn.required_passes_at(at)
		if req > Game.cut_power():
			if req >= 8:
				return "Deep bog · upgrade Hydro Turbine & Bramble Mulcher"
			return "Thick marsh sedge · multi-pass overgrowth"
	return ""


func harvest(lawn: Lawn) -> int:
	var count := _cleared_reeds
	_cleared_reeds = 0
	for p: Vector2 in reeds.keys():
		if lawn.is_uncut(p): continue
		_clear_reed(p)
		count += 1
	return count


func trophy() -> void:
	var base := Vector3(0.95, 0.045, 22.5)
	_part_node(CylinderMesh.new(), Color("5a442d"), base, Vector3(0.55, 0.045, 0.55))
	_part_node(CylinderMesh.new(), Color("ffd24c"), base + Vector3.UP * 0.05, Vector3(0.48, 0.01, 0.48))
	var lotus := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radial_segments = 10
	sphere.rings = 5
	_faces = sphere.get_faces()
	lotus.mesh = _lotus_mesh(Color("ffcf48"), true)
	lotus.position = base + Vector3.UP * 0.14
	lotus.scale = Vector3.ONE * 1.8
	add_child(lotus)
	var glow := Effects.glint()
	glow.position = base + Vector3.UP * 0.45
	add_child(glow)


func _part_node(mesh: Mesh, color: Color, at: Vector3, sz: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.32
	node.material_override = mat
	node.mesh = mesh
	node.position = at
	node.scale = sz
	add_child(node)
	return node


# ---------------------------------------------------------------- pond restoration

func _build_restoration() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 109
	var pad_mesh: Mesh = ArrayMesh.new()
	var pad_basis := Basis.IDENTITY
	var lotus_mesh: Mesh = ArrayMesh.new()
	var lotus_basis := Basis.IDENTITY
	var frog_mesh: Mesh = ArrayMesh.new()
	var df_mesh: Mesh = ArrayMesh.new()
	if DisplayServer.get_name() != "headless":
		var pp := Props.meshes("res://assets/models/lily_pad/lily_pad.glb")[0]
		pad_mesh = pp.mesh
		pad_basis = (pp.basis as Basis).scaled(Vector3.ONE * 1.45)
		var lp := Props.meshes("res://assets/models/lotus_cluster/lotus_cluster.glb")[9]
		lotus_mesh = lp.mesh
		lotus_basis = (lp.basis as Basis).scaled(Vector3.ONE * 0.52)
		var fp := Props.meshes("res://assets/models/american_bullfrog/american_bullfrog.glb")[0]
		frog_mesh = fp.mesh
		_frog_basis = (fp.basis as Basis).scaled(Vector3.ONE * 1.35)
		var dp := Props.meshes("res://assets/models/dragonfly/dragonfly.glb")[0]
		df_mesh = dp.mesh
		_df_basis = (dp.basis as Basis).scaled(Vector3.ONE * 0.55)
	for attempt in 500:
		if _pad_spots.size() >= 54: break
		var p := Vector2(rng.randf_range(-22.0, 22.0), rng.randf_range(-7.5, 5.5))
		if water_sdf(p) > -0.55 or on_crossing(p): continue
		var ok := true
		for t in _pad_spots:
			if Vector2(t.origin.x, t.origin.z).distance_to(p) < 0.85:
				ok = false
				break
		if not ok: continue
		var s := rng.randf_range(0.75, 1.35)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s) * pad_basis, Vector3(p.x, 0.04, p.y))
		_pad_spots.append(xf)
		if _pad_spots.size() % 2 == 0:
			_lotus_spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.15)) * lotus_basis, Vector3(p.x, -0.34, p.y)))
		if _frog_spots.size() < 14 and _pad_spots.size() % 3 == 0:
			_frog_spots.append(Vector3(p.x, 0.085, p.y))
	_df_haunts.assign([
		Vector2(-2.5, -1.2), Vector2(2.6, -1.0), Vector2(-4.2, 0.6), Vector2(3.8, 0.8),
		Vector2(-8.2, -1.2), Vector2(8.0, 0.9), Vector2(-13.2, -1.3), Vector2(13.2, 1.2),
		Vector2(0.0, -5.2), Vector2(0.0, 3.0), Vector2(-2.8, -3.0), Vector2(2.9, -2.8),
		Vector2(-20.0, -1.6), Vector2(20.0, 1.8), Vector2(-16.5, -4.2), Vector2(16.5, 2.6),
	])
	_pads = _batch(pad_mesh, _pad_spots.size())
	_lotus = _batch(lotus_mesh, _lotus_spots.size())
	_frogs = _batch(frog_mesh, _frog_spots.size())
	_dragonflies = _batch(df_mesh, _df_haunts.size())


func _process(dt: float) -> void:
	if not _lawn: return
	_time += dt
	var p := _lawn.progress()
	var pad_count := floori(_pad_spots.size() * clampf(p / Game.GOAL, 0.15, 1.0))
	_pads.visible_instance_count = pad_count
	for i in pad_count:
		var xf := _pad_spots[i]
		xf.origin.y = 0.04 + sin(_time * 1.6 + i) * 0.008
		_pads.set_instance_transform(i, xf)
	var lotus_count := floori(_lotus_spots.size() * clampf(remap(p, 0.05, Game.GOAL, 0.0, 1.0), 0.0, 1.0))
	_lotus.visible_instance_count = lotus_count
	for i in lotus_count:
		var xf := _lotus_spots[i]
		xf.origin.y = -0.34 + sin(_time * 1.6 + i * 2) * 0.008
		_lotus.set_instance_transform(i, xf)
	var frog_count := floori(_frog_spots.size() * clampf(remap(p, 0.12, Game.GOAL, 0.0, 1.0), 0.0, 1.0))
	_frogs.visible_instance_count = frog_count
	for i in frog_count:
		var t := _time * 1.9 + i * 5.3
		var hop := maxf(0.0, sin(t) - 0.88) * 1.8
		var yaw := i * 1.7 + sin(_time * 0.5 + i) * 0.4
		_frogs.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw) * _frog_basis, _frog_spots[i] + Vector3.UP * hop))
	var df_count := 0
	if p >= 0.08:
		df_count = floori(remap(minf(p, Game.GOAL), 0.08, Game.GOAL, 2, _df_haunts.size()))
	_dragonflies.visible_instance_count = df_count
	for i in df_count:
		var t := _time * (1.35 + i * 0.06) + i * 3.7
		var c := _df_haunts[i]
		var at := Vector3(c.x + 1.45 * sin(t), 0.58 + 0.18 * sin(t * 3.1), c.y + 0.95 * cos(t * 1.3))
		var heading := Basis(Vector3.UP, atan2(-1.45 * cos(t), 0.95 * 1.3 * sin(t * 1.3)))
		_dragonflies.set_instance_transform(i, Transform3D(heading * _df_basis, at))


func _batch(mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return mm


func _part(at: Vector3, sz: Vector3, color: Color, rot := Basis.IDENTITY) -> void:
	_surface.set_color(color)
	for v in _faces:
		_surface.set_normal((rot * (v / sz)).normalized())
		_surface.add_vertex(at + rot * (v * sz))


func _finish(metallic := 0.0) -> Mesh:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.45 if metallic > 0.0 else 0.78
	mat.metallic = metallic
	_surface.set_material(mat)
	_surface.index()
	return _surface.commit()


func _lotus_mesh(petal_col: Color, gold: bool) -> Mesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var a := i * TAU / 8.0
		var rot := Basis(Vector3.UP, a) * Basis(Vector3.BACK, 0.45)
		_part(Basis(Vector3.UP, a) * Vector3(0.09, 0.05, 0), Vector3(0.11, 0.045, 0.065), petal_col, rot)
	for i in 6:
		var a := i * TAU / 6.0 + 0.3
		var rot := Basis(Vector3.UP, a) * Basis(Vector3.BACK, 0.78)
		_part(Basis(Vector3.UP, a) * Vector3(0.05, 0.08, 0), Vector3(0.08, 0.04, 0.05), petal_col.lightened(0.2), rot)
	_part(Vector3(0, 0.075, 0), Vector3(0.065, 0.055, 0.065), Color("ffd238"))
	return _finish(0.55 if gold else 0.0)
