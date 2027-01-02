class_name GrandEstate
extends Node3D
## Lawn 6: The Grand Estate (Manor Courtyard & Fountain Gardens).
## 42x42 m manicured manor grounds with a north stone terrace overlook,
## central sunken marble fountain plaza (water + stone rim SDF collision),
## formal parterre rose/hydrangea beds, wide ceremonial walkways,
## golden clover rings, ancient multi-pass hedges, glowing dusk fireflies,
## strutting garden peacocks, and 4 hidden estate treasures.

const HALF := 21.0
const SIZE := 48.0
const DOCK := Vector2(-1.6, 18.4)
const SOUTH_GATE := Vector2(0.0, 20.0)
const FOUNTAIN_RADIUS := 3.75
const FOUNTAIN_WATER_RADIUS := 3.30
const PLAZA_RADIUS := 5.85
const GOLDEN_RING_INNER := 6.00
const GOLDEN_RING_OUTER := 7.35
const HEDGE_CONTACT := 0.58
const HEDGE_CLEAR_SECONDS := 0.72
const ANCIENT_TOUGH := 162
const BRIAR_TOUGH := 192
const CROWN_HEDGE_TOUGH := 218

const FINDS: Array[Dictionary] = [
	{id = &"estate_crown_can", model = "watering_can_metal_01", name = "Gilded Watering Can", line = "Kept the royal roses glowing through summer droughts.", reward = 12000, spot = Vector2(-16.2, 13.5), shelf = Vector3(-3.4, 0.0, 19.3), yaw = 35.0, size = 1.40},
	{id = &"estate_statue", model = "concrete_cat_statue", name = "Marble Manor Cat", line = "Still judging the hedges from its favorite pedestal.", reward = 16000, spot = Vector2(16.2, 13.2), shelf = Vector3(2.4, 0.0, 19.3), yaw = 195.0, size = 1.35},
	{id = &"estate_lantern", model = "wooden_lantern_01", name = "Grand Terrace Lantern", line = "Lit the midnight garden strolls along the fountain.", reward = 20000, spot = Vector2(16.5, -13.8), shelf = Vector3(-4.2, 0.0, 19.3), yaw = 20.0, size = 1.15},
	{id = &"estate_coffer", model = "treasure_chest", name = "Royal Estate Coffer", line = "Filled with gilded shears and vintage seed packets.", reward = 28000, spot = Vector2(-16.5, -13.8), shelf = Vector3(3.4, 0.0, 19.3), yaw = 175.0, size = 0.88},
]

## Formal parterre rose & hydrangea beds (x0, z0, width, depth).
const PARTERRE_BEDS: Array[Rect2] = [
	Rect2(-13.2, 6.8, 5.2, 3.0),
	Rect2(8.0, 6.8, 5.2, 3.0),
	Rect2(-13.2, -9.8, 5.2, 3.0),
	Rect2(8.0, -9.8, 5.2, 3.0),
]

const OBSTACLES: Array[Vector3] = [
	Vector3(-18.2, 18.0, 0.72),   # SW estate lamp pier
	Vector3(18.2, 18.0, 0.72),    # SE estate lamp pier
	Vector3(-18.2, -16.8, 0.72),  # NW terrace corner pier
	Vector3(18.2, -16.8, 0.72),   # NE terrace corner pier
	Vector3(-4.4, -17.2, 0.65),   # terrace left urn pedestal
	Vector3(4.4, -17.2, 0.65),    # terrace right urn pedestal
	Vector3(-3.4, 19.3, 0.45),    # shelf: gilded can
	Vector3(2.4, 19.3, 0.50),     # shelf: marble cat
	Vector3(-4.2, 19.3, 0.45),    # shelf: terrace lantern
	Vector3(3.4, 19.3, 0.52),     # shelf: royal coffer
	Vector3(1.2, 19.3, 0.38),     # trophy pedestal
]

var hedges: Dictionary[Vector2, Node3D] = {}
var _hedge_work: Dictionary[Vector2, float] = {}
var _cleared_hedges := 0
var _lawn: Lawn
var _time := 0.0
var _water_mat: StandardMaterial3D
var _roses: MultiMesh
var _rose_spots: Array[Transform3D] = []
var _hydrangeas: MultiMesh
var _hydrangea_spots: Array[Transform3D] = []
var _fireflies: MultiMesh
var _firefly_haunts: Array[Vector2] = []
var _peacocks: MultiMesh
var _peacock_routes: Array[Dictionary] = []
var _surface := SurfaceTool.new()
var _faces: PackedVector3Array

static var _hedge_shrub: Dictionary = {}
static var _hedge_branch: Dictionary = {}


static func _sd_box(p: Vector2, center: Vector2, half_extents: Vector2) -> float:
	var q := (p - center).abs() - half_extents
	return q.maxf(0.0).length() + minf(maxf(q.x, q.y), 0.0)


## Signed distance to the central sunken marble fountain rim (< 0 inside fountain/rim).
static func fountain_sdf(p: Vector2) -> float:
	return p.length() - FOUNTAIN_RADIUS


## Signed distance to formal parterre borders (< 0 inside a parterre bed).
static func parterre_sdf(p: Vector2) -> float:
	var best := INF
	for r in PARTERRE_BEDS:
		best = minf(best, _sd_box(p, r.get_center(), r.size * 0.5))
	return best


