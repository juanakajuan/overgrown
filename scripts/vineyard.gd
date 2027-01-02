class_name Vineyard
extends Node3D
## Lawn 5: The Vineyard (Terraced Hills). Low stone terrace walls with passable
## stone ramps, wine-barrel courtyard, wooden grapevine trellises, fragrant
## lavender rows (Flow Streak boost), thick multi-pass grapevine brush,
## hidden vineyard treasures, blooming lavender/roses, honeybees & swallows.

const HALF := 19.0
const SIZE := 44.0
const DOCK := Vector2(-1.4, 16.6)
const SOUTH_GATE := Vector2(0.0, 18.0)
const NORTH_GATE := Vector2(0.0, -18.0)
const PLAZA_RADIUS := 3.35
const BRUSH_CONTACT := 0.58
const BRUSH_CLEAR_SECONDS := 0.72
const BRUSH_TOUGH := 162
const WOOD_VINE_TOUGH := 190
const OLD_VINE_TOUGH := 218

const FINDS: Array[Dictionary] = [
	{id = &"vy_barrel", model = "wine_barrel_01", name = "Reserve Oak Cask", line = "Aged three summers beneath the hillside vines.", reward = 12000, spot = Vector2(-14.6, 13.4), shelf = Vector3(-3.3, 0.0, 17.4), yaw = 30.0, size = 0.78},
	{id = &"vy_lantern", model = "wooden_lantern_01", name = "Cellar Master's Lantern", line = "Still smells faintly of crushed grapes and cedar.", reward = 15000, spot = Vector2(14.8, 12.8), shelf = Vector3(2.4, 0.0, 17.4), yaw = 195.0, size = 1.15},
	{id = &"vy_bucket", model = "wooden_bucket_02", name = "Copper Harvest Pail", line = "Brimming with sun-dried lavender sprigs.", reward = 19000, spot = Vector2(15.0, -14.2), shelf = Vector3(-4.2, 0.0, 17.4), yaw = 65.0, size = 1.05},
	{id = &"vy_chest", model = "treasure_chest", name = "Vintner's Strongbox", line = "Sealed with wax and full of vintage harvest coins.", reward = 25000, spot = Vector2(-14.8, -14.2), shelf = Vector3(3.4, 0.0, 17.4), yaw = 170.0, size = 0.85},
]

## Low stone terrace walls dividing the hillside (x0, z0, width, depth).
## Gaps at x = -9.5, 0.0, +9.5 form wide passable stone ramps.
const TERRACE_WALLS: Array[Rect2] = [
	# South terrace wall (z = 6.0)
	Rect2(-19.0, 5.55, 7.9, 0.90),
	Rect2(-7.9, 5.55, 6.3, 0.90),
	Rect2(1.6, 5.55, 6.3, 0.90),
	Rect2(11.1, 5.55, 7.9, 0.90),
	# North terrace wall (z = -6.0)
	Rect2(-19.0, -6.45, 7.9, 0.90),
	Rect2(-7.9, -6.45, 6.3, 0.90),
	Rect2(1.6, -6.45, 6.3, 0.90),
	Rect2(11.1, -6.45, 7.9, 0.90),
]

## Passable stone ramps bridging the terrace walls (x0, z0, width, depth).
const STONE_RAMPS: Array[Rect2] = [
	Rect2(-11.1, 4.6, 3.2, 2.8),
	Rect2(-1.6, 4.6, 3.2, 2.8),
	Rect2(7.9, 4.6, 3.2, 2.8),
	Rect2(-11.1, -7.4, 3.2, 2.8),
	Rect2(-1.6, -7.4, 3.2, 2.8),
	Rect2(7.9, -7.4, 3.2, 2.8),
]

## Fragrant lavender rows that boost Flow Streak & mowing speed.
const LAVENDER_ROWS: Array[Rect2] = [
	Rect2(-15.8, 9.5, 12.2, 1.9),
	Rect2(3.6, 9.5, 12.2, 1.9),
	Rect2(-15.8, -1.9, 10.4, 1.9),
	Rect2(5.4, -1.9, 10.4, 1.9),
	Rect2(-15.8, -13.1, 12.2, 1.9),
	Rect2(3.6, -13.1, 12.2, 1.9),
]

