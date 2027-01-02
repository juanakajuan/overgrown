class_name Greenhouse
extends Node3D
## Lawn 4: The Greenhouse (Botanical Estate). Glasshouse perimeter & vaulted arches
## built with CC0 Poly Haven 2K PBR textures (metal_plate_02, white_sandstone_blocks_02,
## sandstone_blocks_05, farm_soil) and CC0 3D models (fern_02, potted_plant_01/02/04,
## planter_pot_clay, shrub_03, flower_gazania, flower_heliophila, brass_vase_03,
## street_lamp_01, watering_can_metal_01), cobblestone conservatory walkways, raised
## planter beds, tangled ivy vines, mid-lawn solar recharge pads, and wildlife.

const HALF := 18.0
const SIZE := 42.0
const DOCK := Vector2(-1.4, 15.6)
const SOUTH_GATE := Vector2(0.0, 17.0)
const NORTH_GATE := Vector2(0.0, -17.0)
const SOLAR_PAD_RADIUS := 1.45
const IVY_CONTACT := 0.56
const IVY_CLEAR_SECONDS := 0.62
const IVY_TOUGH := 156
const TANGLE_TOUGH := 184
const CANOPY_IVY_TOUGH := 212

const FINDS: Array[Dictionary] = [
	{id = &"gh_watering_can", model = "watering_can_metal_01", name = "Heirloom Copper Can", line = "Still warm from the conservatory sun.", reward = 4500, spot = Vector2(-13.8, 11.5), shelf = Vector3(-3.0, 0.0, 16.5), yaw = 40.0, size = 1.35},
	{id = &"gh_planter", model = "planter_box_01", name = "Botanist's Terrarium", line = "A tiny jungle that never needed mowing.", reward = 6000, spot = Vector2(13.8, 11.2), shelf = Vector3(2.2, 0.0, 16.5), yaw = 190.0, size = 0.85},
	{id = &"gh_lantern", model = "wooden_lantern_01", name = "Conservatory Sunlamp", line = "Kept the orchids awake through three winters.", reward = 8000, spot = Vector2(14.0, -12.8), shelf = Vector3(-3.85, 0.0, 16.5), yaw = 25.0, size = 1.10},
	{id = &"gh_chest", model = "treasure_chest", name = "Seed Vault Coffer", line = "Packed with heirloom bulbs and golden pollen.", reward = 11000, spot = Vector2(-14.0, -12.8), shelf = Vector3(3.15, 0.0, 16.5), yaw = 175.0, size = 0.82},
]

const SOLAR_PADS: Array[Vector2] = [
	Vector2(-8.5, 0.0),
	Vector2(8.5, 0.0),
	Vector2(0.0, -9.0),
	Vector2(0.0, 7.5),
]

## Raised botanical planter beds (x0, z0, width, depth).
const PLANTER_BEDS: Array[Rect2] = [
	Rect2(-11.0, 5.2, 4.4, 2.4),
	Rect2(6.6, 5.2, 4.4, 2.4),
	Rect2(-11.0, -7.6, 4.4, 2.4),
	Rect2(6.6, -7.6, 4.4, 2.4),
]

const OBSTACLES: Array[Vector3] = [
	Vector3(-15.2, 15.2, 0.70),   # SW conservatory lamp column
	Vector3(15.2, 15.2, 0.70),    # SE conservatory lamp column
	Vector3(-15.2, -15.2, 0.70),  # NW conservatory lamp column
	Vector3(15.2, -15.2, 0.70),   # NE conservatory lamp column
	Vector3(-3.0, 16.5, 0.45),    # shelf: copper can
	Vector3(2.2, 16.5, 0.55),     # shelf: terrarium
	Vector3(-3.85, 16.5, 0.45),   # shelf: sunlamp
	Vector3(3.15, 16.5, 0.50),    # shelf: seed vault
	Vector3(1.1, 16.5, 0.35),     # trophy pedestal
]

var vines: Dictionary[Vector2, Node3D] = {}
var active_pad := -1
var north_gate: MeshInstance3D
var _vine_work: Dictionary[Vector2, float] = {}
var _cleared_vines := 0
var _lawn: Lawn
var _time := 0.0
var _pad_mats: Array[StandardMaterial3D] = []
var _pad_lights: Array[OmniLight3D] = []
var _pad_sparks: Array[GPUParticles3D] = []
var _pad_glow: Array[float] = []
var _heirlooms: MultiMesh
var _heirloom_spots: Array[Transform3D] = []
var _heirloom_blue: MultiMesh
var _heirloom_blue_spots: Array[Transform3D] = []
var _hummingbirds: MultiMesh
var _hb_haunts: Array[Vector2] = []
var _hb_basis := Basis.IDENTITY
var _luna_moths: MultiMesh
var _moth_haunts: Array[Vector2] = []
var _moth_basis := Basis.IDENTITY