## Signed distance to the north manor terrace overlook (< 0 on terrace steps/ledge).
static func terrace_sdf(p: Vector2) -> float:
	return -17.4 - p.y


## Signed distance to ceremonial stone walkways and fountain plaza (< 0 on stone).
## Keep in step with ground.gdshader.
static func walkway_sdf(p: Vector2) -> float:
	var ns := absf(p.x) - 1.55
	var ew := absf(p.y) - 1.45
	var plaza := p.length() - PLAZA_RADIUS
	var terrace := p.y + 16.6
	return minf(minf(minf(ns, ew), plaza), terrace)


static func is_fountain(p: Vector2) -> bool:
	return fountain_sdf(p) <= 0.0


static func is_parterre(p: Vector2) -> bool:
	return parterre_sdf(p) <= 0.0


static func is_on_walkway(p: Vector2) -> bool:
	return walkway_sdf(p) <= 0.0


## True inside the high-value golden clover rings around the fountain plaza and parterre beds.
static func is_golden_ring(p: Vector2) -> bool:
	if is_on_walkway(p) or is_parterre(p) or is_fountain(p):
		return false
	var r := p.length()
	if r >= GOLDEN_RING_INNER and r <= GOLDEN_RING_OUTER:
		return true
	var pd := parterre_sdf(p)
	return pd >= 0.30 and pd <= 1.45


static func required_passes(tough_byte: int) -> int:
	if tough_byte >= CROWN_HEDGE_TOUGH: return 34
	if tough_byte >= BRIAR_TOUGH: return 24
	if tough_byte >= ANCIENT_TOUGH: return 15
	return 1


static func field_growth(p: Vector2, n: float, tough: float, height: float) -> Vector2:
	var outer_band := smoothstep(6.5, HALF, p.length())
	var ancient_hedge := smoothstep(-0.08, 0.56, n * 0.90 + 0.34 * absf(sin(p.x * 0.30 + p.y * 0.24)))
	var crown_hedge := smoothstep(0.18, 0.72, n * 0.86 + 0.32 * cos(p.x * 0.26) * sin(p.y * 0.26))
	tough = maxf(tough, clampf(0.66 + ancient_hedge * 0.22 + crown_hedge * 0.16 + outer_band * 0.09, 0.0, 1.0))
	height += 0.24 * ancient_hedge + 0.18 * crown_hedge
	if is_golden_ring(p):
		tough = minf(tough, 0.58)
		height = maxf(height, 0.62)
	return Vector2(tough, height)


static func battery_load(_at: Vector2) -> float:
	return 2.15


## Paints the golden clover rings into the cut map's spare high bit (bit 7).
static func paint_golden_rings(lawn: Lawn) -> void:
	for y in range(lawn.first, Lawn.RES - lawn.first):
		var z := (y + 0.5) * lawn.cell - lawn.map_size * 0.5
		var row := y * Lawn.RES
		for x in range(lawn.first, Lawn.RES - lawn.first):
			var i := (row + x) * 4
			if lawn.field_data[i + 3] <= 127: continue
			var p := Vector2((x + 0.5) * lawn.cell - lawn.map_size * 0.5, z)
			if is_golden_ring(p):
				lawn.cut_data[i + 3] |= 128


func setup(lawn: Lawn) -> void:
	_lawn = lawn
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	paint_golden_rings(lawn)
	lawn.flush_cut_texture()
	_build_manor_terrace()
	_build_estate_walls()
	_build_fountain()
	_build_parterre_beds()
	_build_estate_lamps()
	_build_hedges(lawn)
	_build_restoration()
	_process(0.0)


# ---------------------------------------------------------------- materials

func _marble_mat(tint := Color("f0ebe0")) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.26
	m.metallic = 0.04
	return m


func _limestone_mat(tint := Color("dfd5c3")) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = load("res://assets/textures/cobblestone_floor_08/cobblestone_floor_08_diff.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/textures/cobblestone_floor_08/cobblestone_floor_08_nor.jpg")
	m.normal_scale = 0.55
	m.roughness = 0.78
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.55, 0.55, 0.55)
	return m


func _iron_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("1f2629")
	m.metallic = 0.72
	m.roughness = 0.32
	return m


func _gold_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("e6b84c")
	m.metallic = 0.82
	m.roughness = 0.24
	return m


# ---------------------------------------------------------------- architecture