## Wooden grapevine trellises (center x, center z, length along x).
const TRELLISES: Array[Vector3] = [
	Vector3(-9.5, 13.4, 6.6),
	Vector3(9.5, 13.4, 6.6),
	Vector3(-10.5, 2.2, 6.4),
	Vector3(10.5, 2.2, 6.4),
	Vector3(-9.5, -9.4, 6.6),
	Vector3(9.5, -9.4, 6.6),
]

const OBSTACLES: Array[Vector3] = [
	# Wine-barrel courtyard accents
	Vector3(-2.75, 2.25, 0.56),
	Vector3(2.75, 2.25, 0.56),
	Vector3(-2.75, -2.25, 0.56),
	Vector3(2.75, -2.25, 0.56),
	# Corner vineyard lamps
	Vector3(-16.4, 16.2, 0.65),
	Vector3(16.4, 16.2, 0.65),
	Vector3(-16.4, -16.2, 0.65),
	Vector3(16.4, -16.2, 0.65),
	# Trellis end posts (two per trellis, leaving full mowing clearance between posts)
	Vector3(-12.8, 13.4, 0.28), Vector3(-6.2, 13.4, 0.28),
	Vector3(6.2, 13.4, 0.28), Vector3(12.8, 13.4, 0.28),
	Vector3(-13.7, 2.2, 0.28), Vector3(-7.3, 2.2, 0.28),
	Vector3(7.3, 2.2, 0.28), Vector3(13.7, 2.2, 0.28),
	Vector3(-12.8, -9.4, 0.28), Vector3(-6.2, -9.4, 0.28),
	Vector3(6.2, -9.4, 0.28), Vector3(12.8, -9.4, 0.28),
	# Treasure shelves & trophy pedestal near south dock
	Vector3(-3.3, 17.4, 0.52),
	Vector3(2.4, 17.4, 0.45),
	Vector3(-4.2, 17.4, 0.45),
	Vector3(3.4, 17.4, 0.52),
	Vector3(1.1, 17.4, 0.36),
]

var brush: Dictionary[Vector2, Node3D] = {}
var _brush_work: Dictionary[Vector2, float] = {}
var _cleared_brush := 0
var _lawn: Lawn
var _time := 0.0
var _lavender_tufts: MultiMesh
var _lavender_spots: Array[Dictionary] = []
var _roses: MultiMesh
var _rose_spots: Array[Transform3D] = []
var _bees: MultiMesh
var _bee_haunts: Array[Vector2] = []
var _swallows: MultiMesh
var _swallow_haunts: Array[Vector2] = []
var _swallow_basis := Basis.IDENTITY
var _surface := SurfaceTool.new()
var _faces: PackedVector3Array

static var _brush_branch: Dictionary = {}
static var _brush_fern: Dictionary = {}
static var _brush_peri: Dictionary = {}


static func _sd_box(p: Vector2, center: Vector2, half_extents: Vector2) -> float:
	var q := (p - center).abs() - half_extents
	return q.maxf(0.0).length() + minf(maxf(q.x, q.y), 0.0)


## Signed distance to cobblestone courtyard, central lane, and stone ramps (< 0 on stone).
## Keep in step with shaders/ground.gdshader.
static func stone_sdf(p: Vector2) -> float:
	var lane := absf(p.x) - 1.12
	var plaza := p.length() - PLAZA_RADIUS
	var d := minf(lane, plaza)
	for r in STONE_RAMPS:
		d = minf(d, _sd_box(p, r.get_center(), r.size * 0.5))
	return d


## Signed distance to low stone terrace walls (< 0 inside wall).
static func wall_sdf(p: Vector2) -> float:
	var best := INF
	for w in TERRACE_WALLS:
		best = minf(best, _sd_box(p, w.get_center(), w.size * 0.5))
	return best


## Signed distance to fragrant lavender rows (< 0 inside a lavender row).
static func lavender_sdf(p: Vector2) -> float:
	var best := INF
	for r in LAVENDER_ROWS:
		best = minf(best, _sd_box(p, r.get_center(), r.size * 0.5))
	return best