static var _vine_fern: Dictionary = {}
static var _vine_peri: Dictionary = {}
static var _vine_branch: Dictionary = {}
static var _vine_shrub: Dictionary = {}


static func _sd_box(p: Vector2, center: Vector2, half_extents: Vector2) -> float:
	var q := (p - center).abs() - half_extents
	return q.maxf(0.0).length() + minf(maxf(q.x, q.y), 0.0)


## Signed distance to cobblestone conservatory walkways (< 0 on stone). Keep in step with ground.gdshader.
static func walkway_sdf(p: Vector2) -> float:
	var ns := absf(p.x) - 1.10
	var ew := absf(p.y) - 1.10
	var plaza := p.length() - 2.75
	var d := minf(minf(ns, ew), plaza)
	for pad in SOLAR_PADS:
		d = minf(d, p.distance_to(pad) - (SOLAR_PAD_RADIUS + 0.18))
	return d


## Signed distance to raised planter beds (< 0 inside a planter box).
static func planter_sdf(p: Vector2) -> float:
	var best := INF
	for r in PLANTER_BEDS:
		best = minf(best, _sd_box(p, r.get_center(), r.size * 0.5))
	return best


static func is_on_walkway(p: Vector2) -> bool:
	return walkway_sdf(p) <= 0.0


static func is_planter(p: Vector2) -> bool:
	return planter_sdf(p) <= 0.0


## Returns the index of the solar pad the point is on, or -1 if none.
static func on_solar_pad(p: Vector2) -> int:
	for i in SOLAR_PADS.size():
		if p.distance_to(SOLAR_PADS[i]) <= SOLAR_PAD_RADIUS:
			return i
	return -1


static func battery_load(at: Vector2) -> float:
	if on_solar_pad(at) >= 0:
		return 0.0
	var base := 2.45
	return maxf(1.65, base - 0.16 * Game.levels[&"solar_canopy"])


static func required_passes(tough_byte: int) -> int:
	if tough_byte >= CANOPY_IVY_TOUGH: return 26
	if tough_byte >= TANGLE_TOUGH: return 18
	if tough_byte >= IVY_TOUGH: return 12
	return 1


static func field_growth(p: Vector2, n: float, tough: float, height: float) -> Vector2:
	var vine_band := smoothstep(-0.10, 0.52, n * 0.92 + 0.36 * absf(sin(p.x * 0.38 - p.y * 0.28)))
	var canopy_ivy := smoothstep(0.16, 0.68, n * 0.85 + 0.34 * cos(p.x * 0.32) * sin(p.y * 0.32))
	var quad_depth := smoothstep(3.0, HALF, p.length())
	tough = maxf(tough, clampf(0.64 + vine_band * 0.24 + canopy_ivy * 0.16 + quad_depth * 0.08, 0.0, 1.0))
	height += 0.22 * vine_band + 0.16 * canopy_ivy
	return Vector2(tough, height)


func setup(lawn: Lawn) -> void:
	_lawn = lawn
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_glasshouse()
	_build_planter_beds()
	_build_solar_pads()
	_build_corner_props()
	_build_vines(lawn)
	_build_restoration()
	_process(0.0)


func _pbr_mat(tex_id: String, tint := Color.WHITE, uv_scale := 0.55, normal_scale := 0.90, rough := 1.0, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var base := "res://assets/textures/%s/%s" % [tex_id, tex_id]
	m.albedo_color = tint
	m.albedo_texture = load(base + "_diff.jpg")
	m.normal_enabled = true
	m.normal_texture = load(base + "_nor.jpg")
	m.normal_scale = normal_scale
	var arm: Texture2D = load(base + "_arm.jpg")
	if arm:
		m.ao_enabled = true
		m.ao_texture = arm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness = rough
		m.roughness_texture = arm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic = metal
		m.metallic_texture = arm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	else:
		m.roughness = rough
		m.metallic = metal
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * uv_scale
	return m


func _iron_mat() -> StandardMaterial3D:
	return _pbr_mat("metal_plate_02", Color("324f45"), 0.75, 0.85, 0.72, 0.82)


func _brass_mat() -> StandardMaterial3D:
	return _pbr_mat("metal_plate_02", Color("d4a44c"), 1.10, 0.65, 0.52, 0.92)


func _glass_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.76, 0.94, 0.91, 0.11)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.06
	m.metallic = 0.08
	m.metallic_specular = 0.85
	m.clearcoat_enabled = true
	m.clearcoat = 0.65
	m.clearcoat_roughness = 0.06
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m