func _build_manor_terrace() -> void:
	if DisplayServer.get_name() == "headless": return
	var stone := _limestone_mat(Color("e6dccb"))
	var marble := _marble_mat(Color("f4efe4"))
	var gold := _gold_mat()
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color("36424d")
	roof_mat.roughness = 0.55
	var window_mat := StandardMaterial3D.new()
	window_mat.albedo_color = Color("ffe09e")
	window_mat.emission_enabled = true
	window_mat.emission = Color("ffbe55")
	window_mat.emission_energy_multiplier = 1.65
	window_mat.roughness = 0.15

	# Elevated stone terrace overlook deck spanning the north edge.
	var deck := _box(Vector3(38.0, 1.2, 5.2), stone, Vector3(0.0, 0.6, -HALF - 1.4))
	deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	# Grand central steps descending from the terrace into the north promenade.
	for s in 4:
		var step_w := 5.6 + s * 0.45
		var step_h := 0.28 * (4 - s)
		_box(Vector3(step_w, step_h, 0.55), marble, Vector3(0.0, step_h * 0.5, -18.8 + s * 0.50))

	# Carved stone balustrades left and right of the terrace steps.
	for side: float in [-1.0, 1.0]:
		_box(Vector3(14.5, 0.16, 0.34), marble, Vector3(side * 10.6, 2.02, -18.7))
		_box(Vector3(14.5, 0.22, 0.38), stone, Vector3(side * 10.6, 1.30, -18.7))
		for k in 9:
			var bx := side * (4.0 + k * 1.65)
			var post := MeshInstance3D.new()
			var cmesh := CylinderMesh.new()
			cmesh.top_radius = 0.10
			cmesh.bottom_radius = 0.13
			cmesh.height = 0.65
			post.mesh = cmesh
			post.material_override = marble
			post.position = Vector3(bx, 1.64, -18.7)
			add_child(post)

		# Flanking stone urn pedestals beside the grand staircase.
		var urn_x := side * 4.4
		_box(Vector3(1.0, 1.1, 1.0), stone, Vector3(urn_x, 0.55, -17.2))
		_box(Vector3(1.16, 0.14, 1.16), marble, Vector3(urn_x, 1.14, -17.2))
		var urn := MeshInstance3D.new()
		var umesh := CylinderMesh.new()
		umesh.top_radius = 0.44
		umesh.bottom_radius = 0.24
		umesh.height = 0.58
		urn.mesh = umesh
		urn.material_override = marble
		urn.position = Vector3(urn_x, 1.50, -17.2)
		add_child(urn)
		var finial := MeshInstance3D.new()
		var fmesh := SphereMesh.new()
		fmesh.radius = 0.18
		fmesh.height = 0.36
		finial.mesh = fmesh
		finial.material_override = gold
		finial.position = Vector3(urn_x, 1.88, -17.2)
		add_child(finial)

	# Manor house grand facade rising behind the terrace overlook.
	var facade_z := -HALF - 5.2
	_box(Vector3(28.0, 7.6, 5.4), stone, Vector3(0.0, 5.0, facade_z))
	_box(Vector3(29.2, 0.45, 6.0), marble, Vector3(0.0, 8.95, facade_z))
	# Mansard slate roof cap.
	var roof := MeshInstance3D.new()
	var rmesh := PrismMesh.new()
	rmesh.size = Vector3(28.6, 3.2, 5.8)
	roof.mesh = rmesh
	roof.material_override = roof_mat
	roof.position = Vector3(0.0, 10.75, facade_z)
	add_child(roof)

	# Classical portico columns and warm lit manor windows.
	for cx: float in [-9.6, -6.4, -3.2, 3.2, 6.4, 9.6]:
		var col := MeshInstance3D.new()
		var cmesh := CylinderMesh.new()
		cmesh.top_radius = 0.30
		cmesh.bottom_radius = 0.35
		cmesh.height = 6.8
		col.mesh = cmesh
		col.material_override = marble
		col.position = Vector3(cx, 4.6, facade_z + 2.85)
		add_child(col)
	for wx: float in [-11.2, -8.0, -4.8, 0.0, 4.8, 8.0, 11.2]:
		_box(Vector3(1.55, 2.6, 0.12), window_mat, Vector3(wx, 3.3, facade_z + 2.74))
		_box(Vector3(1.35, 1.8, 0.12), window_mat, Vector3(wx, 6.8, facade_z + 2.74))
		_box(Vector3(1.80, 0.16, 0.24), marble, Vector3(wx, 4.7, facade_z + 2.78))

	# Warm golden terrace glow illuminating the overlook.
	var manor_light := OmniLight3D.new()
	manor_light.position = Vector3(0.0, 4.2, -HALF - 1.2)
	manor_light.light_color = Color("ffd280")
	manor_light.light_energy = 1.8
	manor_light.omni_range = 16.0
	add_child(manor_light)