static func is_on_stone(p: Vector2) -> bool:
	return stone_sdf(p) <= 0.0


static func is_wall(p: Vector2) -> bool:
	return wall_sdf(p) <= 0.0


static func is_lavender(p: Vector2) -> bool:
	return lavender_sdf(p) <= 0.0


static func required_passes(tough_byte: int) -> int:
	if tough_byte >= OLD_VINE_TOUGH: return 34
	if tough_byte >= WOOD_VINE_TOUGH: return 24
	if tough_byte >= BRUSH_TOUGH: return 16
	return 1


static func field_growth(p: Vector2, n: float, tough: float, height: float) -> Vector2:
	if is_lavender(p):
		# Fragrant lavender strips are tall and lush, rewarding clean single-pass flow lines.
		return Vector2(0.32, clampf(height + 0.24, 0.0, 1.0))
	var row_band := smoothstep(-0.08, 0.54, n * 0.90 + 0.36 * absf(sin(p.y * 0.42 + p.x * 0.22)))
	var old_vines := smoothstep(0.18, 0.70, n * 0.88 + 0.34 * cos(p.x * 0.30) * cos(p.y * 0.34))
	var hill_depth := smoothstep(4.0, HALF, p.length())
	tough = maxf(tough, clampf(0.66 + row_band * 0.22 + old_vines * 0.18 + hill_depth * 0.08, 0.0, 1.0))
	height += 0.22 * row_band + 0.16 * old_vines
	return Vector2(tough, height)


func setup(lawn: Lawn) -> void:
	_lawn = lawn
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_terrace_walls_and_ramps()
	_build_trellises()
	_build_courtyard_props()
	_build_lavender_tufts(lawn)
	_build_brush(lawn)
	_build_restoration()
	_process(0.0)


func _limestone_mat(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = load("res://assets/textures/cobblestone_floor_08/cobblestone_floor_08_diff.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/textures/cobblestone_floor_08/cobblestone_floor_08_nor.jpg")
	m.normal_scale = 0.85
	m.roughness = 0.86
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.55, 0.55, 0.55)
	return m


func _wood_mat(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = load("res://assets/textures/weathered_planks/weathered_planks_diff.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/textures/weathered_planks/weathered_planks_nor.jpg")
	m.roughness = 0.82
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.8, 0.8, 0.8)
	return m


func _build_terrace_walls_and_ramps() -> void:
	if DisplayServer.get_name() == "headless": return
	var wall_mat := _limestone_mat(Color("dfd2b8"))
	var cap_mat := _limestone_mat(Color("efe4cd"))
	var ramp_mat := _limestone_mat(Color("d6c7aa"))
	var kerb_mat := _limestone_mat(Color("cbb997"))

	for w in TERRACE_WALLS:
		var c := w.get_center()
		var body := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(w.size.x, 0.54, w.size.y)
		body.mesh = bmesh
		body.material_override = wall_mat
		body.position = Vector3(c.x, 0.27, c.y)
		add_child(body)

		var cap := MeshInstance3D.new()
		var cmesh := BoxMesh.new()
		cmesh.size = Vector3(w.size.x + 0.10, 0.09, w.size.y + 0.12)
		cap.mesh = cmesh
		cap.material_override = cap_mat
		cap.position = Vector3(c.x, 0.56, c.y)
		add_child(cap)

	for r in STONE_RAMPS:
		var c := r.get_center()
		var slab := MeshInstance3D.new()
		var smesh := BoxMesh.new()
		smesh.size = Vector3(r.size.x, 0.05, r.size.y)
		slab.mesh = smesh
		slab.material_override = ramp_mat
		slab.position = Vector3(c.x, 0.025, c.y)
		add_child(slab)
		# Low beveled stone kerbs flanking each passable ramp.
		for side: float in [-1.0, 1.0]:
			var kerb := MeshInstance3D.new()
			var kmesh := BoxMesh.new()
			kmesh.size = Vector3(0.22, 0.16, r.size.y)
			kerb.mesh = kmesh
			kerb.material_override = kerb_mat
			kerb.position = Vector3(c.x + side * (r.size.x * 0.5 + 0.08), 0.08, c.y)
			add_child(kerb)


