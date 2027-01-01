class_name Cosmetics
extends RefCounted
## Mower visual customization: paint jobs, decals, headlights, and antenna toppers.
## Pure state + catalog + modular 3D and dock-shop UI builders so core scripts stay thin.

const SLOTS: Array[StringName] = [&"paint", &"decal", &"headlight", &"topper"]

const SLOT_NAMES: Dictionary[StringName, String] = {
	&"paint": "Paint",
	&"decal": "Decals",
	&"headlight": "Headlights",
	&"topper": "Topper",
}

const DEFAULTS: Dictionary[StringName, StringName] = {
	&"paint": &"classic_cream",
	&"decal": &"none",
	&"headlight": &"standard",
	&"topper": &"none",
}

const CATALOG: Dictionary[StringName, Dictionary] = {
	&"paint": {
		&"classic_cream": {
			name = "Classic Cream",
			desc = "Original cream & coral finish",
			swatch = Color("dfd0b0"),
			tint = Color(1.0, 1.0, 1.0),
			accent = Color("e9532a"),
			metallic = 0.0,
			roughness = -1.0,
			unlock = "default",
		},
		&"meadow_sage": {
			name = "Meadow Sage",
			desc = "Fresh garden green enamel",
			swatch = Color("76b568"),
			tint = Color(0.62, 0.88, 0.58),
			accent = Color("3f7a38"),
			metallic = 0.0,
			roughness = -1.0,
			unlock = "coins",
			cost = 250,
		},
		&"orchard_red": {
			name = "Orchard Red",
			desc = "Barn-red coat for orchard runs",
			swatch = Color("d84937"),
			tint = Color(1.0, 0.42, 0.36),
			accent = Color("f4d35e"),
			metallic = 0.05,
			roughness = -1.0,
			unlock = "orchard",
		},
		&"pond_teal": {
			name = "Pond Teal",
			desc = "Waterproof marsh-teal shell",
			swatch = Color("3ab5aa"),
			tint = Color(0.42, 0.88, 0.86),
			accent = Color("e9f7ef"),
			metallic = 0.08,
			roughness = -1.0,
			unlock = "pond",
		},
		&"midnight_gold": {
			name = "Midnight Gold",
			desc = "Obsidian sheen with gilded trim",
			swatch = Color("2b3248"),
			tint = Color(0.24, 0.28, 0.42),
			accent = Color("ffb838"),
			metallic = 0.34,
			roughness = 0.28,
			gold_trim = true,
			unlock = "season2",
		},
	},
	&"decal": {
		&"none": {
			name = "None",
			desc = "Clean factory finish",
			swatch = Color("d7ccb6"),
			unlock = "default",
		},
		&"racing_stripe": {
			name = "Racing Stripe",
			desc = "Twin rally stripes over the hood",
			swatch = Color("f4f1e6"),
			primary = Color("faf6ec"),
			secondary = Color("e2592e"),
			unlock = "coins",
			cost = 180,
		},
		&"daisy_trim": {
			name = "Daisy Trim",
			desc = "Hand-painted daisies on the shell",
			swatch = Color("fff3c4"),
			primary = Color("fffdf6"),
			secondary = Color("f4b938"),
			unlock = "treasures",
			need = 2,
		},
		&"golden_leaf": {
			name = "Golden Leaf",
			desc = "Gilded botanical crest & trim",
			swatch = Color("f2be42"),
			primary = Color("ffc847"),
			secondary = Color("6fa838"),
			unlock = "seeds",
			cost = 1,
		},
	},
	&"headlight": {
		&"standard": {
			name = "Standard",
			desc = "Built-in amber visor glow",
			swatch = Color("ff9e3d"),
			light_color = Color(1.0, 0.62, 0.24),
			energy = 0.7,
			range_m = 3.2,
			angle = 38.0,
			unlock = "default",
		},
		&"warm_lantern": {
			name = "Warm Lantern",
			desc = "Twin brass lanterns with warm glow",
			swatch = Color("ffb94c"),
			light_color = Color(1.0, 0.78, 0.36),
			energy = 1.05,
			range_m = 4.0,
			angle = 44.0,
			unlock = "coins",
			cost = 320,
		},
		&"twin_rally": {
			name = "Twin Rally",
			desc = "Chrome rally bar with high-beam pods",
			swatch = Color("d8f2ff"),
			light_color = Color(0.88, 0.96, 1.0),
			energy = 1.35,
			range_m = 4.8,
			angle = 48.0,
			unlock = "treasures",
			need = 4,
		},
	},
	&"topper": {
		&"none": {
			name = "None",
			desc = "Classic coral antenna tip",
			swatch = Color("e9532a"),
			unlock = "default",
		},
		&"sprout_leaf": {
			name = "Sprout Leaf",
			desc = "Springy twin-leaf seedling",
			swatch = Color("70bd42"),
			unlock = "coins",
			cost = 150,
		},
		&"tiny_flag": {
			name = "Tiny Flag",
			desc = "Cheerful garden pennant",
			swatch = Color("e2592e"),
			unlock = "treasures",
			need = 1,
		},
		&"golden_apple": {
			name = "Golden Apple",
			desc = "Polished orchard trophy topper",
			swatch = Color("ffd052"),
			unlock = "orchard",
		},
	},
}