func _build_estate_walls() -> void:
	if DisplayServer.get_name() == "headless": return
	var stone := _limestone_mat(Color("ddd3c1"))
	var marble := _marble_mat(Color("efe9dc"))
	var iron := _iron_mat()
	var gold := _gold_mat()
	var edge := HALF + 0.35

	# East, West, and South perimeter low limestone walls with wrought-iron railings.
	for side in [1, 2, 3]:
		var segments := 14
		var span := edge * 2.0
		var seg_len := span / segments
		for i in segments:
			var a := -edge + (i + 0.5) * seg_len
			if side == 2 and absf(a) < 2.2: continue
			var pos: Vector3
			var rot_y := 0.0
			match side:
				1: pos = Vector3(edge, 0.0, a); rot_y = -PI * 0.5
				2: pos = Vector3(a, 0.0, edge); rot_y = PI
				_: pos = Vector3(-edge, 0.0, a); rot_y = PI * 0.5
			var wall := _box(Vector3(seg_len, 0.78, 0.40), stone, pos + Vector3.UP * 0.39)
			wall.rotation.y = rot_y
			var cap := _box(Vector3(seg_len + 0.04, 0.12, 0.48), marble, pos + Vector3.UP * 0.84)
			cap.rotation.y = rot_y
			var rail := _box(Vector3(seg_len, 0.07, 0.08), iron, pos + Vector3.UP * 1.62)
			rail.rotation.y = rot_y
			# Decorative iron pickets.
			for p_idx in 4:
				var px := lerpf(-seg_len * 0.38, seg_len * 0.38, float(p_idx) / 3.0)
				var picket := _box(Vector3(0.05, 0.78, 0.05), iron, pos + Vector3(px, 1.24, 0.0).rotated(Vector3.UP, rot_y))
				picket.rotation.y = rot_y
			if i % 2 == 0:
				var pier := _box(Vector3(0.56, 1.85, 0.56), stone, pos + Vector3(seg_len * 0.5, 0.925, 0.0).rotated(Vector3.UP, rot_y))
				pier.rotation.y = rot_y
				var ball := MeshInstance3D.new()
				var smesh := SphereMesh.new()
				smesh.radius = 0.17
				smesh.height = 0.34
				ball.mesh = smesh
				ball.material_override = gold
				ball.position = pier.position + Vector3.UP * 1.06
				add_child(ball)

	# South grand entrance stone gateposts with gilded finials.
	for sx: float in [-2.35, 2.35]:
		_box(Vector3(0.85, 2.6, 0.85), stone, Vector3(sx, 1.3, edge))
		_box(Vector3(1.02, 0.18, 1.02), marble, Vector3(sx, 2.68, edge))
		var orb := MeshInstance3D.new()
		var omesh := SphereMesh.new()
		omesh.radius = 0.24
		omesh.height = 0.48
		orb.mesh = omesh
		orb.material_override = gold
		orb.position = Vector3(sx, 2.98, edge)
		add_child(orb)


func _build_fountain() -> void:
	var headless := DisplayServer.get_name() == "headless"
	var marble := _marble_mat(Color("f4efe6"))
	var marble_dark := _marble_mat(Color("dad2c2"))
	var gold := _gold_mat()

	_water_mat = StandardMaterial3D.new()
	_water_mat.albedo_color = Color(0.16, 0.62, 0.72, 0.86)
	_water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water_mat.roughness = 0.08
	_water_mat.metallic = 0.18
	_water_mat.metallic_specular = 0.9
	_water_mat.emission_enabled = true
	_water_mat.emission = Color("36a6ba")
	_water_mat.emission_energy_multiplier = 0.22

	if headless: return

	# Sunken outer stone coping ring built from 16 smooth bevelled marble segments.
	var rim_segs := 16
	var mid_r := (FOUNTAIN_RADIUS + FOUNTAIN_WATER_RADIUS) * 0.5
	var rim_w := FOUNTAIN_RADIUS - FOUNTAIN_WATER_RADIUS + 0.10
	var seg_arc := TAU * mid_r / rim_segs + 0.16
	for i in rim_segs:
		var a := i * TAU / rim_segs
		var p := Vector3(cos(a) * mid_r, 0.24, sin(a) * mid_r)
		var wall := _box(Vector3(rim_w, 0.48, seg_arc), marble_dark, p)
		wall.rotation.y = -a
		var lip := _box(Vector3(rim_w + 0.12, 0.10, seg_arc + 0.04), marble, Vector3(p.x, 0.50, p.z))
		lip.rotation.y = -a

	# Basin floor & shimmering water surface.
	var floor_disc := MeshInstance3D.new()
	var fmesh := CylinderMesh.new()
	fmesh.top_radius = FOUNTAIN_WATER_RADIUS + 0.05
	fmesh.bottom_radius = FOUNTAIN_WATER_RADIUS + 0.05
	fmesh.height = 0.06
	fmesh.radial_segments = 32
	floor_disc.mesh = fmesh
	floor_disc.material_override = marble_dark
	floor_disc.position = Vector3(0.0, 0.03, 0.0)
	add_child(floor_disc)

	var water := MeshInstance3D.new()
	var wmesh := CylinderMesh.new()
	wmesh.top_radius = FOUNTAIN_WATER_RADIUS + 0.02
	wmesh.bottom_radius = FOUNTAIN_WATER_RADIUS + 0.02
	wmesh.height = 0.04
	wmesh.radial_segments = 32
	water.mesh = wmesh
	water.material_override = _water_mat
	water.position = Vector3(0.0, 0.30, 0.0)
	add_child(water)

	# Three-tiered central marble fountain sculpture with golden crown finial.
	var tiers := [
		[0.52, 0.65, 1.05, 0.72],
		[1.22, 1.55, 0.22, 1.48],
		[1.82, 0.34, 0.95, 0.42],
		[2.38, 0.96, 0.18, 0.92],
		[2.78, 0.22, 0.65, 0.28],
	]
	for spec: Array in tiers:
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = spec[1]
		cm.bottom_radius = spec[3]
		cm.height = spec[2]
		cm.radial_segments = 20
		m.mesh = cm
		m.material_override = marble
		m.position = Vector3(0.0, spec[0], 0.0)
		add_child(m)

	var crown := MeshInstance3D.new()
	var cmesh := SphereMesh.new()
	cmesh.radius = 0.22
	cmesh.height = 0.44
	crown.mesh = cmesh
	crown.material_override = gold
	crown.position = Vector3(0.0, 3.24, 0.0)
	add_child(crown)

	# Sparkling animated water spray particles cascading from the fountain apex.
	var spray := GPUParticles3D.new()
	spray.amount = 64
	spray.lifetime = 1.15
	spray.position = Vector3(0.0, 3.35, 0.0)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 38.0
	pm.initial_velocity_min = 1.8
	pm.initial_velocity_max = 3.1
	pm.gravity = Vector3(0.0, -7.8, 0.0)
	pm.scale_min = 0.06
	pm.scale_max = 0.14
	pm.color = Color(0.84, 0.97, 1.0, 0.85)
	spray.process_material = pm
	var drop := SphereMesh.new()
	drop.radius = 0.06
	drop.height = 0.12
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.88, 0.98, 1.0, 0.85)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.emission_enabled = true
	dmat.emission = Color("a8efff")
	dmat.emission_energy_multiplier = 0.65
	drop.material = dmat
	spray.draw_pass_1 = drop
	add_child(spray)

	var fountain_light := OmniLight3D.new()
	fountain_light.position = Vector3(0.0, 1.4, 0.0)
	fountain_light.light_color = Color("7ce8f5")
	fountain_light.light_energy = 1.35
	fountain_light.omni_range = 8.5
	add_child(fountain_light)