func _stone_mat(tint := Color("f0e7d8"), tex_id := "white_sandstone_blocks_02", uv_scale := 0.42) -> StandardMaterial3D:
	return _pbr_mat(tex_id, tint, uv_scale, 0.92, 0.96, 0.0)


func _soil_mat() -> StandardMaterial3D:
	return _pbr_mat("farm_soil", Color("b8a287"), 0.85, 1.0, 1.0, 0.0)


func _build_glasshouse() -> void:
	if DisplayServer.get_name() == "headless": return
	var iron := _iron_mat()
	var glass := _glass_mat()
	var plinth := _stone_mat(Color("f0e8da"), "white_sandstone_blocks_02", 0.42)
	var coping := _stone_mat(Color("e8decc"), "sandstone_blocks_05", 0.65)
	var edge := HALF + 0.35
	var wall_h := 3.6
	var plinth_h := 0.55

	# Perimeter conservatory walls (with south gate opening at |x| < 1.8 and removable north gate).
	for side in 4:
		var segments := 12
		var span := edge * 2.0
		var seg_len := span / segments
		for i in segments:
			var a := -edge + (i + 0.5) * seg_len
			if side == 2 and absf(a) < 1.8: continue
			if side == 0 and absf(a) < 1.8:
				if north_gate == null:
					north_gate = MeshInstance3D.new()
					var gmesh := BoxMesh.new()
					gmesh.size = Vector3(3.5, 1.35, 0.16)
					north_gate.mesh = gmesh
					north_gate.material_override = iron
					north_gate.position = Vector3(0.0, 0.68, -edge)
					add_child(north_gate)
				continue
			var pos: Vector3
			var rot_y := 0.0
			match side:
				0: pos = Vector3(a, 0.0, -edge); rot_y = 0.0
				1: pos = Vector3(edge, 0.0, a); rot_y = -PI * 0.5
				2: pos = Vector3(a, 0.0, edge); rot_y = PI
				_: pos = Vector3(-edge, 0.0, a); rot_y = PI * 0.5
			var base := MeshInstance3D.new()
			var bmesh := BoxMesh.new()
			bmesh.size = Vector3(seg_len, plinth_h, 0.34)
			base.mesh = bmesh
			base.material_override = plinth
			base.position = pos + Vector3.UP * (plinth_h * 0.5)
			base.rotation.y = rot_y
			add_child(base)

			var pane := MeshInstance3D.new()
			var pmesh := BoxMesh.new()
			pmesh.size = Vector3(seg_len - 0.14, wall_h - plinth_h, 0.05)
			pane.mesh = pmesh
			pane.material_override = glass
			pane.position = pos + Vector3.UP * (plinth_h + (wall_h - plinth_h) * 0.5)
			pane.rotation.y = rot_y
			pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(pane)

			var post := MeshInstance3D.new()
			var post_mesh := BoxMesh.new()
			post_mesh.size = Vector3(0.14, wall_h + 0.12, 0.18)
			post.mesh = post_mesh
			post.material_override = iron
			var offset := Vector3(seg_len * 0.5, (wall_h + 0.12) * 0.5, 0.0).rotated(Vector3.UP, rot_y)
			post.position = pos + offset
			post.rotation.y = rot_y
			add_child(post)

			var top_rail := MeshInstance3D.new()
			var rmesh := BoxMesh.new()
			rmesh.size = Vector3(seg_len, 0.14, 0.22)
			top_rail.mesh = rmesh
			top_rail.material_override = iron
			top_rail.position = pos + Vector3.UP * wall_h
			top_rail.rotation.y = rot_y
			add_child(top_rail)

	# Vaulted iron-and-glass conservatory arches spanning east-west across the grounds.
	var arch_zs := [-14.0, -7.0, 0.0, 7.0, 14.0]
	var arch_steps := 14
	for z: float in arch_zs:
		for s in arch_steps:
			var t0 := float(s) / arch_steps
			var t1 := float(s + 1) / arch_steps
			var x0 := lerpf(-edge, edge, t0)
			var x1 := lerpf(-edge, edge, t1)
			var y0 := wall_h + sin(t0 * PI) * 4.8
			var y1 := wall_h + sin(t1 * PI) * 4.8
			var p0 := Vector3(x0, y0, z)
			var p1 := Vector3(x1, y1, z)
			var seg_vec := p1 - p0
			var rib := MeshInstance3D.new()
			var rbox := BoxMesh.new()
			rbox.size = Vector3(seg_vec.length() + 0.08, 0.16, 0.18)
			rib.mesh = rbox
			rib.material_override = iron
			rib.position = (p0 + p1) * 0.5
			rib.rotation.z = atan2(seg_vec.y, seg_vec.x)
			add_child(rib)

	# Flanking sandstone conservatory entrance piers at south & north gates topped with CC0 urns.
	for gz: float in [-edge, edge]:
		for gx: float in [-1.88, 1.88]:
			var pier := MeshInstance3D.new()
			var pmesh := BoxMesh.new()
			pmesh.size = Vector3(0.56, 1.55, 0.56)
			pier.mesh = pmesh
			pier.material_override = plinth
			pier.position = Vector3(gx, 0.775, gz)
			add_child(pier)

			var cap := MeshInstance3D.new()
			var cmesh := BoxMesh.new()
			cmesh.size = Vector3(0.68, 0.12, 0.68)
			cap.mesh = cmesh
			cap.material_override = coping
			cap.position = Vector3(gx, 1.61, gz)
			add_child(cap)

			Props.spawn("antique_ceramic_vase_01", self, Vector3(gx, 1.67, gz), gx * 14.0 + gz, 1.35)

	# Central ridge beam and sunlit skylight ribbon along the conservatory apex.
	var ridge := MeshInstance3D.new()
	var ridge_mesh := BoxMesh.new()
	ridge_mesh.size = Vector3(0.24, 0.22, edge * 2.0)
	ridge.mesh = ridge_mesh
	ridge.material_override = iron
	ridge.position = Vector3(0.0, wall_h + 4.8, 0.0)
	add_child(ridge)

	for side: float in [-1.0, 1.0]:
		var sky_pane := MeshInstance3D.new()
		var sp_mesh := BoxMesh.new()
		sp_mesh.size = Vector3(6.5, 0.05, edge * 1.92)
		sky_pane.mesh = sp_mesh
		sky_pane.material_override = glass
		sky_pane.position = Vector3(side * 3.1, wall_h + 4.35, 0.0)
		sky_pane.rotation.z = -side * 0.24
		sky_pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sky_pane)