func _build_trellises() -> void:
	if DisplayServer.get_name() == "headless": return
	var wood := _wood_mat(Color("8a5a36"))
	var foliage_mat := StandardMaterial3D.new()
	foliage_mat.albedo_color = Color("3d6b2e")
	foliage_mat.roughness = 0.78
	var grape_mat := StandardMaterial3D.new()
	grape_mat.albedo_color = Color("5d2a78")
	grape_mat.roughness = 0.34
	grape_mat.metallic = 0.06
	var post_h := 2.25

	for tr in TRELLISES:
		var cx := tr.x
		var cz := tr.y
		var span := tr.z
		# Two sturdy wooden end posts + overhead crossbeam + vine wires.
		for side: float in [-1.0, 1.0]:
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.20, post_h, 0.20)
			post.mesh = pm
			post.material_override = wood
			post.position = Vector3(cx + side * (span * 0.5), post_h * 0.5, cz)
			add_child(post)

			var cross := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(0.14, 0.12, 1.05)
			cross.mesh = cm
			cross.material_override = wood
			cross.position = Vector3(cx + side * (span * 0.5), post_h - 0.10, cz)
			add_child(cross)

		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(span + 0.45, 0.14, 0.16)
		beam.mesh = bm
		beam.material_override = wood
		beam.position = Vector3(cx, post_h, cz)
		add_child(beam)

		for rail_z: float in [-0.36, 0.36]:
			var rail := MeshInstance3D.new()
			var rm := BoxMesh.new()
			rm.size = Vector3(span + 0.30, 0.07, 0.07)
			rail.mesh = rm
			rail.material_override = wood
			rail.position = Vector3(cx, post_h - 0.14, cz + rail_z)
			add_child(rail)

		# Draped sunlit grapevine canopy & hanging purple grape clusters.
		for k in 5:
			var gx := lerpf(cx - span * 0.40, cx + span * 0.40, float(k) / 4.0)
			var canopy := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.52
			sm.height = 0.55
			sm.radial_segments = 10
			sm.rings = 5
			canopy.mesh = sm
			canopy.material_override = foliage_mat
			canopy.position = Vector3(gx, post_h + 0.05, cz + sin(k * 1.7) * 0.16)
			canopy.scale = Vector3(1.25, 0.72, 1.05)
			add_child(canopy)

			var cluster := MeshInstance3D.new()
			var gm := SphereMesh.new()
			gm.radius = 0.12
			gm.height = 0.28
			gm.radial_segments = 8
			gm.rings = 4
			cluster.mesh = gm
			cluster.material_override = grape_mat
			cluster.position = Vector3(gx + 0.12, post_h - 0.28, cz + (0.24 if k % 2 == 0 else -0.24))
			add_child(cluster)


func _build_courtyard_props() -> void:
	if DisplayServer.get_name() == "headless": return
	# Four rustic wine barrels framing the central plaza, topped with warm lanterns.
	for i in 4:
		var sx := -2.75 if i % 2 == 0 else 2.75
		var sz := 2.25 if i < 2 else -2.25
		Props.spawn("wine_barrel_01", self, Vector3(sx, 0.0, sz), i * 65.0, 0.96)
		if i < 2:
			Props.spawn("wooden_lantern_01", self, Vector3(sx, 0.86, sz), i * 140.0 + 25.0, 0.95)
			var light := OmniLight3D.new()
			light.position = Vector3(sx, 1.08, sz)
			light.light_color = Color("ffae4c")
			light.light_energy = 1.35
			light.omni_range = 4.6
			add_child(light)
	for corner: Vector2 in [Vector2(-16.4, 16.2), Vector2(16.4, 16.2), Vector2(-16.4, -16.2), Vector2(16.4, -16.2)]:
		Props.spawn("street_lamp_01", self, Vector3(corner.x, 0.0, corner.y), corner.x * 11.0 + corner.y, 0.72)


