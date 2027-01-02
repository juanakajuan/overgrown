class_name BuddyRoles
extends RefCounted
## Specialized buddy roles, dock parking, and buddy paint/hat cosmetics.
## Kept modular so core game/mower/UI scripts only need thin hooks.

const MODES: Array[String] = ["Roam", "Edges", "Sweeper", "Hunter", "Pause"]

const MODE_SUMMARY := "Roam: nearby · Edges: borders · Sweeper: brush & thick · Hunter: gold & apples · Pause: dock"

const PAINT_IDS: Array[StringName] = [
	&"sky_blue",
	&"match_player",
	&"mint_leaf",
	&"buttercup",
	&"berry_coral",
	&"lavender",
]

const PAINTS: Dictionary[StringName, Dictionary] = {
	&"sky_blue": {name = "Sky Blue", swatch = Color("9edbf2"), tint = Color(0.62, 0.86, 0.95), metallic = 0.0, roughness = -1.0},
	&"match_player": {name = "Match Player", swatch = Color("dfd0b0"), tint = Color.WHITE, metallic = 0.0, roughness = -1.0},
	&"mint_leaf": {name = "Mint Leaf", swatch = Color("8ce3b0"), tint = Color(0.56, 0.90, 0.70), metallic = 0.0, roughness = -1.0},
	&"buttercup": {name = "Buttercup", swatch = Color("f8d668"), tint = Color(0.98, 0.84, 0.40), metallic = 0.04, roughness = -1.0},
	&"berry_coral": {name = "Berry Coral", swatch = Color("f28d82"), tint = Color(0.96, 0.56, 0.52), metallic = 0.04, roughness = -1.0},
	&"lavender": {name = "Lavender", swatch = Color("c2aef2"), tint = Color(0.76, 0.68, 0.96), metallic = 0.02, roughness = -1.0},
}

const HAT_IDS: Array[StringName] = [
	&"none",
	&"sprout_cap",
	&"straw_hat",
	&"hard_hat",
]

const HATS: Dictionary[StringName, Dictionary] = {
	&"none": {name = "None", swatch = Color("d7ccb6")},
	&"sprout_cap": {name = "Sprout Cap", swatch = Color("70bd42")},
	&"straw_hat": {name = "Straw Hat", swatch = Color("e8c468")},
	&"hard_hat": {name = "Hard Hat", swatch = Color("f6b922")},
}


static func normalize_mode(raw: Variant) -> String:
	var s := str(raw)
	return s if s in MODES else "Roam"


static func default_styles(count := 3) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for _i in count:
		out.append({paint = &"sky_blue", hat = &"none"})
	return out


static func sanitize_styles(raw: Variant, count := 3) -> Array[Dictionary]:
	var out := default_styles(count)
	if raw is not Array: return out
	for i in mini(raw.size(), count):
		var item: Variant = raw[i]
		if item is not Dictionary: continue
		var p := StringName(str(item.get("paint", "sky_blue")))
		var h := StringName(str(item.get("hat", "none")))
		out[i] = {
			paint = p if PAINTS.has(p) else &"sky_blue",
			hat = h if HATS.has(h) else &"none",
		}
	return out