func _build_parterre_beds() -> void:
	if DisplayServer.get_name() == "headless": return
	var stone := _limestone_mat(Color("e2d8c7"))
	var marble := _marble_mat(Color("f2ece1"))
	var soil_mat := StandardMaterial3D.new()
	soil_mat.albedo_color = Color("3a291b")
	soil_mat.roughness = 0.95
	var boxwood_mat := StandardMaterial3D.new()
	boxwood_mat.albedo_color = Color("264f2a")
	boxwood_mat.roughness = 0.86

	for rect in PARTERRE_BEDS:
		var c := rect.get_center()
		_box(Vector3(rect.size.x, 0.36, rect.size.y), stone, Vector3(c.x, 0.18, c.y))
		_box(Vector3(rect.size.x + 0.16, 0.08, rect.size.y + 0.16), marble, Vector3(c.x, 0.39, c.y))
		_box(Vector3(rect.size.x - 0.30, 0.06, rect.size.y - 0.30), soil_mat, Vector3(c.x, 0.42, c.y))
		# Sculpted corner boxwood topiary globes on each parterre bed.
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var globe := MeshInstance3D.new()
				var smesh := SphereMesh.new()
				smesh.radius = 0.32
				smesh.height = 0.56
				globe.mesh = smesh
				globe.material_override = boxwood_mat
				globe.position = Vector3(c.x + sx * (rect.size.x * 0.5 - 0.38), 0.62, c.y + sz * (rect.size.y * 0.5 - 0.38))
				add_child(globe)


func _build_estate_lamps() -> void:
	if DisplayServer.get_name() == "headless": return
	for corner: Vector2 in [Vector2(-18.2, 18.0), Vector2(18.2, 18.0), Vector2(-18.2, -16.8), Vector2(18.2, -16.8)]:
		Props.spawn("street_lamp_01", self, Vector3(corner.x, 0.0, corner.y), corner.x * 11.0 + corner.y, 0.78)
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(corner.x, 2.9, corner.y)
		lamp.light_color = Color("ffcf7a")
		lamp.light_energy = 1.15
		lamp.omni_range = 9.0
		add_child(lamp)


# ---------------------------------------------------------------- ancient hedges & collision

func _hedge_clump() -> Node3D:
	var clump := Node3D.new()
	if DisplayServer.get_name() == "headless":
		return clump
	if _hedge_shrub.is_empty():
		_hedge_shrub = Props.meshes("res://assets/models/shrub_02/shrub_02.gltf")[0]
		_hedge_branch = Props.meshes("res://assets/models/dry_branches_medium_01/dry_branches_medium_01.gltf")[0]
	for i in 2:
		var shrub := MeshInstance3D.new()
		shrub.mesh = _hedge_shrub.mesh
		shrub.transform = Transform3D(Basis(Vector3.UP, i * 1.9).scaled(Vector3(0.72, 0.82, 0.72)) * (_hedge_shrub.basis as Basis), Vector3.ZERO)
		clump.add_child(shrub)
	var tangle := MeshInstance3D.new()
	tangle.mesh = _hedge_branch.mesh
	tangle.transform = Transform3D(Basis(Vector3.UP, 1.1).scaled(Vector3.ONE * 0.56) * (_hedge_branch.basis as Basis), Vector3(0.0, 0.08, 0.0))
	clump.add_child(tangle)
	return clump


func _build_hedges(lawn: Lawn) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 269
	var spots: Array[Vector2] = []
	for _attempt in 720:
		if spots.size() >= 48: break
		var p := Vector2(rng.randf_range(-HALF + 1.6, HALF - 1.6), rng.randf_range(-15.5, HALF - 2.0))
		if walkway_sdf(p) < 0.85 or parterre_sdf(p) < 1.10 or fountain_sdf(p) < 2.8: continue
		if is_golden_ring(p): continue
		if p.distance_to(DOCK) < 3.0: continue
		var ok := true
		for s in spots:
			if s.distance_to(p) < 2.4:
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
			var clump := _hedge_clump()
			clump.position = Vector3(p.x, 0.0, p.y)
			clump.rotation.y = rng.randf() * TAU
			add_child(clump)
			hedges[p] = clump
			_hedge_work[p] = 0.0