func _lavender_spike_mesh() -> Mesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 8
	sphere.rings = 4
	_faces = sphere.get_faces()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var a := i * TAU / 3.0
		var tilt := Basis(Vector3.UP, a) * Basis(Vector3.BACK, 0.22)
		var stem_p := Basis(Vector3.UP, a) * Vector3(0.055, 0.14, 0.0)
		_part(stem_p, Vector3(0.022, 0.15, 0.022), Color("3c6e3b"), tilt)
		var tip_p := Basis(Vector3.UP, a) * Vector3(0.088, 0.29, 0.0)
		_part(tip_p, Vector3(0.048, 0.125, 0.048), Color("8858d6") if i % 2 == 0 else Color("a172eb"), tilt)
	_part(Vector3(0.0, 0.34, 0.0), Vector3(0.052, 0.14, 0.052), Color("b78cf7"))
	return _finish()


func _build_lavender_tufts(lawn: Lawn) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 251
	var mesh: Mesh = ArrayMesh.new() if DisplayServer.get_name() == "headless" else _lavender_spike_mesh()
	for r in LAVENDER_ROWS:
		var cols := int(r.size.x * 1.45)
		var rows := 3
		for ix in cols:
			for iz in rows:
				var px := lerpf(r.position.x + 0.35, r.end.x - 0.35, (float(ix) + rng.randf_range(0.15, 0.85)) / float(cols))
				var pz := lerpf(r.position.y + 0.30, r.end.y - 0.30, (float(iz) + 0.5) / float(rows)) + rng.randf_range(-0.14, 0.14)
				var p := Vector2(px, pz)
				if not lawn.is_uncut(p): continue
				var s := rng.randf_range(0.85, 1.28)
				var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(px, 0.0, pz))
				_lavender_spots.append({pos = p, xf = xf, alive = true})
	_lavender_tufts = _batch(mesh, maxi(1, _lavender_spots.size()))
	_lavender_tufts.visible_instance_count = _lavender_spots.size()
	for i in _lavender_spots.size():
		_lavender_tufts.set_instance_transform(i, _lavender_spots[i].xf)


func _brush_clump() -> Node3D:
	var clump := Node3D.new()
	if DisplayServer.get_name() == "headless":
		return clump
	if _brush_branch.is_empty():
		_brush_branch = Props.meshes("res://assets/models/dry_branches_medium_01/dry_branches_medium_01.gltf")[0]
		_brush_fern = Props.meshes("res://assets/models/fern_02/fern_02.gltf")[3]
		_brush_peri = Props.meshes("res://assets/models/periwinkle_plant/periwinkle_plant.gltf")[0]
	for i in 2:
		var woody := MeshInstance3D.new()
		woody.mesh = _brush_branch.mesh
		woody.transform = Transform3D(Basis(Vector3.UP, i * 1.9 + 0.4).scaled(Vector3.ONE * 0.64) * (_brush_branch.basis as Basis), Vector3(0.0, 0.06, 0.0))
		clump.add_child(woody)
	var foliage := MeshInstance3D.new()
	foliage.mesh = _brush_fern.mesh
	foliage.transform = Transform3D(Basis(Vector3.UP, 0.8).scaled(Vector3(1.38, 1.28, 1.38)) * (_brush_fern.basis as Basis), Vector3.ZERO)
	clump.add_child(foliage)
	var vine := MeshInstance3D.new()
	vine.mesh = _brush_peri.mesh
	vine.transform = Transform3D(Basis(Vector3.UP, 2.3).scaled(Vector3.ONE * 1.25) * (_brush_peri.basis as Basis), Vector3(0.0, 0.10, 0.0))
	clump.add_child(vine)
	return clump


func _build_brush(lawn: Lawn) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 263
	var spots: Array[Vector2] = []
	for attempt in 680:
		if spots.size() >= 44: break
		var p := Vector2(rng.randf_range(-HALF + 1.5, HALF - 1.5), rng.randf_range(-HALF + 1.5, HALF - 1.8))
		if stone_sdf(p) < 0.85 or wall_sdf(p) < 0.95 or lavender_sdf(p) < 0.85: continue
		if p.distance_to(DOCK) < 3.0: continue
		var ok := true
		for s in spots:
			if s.distance_to(p) < 2.2:
				ok = false
				break
		for o in OBSTACLES:
			if p.distance_to(Vector2(o.x, o.y)) < o.z + 0.95:
				ok = false
				break
		for f in FINDS:
			if p.distance_to(f.spot) < 1.6:
				ok = false
				break
		if not ok: continue
		spots.append(p)
		if lawn.is_uncut(p):
			var clump := _brush_clump()
			clump.position = Vector3(p.x, 0.0, p.y)
			clump.rotation.y = rng.randf() * TAU
			add_child(clump)
			brush[p] = clump
			_brush_work[p] = 0.0


