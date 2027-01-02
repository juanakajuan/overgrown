class_name Garden
extends Node3D
## The set: light, air, trees, fence, furniture, and the lost things in the grass.

const TREE := "res://assets/models/tree/tree.glb"
const SUN_YAW := -142.0     ## light falls from the north-west, toward the camera
const SUN_PITCH := -23.0

## spot: where it is lost. shelf: where it ends up once found.
const TREASURES: Array[Dictionary] = [
	{id = &"gnome", model = "garden_gnome", name = "Gerald", line = "He has been guarding this lawn for years. Badly.", reward = 60, spot = Vector2(-1.2, 4.9), shelf = Vector3(-1.45, 0.0, 10.5), yaw = 15.0, size = 1.0},
	{id = &"duck", model = "rubber_duck_toy", name = "Captain Quack", line = "A long way from any bath.", reward = 90, spot = Vector2(-4.4, 5.2), shelf = Vector3(-6.75, 0.70, 1.45), yaw = 40.0, size = 1.0},
	{id = &"boombox", model = "boombox", name = "The Boombox", line = "Still has batteries. Still has taste.", reward = 150, spot = Vector2(-2.6, 0.2), shelf = Vector3(-7.25, 0.70, 2.15), yaw = 62.0, size = 1.0},
	{id = &"can", model = "watering_can_metal_01", name = "Leaky Can", line = "Ironically, this caused the whole situation.", reward = 150, spot = Vector2(7.6, 0.6), shelf = Vector3(-7.15, 0.70, 2.95), yaw = 120.0, size = 1.3},
	{id = &"ball", model = "dirty_football", name = "Next Door's Ball", line = "They stopped asking for it in spring.", reward = 200, spot = Vector2(9.2, -3.4), shelf = Vector3(-5.6, 0.0, 3.9), yaw = 0.0, size = 1.15},
	{id = &"cat", model = "concrete_cat_statue", name = "Concrete Cat", line = "Unimpressed by your work so far.", reward = 275, spot = Vector2(-9.6, -3.4), shelf = Vector3(-6.55, 0.70, 2.55), yaw = 75.0, size = 1.25},
	{id = &"chest", model = "treasure_chest", name = "An Actual Treasure Chest", line = "In a garden this size? Sure.", reward = 750, spot = Vector2(1.0, -9.6), shelf = Vector3(1.75, 0.0, 10.6), yaw = 200.0, size = 0.72},
]

var orchard: Orchard
var pond: Pond
var greenhouse: Greenhouse
var vineyard: Vineyard
var estate: GrandEstate
var gate: MeshInstance3D
var environment: Environment
var sun: DirectionalLight3D
var sky_sun_yaw := 0.0
var _lost: Dictionary[StringName, Dictionary] = {}   ## id -> {node, glint, def}
var _lamp: OmniLight3D
var _blossom: ShaderMaterial
static var _outer_tree_meshes: Dictionary[String, ArrayMesh] = {}
static var _sun_yaw_cache: Dictionary[String, float] = {}


static func treasures() -> Array[Dictionary]:
	if Game.is_estate(): return GrandEstate.FINDS
	if Game.is_vineyard(): return Vineyard.FINDS
	if Game.is_greenhouse(): return Greenhouse.FINDS
	if Game.is_pond(): return Pond.FINDS
	return Orchard.FINDS if Game.orchard else TREASURES


func setup(lawn: Lawn) -> void:
	var headless := DisplayServer.get_name() == "headless"
	if not headless: _build_light(lawn)
	_build_fence(lawn)
	_build_trees(lawn)
	_build_props(lawn.dock, lawn.is_zen())
	var restoration := GardenRestoration.new()
	add_child(restoration)
	restoration.setup(lawn)
	Settings.changed.connect(_on_setting_changed)
	if lawn.is_zen(): return
	for t in treasures():
		var node: Node3D
		if headless:
			node = Node3D.new()
			add_child(node)
		else:
			node = Props.spawn(t.model, self, Vector3.ZERO, t.yaw, t.size)
		if t.id in Game.found:
			node.position = t.shelf
			continue
		node.position = Vector3(t.spot.x, -0.04, t.spot.y)
		node.rotation = Vector3(deg_to_rad(68 if t.id == &"gnome" else 14), deg_to_rad(t.yaw + 70), 0.25)
		var g := Effects.glint()
		g.position = Vector3(t.spot.x, 0.42, t.spot.y)
		add_child(g)
		_lost[t.id] = {node = node, glint = g, def = t}