func _build_planter_beds() -> void:
	if DisplayServer.get_name() == "headless": return
	var stone := _stone_mat(Color("e8dcc8"), "sandstone_blocks_05", 0.55)
	var cap_mat := _iron_mat()
	var soil_mat := _soil_mat()
	var fern_part := Props.meshes("res://assets/models/fern_02/fern_02.gltf")[2]
	var bed_idx := 0
	for rect in PLANTER_BEDS:
		var c := rect.get_center()
		var wall := MeshInstance3D.new()
		var wmesh := BoxMesh.new()
		wmesh.size = Vector3(rect.size.x, 0.46, rect.size.y)
		wall.mesh = wmesh
		wall.material_override = stone
		wall.position = Vector3(c.x, 0.23, c.y)
		add_child(wall)

		var rim := MeshInstance3D.new()
		var rmesh := BoxMesh.new()
		rmesh.size = Vector3(rect.size.x + 0.14, 0.07, rect.size.y + 0.14)
		rim.mesh = rmesh
		rim.material_override = cap_mat
		rim.position = Vector3(c.x, 0.47, c.y)
		add_child(rim)

		var soil := MeshInstance3D.new()
		var smesh := BoxMesh.new()
		smesh.size = Vector3(rect.size.x - 0.24, 0.08, rect.size.y - 0.24)
		soil.mesh = smesh
		soil.material_override = soil_mat
		soil.position = Vector3(c.x, 0.48, c.y)
		add_child(soil)

		# Lush CC0 ferns & conservatory potted specimens nested inside each raised planter bed.
		for k in 3:
			var fx := lerpf(rect.position.x + 0.85, rect.end.x - 0.85, float(k) / 2.0)
			var fern := MeshInstance3D.new()
			fern.mesh = fern_part.mesh
			fern.transform = Transform3D(Basis(Vector3.UP, k * 2.1 + bed_idx * 0.9).scaled(Vector3.ONE * 1.25) * (fern_part.basis as Basis), Vector3(fx, 0.51, c.y))
			add_child(fern)
		var end_model := "potted_plant_01" if bed_idx % 2 == 0 else "potted_plant_02"
		Props.spawn(end_model, self, Vector3(rect.position.x + 0.52, 0.51, c.y - 0.42), bed_idx * 55.0 + 20.0, 0.92)
		Props.spawn("potted_plant_04", self, Vector3(rect.end.x - 0.52, 0.51, c.y + 0.42), bed_idx * 70.0 + 135.0, 0.88)
		Props.spawn("planter_pot_clay", self, Vector3(rect.end.x - 0.56, 0.51, c.y - 0.46), bed_idx * 40.0, 0.72)
		bed_idx += 1