## Smoothly slides around low stone terrace walls and handles woody grapevine brush clumps.
func collide(mower: Mower, at: Vector2, dt: float) -> Vector2:
	var eps := 0.08
	var margin := 0.34
	for _iter in 3:
		var d := wall_sdf(at) - margin
		if d >= 0.0: break
		var gx := wall_sdf(at + Vector2(eps, 0.0)) - wall_sdf(at - Vector2(eps, 0.0))
		var gz := wall_sdf(at + Vector2(0.0, eps)) - wall_sdf(at - Vector2(0.0, eps))
		var grad := Vector2(gx, gz)
		if grad.length_squared() <= 0.000001:
			at = mower.ground()
			break
		at += grad.normalized() * minf(-d + 0.002, 0.25)
	for center: Vector2 in brush.keys():
		var away := at - center
		if away.length_squared() >= BRUSH_CONTACT * BRUSH_CONTACT: continue
		var clump := brush[center]
		var turbo := not mower.is_buddy and Game.levels[&"turbo_mulcher"] > 0
		if turbo:
			_clear_brush(center)
			mower.lawn.cut(center, 0.40, mower.forward(), Game.cut_power())
			_cleared_brush += 1
			return at
		if mower.active and mower.want.dot(away) < -0.05:
			var work: float = _brush_work.get(center, 0.0) + dt / BRUSH_CLEAR_SECONDS
			_brush_work[center] = work
			clump.scale.y = 1.0 - 0.52 * minf(work, 1.0)
			if work >= 1.0:
				_clear_brush(center)
				mower.lawn.cut(center, 0.34, mower.forward())
				_cleared_brush += 1
				return at
		return center + away.normalized() * BRUSH_CONTACT
	return at


func _clear_brush(p: Vector2) -> void:
	if not brush.has(p): return
	var clump := brush[p]
	brush.erase(p)
	_brush_work.erase(p)
	var t := create_tween()
	t.tween_property(clump, "position:y", 0.52, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(clump, "scale", Vector3.ZERO, 0.22)
	t.tween_callback(Effects.bramble_debris.bind(self, clump.position + Vector3.UP * 0.40))
	t.tween_callback(clump.queue_free)


func hint(mower: Mower) -> String:
	var at := mower.ground()
	if is_lavender(at) and mower.fresh() > 0.03:
		return "Fragrant lavender row · Flow Streak & speed boost!"
	for center in brush:
		if at.distance_squared_to(center) < 1.65:
			return "Turbo Mulcher shredding grapevine brush" if Game.levels[&"turbo_mulcher"] > 0 else "Woody grapevine brush · buy Turbo Mulcher at dock"
	if _lawn and mower.fresh() > 0.05:
		var req := _lawn.required_passes_at(at)
		if req > Game.cut_power():
			if req >= 16:
				return "Thick grapevine brush · upgrade Turbo Mulcher"
			return "Woody vineyard brush · multi-pass overgrowth"
	return ""


## Returns (cleared_brush_count, freshly_mowed_lavender_tufts).
func harvest(lawn: Lawn) -> Vector2i:
	var count := _cleared_brush
	_cleared_brush = 0
	for p: Vector2 in brush.keys():
		if lawn.is_uncut(p): continue
		_clear_brush(p)
		count += 1
	var lav_cut := 0
	for i in _lavender_spots.size():
		if not _lavender_spots[i].alive: continue
		if not lawn.is_uncut(_lavender_spots[i].pos):
			_lavender_spots[i].alive = false
			_lavender_tufts.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -5, 0)))
			lav_cut += 1
	return Vector2i(count, lav_cut)