## Smoothly slides around the central sunken fountain rim, formal parterre beds,
## north terrace overlook, and handles ancient multi-pass hedge clumps.
func collide(mower: Mower, at: Vector2, dt: float) -> Vector2:
	var eps := 0.08
	var margin := 0.34
	# 1. Central sunken marble fountain rim SDF collision.
	var fd := fountain_sdf(at) - margin
	if fd < 0.0:
		var dir := at.normalized() if at.length_squared() > 0.0001 else Vector2.DOWN
		at = dir * (FOUNTAIN_RADIUS + margin + 0.004)
	# 2. North manor terrace overlook curb.
	var td := terrace_sdf(at)
	if td > -margin:
		at.y = maxf(at.y, -17.4 + margin + 0.004)
	# 3. Formal parterre borders SDF collision.
	for _iter in 3:
		var d := parterre_sdf(at) - margin
		if d >= 0.0: break
		var gx := parterre_sdf(at + Vector2(eps, 0.0)) - parterre_sdf(at - Vector2(eps, 0.0))
		var gz := parterre_sdf(at + Vector2(0.0, eps)) - parterre_sdf(at - Vector2(0.0, eps))
		var grad := Vector2(gx, gz)
		if grad.length_squared() <= 0.000001:
			at = mower.ground()
			break
		at += grad.normalized() * minf(-d + 0.002, 0.28)
	# 4. Ancient hedge clumps.
	for center: Vector2 in hedges.keys():
		var away := at - center
		if away.length_squared() >= HEDGE_CONTACT * HEDGE_CONTACT: continue
		var clump := hedges[center]
		var has_master := (not mower.is_buddy and Game.levels[&"master_deck"] > 0) or (mower.is_buddy and Game.levels[&"elite_buddy"] > 0)
		if has_master:
			_clear_hedge(center)
			mower.lawn.cut(center, 0.42, mower.forward(), Game.cut_power())
			_cleared_hedges += 1
			return at
		if mower.active and mower.want.dot(away) < -0.05:
			var work: float = _hedge_work.get(center, 0.0) + dt / HEDGE_CLEAR_SECONDS
			_hedge_work[center] = work
			clump.scale.y = 1.0 - 0.52 * minf(work, 1.0)
			if work >= 1.0:
				_clear_hedge(center)
				mower.lawn.cut(center, 0.34, mower.forward())
				_cleared_hedges += 1
				return at
		return center + away.normalized() * HEDGE_CONTACT
	return at