static func styles_to_json(styles: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in styles:
		out.append({
			paint = String(s.get("paint", &"sky_blue")),
			hat = String(s.get("hat", &"none")),
		})
	return out


static func paint_name(id: StringName) -> String:
	return str(PAINTS.get(id, PAINTS[&"sky_blue"]).name)


static func hat_name(id: StringName) -> String:
	return str(HATS.get(id, HATS[&"none"]).name)


static func next_paint(id: StringName, step := 1) -> StringName:
	var idx := PAINT_IDS.find(id)
	if idx < 0: idx = 0
	return PAINT_IDS[posmod(idx + step, PAINT_IDS.size())]


static func next_hat(id: StringName, step := 1) -> StringName:
	var idx := HAT_IDS.find(id)
	if idx < 0: idx = 0
	return HAT_IDS[posmod(idx + step, HAT_IDS.size())]


static func resolve_paint(id: StringName) -> Dictionary:
	if id == &"match_player":
		var pid := Game.cosmetics.equipped_id(&"paint")
		var info := Game.cosmetics.item_info(&"paint", pid)
		return {
			name = "Match Player",
			use_base = pid == &"classic_cream",
			tint = info.get("tint", Color.WHITE),
			metallic = float(info.get("metallic", 0.0)),
			roughness = float(info.get("roughness", -1.0)),
			swatch = info.get("swatch", Color("dfd0b0")),
		}
	var p: Dictionary = PAINTS.get(id, PAINTS[&"sky_blue"])
	return {
		name = str(p.name),
		use_base = false,
		tint = p.tint,
		metallic = float(p.get("metallic", 0.0)),
		roughness = float(p.get("roughness", -1.0)),
		swatch = p.swatch,
	}


static func dock_spot(lawn: Lawn, buddy_index: int) -> Vector2:
	var offsets := [Vector2(-1.25, -0.58), Vector2(1.25, -0.58), Vector2(0.0, -1.35)]
	var off: Vector2 = offsets[clampi(buddy_index, 0, offsets.size() - 1)]
	if lawn == null: return Vector2(0.0, 9.6) + off
	var raw := lawn.dock + off
	var lim := lawn.half - 0.75
	return raw.clamp(Vector2(-lim, -lim), Vector2(lim, lim))


static func dock_heading(buddy_index: int) -> float:
	return [0.24, -0.24, 0.0][clampi(buddy_index, 0, 2)]


# ---------------------------------------------------------------- Role targeting AI

## Returns a role-specific target on the ground plane, or Vector2.INF to fall back to Roam.
static func pick_target(mower: Mower, mode: String, at: Vector2) -> Vector2:
	var lawn := mower.lawn
	if lawn == null: return Vector2.INF
	match mode:
		"Edges":
			return _edges_target(lawn, at)
		"Sweeper":
			return _sweeper_target(lawn, at)
		"Hunter":
			return _hunter_target(mower, lawn, at)
		_:
			return Vector2.INF


## Prioritizes fence borders first, then obstacle perimeters when borders are clean.
static func _edges_target(lawn: Lawn, at: Vector2) -> Vector2:
	var best := Vector2.INF
	var distance := INF
	var steps := int(lawn.half * 2) - 1
	for side: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		for step in range(-steps, steps + 1):
			var p: Vector2 = side * (lawn.half - 0.55) + side.orthogonal() * step * 0.5
			var d := at.distance_squared_to(p)
			if d < distance and d > 0.04 and lawn.is_uncut(p):
				if lawn.pond and Pond.is_blocked_water(p): continue
				best = p
				distance = d
	if best != Vector2.INF: return best
	for o: Vector3 in lawn.obstacles:
		var center := Vector2(o.x, o.y)
		var ring_r := o.z + Mower.BODY_RADIUS + 0.34
		for k in 8:
			var p := center + Vector2.from_angle(k * TAU / 8.0) * ring_r
			var d := at.distance_squared_to(p)
			if d < distance and d > 0.04 and lawn.is_uncut(p):
				if lawn.pond and Pond.is_blocked_water(p): continue
				best = p
				distance = d
	return best


## Actively seeks brush piles, tall reeds, and thick overgrowth / brambles / bog.
static func _sweeper_target(lawn: Lawn, at: Vector2) -> Vector2:
	var best := Vector2.INF
	var best_d := INF
	# 1. Brush piles on front lawn
	if lawn.routes and not lawn.routes.piles.is_empty():
		for pile_pos: Vector2 in lawn.routes.piles:
			var d := at.distance_squared_to(pile_pos)
			if d < best_d:
				best_d = d
				best = pile_pos
		if best != Vector2.INF: return best
	# 2. Tall reeds on Pond
	if lawn.pond and not lawn.pond.reeds.is_empty():
		for reed_pos: Vector2 in lawn.pond.reeds:
			var d := at.distance_squared_to(reed_pos)
			if d < best_d:
				best_d = d
				best = reed_pos
		if best != Vector2.INF: return best
	# 2b. Grapevine brush on Vineyard
	if lawn.vineyard and not lawn.vineyard.brush.is_empty():
		for b_pos: Vector2 in lawn.vineyard.brush:
			var d := at.distance_squared_to(b_pos)
			if d < best_d:
				best_d = d
				best = b_pos
		if best != Vector2.INF: return best
	# 3. Thickest uncut overgrowth (brambles / weeds / bog / dense turf)
	var best_score := -INF
	var step := 6
	var lo := lawn.first + 2
	var hi := Lawn.RES - lawn.first - 2
	for y in range(lo, hi, step):
		var z := (y + 0.5) * lawn.cell - lawn.map_size * 0.5
		for x in range(lo, hi, step):
			var i := (y * Lawn.RES + x) * 4
			if lawn.cut_data[i] >= 200 or lawn.field_data[i + 3] <= 127: continue
			var tough := int(lawn.field_data[i + 1])
			var p := Vector2((x + 0.5) * lawn.cell - lawn.map_size * 0.5, z)
			var passes := lawn.required_passes_at(p)
			if passes < 2 and tough < 145: continue
			if lawn.pond and Pond.is_blocked_water(p): continue
			var dist := at.distance_to(p)
			var score := float(passes) * 140.0 + float(tough) * 0.9 - dist * 4.5
			if score > best_score:
				best_score = score
				best = p
	return best


## Prioritizes fallen apples, golden grass routes, and morning dew sparkles.
static func _hunter_target(mower: Mower, lawn: Lawn, at: Vector2) -> Vector2:
	var best := Vector2.INF
	var best_d := INF
	# 1. Fallen apples in Orchard
	if mower.garden and mower.garden.orchard:
		for apple_pos: Vector2 in mower.garden.orchard._fallen:
			if not lawn.is_uncut(apple_pos): continue
			var d := at.distance_squared_to(apple_pos)
			if d < best_d:
				best_d = d
				best = apple_pos
		if best != Vector2.INF: return best
	# 2. Golden grass strips (high bit in cut_data[i + 3])
	var step := 4
	var lo := lawn.first + 2
	var hi := Lawn.RES - lawn.first - 2
	for y in range(lo, hi, step):
		var z := (y + 0.5) * lawn.cell - lawn.map_size * 0.5
		for x in range(lo, hi, step):
			var i := (y * Lawn.RES + x) * 4
			if (lawn.cut_data[i + 3] & 128) == 0: continue
			if lawn.cut_data[i] >= 200 or lawn.field_data[i + 3] <= 127: continue
			var p := Vector2((x + 0.5) * lawn.cell - lawn.map_size * 0.5, z)
			if lawn.pond and Pond.is_blocked_water(p): continue
			var d := at.distance_squared_to(p)
			if d < best_d and d > 0.04:
				best_d = d
				best = p
	if best != Vector2.INF: return best
	# 3. Morning dew sparkles when weather is Morning Dew
	if mower.weather and mower.weather.state == Weather.State.DEW:
		var dew_spots: Array[Vector3] = mower.weather._dew_spots
		if not dew_spots.is_empty():
			for s in dew_spots:
				var p := Vector2(s.x, s.z)
				if not lawn.is_uncut(p): continue
				if lawn.pond and Pond.is_blocked_water(p): continue
				var d := at.distance_squared_to(p)
				if d < best_d and d > 0.04:
					best_d = d
					best = p
		else:
			# Deterministic dew-sparkle sample in headless mode where _dew_spots isn't built visually.
			var rng := RandomNumberGenerator.new()
			rng.seed = 407 + int(floor(at.x * 0.5)) * 31 + int(floor(at.y * 0.5)) * 17
			var lim := lawn.half - 0.6
			for _i in 64:
				var p := Vector2(
					clampf(at.x + rng.randf_range(-8.0, 8.0), -lim, lim),
					clampf(at.y + rng.randf_range(-8.0, 8.0), -lim, lim)
				)
				if not lawn.is_uncut(p): continue
				if lawn.pond and Pond.is_blocked_water(p): continue
				var d := at.distance_squared_to(p)
				if d < best_d and d > 0.04:
					best_d = d
					best = p
	return best


# ---------------------------------------------------------------- 3D Buddy Paint, Hats & Dock Glow

static func apply_buddy_3d(kit: Node3D, model: Node3D, buddy_index: int) -> StandardMaterial3D:
	if not model: return null
	var style := Game.buddy_style(buddy_index)
	var paint_info := resolve_paint(style.get("paint", &"sky_blue"))
	var body := model.find_child("Body", true, false) as MeshInstance3D
	if body and body.mesh and body.mesh.get_surface_count() > 0:
		if not body.has_meta("base_material"):
			body.set_meta("base_material", body.mesh.surface_get_material(0))
		var base_mat := body.get_meta("base_material") as BaseMaterial3D
		if base_mat:
			if paint_info.get("use_base", false):
				body.material_override = null
			else:
				var mat := base_mat.duplicate() as BaseMaterial3D
				mat.albedo_color = paint_info.get("tint", Color(0.62, 0.86, 0.95))
				var met := float(paint_info.get("metallic", 0.0))
				if met > 0.0:
					mat.metallic = clampf(mat.metallic + met, 0.0, 0.85)
				var rgh := float(paint_info.get("roughness", -1.0))
				if rgh >= 0.0:
					mat.roughness = rgh
				body.material_override = mat

	var hat_id: StringName = style.get("hat", &"none")
	if hat_id != &"none":
		_build_hat(kit, hat_id)

	# Subtle charging pad ring under buddy when paused at dock.
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(0.28, 0.92, 0.80, 0.0)
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.32, 0.96, 0.82)
	glow_mat.emission_energy_multiplier = 0.0
	var ring := MeshInstance3D.new()
	ring.name = "DockChargeGlow"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.27
	torus.outer_radius = 0.34
	torus.rings = 24
	torus.ring_segments = 12
	ring.mesh = torus
	ring.material_override = glow_mat
	ring.position = Vector3(0.0, 0.018, 0.0)
	ring.scale = Vector3(1.0, 0.22, 1.18)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kit.add_child(ring)
	return glow_mat