func trophy() -> void:
	var base := Vector3(1.1, 0.045, 17.4)
	_part_node(CylinderMesh.new(), Color("5a3a26"), base, Vector3(0.56, 0.05, 0.56))
	_part_node(CylinderMesh.new(), Color("ffd24c"), base + Vector3.UP * 0.055, Vector3(0.46, 0.012, 0.46))
	var chalice := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radial_segments = 10
	sphere.rings = 5
	_faces = sphere.get_faces()
	chalice.mesh = _golden_grapes_mesh()
	chalice.position = base + Vector3.UP * 0.14
	chalice.scale = Vector3.ONE * 1.65
	add_child(chalice)
	var glow := Effects.glint()
	glow.position = base + Vector3.UP * 0.52
	add_child(glow)


func _part_node(mesh: Mesh, color: Color, at: Vector3, sz: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.30
	node.material_override = mat
	node.mesh = mesh
	node.position = at
	node.scale = sz
	add_child(node)
	return node


# ---------------------------------------------------------------- vineyard restoration & wildlife

func _build_restoration() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 277
	var rose_mesh: Mesh = ArrayMesh.new()
	var rose_basis := Basis.IDENTITY
	var bee_mesh: Mesh = ArrayMesh.new()
	var swallow_mesh: Mesh = ArrayMesh.new()
	if DisplayServer.get_name() != "headless":
		var rp := Props.meshes("res://assets/models/flower_gazania/flower_gazania.gltf")[4]
		rose_mesh = rp.mesh
		rose_basis = (rp.basis as Basis).scaled(Vector3.ONE * 1.38)
		var sphere := SphereMesh.new()
		sphere.radial_segments = 8
		sphere.rings = 4
		_faces = sphere.get_faces()
		bee_mesh = _honeybee_mesh()
		var sp := Props.meshes("res://assets/models/songbird/songbird.glb")[0]
		swallow_mesh = sp.mesh
		var sw_scale := 0.22 / maxf((sp.size as Vector3).y, 0.05)
		_swallow_basis = (sp.basis as Basis).scaled(Vector3.ONE * sw_scale)

	# Blooming roses & restored lavender along terrace walls, trellises, and central barrel plaza.
	for w in TERRACE_WALLS:
		for k in 5:
			var rx := lerpf(w.position.x + 0.5, w.end.x - 0.5, float(k) / 4.0)
			var rz := w.get_center().y + (0.62 if k % 2 == 0 else -0.62)
			var s := rng.randf_range(0.95, 1.40)
			_rose_spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s) * rose_basis, Vector3(rx, 0.02, rz)))
	for tr in TRELLISES:
		for k in 4:
			var rx := lerpf(tr.x - tr.z * 0.42, tr.x + tr.z * 0.42, float(k) / 3.0)
			var rz := tr.y + (0.48 if k % 2 == 0 else -0.48)
			_rose_spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.35)) * rose_basis, Vector3(rx, 0.02, rz)))
	for i in 14:
		var a := i * TAU / 14.0
		var p := Vector2.from_angle(a) * (PLAZA_RADIUS + 0.35)
		if absf(p.x) < 1.3: continue
		_rose_spots.append(Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * rng.randf_range(0.95, 1.30)) * rose_basis, Vector3(p.x, 0.02, p.y)))

	_bee_haunts.assign([
		Vector2(-10.5, 10.4), Vector2(10.5, 10.4), Vector2(-10.5, -1.0), Vector2(10.5, -1.0),
		Vector2(-10.5, -12.1), Vector2(10.5, -12.1), Vector2(-4.5, 10.4), Vector2(4.5, 10.4),
		Vector2(-6.5, -1.0), Vector2(6.5, -1.0), Vector2(-4.5, -12.1), Vector2(4.5, -12.1),
		Vector2(-3.2, 3.0), Vector2(3.2, -3.0),
	])
	_swallow_haunts.assign([
		Vector2(-9.5, 11.0), Vector2(9.5, 11.0), Vector2(-10.0, 0.0), Vector2(10.0, 0.0),
		Vector2(-9.5, -10.5), Vector2(9.5, -10.5), Vector2(0.0, 7.5), Vector2(0.0, -7.5),
	])
	_roses = _batch(rose_mesh, _rose_spots.size())
	_bees = _batch(bee_mesh, _bee_haunts.size())
	_swallows = _batch(swallow_mesh, _swallow_haunts.size())