func _clear_hedge(p: Vector2) -> void:
	if not hedges.has(p): return
	var clump := hedges[p]
	hedges.erase(p)
	_hedge_work.erase(p)
	var t := create_tween()
	t.tween_property(clump, "position:y", 0.55, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(clump, "scale", Vector3.ZERO, 0.22)
	t.tween_callback(Effects.ivy_debris.bind(self, clump.position + Vector3.UP * 0.40))
	t.tween_callback(clump.queue_free)


func hint(mower: Mower) -> String:
	var at := mower.ground()
	if mower.gold_area > 0.0 or is_golden_ring(at):
		var rate := roundi(8.0 * Game.estate_golden_multiplier() * (2.0 if Game.levels[&"mulch"] else 1.0) * Game.prestige.golden_bonus_multiplier())
		return "Golden Clover Ring   +%d / m²" % rate
	for center in hedges:
		if at.distance_squared_to(center) < 1.8:
			return "Master Deck carving ancient hedge" if Game.levels[&"master_deck"] > 0 else "Ancient estate hedge · buy Master Deck at dock"
	if _lawn and mower.fresh() > 0.05:
		var req := _lawn.required_passes_at(at)
		if req > Game.cut_power():
			if req >= 15:
				return "Ancient estate overgrowth · upgrade Master Deck"
			return "Dense manor turf · multi-pass overgrowth"
	return ""


func harvest(lawn: Lawn) -> int:
	var count := _cleared_hedges
	_cleared_hedges = 0
	for p: Vector2 in hedges.keys():
		if lawn.is_uncut(p): continue
		_clear_hedge(p)
		count += 1
	return count


func trophy() -> void:
	var base := Vector3(1.2, 0.05, 19.3)
	_part_node(CylinderMesh.new(), Color("f0ebe0"), base, Vector3(0.58, 0.06, 0.58))
	_part_node(CylinderMesh.new(), Color("ffd24c"), base + Vector3.UP * 0.065, Vector3(0.48, 0.014, 0.48))
	var crown := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radial_segments = 10
	sphere.rings = 5
	_faces = sphere.get_faces()
	crown.mesh = _crown_trophy_mesh()
	crown.position = base + Vector3.UP * 0.18
	crown.scale = Vector3.ONE * 1.9
	add_child(crown)
	var glow := Effects.glint()
	glow.position = base + Vector3.UP * 0.56
	add_child(glow)


func _part_node(mesh: Mesh, color: Color, at: Vector3, sz: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.28
	node.material_override = mat
	node.mesh = mesh
	node.position = at
	node.scale = sz
	add_child(node)
	return node


func _box(sz: Vector3, mat: Material, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	node.mesh = b
	node.material_override = mat
	node.position = at
	add_child(node)
	return node


# ---------------------------------------------------------------- restoration: roses, hydrangeas, fireflies & peacocks

func _build_restoration() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 317
	var sphere := SphereMesh.new()
	sphere.radial_segments = 8
	sphere.rings = 4
	_faces = sphere.get_faces()

	var rose_mesh: Mesh = ArrayMesh.new()
	var hydrangea_mesh: Mesh = ArrayMesh.new()
	var firefly_mesh: Mesh = ArrayMesh.new()
	var peacock_mesh: Mesh = ArrayMesh.new()
	if DisplayServer.get_name() != "headless":
		rose_mesh = _rose_bush_mesh()
		hydrangea_mesh = _hydrangea_mesh()
		firefly_mesh = _firefly_mesh()
		peacock_mesh = _peacock_mesh()

	# Formal rose & hydrangea beds inside the 4 parterre beds and framing the fountain & terrace.
	for rect in PARTERRE_BEDS:
		for i in 10:
			var rx := rng.randf_range(rect.position.x + 0.55, rect.end.x - 0.55)
			var rz := rng.randf_range(rect.position.y + 0.55, rect.end.y - 0.55)
			var s := rng.randf_range(1.15, 1.55)
			var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(rx, 0.45, rz))
			if i % 2 == 0:
				_rose_spots.append(xf)
			else:
				_hydrangea_spots.append(xf)
	# Fountain plaza perimeter accent rose & hydrangea pots.
	for i in 16:
		var a := i * TAU / 16.0
		var p := Vector2.from_angle(a) * (PLAZA_RADIUS - 0.35)
		if absf(p.x) < 1.85 or absf(p.y) < 1.75: continue
		var xf := Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * rng.randf_range(0.95, 1.25)), Vector3(p.x, 0.02, p.y))
		if i % 2 == 0:
			_rose_spots.append(xf)
		else:
			_hydrangea_spots.append(xf)
	# Terrace overlook rose border.
	for x_i in range(-14, 15, 3):
		if absf(float(x_i)) < 3.5: continue
		_rose_spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 1.1), Vector3(float(x_i), 0.02, -16.8)))

	_firefly_haunts.assign([
		Vector2(-10.6, 8.3), Vector2(10.6, 8.3), Vector2(-10.6, -8.3), Vector2(10.6, -8.3),
		Vector2(-4.2, 4.2), Vector2(4.2, 4.2), Vector2(-4.2, -4.2), Vector2(4.2, -4.2),
		Vector2(0.0, -14.5), Vector2(0.0, 12.0), Vector2(-14.0, 0.0), Vector2(14.0, 0.0),
		Vector2(-8.0, 14.0), Vector2(8.0, 14.0), Vector2(-8.0, -14.0), Vector2(8.0, -14.0),
		Vector2(-15.0, -6.0), Vector2(15.0, -6.0),
	])
	_peacock_routes.assign([
		{center = Vector2(-5.0, 4.4), rx = 0.85, rz = 0.85, speed = 0.28, phase = 0.0},
		{center = Vector2(5.0, -4.4), rx = 0.85, rz = 0.85, speed = 0.25, phase = 1.8},
		{center = Vector2(0.0, -11.5), rx = 2.8, rz = 1.1, speed = 0.22, phase = 3.1},
		{center = Vector2(-10.5, 0.0), rx = 2.0, rz = 0.85, speed = 0.26, phase = 4.4},
		{center = Vector2(10.5, 0.0), rx = 2.0, rz = 0.85, speed = 0.24, phase = 5.5},
		{center = Vector2(0.0, 11.2), rx = 2.4, rz = 0.95, speed = 0.21, phase = 2.5},
	])

	_roses = _batch(rose_mesh, _rose_spots.size())
	_hydrangeas = _batch(hydrangea_mesh, _hydrangea_spots.size())
	_fireflies = _batch(firefly_mesh, _firefly_haunts.size())
	_peacocks = _batch(peacock_mesh, _peacock_routes.size())