func _build_solar_pads() -> void:
	_pad_mats.clear()
	_pad_lights.clear()
	_pad_sparks.clear()
	_pad_glow.clear()
	var headless := DisplayServer.get_name() == "headless"
	var bezel_mat := _brass_mat()

	for i in SOLAR_PADS.size():
		var p := SOLAR_PADS[i]
		_pad_glow.append(0.0)
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color("1f4f63")
		gmat.metallic = 0.35
		gmat.roughness = 0.14
		gmat.emission_enabled = true
		gmat.emission = Color("ffcb57")
		gmat.emission_energy_multiplier = 0.35
		_pad_mats.append(gmat)

		var light := OmniLight3D.new()
		light.position = Vector3(p.x, 0.45, p.y)
		light.light_color = Color("ffd36b")
		light.light_energy = 0.35
		light.omni_range = 3.8
		add_child(light)
		_pad_lights.append(light)

		if headless:
			_pad_sparks.append(null)
			continue

		var bezel := MeshInstance3D.new()
		var bmesh := CylinderMesh.new()
		bmesh.top_radius = SOLAR_PAD_RADIUS + 0.08
		bmesh.bottom_radius = SOLAR_PAD_RADIUS + 0.14
		bmesh.height = 0.045
		bmesh.radial_segments = 8
		bezel.mesh = bmesh
		bezel.material_override = bezel_mat
		bezel.position = Vector3(p.x, 0.022, p.y)
		add_child(bezel)

		var glass := MeshInstance3D.new()
		var dmesh := CylinderMesh.new()
		dmesh.top_radius = SOLAR_PAD_RADIUS - 0.06
		dmesh.bottom_radius = SOLAR_PAD_RADIUS - 0.06
		dmesh.height = 0.052
		dmesh.radial_segments = 8
		glass.mesh = dmesh
		glass.material_override = gmat
		glass.position = Vector3(p.x, 0.026, p.y)
		add_child(glass)

		# Inner solar grid crossbars for photovoltaic detail.
		for a in [0.0, PI * 0.5, PI * 0.25, -PI * 0.25]:
			var bar := MeshInstance3D.new()
			var bbar := BoxMesh.new()
			bbar.size = Vector3((SOLAR_PAD_RADIUS - 0.10) * 1.92, 0.015, 0.045)
			bar.mesh = bbar
			bar.material_override = bezel_mat
			bar.position = Vector3(p.x, 0.054, p.y)
			bar.rotation.y = a
			add_child(bar)

		var sparks := Effects.solar_motes()
		sparks.position = Vector3(p.x, 0.08, p.y)
		sparks.emitting = false
		add_child(sparks)
		_pad_sparks.append(sparks)


func _build_corner_props() -> void:
	if DisplayServer.get_name() == "headless": return
	var corners: Array[Vector2] = [Vector2(-15.2, 15.2), Vector2(15.2, 15.2), Vector2(-15.2, -15.2), Vector2(15.2, -15.2)]
	for i in corners.size():
		var corner := corners[i]
		Props.spawn("street_lamp_01", self, Vector3(corner.x, 0.0, corner.y), corner.x * 15.0 + corner.y, 0.72)
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(corner.x, 2.75, corner.y)
		lamp.light_color = Color("ffcf7a")
		lamp.light_energy = 1.10
		lamp.omni_range = 8.5
		add_child(lamp)
		# Cluster CC0 botanical pots & copper watering can tightly inside each corner lamp's obstacle footprint.
		var out_x := signf(corner.x)
		var out_z := signf(corner.y)
		var pot_model := "potted_plant_01" if i % 2 == 0 else "potted_plant_04"
		Props.spawn(pot_model, self, Vector3(corner.x + out_x * 0.34, 0.0, corner.y + out_z * 0.14), i * 85.0 + 15.0, 0.85)
		Props.spawn("planter_pot_clay", self, Vector3(corner.x + out_x * 0.12, 0.0, corner.y + out_z * 0.36), i * 60.0 + 30.0, 0.78)
		if i == 0 or i == 3:
			Props.spawn("watering_can_metal_01", self, Vector3(corner.x - out_x * 0.24, 0.0, corner.y + out_z * 0.26), i * 110.0 + 45.0, 0.92)