func _process(dt: float) -> void:
	if not _lawn: return
	_time += dt
	var p := _lawn.progress()
	var rose_count := floori(_rose_spots.size() * clampf(remap(p, 0.05, Game.GOAL, 0.0, 1.0), 0.0, 1.0))
	_roses.visible_instance_count = rose_count
	for i in rose_count:
		var xf := _rose_spots[i]
		var sway := 1.0 + 0.035 * sin(_time * 2.1 + i)
		_roses.set_instance_transform(i, xf.scaled_local(Vector3(sway, 1.0, sway)))

	var bee_count := 0
	if p >= 0.08:
		bee_count = floori(remap(minf(p, Game.GOAL), 0.08, Game.GOAL, 3, _bee_haunts.size()))
	_bees.visible_instance_count = bee_count
	for i in bee_count:
		var t := _time * (2.4 + i * 0.08) + i * 3.7
		var c := _bee_haunts[i]
		var at := Vector3(c.x + 1.4 * sin(t * 0.8), 0.72 + 0.16 * sin(t * 4.2), c.y + 0.85 * cos(t * 1.1))
		var heading := Basis(Vector3.UP, atan2(-1.4 * 0.8 * cos(t * 0.8), 0.85 * 1.1 * sin(t * 1.1)))
		_bees.set_instance_transform(i, Transform3D(heading, at))

	var swallow_count := 0
	if p >= 0.16:
		swallow_count = floori(remap(minf(p, Game.GOAL), 0.16, Game.GOAL, 2, _swallow_haunts.size()))
	_swallows.visible_instance_count = swallow_count
	for i in swallow_count:
		var t := _time * (1.15 + i * 0.06) + i * 4.4
		var c := _swallow_haunts[i]
		var at := Vector3(c.x + 3.4 * sin(t), 2.85 + 0.65 * sin(t * 1.8), c.y + 2.2 * sin(t * 2.0) * 0.65)
		var heading := Basis(Vector3.UP, atan2(-3.4 * cos(t), -2.2 * 1.3 * cos(t * 2.0)))
		var bank := Basis(Vector3.FORWARD, 0.35 * sin(t * 2.0))
		_swallows.set_instance_transform(i, Transform3D(heading * bank * _swallow_basis, at))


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
	mat.roughness = 0.32 if metallic > 0.0 else 0.72
	mat.metallic = metallic
	_surface.set_material(mat)
	_surface.index()
	return _surface.commit()


func _honeybee_mesh() -> Mesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_part(Vector3(0.0, 0.0, 0.0), Vector3(0.045, 0.040, 0.075), Color("ffbf26"))
	_part(Vector3(0.0, 0.0, -0.025), Vector3(0.047, 0.041, 0.022), Color("241c14"))
	_part(Vector3(0.0, 0.0, 0.025), Vector3(0.044, 0.039, 0.022), Color("241c14"))
	for side: float in [-1.0, 1.0]:
		var wing_rot := Basis(Vector3.FORWARD, side * 0.45)
		_part(Vector3(side * 0.055, 0.032, 0.0), Vector3(0.065, 0.008, 0.034), Color("eef6ff"), wing_rot)
	return _finish()


func _golden_grapes_mesh() -> Mesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 3:
		var count := 5 - row
		var y := 0.24 - row * 0.065
		var rad := 0.065 - row * 0.016
		for i in count:
			var a := i * TAU / count + row * 0.45
			_part(Vector3(cos(a) * rad, y, sin(a) * rad), Vector3(0.044, 0.044, 0.044), Color("ffd859"))
	_part(Vector3(0.0, 0.06, 0.0), Vector3(0.042, 0.042, 0.042), Color("ffbe33"))
	_part(Vector3(0.0, 0.30, 0.0), Vector3(0.018, 0.055, 0.018), Color("6e4a24"))
	return _finish(0.68)