func _process(dt: float) -> void:
	if not _lawn: return
	_time += dt
	var p := _lawn.progress()
	if _water_mat:
		_water_mat.emission_energy_multiplier = 0.20 + 0.06 * sin(_time * 2.4)

	var frac := clampf(remap(p, 0.04, Game.GOAL, 0.0, 1.0), 0.0, 1.0)
	var rose_count := floori(_rose_spots.size() * frac)
	_roses.visible_instance_count = rose_count
	for i in rose_count:
		var xf := _rose_spots[i]
		var sway := 1.0 + 0.025 * sin(_time * 2.0 + i)
		_roses.set_instance_transform(i, xf.scaled_local(Vector3(sway, 1.0, sway)))

	var hyd_count := floori(_hydrangea_spots.size() * frac)
	_hydrangeas.visible_instance_count = hyd_count
	for i in hyd_count:
		var xf := _hydrangea_spots[i]
		var sway := 1.0 + 0.025 * sin(_time * 1.8 + i * 1.3)
		_hydrangeas.set_instance_transform(i, xf.scaled_local(Vector3(sway, 1.0, sway)))

	var ff_count := 0
	if p >= 0.08:
		ff_count = floori(remap(minf(p, Game.GOAL), 0.08, Game.GOAL, 3, _firefly_haunts.size()))
	_fireflies.visible_instance_count = ff_count
	for i in ff_count:
		var t := _time * (0.95 + (i % 5) * 0.11) + i * 2.7
		var c := _firefly_haunts[i]
		var at := Vector3(c.x + 1.8 * sin(t), 1.05 + 0.48 * sin(t * 1.7), c.y + 1.4 * cos(t * 0.85))
		var pulse := 0.72 + 0.55 * (0.5 + 0.5 * sin(t * 4.5 + i))
		_fireflies.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * pulse), at))

	var pc_count := 0
	if p >= 0.14:
		pc_count = floori(remap(minf(p, Game.GOAL), 0.14, Game.GOAL, 1, _peacock_routes.size()))
	_peacocks.visible_instance_count = pc_count
	for i in pc_count:
		var route: Dictionary = _peacock_routes[i]
		var t := _time * float(route.speed) + float(route.phase)
		var c: Vector2 = route.center
		var rx: float = route.rx
		var rz: float = route.rz
		var x := c.x + rx * cos(t)
		var z := c.y + rz * sin(t)
		var dx := -rx * sin(t)
		var dz := rz * cos(t)
		var yaw := atan2(dx, dz)
		var strut := absf(sin(t * 9.0)) * 0.035
		_peacocks.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw), Vector3(x, strut, z)))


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


func _finish(metallic := 0.0, emission := Color.BLACK, emission_energy := 0.0) -> Mesh:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.28 if metallic > 0.0 else 0.70
	mat.metallic = metallic
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	_surface.set_material(mat)
	_surface.index()
	return _surface.commit()


func _rose_bush_mesh() -> Mesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_part(Vector3(0.0, 0.14, 0.0), Vector3(0.28, 0.18, 0.28), Color("28542a"))
	var blooms := [
		[Vector3(0.0, 0.30, 0.0), Color("d63354")],
		[Vector3(0.14, 0.26, 0.09), Color("f26885")],
		[Vector3(-0.13, 0.25, 0.10), Color("c92a49")],
		[Vector3(0.06, 0.24, -0.14), Color("ff8da6")],
		[Vector3(-0.12, 0.23, -0.10), Color("df3b5c")],
	]
	for b: Array in blooms:
		_part(b[0], Vector3(0.09, 0.08, 0.09), b[1])
	return _finish()


func _hydrangea_mesh() -> Mesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_part(Vector3(0.0, 0.13, 0.0), Vector3(0.30, 0.16, 0.30), Color("2b5c34"))
	var clusters := [
		[Vector3(0.0, 0.29, 0.0), Color("7a9eff")],
		[Vector3(0.15, 0.24, 0.06), Color("9fb8ff")],
		[Vector3(-0.14, 0.25, -0.05), Color("887eff")],
		[Vector3(0.02, 0.24, 0.15), Color("b4c7ff")],
	]
	for cl: Array in clusters:
		_part(cl[0], Vector3(0.12, 0.10, 0.12), cl[1])
	return _finish()


func _firefly_mesh() -> Mesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_part(Vector3.ZERO, Vector3(0.085, 0.085, 0.085), Color("ffe680"))
	return _finish(0.0, Color("ffcf52"), 5.2)


func _peacock_mesh() -> Mesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Royal-blue body, neck, head, golden beak, and fanned emerald-teal tail train.
	_part(Vector3(0.0, 0.36, 0.0), Vector3(0.14, 0.13, 0.24), Color("11488a"))
	_part(Vector3(0.0, 0.56, 0.18), Vector3(0.055, 0.16, 0.055), Color("0e59a3"))
	_part(Vector3(0.0, 0.72, 0.22), Vector3(0.065, 0.065, 0.08), Color("0c62b3"))
	_part(Vector3(0.0, 0.71, 0.30), Vector3(0.025, 0.022, 0.05), Color("e6b84c"))
	# Fanned iridescent tail feathers.
	for i in 7:
		var a := lerpf(-0.95, 0.95, float(i) / 6.0)
		var rot := Basis(Vector3.FORWARD, a) * Basis(Vector3.RIGHT, -0.35)
		var dir := rot * Vector3(0.0, 0.42, -0.18)
		_part(Vector3(0.0, 0.42, -0.14) + dir * 0.65, Vector3(0.07, 0.34, 0.025), Color("1a8c70"), rot)
		_part(Vector3(0.0, 0.42, -0.14) + dir * 1.18, Vector3(0.055, 0.065, 0.028), Color("e8b938"), rot)
	return _finish(0.18)


func _crown_trophy_mesh() -> Mesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_part(Vector3(0.0, 0.08, 0.0), Vector3(0.15, 0.06, 0.15), Color("f5c542"))
	for i in 6:
		var a := i * TAU / 6.0
		var rot := Basis(Vector3.UP, a)
		_part(rot * Vector3(0.12, 0.16, 0.0), Vector3(0.032, 0.095, 0.032), Color("ffd859"), rot)
		_part(rot * Vector3(0.12, 0.24, 0.0), Vector3(0.036, 0.036, 0.036), Color("fff0a8"), rot)
	_part(Vector3(0.0, 0.15, 0.0), Vector3(0.08, 0.08, 0.08), Color("9e2a4b"))
	return _finish(0.78)