## Anything whose grass is gone counts as found. Returns the newly found definitions.
func reveal(lawn: Lawn) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in _lost.keys():
		var def: Dictionary = _lost[id].def
		var open := 0
		for i in 6:
			if not lawn.is_uncut(def.spot + Vector2.from_angle(i * TAU / 6) * 0.17): open += 1
		if open < 4: continue
		out.append(def)
		_celebrate(_lost[id])
		_lost.erase(id)
	return out


func _celebrate(entry: Dictionary) -> void:
	var node: Node3D = entry.node
	var def: Dictionary = entry.def
	(entry.glint as GPUParticles3D).emitting = false
	Effects.burst(self, node.position + Vector3.UP * 0.3, Color(1.0, 0.78, 0.32), true)
	var size: Vector3 = node.scale
	var up := node.position + Vector3.UP * 0.85
	var t := create_tween()
	t.set_parallel()
	t.tween_property(node, "position", up, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(node, "rotation", Vector3(0, TAU + 0.15, 0), 1.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.chain().tween_property(node, "scale", size * 0.01, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(func() -> void:
		Effects.burst(self, node.position, Color(1.0, 0.85, 0.5), true)
		node.position = def.shelf
		node.rotation = Vector3(0, deg_to_rad(def.yaw), 0))
	t.chain().tween_property(node, "scale", size, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build_light(lawn: Lawn) -> void:
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(SUN_PITCH, SUN_YAW, 0)
	sun.light_color = Color(1.0, 0.76, 0.47)
	sun.light_energy = 2.7
	sun.light_angular_distance = 0.6
	sun.light_volumetric_fog_energy = 1.4
	sun.shadow_enabled = bool(Settings.get_value(&"shadows"))
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 0.6
	sun.shadow_blur = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 24.0 * lawn.half / Lawn.HALF
	sun.directional_shadow_split_1 = 0.30
	sun.directional_shadow_blend_splits = int(Settings.get_value(&"shadow_quality")) == 3
	add_child(sun)

	var e := Environment.new()
	environment = e
	var sky := Sky.new()
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = load("res://assets/hdri/belfast_sunset_puresky.hdr")
	sky.sky_material = pano
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	sky_sun_yaw = _panorama_sun_yaw(pano.panorama)
	e.sky_rotation.y = deg_to_rad(SUN_YAW - sky_sun_yaw)
	e.background_energy_multiplier = 0.6
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 1.5
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.32
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Color(1.0, 0.74, 0.42)
	e.fog_light_energy = 0.48
	e.fog_depth_begin = 13
	e.fog_depth_end = 72
	e.fog_density = 0.88
	e.fog_sky_affect = 0.1
	e.fog_sun_scatter = 0.30
	e.glow_enabled = bool(Settings.get_value(&"sunlight"))
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	e.glow_intensity = 0.19
	e.glow_hdr_threshold = 1.35
	e.glow_hdr_scale = 0.65
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.08
	e.adjustment_saturation = 1.18
	var w := WorldEnvironment.new()
	w.environment = e
	add_child(w)


## Yaw a DirectionalLight3D would need to match the brightest spot of the panorama.
func _panorama_sun_yaw(tex: Texture2D) -> float:
	var key := tex.resource_path
	if _sun_yaw_cache.has(key): return _sun_yaw_cache[key]
	var img := tex.get_image()
	if img.is_compressed(): img.decompress()
	img.resize(128, 64, Image.INTERPOLATE_BILINEAR)
	var best := -1.0
	var bx := 0
	for y in 40:
		for x in 128:
			var l := img.get_pixel(x, y).get_luminance()
			if l > best:
				best = l
				bx = x
	# panorama centre looks down -Z; the light must point away from the sun
	var yaw := 180.0 - (bx + 0.5) / 128.0 * 360.0 + 180.0
	if not key.is_empty(): _sun_yaw_cache[key] = yaw
	return yaw


func _build_fence(lawn: Lawn) -> void:
	if Game.is_estate():
		return
	if Game.is_greenhouse():
		if DisplayServer.get_name() == "headless":
			gate = MeshInstance3D.new()
			add_child(gate)
		return
	var has_north_gate := Game.lawn_id in ["front", "orchard", "pond"]
	if DisplayServer.get_name() == "headless":
		if has_north_gate:
			gate = MeshInstance3D.new()
			add_child(gate)
		return
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/fence.gdshader")
	for k in {wood_d = "diff", wood_n = "nor", wood_r = "arm"}:
		var suffix: String = {wood_d = "diff", wood_n = "nor", wood_r = "arm"}[k]
		mat.set_shader_parameter(k, load("res://assets/textures/weathered_planks/weathered_planks_%s.jpg" % suffix))
	var n := NoiseTexture2D.new()
	n.seamless = true
	n.generate_mipmaps = true
	var noise := FastNoiseLite.new()
	noise.frequency = 0.014
	n.noise = noise
	mat.set_shader_parameter(&"noise_tex", n)
	var mesh: Mesh = Props.meshes("res://assets/models/fence/fence.glb")[0].mesh
	var spots: Array[Transform3D] = []
	var edge := lawn.half + 0.25
	var panels := int(lawn.half)
	var has_south_opening := Game.lawn_id in ["orchard", "pond", "vineyard"]
	for i in panels:
		var a := -lawn.half + i * 2.0 + 1.0
		if not has_north_gate or not Lawn.at_gate(a):
			spots.append(Transform3D(Basis.IDENTITY, Vector3(a, 0, -edge)))
		elif gate == null:
			gate = MeshInstance3D.new()
			gate.mesh = mesh
			gate.material_override = mat
			gate.position = Vector3(a, 0, -edge)
			add_child(gate)
		else:
			var extra := MeshInstance3D.new()
			extra.mesh = mesh
			extra.material_override = mat
			extra.position = Vector3(a - gate.position.x, 0, 0)
			gate.add_child(extra)
		if not has_south_opening or not Lawn.at_gate(a):
			spots.append(Transform3D(Basis(Vector3.UP, PI), Vector3(a, 0, edge)))
		spots.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-edge, 0, a)))
		spots.append(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(edge, 0, a)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size(): mm.set_instance_transform(i, spots[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	add_child(node)


## Keep 1 of every `stride` triangle pairs for distant trees blurred by fog and DOF.
func _thin_mesh(src: Mesh, stride: int) -> ArrayMesh:
	var key := "%d:%d" % [src.get_instance_id(), stride]
	if _outer_tree_meshes.has(key):
		return _outer_tree_meshes[key]
	var dst := ArrayMesh.new()
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if idx.size() >= stride * 6:
			var kept := PackedInt32Array()
			var pairs := idx.size() / 6
			kept.resize((pairs / stride + 1) * 6)
			var w := 0
			for p in range(0, pairs, stride):
				var o := p * 6
				kept[w] = idx[o]; kept[w + 1] = idx[o + 1]; kept[w + 2] = idx[o + 2]
				kept[w + 3] = idx[o + 3]; kept[w + 4] = idx[o + 4]; kept[w + 5] = idx[o + 5]
				w += 6
			kept.resize(w)
			arrays[Mesh.ARRAY_INDEX] = kept
		dst.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		dst.surface_set_material(s, src.surface_get_material(s))
	_outer_tree_meshes[key] = dst
	return dst


## Swap the leaf material for lilac blossom.
func _tree(at: Vector3, yaw: float, size: float, shadows: bool) -> Node3D:
	var node := Props.place(TREE, self, at, yaw, size)
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if not shadows:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var is_leaves := false
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null or not "leaves" in src.resource_name: continue
			is_leaves = true
			if _blossom == null:
				_blossom = ShaderMaterial.new()
				_blossom.shader = preload("res://shaders/blossom.gdshader")
				_blossom.set_shader_parameter(&"leaf_tex", src.albedo_texture)
				var n := NoiseTexture2D.new()
				n.seamless = true
				n.noise = FastNoiseLite.new()
				_blossom.set_shader_parameter(&"noise_tex", n)
			if not shadows:
				m.mesh = _thin_mesh(m.mesh, 5)
			m.set_surface_override_material(i, _blossom)
		if not shadows and not is_leaves:
			m.mesh = _thin_mesh(m.mesh, 3)
	return node


func _build_trees(lawn: Lawn) -> void:
	var headless := DisplayServer.get_name() == "headless"
	if lawn.is_zen():
		ZenMode.build_props(self, lawn)
		if headless: return
	elif Game.is_estate():
		estate = GrandEstate.new()
		add_child(estate)
		estate.setup(lawn)
		lawn.estate = estate
		if headless: return
	elif Game.is_vineyard():
		vineyard = Vineyard.new()
		add_child(vineyard)
		vineyard.setup(lawn)
		lawn.vineyard = vineyard
		if headless: return
	elif Game.is_greenhouse():
		greenhouse = Greenhouse.new()
		add_child(greenhouse)
		greenhouse.setup(lawn)
		lawn.greenhouse = greenhouse
		if greenhouse.north_gate:
			gate = greenhouse.north_gate
		if headless: return
	elif Game.is_pond():
		pond = Pond.new()
		add_child(pond)
		pond.setup(lawn)
		lawn.pond = pond
		if headless: return
		for p in Pond.TREES:
			var tree := _tree(Vector3(p.x, 0, p.y), p.x * 31 + p.y, 0.34, true)
			tree.scale.y = 0.42
		_blossom.set_shader_parameter(&"shade", Color("1f4d35"))
		_blossom.set_shader_parameter(&"petal", Color("6eb863"))
	elif Game.orchard:
		orchard = Orchard.new()
		add_child(orchard)
		for p in Lawn.FRUIT_TREES:
			var tree: Node3D
			if headless:
				tree = Node3D.new()
				tree.position = Vector3(p.x, 0, p.y)
				add_child(tree)
			else:
				tree = _tree(Vector3(p.x, 0, p.y), p.x * 42 + p.y, 0.2, true)
				tree.scale.y = 0.29
			orchard.plant(tree, lawn)
		if headless: return
		_blossom.set_shader_parameter(&"shade", Color("365521"))
		_blossom.set_shader_parameter(&"petal", Color("a6bd39"))
	else:
		if headless: return
		_tree(Vector3(6.4, 0, -6.2), 20, 0.42, true)
		var petals := Effects.falling_petals()
		petals.position = Vector3(6.4, 3.4, -6.2)
		add_child(petals)
	var scale_out := lawn.half / Lawn.HALF
	for t: Array in [[-15.5, -10.5, 140, 0.55], [-7.5, -19, 80, 0.62], [3.5, -21, 200, 0.55], [14.5, -17, 300, 0.66], [17.5, -4, 45, 0.50], [-18.5, 2.5, 250, 0.52], [-9.0, 23.0, 120, 0.6], [6.5, 24.5, 10, 0.66], [19.0, 14.0, 170, 0.6], [-19.0, 15.0, 60, 0.62]]:
		_tree(Vector3(t[0] * scale_out, 0, t[1] * scale_out), t[2], t[3], false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var shrub_parts := Props.meshes("res://assets/models/shrub_02/shrub_02.gltf")
	var far_lists: Array[Array] = []
	var near_lists: Array[Array] = []
	for p in shrub_parts:
		far_lists.append([])
		near_lists.append([])
	var far_count := int(round(30 * scale_out))
	for i in far_count:       # taller hedge well behind the camera, so looking back is not a void
		var part := i % shrub_parts.size()
		var p := shrub_parts[part]
		var at := Vector3((-16.0 * scale_out) + i * 1.12, 0, lawn.half + 6.2 + rng.randf() * 1.6)
		var b := Basis(Vector3.UP, deg_to_rad(rng.randf() * 360)).scaled(Vector3.ONE * rng.randf_range(1.4, 2.2)) * (p.basis as Basis)
		far_lists[part].append(Transform3D(b, at))
	var near_count := int(round(46 * scale_out))
	for i in near_count:       # hedge line outside the fence
		var side := i % 3
		var a := rng.randf_range(-lawn.half - 2.5, lawn.half + 1.0)
		var out := lawn.half + rng.randf_range(1.1, 2.6)
		var at := Vector3(a, 0, -out) if side == 0 else Vector3(-out if side == 1 else out, 0, a)
		if side == 0 and Game.lawn_id in ["front", "orchard", "pond"] and absf(a - Lawn.path_x(-out)) < 1.5: continue
		var part := rng.randi() % shrub_parts.size()
		var p := shrub_parts[part]
		var b := Basis(Vector3.UP, deg_to_rad(rng.randf() * 360)).scaled(Vector3.ONE * rng.randf_range(0.85, 1.5)) * (p.basis as Basis)
		near_lists[part].append(Transform3D(b, at))
	for lists_idx in 2:
		var lists: Array[Array] = far_lists if lists_idx == 0 else near_lists
		for part in shrub_parts.size():
			if lists[part].is_empty(): continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = shrub_parts[part].mesh
			mm.instance_count = lists[part].size()
			for i in lists[part].size(): mm.set_instance_transform(i, lists[part][i])
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)


func _front_props() -> void:
	Props.spawn("wooden_picnic_table", self, Vector3(-7.05, 0, 2.1), 32)
	Props.spawn_part("rock_moss_set_01", 3, self, Vector3(-7.8, -0.22, -7.4), 30, 0.72)
	Props.spawn_part("rock_moss_set_01", 2, self, Vector3(-9.9, -0.2, 11.2), 100, 0.5)
	Props.spawn("tree_stump_01", self, Vector3(8.6, -0.03, 4.4), 50, 0.9)
	Props.spawn("wine_barrel_01", self, Vector3(10.7, 0, 9.6), 0, 1.0)
	Props.spawn("wooden_bucket_02", self, Vector3(11.2, 0, 8.6), 40, 0.8)
	Props.spawn("wooden_lantern_01", self, Vector3(10.7, 0.87, 9.6), 210)
	Props.spawn("street_lamp_01", self, Vector3(3.1, 0, 11.0), 200, 0.72)
	Props.spawn("planter_box_01", self, Vector3(-3.4, 0, 11.4), 5)
	var shelf_light := OmniLight3D.new()
	shelf_light.position = Vector3(10.7, 1.05, 9.6)
	shelf_light.light_color = Color(1.0, 0.62, 0.28)
	shelf_light.light_energy = 1.2
	shelf_light.omni_range = 2.6
	add_child(shelf_light)


func _build_props(dock: Vector2, is_zen := false) -> void:
	if DisplayServer.get_name() != "headless":
		if Game.lawn_id == "front" and not is_zen: _front_props()
		Props.place("res://assets/models/mower/dock.glb", self, Vector3(dock.x, 0, dock.y))
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(dock.x, 0.26, dock.y + 0.18)
	_lamp.light_color = Color(1.0, 0.66, 0.32)
	_lamp.light_energy = 0.2
	_lamp.omni_range = 1.6
	add_child(_lamp)


func dock_glow(on: bool) -> void:
	create_tween().tween_property(_lamp, "light_energy", 0.45 if on else 0.2, 0.8)


func _on_setting_changed(key: StringName, value: Variant) -> void:
	if key == &"shadows" and sun:
		sun.shadow_enabled = bool(value)
	if key == &"shadow_quality" and sun:
		sun.directional_shadow_blend_splits = int(value) == 3
	if key == &"sunlight" and environment:
		environment.glow_enabled = bool(value)