# Analytic shell parameters matching tools/build_mower.py (Blender +Y -> Godot -Z, +Z -> +Y)
const SHELL_A := 0.185
const SHELL_B := 0.30
const SHELL_H := 0.150
const SHELL_Z0 := 0.098
const SHELL_N := 3.3
const SHELL_P := 2.7

var equipped: Dictionary[StringName, StringName] = {}
var purchased: Array[StringName] = []
var earned_milestones: Array[StringName] = []
var unlock_all := false


func _init() -> void:
	reset()


func reset() -> void:
	equipped.clear()
	for slot in SLOTS:
		equipped[slot] = DEFAULTS[slot]
	purchased.clear()
	earned_milestones.clear()
	unlock_all = false


func slot_ids(slot: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	if not CATALOG.has(slot): return out
	for id: StringName in CATALOG[slot]:
		out.append(id)
	return out


func item_info(slot: StringName, id: StringName) -> Dictionary:
	if not CATALOG.has(slot): return {}
	return CATALOG[slot].get(id, {})


func equipped_id(slot: StringName) -> StringName:
	return equipped.get(slot, DEFAULTS.get(slot, &""))


func _key(slot: StringName, id: StringName) -> StringName:
	return StringName("%s:%s" % [String(slot), String(id)])


func _milestone_met(info: Dictionary) -> bool:
	match str(info.get("unlock", "default")):
		"default": return true
		"orchard": return Game.orchard_unlocked or Game.is_lawn_unlocked("orchard")
		"pond": return Game.pond_unlocked or Game.is_lawn_unlocked("pond")
		"season2": return Game.prestige.season >= 2
		"treasures": return Game.found.size() >= int(info.get("need", 1))
		_: return false


func is_unlocked(slot: StringName, id: StringName) -> bool:
	var info := item_info(slot, id)
	if info.is_empty(): return false
	if unlock_all: return true
	var k := _key(slot, id)
	if k in purchased or k in earned_milestones: return true
	return _milestone_met(info)


func record_milestones() -> void:
	for slot in SLOTS:
		for id: StringName in CATALOG[slot]:
			var info: Dictionary = CATALOG[slot][id]
			var kind := str(info.get("unlock", "default"))
			if kind in ["orchard", "pond", "season2", "treasures"] and _milestone_met(info):
				var k := _key(slot, id)
				if k not in earned_milestones:
					earned_milestones.append(k)


func can_buy(slot: StringName, id: StringName) -> bool:
	var info := item_info(slot, id)
	if info.is_empty() or is_unlocked(slot, id): return false
	var kind := str(info.get("unlock", "default"))
	var cost := int(info.get("cost", 0))
	if kind == "coins":
		return floorf(Game.coins) >= cost
	if kind == "seeds":
		return Game.prestige.tokens >= cost
	return false


func buy(slot: StringName, id: StringName) -> bool:
	if not can_buy(slot, id): return false
	var info := item_info(slot, id)
	var kind := str(info.get("unlock", "default"))
	var cost := int(info.get("cost", 0))
	if kind == "coins":
		Game.coins -= cost
		Game.coins_changed.emit(Game.coins)
	elif kind == "seeds":
		Game.prestige.tokens -= cost
		Game.prestige_changed.emit()
	var k := _key(slot, id)
	if k not in purchased:
		purchased.append(k)
	return true


func equip(slot: StringName, id: StringName) -> bool:
	if not is_unlocked(slot, id): return false
	if equipped.get(slot, &"") == id: return true
	equipped[slot] = id
	return true


func unlock_label(slot: StringName, id: StringName) -> String:
	var info := item_info(slot, id)
	if info.is_empty(): return ""
	if equipped_id(slot) == id: return "Equipped"
	if is_unlocked(slot, id): return "Equip"
	match str(info.get("unlock", "default")):
		"coins": return "%d coins" % int(info.get("cost", 0))
		"seeds":
			var c := int(info.get("cost", 1))
			return "%d seed" % c if c == 1 else "%d seeds" % c
		"orchard": return "Unlock Orchard"
		"pond": return "Unlock Pond"
		"season2": return "Season 2+"
		"treasures":
			var n := int(info.get("need", 1))
			return "Find %d thing" % n if n == 1 else "Find %d things" % n
		_: return "Locked"


func unlocked_count() -> int:
	var total := 0
	for slot in SLOTS:
		for id: StringName in CATALOG[slot]:
			if is_unlocked(slot, id): total += 1
	return total


func total_count() -> int:
	var total := 0
	for slot in SLOTS:
		total += CATALOG[slot].size()
	return total


func to_dict() -> Dictionary:
	var eq := {}
	for slot in SLOTS:
		eq[String(slot)] = String(equipped_id(slot))
	var buy_out: Array[String] = []
	for k in purchased: buy_out.append(String(k))
	var mile_out: Array[String] = []
	for k in earned_milestones: mile_out.append(String(k))
	return {
		equipped = eq,
		purchased = buy_out,
		earned_milestones = mile_out,
	}


func from_dict(raw: Variant) -> void:
	reset()
	if raw is not Dictionary: return
	var raw_buy: Variant = raw.get("purchased", [])
	if raw_buy is Array:
		for item in raw_buy:
			var k := StringName(str(item))
			if k not in purchased: purchased.append(k)
	var raw_mile: Variant = raw.get("earned_milestones", [])
	if raw_mile is Array:
		for item in raw_mile:
			var k := StringName(str(item))
			if k not in earned_milestones: earned_milestones.append(k)
	var raw_eq: Variant = raw.get("equipped", {})
	if raw_eq is Dictionary:
		for slot in SLOTS:
			var id := StringName(str(raw_eq.get(String(slot), String(DEFAULTS[slot]))))
			if CATALOG[slot].has(id):
				equipped[slot] = id


# ---------------------------------------------------------------- 3D rendering helpers

static func _shell_point(x: float, y_blender: float, lift := 0.004) -> Vector3:
	var plan := pow(pow(absf(x / SHELL_A), SHELL_N) + pow(absf(y_blender / SHELL_B), SHELL_N), 1.0 / SHELL_N)
	var r := minf(plan, 0.999)
	var z_raw := SHELL_Z0 + SHELL_H * pow(maxf(0.0, 1.0 - pow(r, SHELL_P)), 1.0 / SHELL_P)
	var k := y_blender / SHELL_B
	var xd := x * (1.0 - 0.10 * pow(maxf(k, 0.0), 2.0))
	var zd := SHELL_Z0 + (z_raw - SHELL_Z0) * (1.0 - 0.17 * k - 0.05 * k * k)
	# Blender (x, y, z) -> Godot (x, z, -y)
	return Vector3(xd, zd + lift, -y_blender)


static func _make_mat(color: Color, roughness := 0.32, metallic := 0.08, emit := Color.BLACK, emit_energy := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if emit_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emit
		mat.emission_energy_multiplier = emit_energy
	return mat


static func _add_box(parent: Node3D, at: Vector3, size: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = mat
	mi.position = at
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_cyl(parent: Node3D, at: Vector3, height: float, radius: float, mat: Material, rot := Vector3.ZERO, top_r := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.height = height
	m.bottom_radius = radius
	m.top_radius = radius if top_r < 0.0 else top_r
	m.radial_segments = 20
	mi.mesh = m
	mi.material_override = mat
	mi.position = at
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_sphere(parent: Node3D, at: Vector3, radius: float, mat: Material, scale_v := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 20
	m.rings = 12
	mi.mesh = m
	mi.material_override = mat
	mi.position = at
	mi.scale = scale_v
	parent.add_child(mi)
	return mi


static func apply_3d(kit: Node3D, model: Node3D, mower_root: Node3D) -> void:
	if not model: return
	var c: Cosmetics = Game.cosmetics
	# 1. Paint job on Body mesh (preserving baked wear/AO texture)
	var paint_id := c.equipped_id(&"paint")
	var paint_info := c.item_info(&"paint", paint_id)
	var body := model.find_child("Body", true, false) as MeshInstance3D
	if body and body.mesh and body.mesh.get_surface_count() > 0:
		if not body.has_meta("base_material"):
			body.set_meta("base_material", body.mesh.surface_get_material(0))
		var base_mat := body.get_meta("base_material") as BaseMaterial3D
		if base_mat:
			if paint_id == &"classic_cream":
				body.material_override = null
			else:
				var mat := base_mat.duplicate() as BaseMaterial3D
				mat.albedo_color = paint_info.get("tint", Color.WHITE)
				var met := float(paint_info.get("metallic", 0.0))
				if met > 0.0:
					mat.metallic = clampf(mat.metallic + met, 0.0, 0.85)
				var rgh := float(paint_info.get("roughness", -1.0))
				if rgh >= 0.0:
					mat.roughness = rgh
				body.material_override = mat
	if paint_info.get("gold_trim", false):
		_build_gold_trim(kit)

	# 2. Decal / trim stripes on shell
	var decal_id := c.equipped_id(&"decal")
	if decal_id != &"none":
		_build_decal(kit, decal_id, c.item_info(&"decal", decal_id))

	# 3. Headlights on upper front brow + SpotLight tint
	var hl_id := c.equipped_id(&"headlight")
	var hl_info := c.item_info(&"headlight", hl_id)
	if hl_id != &"standard":
		_build_headlights(kit, hl_id)
	if mower_root:
		var spot := mower_root.get("_headlight") as SpotLight3D
		if spot:
			spot.light_color = hl_info.get("light_color", Color(1.0, 0.62, 0.24))
			spot.spot_range = float(hl_info.get("range_m", 3.2))
			spot.spot_angle = float(hl_info.get("angle", 38.0))

	# 4. Antenna topper (attached to Antenna so it wobbles with the rod)
	var antenna := model.find_child("Antenna", true, false) as Node3D
	if antenna:
		var old := antenna.get_node_or_null("CosmeticTopper")
		if old: old.free()
		var topper_id := c.equipped_id(&"topper")
		if topper_id != &"none":
			var holder := Node3D.new()
			holder.name = "CosmeticTopper"
			holder.position = Vector3(0.0, 0.148, 0.0)
			antenna.add_child(holder)
			_build_topper(holder, topper_id)


static func _build_gold_trim(kit: Node3D) -> void:
	var gold := _make_mat(Color("f4c145"), 0.22, 0.78)
	# Sleek gilded side trim rails along upper fender seam
	for side in [-1.0, 1.0]:
		_add_box(kit, Vector3(side * 0.184, 0.122, -0.02), Vector3(0.012, 0.010, 0.42), gold)
	# Gilded rear badge strip
	_add_box(kit, Vector3(0.0, 0.206, 0.215), Vector3(0.15, 0.008, 0.014), gold)


static func _build_decal(kit: Node3D, decal_id: StringName, info: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "CosmeticDecal"
	kit.add_child(root)
	var primary := _make_mat(info.get("primary", Color.WHITE), 0.28, 0.08)
	var secondary := _make_mat(info.get("secondary", Color("e2592e")), 0.28, 0.12)
	match decal_id:
		&"racing_stripe":
			# Twin wide rally stripes hugging the curved dome + crisp accent pinstripes
			var segs := 8
			for i in segs:
				var y0 := lerpf(-0.18, 0.21, float(i) / segs)
				var y1 := lerpf(-0.18, 0.21, float(i + 1) / segs)
				var ym := (y0 + y1) * 0.5
				var p0 := _shell_point(0.0, y0, 0.005)
				var p1 := _shell_point(0.0, y1, 0.005)
				var slope := atan2(p1.y - p0.y, p0.z - p1.z)
				var seg_len := p0.distance_to(p1) + 0.006
				for side in [-1.0, 1.0]:
					var c := _shell_point(side * 0.052, ym, 0.0055)
					_add_box(root, c, Vector3(0.026, 0.005, seg_len), primary, Vector3(slope, 0.0, 0.0))
					var pin := _shell_point(side * 0.072, ym, 0.005)
					_add_box(root, pin, Vector3(0.007, 0.0045, seg_len), secondary, Vector3(slope, 0.0, 0.0))
		&"daisy_trim":
			# Cheerful daisy medallions along both flanks and rear hood
			var spots := [
				Vector2(-0.115, 0.09), Vector2(0.115, 0.09),
				Vector2(-0.125, -0.05), Vector2(0.125, -0.05),
				Vector2(0.0, 0.175),
			]
			for sp: Vector2 in spots:
				var base := _shell_point(sp.x, sp.y, 0.005)
				var daisy := Node3D.new()
				daisy.position = base
				# Tilt outward slightly on sides
				daisy.rotation = Vector3(-sp.y * 0.45, 0.0, -sp.x * 1.65)
				root.add_child(daisy)
				_add_cyl(daisy, Vector3(0, 0.003, 0), 0.006, 0.011, secondary)
				for p in 6:
					var ang := float(p) * TAU / 6.0
					var off := Vector3(cos(ang) * 0.016, 0.002, sin(ang) * 0.016)
					_add_sphere(daisy, off, 0.0085, primary, Vector3(1.0, 0.35, 1.0))
		&"golden_leaf":
			# Gilded leaf crest along center ridge + gold cheek chevrons
			var gold := _make_mat(info.get("primary", Color("ffc847")), 0.20, 0.82)
			var leaf_green := _make_mat(info.get("secondary", Color("6fa838")), 0.30, 0.20)
			for i in 4:
				var yb := -0.09 + float(i) * 0.075
				var p := _shell_point(0.0, yb, 0.006)
				_add_box(root, p, Vector3(0.007, 0.005, 0.068), gold)
				for side in [-1.0, 1.0]:
					var lp := _shell_point(side * 0.036, yb + 0.012, 0.0055)
					_add_sphere(root, lp, 0.018, gold if i % 2 == 0 else leaf_green, Vector3(1.25, 0.24, 0.65)).rotation.y = side * 0.55
			for side in [-1.0, 1.0]:
				var cheek := _shell_point(side * 0.145, 0.06, 0.005)
				_add_box(root, cheek, Vector3(0.014, 0.006, 0.14), gold, Vector3(0.0, 0.0, -side * 0.42))


static func _build_headlights(kit: Node3D, hl_id: StringName) -> void:
	var root := Node3D.new()
	root.name = "CosmeticHeadlights"
	kit.add_child(root)
	var dark := _make_mat(Color("2b2e33"), 0.42, 0.35)
	var brass := _make_mat(Color("d9a441"), 0.26, 0.78)
	var chrome := _make_mat(Color("d8e1e6"), 0.18, 0.88)
	match hl_id:
		&"warm_lantern":
			var glow := _make_mat(Color("ffe09e"), 0.15, 0.0, Color("ffba42"), 3.2)
			for side in [-1.0, 1.0]:
				var at := Vector3(side * 0.142, 0.188, -0.228)
				# Brass lantern mount + lantern body + warm glowing glass core
				_add_cyl(root, at + Vector3(0, -0.022, 0.015), 0.032, 0.010, dark)
				_add_cyl(root, at, 0.056, 0.026, glow)
				_add_cyl(root, at + Vector3(0, 0.032, 0), 0.012, 0.032, brass, Vector3.ZERO, 0.014)
				_add_cyl(root, at + Vector3(0, -0.030, 0), 0.010, 0.030, brass)
				for bar in 4:
					var a := float(bar) * PI * 0.5 + PI * 0.25
					_add_cyl(root, at + Vector3(cos(a) * 0.025, 0.0, sin(a) * 0.025), 0.058, 0.0032, brass)
		&"twin_rally":
			var beam := _make_mat(Color("eef9ff"), 0.10, 0.0, Color("d8f3ff"), 4.2)
			# Chrome front rally bar arching above the visor
			_add_cyl(root, Vector3(0.0, 0.212, -0.222), 0.24, 0.0085, chrome, Vector3(0, 0, PI * 0.5))
			for side in [-1.0, 1.0]:
				_add_cyl(root, Vector3(side * 0.112, 0.190, -0.215), 0.044, 0.0075, chrome, Vector3(0.25, 0, 0))
				var pod := Vector3(side * 0.072, 0.228, -0.232)
				_add_cyl(root, pod, 0.038, 0.036, dark, Vector3(PI * 0.5, 0, 0))
				_add_cyl(root, pod + Vector3(0, 0, -0.014), 0.014, 0.039, chrome, Vector3(PI * 0.5, 0, 0))
				_add_sphere(root, pod + Vector3(0, 0, -0.020), 0.030, beam, Vector3(1.0, 1.0, 0.45))


static func _build_topper(holder: Node3D, topper_id: StringName) -> void:
	match topper_id:
		&"sprout_leaf":
			var stem := _make_mat(Color("4f8a2e"), 0.42, 0.0)
			var leaf := _make_mat(Color("78cc44"), 0.36, 0.0)
			_add_cyl(holder, Vector3(0, 0.024, 0), 0.052, 0.0045, stem)
			var l1 := _add_sphere(holder, Vector3(-0.024, 0.054, 0.0), 0.026, leaf, Vector3(1.2, 0.32, 0.72))
			l1.rotation = Vector3(0.0, 0.15, 0.55)
			var l2 := _add_sphere(holder, Vector3(0.022, 0.048, 0.006), 0.022, leaf, Vector3(1.15, 0.32, 0.68))
			l2.rotation = Vector3(0.0, -0.20, -0.48)
		&"tiny_flag":
			var pole := _make_mat(Color("d8e1e6"), 0.24, 0.75)
			var coral := _make_mat(Color("e2592e"), 0.45, 0.0)
			var cream := _make_mat(Color("f6ecd6"), 0.45, 0.0)
			_add_cyl(holder, Vector3(0, 0.042, 0), 0.088, 0.0036, pole)
			_add_sphere(holder, Vector3(0, 0.088, 0), 0.008, _make_mat(Color("ffd069"), 0.25, 0.6))
			# Tapered pennant banner extending backward (+Z)
			_add_box(holder, Vector3(0, 0.064, 0.028), Vector3(0.005, 0.036, 0.054), coral)
			_add_box(holder, Vector3(0, 0.064, 0.062), Vector3(0.005, 0.022, 0.028), cream)
		&"golden_apple":
			var gold := _make_mat(Color("ffd052"), 0.18, 0.82, Color("ffb838"), 0.25)
			var stem := _make_mat(Color("5c3d24"), 0.6, 0.0)
			var leaf := _make_mat(Color("68b83a"), 0.35, 0.0)
			_add_sphere(holder, Vector3(0, 0.030, 0), 0.032, gold, Vector3(1.06, 0.96, 1.06))
			_add_cyl(holder, Vector3(0, 0.064, 0), 0.018, 0.004, stem, Vector3(0, 0, -0.18))
			var lf := _add_sphere(holder, Vector3(0.016, 0.068, 0), 0.014, leaf, Vector3(1.2, 0.32, 0.65))
			lf.rotation = Vector3(0, 0, 0.45)


# ---------------------------------------------------------------- Dock shop UI builder

static func build_shop_ui(hud: CanvasLayer, on_select: Callable) -> Dictionary:
	var root := VBoxContainer.new()
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 8)
	root.visible = false
	var summary: Label = hud._label("", hud._strong, 16, Hud.LEAF)
	root.add_child(summary)
	var slot_row := HBoxContainer.new()
	slot_row.add_theme_constant_override("separation", 8)
	root.add_child(slot_row)
	var slot_btns: Dictionary[StringName, Button] = {}
	var ui := {
		root = root,
		summary = summary,
		slot_btns = slot_btns,
		active_slot = &"paint",
		cards = {},
		grid = null,
		hud = hud,
		on_select = on_select,
	}
	for slot in SLOTS:
		var btn := Button.new()
		btn.text = SLOT_NAMES[slot]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_font_override("font", hud._strong)
		btn.add_theme_font_size_override("font_size", 16)
		btn.pressed.connect(func() -> void:
			Sfx.play("click", -16, 1.15)
			ui.active_slot = slot
			refresh_shop_ui(hud, ui))
		slot_row.add_child(btn)
		slot_btns[slot] = btn
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	root.add_child(grid)
	ui.grid = grid
	for slot in SLOTS:
		var slot_cards: Dictionary[StringName, Dictionary] = {}
		for id: StringName in CATALOG[slot]:
			var info: Dictionary = CATALOG[slot][id]
			var card := _make_cosmetic_card(hud, slot, id, info, on_select)
			grid.add_child(card.button)
			slot_cards[id] = card
		ui.cards[slot] = slot_cards
	return ui


static func _make_cosmetic_card(hud: CanvasLayer, slot: StringName, id: StringName, info: Dictionary, on_select: Callable) -> Dictionary:
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 108)
	b.focus_mode = Control.FOCUS_NONE
	b.pivot_offset = Vector2(145, 54)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for s: String in ["margin_left", "margin_right"]: m.add_theme_constant_override(s, 14)
	for s: String in ["margin_top", "margin_bottom"]: m.add_theme_constant_override(s, 8)
	b.add_child(m)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 3)
	m.add_child(col)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 9)
	col.add_child(top)
	var swatch := Panel.new()
	swatch.custom_minimum_size = Vector2(24, 24)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sw_box: StyleBoxFlat = hud._box(info.get("swatch", Hud.PAPER_DIM), 12, Vector2.ZERO)
	sw_box.set_border_width_all(2)
	sw_box.border_color = Hud.INK
	swatch.add_theme_stylebox_override("panel", sw_box)
	top.add_child(swatch)
	var name_lbl: Label = hud._label(str(info.get("name", id)), hud._strong, 18, Hud.INK)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_lbl)
	var desc_lbl: Label = hud._label(str(info.get("desc", "")), hud._body, 14, Hud.INK_SOFT)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(desc_lbl)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(gap)
	var status: Label = hud._label("", hud._strong, 16, Hud.LEAF)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(status)
	b.pressed.connect(func() -> void:
		on_select.call(slot, id)
		b.scale = Vector2.ONE * 0.96
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	b.mouse_entered.connect(func() -> void: Sfx.play("click", -20, 1.3))
	return {button = b, status = status, content = m}


static func refresh_shop_ui(hud: CanvasLayer, ui: Dictionary) -> void:
	if ui.is_empty(): return
	var c: Cosmetics = Game.cosmetics
	var active_slot: StringName = ui.active_slot
	(ui.summary as Label).text = "Unlocked %d / %d  ·  %s: %s" % [
		c.unlocked_count(),
		c.total_count(),
		SLOT_NAMES[active_slot],
		str(c.item_info(active_slot, c.equipped_id(active_slot)).get("name", "")),
	]
	var slot_btns: Dictionary = ui.slot_btns
	for slot in SLOTS:
		var btn: Button = slot_btns[slot]
		var is_active := slot == active_slot
		for s: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			btn.add_theme_color_override(s, Hud.PAPER if is_active else Hud.INK)
		btn.add_theme_stylebox_override("normal", hud._box(Hud.LEAF if is_active else Hud.PAPER_DIM, 14, Vector2(10, 6)))
		btn.add_theme_stylebox_override("hover", hud._box(Hud.LEAF.lightened(0.1) if is_active else Hud.PAPER_DIM.lightened(0.05), 14, Vector2(10, 6)))
		btn.add_theme_stylebox_override("pressed", hud._box(Hud.LEAF.darkened(0.08) if is_active else Hud.PAPER_DIM.darkened(0.08), 14, Vector2(10, 6)))
	for slot in SLOTS:
		var slot_cards: Dictionary = ui.cards[slot]
		var show_slot := slot == active_slot
		for id: StringName in slot_cards:
			var card: Dictionary = slot_cards[id]
			var b: Button = card.button
			b.visible = show_slot
			if not show_slot: continue
			var equipped_now := c.equipped_id(slot) == id
			var unlocked := c.is_unlocked(slot, id)
			var buyable := c.can_buy(slot, id)
			var interactive := unlocked or buyable
			var st: Label = card.status
			st.text = c.unlock_label(slot, id)
			if equipped_now:
				st.label_settings.font_color = Hud.CORAL
			elif unlocked:
				st.label_settings.font_color = Hud.LEAF
			elif buyable:
				st.label_settings.font_color = Hud.INK
			else:
				st.label_settings.font_color = Hud.INK_SOFT
			(card.content as Control).modulate.a = 1.0 if interactive else 0.56
			var bg: Color = Color("fff7e6") if equipped_now else (Color("fffaf0") if interactive else Hud.PAPER_DIM)
			var normal: StyleBoxFlat = hud._box(bg, 18, Vector2.ZERO, 7 if interactive else 0)
			if equipped_now:
				normal.set_border_width_all(3)
				normal.border_color = Hud.CORAL
			var hover := normal.duplicate() as StyleBoxFlat
			if interactive and not equipped_now:
				hover.set_border_width_all(3)
				hover.border_color = Hud.LEAF if unlocked else Hud.GOLD.darkened(0.15)
			b.add_theme_stylebox_override("normal", normal)
			b.add_theme_stylebox_override("hover", hover)
			b.add_theme_stylebox_override("pressed", hover)
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if interactive else Control.CURSOR_ARROW