func _vine_clump() -> Node3D:
	var clump := Node3D.new()
	if DisplayServer.get_name() == "headless":
		return clump
	if _vine_fern.is_empty():
		_vine_fern = Props.meshes("res://assets/models/fern_02/fern_02.gltf")[3]
		_vine_peri = Props.meshes("res://assets/models/periwinkle_plant/periwinkle_plant.gltf")[0]
		_vine_branch = Props.meshes("res://assets/models/dry_branches_medium_01/dry_branches_medium_01.gltf")[0]
		_vine_shrub = Props.meshes("res://assets/models/shrub_03/shrub_03.gltf")[0]
	for i in 2:
		var fern := MeshInstance3D.new()
		fern.mesh = _vine_fern.mesh
		fern.transform = Transform3D(Basis(Vector3.UP, i * 1.65).scaled(Vector3(1.45, 1.35, 1.45)) * (_vine_fern.basis as Basis), Vector3.ZERO)
		clump.add_child(fern)
	var shrub := MeshInstance3D.new()
	shrub.mesh = _vine_shrub.mesh
	shrub.transform = Transform3D(Basis(Vector3.UP, 1.2).scaled(Vector3(1.35, 1.35, 1.35)) * (_vine_shrub.basis as Basis), Vector3(0.05, 0.0, -0.04))
	clump.add_child(shrub)
	var peri := MeshInstance3D.new()
	peri.mesh = _vine_peri.mesh
	peri.transform = Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3.ONE * 1.35) * (_vine_peri.basis as Basis), Vector3(0.0, 0.08, 0.0))
	clump.add_child(peri)
	var tangle := MeshInstance3D.new()
	tangle.mesh = _vine_branch.mesh
	tangle.transform = Transform3D(Basis(Vector3.UP, 2.2).scaled(Vector3.ONE * 0.52) * (_vine_branch.basis as Basis), Vector3(0.0, 0.06, 0.0))
	clump.add_child(tangle)
	return clump


func _build_vines(lawn: Lawn) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 143
	var spots: Array[Vector2] = []
	for attempt in 620:
		if spots.size() >= 46: break
		var p := Vector2(rng.randf_range(-HALF + 1.4, HALF - 1.4), rng.randf_range(-HALF + 1.4, HALF - 1.8))
		if walkway_sdf(p) < 0.75 or planter_sdf(p) < 0.85: continue
		if p.distance_to(DOCK) < 2.8: continue
		var ok := true
		for s in spots:
			if s.distance_to(p) < 2.1:
				ok = false
				break
		for o in OBSTACLES:
			if p.distance_to(Vector2(o.x, o.y)) < o.z + 0.9:
				ok = false
				break
		for f in FINDS:
			if p.distance_to(f.spot) < 1.5:
				ok = false
				break
		if not ok: continue
		spots.append(p)
		if lawn.is_uncut(p):
			var clump := _vine_clump()
			clump.position = Vector3(p.x, 0.0, p.y)
			clump.rotation.y = rng.randf() * TAU
			add_child(clump)
			vines[p] = clump
			_vine_work[p] = 0.0


## Smoothly slides around raised planter beds and handles tangled ivy vine clumps.
func collide(mower: Mower, at: Vector2, dt: float) -> Vector2:
	var eps := 0.08
	var margin := 0.34
	for _iter in 3:
		var d := planter_sdf(at) - margin
		if d >= 0.0: break
		var gx := planter_sdf(at + Vector2(eps, 0.0)) - planter_sdf(at - Vector2(eps, 0.0))
		var gz := planter_sdf(at + Vector2(0.0, eps)) - planter_sdf(at - Vector2(0.0, eps))
		var grad := Vector2(gx, gz)
		if grad.length_squared() <= 0.000001:
			at = mower.ground()
			break
		at += grad.normalized() * minf(-d + 0.002, 0.25)
	for center: Vector2 in vines.keys():
		var away := at - center
		if away.length_squared() >= IVY_CONTACT * IVY_CONTACT: continue
		var clump := vines[center]
		var shears := not mower.is_buddy and Game.levels[&"vine_shears"] > 0
		if shears:
			_clear_vine(center)
			mower.lawn.cut(center, 0.36, mower.forward(), Game.cut_power())
			_cleared_vines += 1
			return at
		if mower.active and mower.want.dot(away) < -0.05:
			var work: float = _vine_work.get(center, 0.0) + dt / IVY_CLEAR_SECONDS
			_vine_work[center] = work
			clump.scale.y = 1.0 - 0.52 * minf(work, 1.0)
			if work >= 1.0:
				_clear_vine(center)
				mower.lawn.cut(center, 0.32, mower.forward())
				_cleared_vines += 1
				return at
		return center + away.normalized() * IVY_CONTACT
	return at