static func _mat(color: Color, roughness := 0.38, metallic := 0.05) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m


static func _build_hat(kit: Node3D, hat_id: StringName) -> void:
	var holder := Node3D.new()
	holder.name = "BuddyHat"
	holder.position = Vector3(0.0, 0.242, -0.02)
	kit.add_child(holder)
	match hat_id:
		&"sprout_cap":
			var cap_mat := _mat(Color("3f8f3b"), 0.55)
			var leaf_mat := _mat(Color("7bd948"), 0.42)
			var stem_mat := _mat(Color("4f8c2f"), 0.50)
			# Rounded green beanie cap
			var dome := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.125
			sm.height = 0.16
			dome.mesh = sm
			dome.material_override = cap_mat
			dome.position = Vector3(0.0, 0.015, 0.0)
			dome.scale = Vector3(1.0, 0.72, 1.05)
			holder.add_child(dome)
			# Cute little front visor brim
			var brim := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.115
			bm.bottom_radius = 0.122
			bm.height = 0.018
			brim.mesh = bm
			brim.material_override = cap_mat
			brim.position = Vector3(0.0, -0.008, -0.075)
			brim.scale = Vector3(0.88, 1.0, 0.72)
			holder.add_child(brim)
			# Sprout stem
			var stem := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.010
			cm.bottom_radius = 0.014
			cm.height = 0.085
			stem.mesh = cm
			stem.material_override = stem_mat
			stem.position = Vector3(0.0, 0.095, 0.0)
			holder.add_child(stem)
			# Twin sprouting leaves
			for side in [-1.0, 1.0]:
				var leaf := MeshInstance3D.new()
				var lm := SphereMesh.new()
				lm.radius = 0.046
				lm.height = 0.092
				leaf.mesh = lm
				leaf.material_override = leaf_mat
				leaf.position = Vector3(side * 0.045, 0.145, 0.0)
				leaf.rotation = Vector3(0.18, 0.0, -side * 0.72)
				leaf.scale = Vector3(1.15, 0.34, 0.65)
				holder.add_child(leaf)
		&"straw_hat":
			var straw_mat := _mat(Color("e8c468"), 0.68)
			var band_mat := _mat(Color("d94a38"), 0.45)
			# Wide woven sun brim
			var brim := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.215
			bm.bottom_radius = 0.228
			bm.height = 0.018
			brim.mesh = bm
			brim.material_override = straw_mat
			brim.position = Vector3(0.0, 0.006, 0.0)
			holder.add_child(brim)
			# Tapered straw crown
			var crown := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.105
			cm.bottom_radius = 0.125
			cm.height = 0.095
			crown.mesh = cm
			crown.material_override = straw_mat
			crown.position = Vector3(0.0, 0.056, 0.0)
			holder.add_child(crown)
			# Cheerful coral ribbon band
			var band := MeshInstance3D.new()
			var rbm := CylinderMesh.new()
			rbm.top_radius = 0.122
			rbm.bottom_radius = 0.126
			rbm.height = 0.024
			band.mesh = rbm
			band.material_override = band_mat
			band.position = Vector3(0.0, 0.026, 0.0)
			holder.add_child(band)
		&"hard_hat":
			var yellow_mat := _mat(Color("f7b81e"), 0.26, 0.12)
			var stripe_mat := _mat(Color("e29310"), 0.30, 0.14)
			# Safety helmet dome
			var dome := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.142
			sm.height = 0.21
			dome.mesh = sm
			dome.material_override = yellow_mat
			dome.position = Vector3(0.0, 0.022, 0.0)
			dome.scale = Vector3(0.96, 0.85, 1.06)
			holder.add_child(dome)
			# Front brim + wrap rim
			var rim := MeshInstance3D.new()
			var rm := CylinderMesh.new()
			rm.top_radius = 0.155
			rm.bottom_radius = 0.162
			rm.height = 0.018
			rim.mesh = rm
			rim.material_override = yellow_mat
			rim.position = Vector3(0.0, 0.002, -0.025)
			rim.scale = Vector3(0.95, 1.0, 1.12)
			holder.add_child(rim)
			# Top reinforcing ridge
			var ridge := MeshInstance3D.new()
			var rgm := BoxMesh.new()
			rgm.size = Vector3(0.042, 0.036, 0.215)
			ridge.mesh = rgm
			ridge.material_override = stripe_mat
			ridge.position = Vector3(0.0, 0.102, 0.0)
			holder.add_child(ridge)