func _clear_vine(p: Vector2) -> void:
	if not vines.has(p): return
	var clump := vines[p]
	vines.erase(p)
	_vine_work.erase(p)
	var t := create_tween()
	t.tween_property(clump, "position:y", 0.52, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(clump, "scale", Vector3.ZERO, 0.22)
	t.tween_callback(Effects.ivy_debris.bind(self, clump.position + Vector3.UP * 0.40))
	t.tween_callback(clump.queue_free)


func set_solar_active(pad_index: int, dt: float) -> void:
	active_pad = pad_index
	for i in SOLAR_PADS.size():
		var is_on := i == pad_index
		var target := 1.0 if is_on else 0.0
		_pad_glow[i] = lerpf(_pad_glow[i], target, 1.0 - exp(-dt * 8.0)) if dt > 0.0 else target
		var pulse := 1.0 + 0.22 * sin(_time * 7.5 + i) if is_on else 1.0
		if i < _pad_mats.size():
			_pad_mats[i].emission_energy_multiplier = lerpf(0.28, 1.85, _pad_glow[i]) * pulse
			_pad_mats[i].albedo_color = Color("1f4f63").lerp(Color("45929e"), _pad_glow[i])
		if i < _pad_lights.size():
			_pad_lights[i].light_energy = lerpf(0.30, 2.2, _pad_glow[i]) * pulse
		if i < _pad_sparks.size() and _pad_sparks[i] != null:
			_pad_sparks[i].emitting = is_on


func hint(mower: Mower) -> String:
	var at := mower.ground()
	if on_solar_pad(at) >= 0:
		return "Solar Canopy supercharging battery!" if Game.levels[&"solar_canopy"] > 0 else "Solar Pad recharging battery"
	for center in vines:
		if at.distance_squared_to(center) < 1.6:
			return "Vine Shears slicing tangled ivy" if Game.levels[&"vine_shears"] > 0 else "Tangled ivy vines · buy Vine Shears at dock"
	if _lawn and mower.fresh() > 0.05:
		var req := _lawn.required_passes_at(at)
		if req > Game.cut_power():
			if req >= 12:
				return "Dense conservatory ivy · upgrade Vine Shears"
			return "Tangled ivy · multi-pass overgrowth"
	return ""


func harvest(lawn: Lawn) -> int:
	var count := _cleared_vines
	_cleared_vines = 0
	for p: Vector2 in vines.keys():
		if lawn.is_uncut(p): continue
		_clear_vine(p)
		count += 1
	return count


func trophy() -> void:
	if DisplayServer.get_name() == "headless": return
	var base := Vector3(1.1, 0.0, 16.5)
	var plinth := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.30
	pm.bottom_radius = 0.35
	pm.height = 0.16
	pm.radial_segments = 18
	plinth.mesh = pm
	plinth.material_override = _stone_mat(Color("f4ebd8"), "sandstone_blocks_05", 1.15)
	plinth.position = base + Vector3.UP * 0.08
	add_child(plinth)

	var collar := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.25
	cm.bottom_radius = 0.27
	cm.height = 0.03
	cm.radial_segments = 18
	collar.mesh = cm
	collar.material_override = _brass_mat()
	collar.position = base + Vector3.UP * 0.175
	add_child(collar)

	Props.spawn("brass_vase_03", self, base + Vector3.UP * 0.19, 20.0, 2.1)
	var glow := Effects.glint()
	glow.position = base + Vector3.UP * 0.58
	add_child(glow)


# ---------------------------------------------------------------- heirloom restoration & wildlife

func _build_restoration() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 211
	var bloom_mesh: Mesh = ArrayMesh.new()
	var bloom_basis := Basis.IDENTITY
	var blue_mesh: Mesh = ArrayMesh.new()
	var blue_basis := Basis.IDENTITY
	var hb_mesh: Mesh = ArrayMesh.new()
	var moth_mesh: Mesh = ArrayMesh.new()
	if DisplayServer.get_name() != "headless":
		var bp := Props.meshes("res://assets/models/flower_gazania/flower_gazania.gltf")[4]
		bloom_mesh = bp.mesh
		bloom_basis = (bp.basis as Basis).scaled(Vector3.ONE * 1.40)
		var hp := Props.meshes("res://assets/models/flower_heliophila/flower_heliophila.gltf")[1]
		blue_mesh = hp.mesh
		blue_basis = (hp.basis as Basis).scaled(Vector3.ONE * 1.12)
		var sp := Props.meshes("res://assets/models/songbird/songbird.glb")[0]
		hb_mesh = sp.mesh
		var hb_scale := 0.11 / maxf((sp.size as Vector3).y, 0.05)
		_hb_basis = (sp.basis as Basis).scaled(Vector3.ONE * hb_scale)
		var mp := Props.meshes("res://assets/models/butterfly/butterfly.glb")[0]
		moth_mesh = mp.mesh
		_moth_basis = (mp.basis as Basis).scaled(Vector3.ONE * 4.0)

	# Heirloom CC0 blooms (gazania + heliophila) inside the 4 raised planter beds and bordering the central plaza.
	for rect in PLANTER_BEDS:
		for i in 14:
			var bx := rng.randf_range(rect.position.x + 0.55, rect.end.x - 0.55)
			var bz := rng.randf_range(rect.position.y + 0.38, rect.end.y - 0.38)
			var s := rng.randf_range(0.85, 1.35)
			var yaw := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
			if i % 2 == 0:
				_heirloom_spots.append(Transform3D(yaw * bloom_basis, Vector3(bx, 0.51, bz)))
			else:
				_heirloom_blue_spots.append(Transform3D(yaw * blue_basis, Vector3(bx, 0.51, bz)))
	for i in 16:
		var a := i * TAU / 16.0
		var p := Vector2.from_angle(a) * 3.15
		if absf(p.x) < 1.25 or absf(p.y) < 1.25: continue
		var yaw := Basis(Vector3.UP, a).scaled(Vector3.ONE * rng.randf_range(0.9, 1.25))
		if i % 2 == 0:
			_heirloom_spots.append(Transform3D(yaw * bloom_basis, Vector3(p.x, 0.02, p.y)))
		else:
			_heirloom_blue_spots.append(Transform3D(yaw * blue_basis, Vector3(p.x, 0.02, p.y)))

	_hb_haunts.assign([
		Vector2(-8.8, 6.4), Vector2(8.8, 6.4), Vector2(-8.8, -6.4), Vector2(8.8, -6.4),
		Vector2(-3.2, 3.2), Vector2(3.2, 3.2), Vector2(-3.2, -3.2), Vector2(3.2, -3.2),
		Vector2(-12.0, 0.0), Vector2(12.0, 0.0),
	])
	_moth_haunts.assign([
		Vector2(-5.0, -4.0), Vector2(5.0, -4.0), Vector2(-5.0, 4.0), Vector2(5.0, 4.0),
		Vector2(0.0, -11.0), Vector2(0.0, 9.5), Vector2(-11.5, -10.5), Vector2(11.5, -10.5),
		Vector2(-11.5, 10.5), Vector2(11.5, 10.5),
	])
	_heirlooms = _batch(bloom_mesh, _heirloom_spots.size())
	_heirloom_blue = _batch(blue_mesh, _heirloom_blue_spots.size())
	_hummingbirds = _batch(hb_mesh, _hb_haunts.size())
	_luna_moths = _batch(moth_mesh, _moth_haunts.size())


func _process(dt: float) -> void:
	if not _lawn: return
	_time += dt
	var p := _lawn.progress()
	var frac := clampf(remap(p, 0.05, Game.GOAL, 0.0, 1.0), 0.0, 1.0)
	var bloom_count := floori(_heirloom_spots.size() * frac)
	_heirlooms.visible_instance_count = bloom_count
	for i in bloom_count:
		var xf := _heirloom_spots[i]
		var sway := 1.0 + 0.03 * sin(_time * 2.2 + i)
		_heirlooms.set_instance_transform(i, xf.scaled_local(Vector3(sway, 1.0, sway)))

	var blue_count := floori(_heirloom_blue_spots.size() * frac)
	_heirloom_blue.visible_instance_count = blue_count
	for i in blue_count:
		var xf := _heirloom_blue_spots[i]
		var sway := 1.0 + 0.03 * sin(_time * 1.9 + i * 1.3)
		_heirloom_blue.set_instance_transform(i, xf.scaled_local(Vector3(sway, 1.0, sway)))

	var hb_count := 0
	if p >= 0.08:
		hb_count = floori(remap(minf(p, Game.GOAL), 0.08, Game.GOAL, 2, _hb_haunts.size()))
	_hummingbirds.visible_instance_count = hb_count
	for i in hb_count:
		var t := _time * (2.6 + i * 0.09) + i * 4.1
		var c := _hb_haunts[i]
		var hover := 0.08 * sin(t * 6.5)
		var at := Vector3(c.x + 1.35 * sin(t * 0.7), 1.15 + hover, c.y + 0.95 * cos(t * 0.9))
		var heading := Basis(Vector3.UP, atan2(-1.35 * 0.7 * cos(t * 0.7), 0.95 * 0.9 * sin(t * 0.9)))
		_hummingbirds.set_instance_transform(i, Transform3D(heading * _hb_basis, at))

	var moth_count := 0
	if p >= 0.14:
		moth_count = floori(remap(minf(p, Game.GOAL), 0.14, Game.GOAL, 2, _moth_haunts.size()))
	_luna_moths.visible_instance_count = moth_count
	for i in moth_count:
		var t := _time * (0.85 + i * 0.05) + i * 3.3
		var c := _moth_haunts[i]
		var at := Vector3(c.x + 1.9 * sin(t), 1.95 + 0.42 * sin(t * 2.1), c.y + 1.35 * sin(t * 2.0) * 0.65)
		var heading := Basis(Vector3.UP, atan2(-1.9 * cos(t), -1.35 * 1.3 * cos(t * 2.0)))
		var wing := Basis(Vector3.FORWARD, 0.42 * sin(t * 14.0))
		_luna_moths.set_instance_transform(i, Transform3D(heading * wing * _moth_basis, at))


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
