class_name MowerKit
extends Node3D
## Fittings live on the sprung shell so they follow its lean and bounce.

const CORAL := Color("e9532a")
const DARK := Color("303339")
const STEEL := Color("aab8b9")
const GOLD := Color("ffb838")
const MARSH := Color("1f8a7a")
const BRASS := Color("d9a441")
const AQUA := Color("4ae3c4")
const EMERALD := Color("2b8c5a")
const SOLAR := Color("1d5e7a")
const BURGUNDY := Color("7a2442")
const LAVENDER := Color("a87ef2")
const ROYAL_GOLD := Color("f5c542")
const ESTATE_PLUM := Color("7a2848")

var buddy_index := -1
var _eco_lamps: Array[StandardMaterial3D] = []
var _solar_lamps: Array[StandardMaterial3D] = []
var _charge_glow_mat: StandardMaterial3D


func show_eco(enabled: bool) -> void:
	for lamp in _eco_lamps:
		if lamp.emission_enabled != enabled: lamp.emission_enabled = enabled


func show_solar(enabled: bool) -> void:
	for lamp in _solar_lamps:
		var target := 3.4 if enabled else 0.7
		if not is_equal_approx(lamp.emission_energy_multiplier, target):
			lamp.emission_energy_multiplier = target


func set_charge_glow(strength: float) -> void:
	if _charge_glow_mat == null: return
	var s := clampf(strength, 0.0, 1.0)
	_charge_glow_mat.albedo_color.a = s * 0.58
	_charge_glow_mat.emission_energy_multiplier = s * 2.4


func _ready() -> void:
	Game.upgraded.connect(_fit)
	Game.cosmetics_changed.connect(_fit)
	Game.buddy_styles_changed.connect(_fit)
	_fit()


func _fit(id := &"") -> void:
	if buddy_index >= 0:
		_charge_glow_mat = null
		for part in get_children():
			remove_child(part)
			part.queue_free()
		_charge_glow_mat = BuddyRoles.apply_buddy_3d(self, get_parent() as Node3D, buddy_index)
		var elite := Game.levels[&"elite_buddy"]
		if elite > 0:
			# Tier 6 Elite Buddy golden chassis trim collar & glowing crown orb.
			for side in [-1.0, 1.0]:
				var trim := _rod(Vector3(side * 0.205, 0.142, -0.02), 0.34, 0.016, ROYAL_GOLD)
				var tmat := trim.material_override as StandardMaterial3D
				tmat.metallic = 0.85
				tmat.roughness = 0.22
			var crown := _disc(Vector3(0.0, 0.265, 0.06), 0.065 + 0.012 * elite, 0.024, ROYAL_GOLD)
			var cmat := crown.material_override as StandardMaterial3D
			cmat.metallic = 0.88
			cmat.roughness = 0.20
			cmat.emission_enabled = true
			cmat.emission = ROYAL_GOLD
			cmat.emission_energy_multiplier = 0.85 + 0.35 * elite
		return
	if id == &"buddy": return
	_eco_lamps.clear()
	_solar_lamps.clear()
	for part in get_children():
		remove_child(part)
		part.queue_free()
	var power := Game.levels[&"battery"]
	var motor := Game.levels[&"motor"]
	for side in [-1.0, 1.0]:
		var wheel := get_parent().find_child("WheelL" if side < 0 else "WheelR", true, false) as Node3D
		wheel.scale.x = 1.0 + 0.055 * motor
		if Game.levels[&"blades"]:
			_guard(side, Game.levels[&"blades"])
		if power:
			var length := 0.10 + 0.013 * mini(power, 13)
			var cell_color := AQUA if power > 11 else (GOLD if power > 8 else CORAL)
			_rod(Vector3(side * 0.186, 0.157, -0.088), length, 0.041, DARK)
			_rod(Vector3(side * 0.186, 0.157, -0.088), length - 0.034, 0.043, cell_color)
			if power >= Game.ECO_LEVEL:
				var at := Vector3(side * 0.186, 0.192, -0.088)
				_rod(at, length * 0.63, 0.026, DARK)
				var light := _rod(at, length * 0.48, 0.028, Color("239a79"))
				var lamp := light.material_override as StandardMaterial3D
				lamp.emission = Color("54ffbf")
				lamp.emission_energy_multiplier = 3.0
				_eco_lamps.append(lamp)
		if Game.levels[&"overdrive"]:
			var od := Game.levels[&"overdrive"]
			var fin_at := Vector3(side * 0.14, 0.205, 0.18)
			_rod(fin_at, 0.09 + 0.02 * od, 0.024, DARK)
			var coil := _rod(fin_at + Vector3(0, 0.018, 0), 0.06 + 0.018 * od, 0.018, GOLD)
			var cmat := coil.material_override as StandardMaterial3D
			cmat.emission_enabled = true
			cmat.emission = Color("ffb838")
			cmat.emission_energy_multiplier = 1.6 + 0.4 * od
	if Game.levels[&"sharp"] or Game.levels[&"bramble"]:
		var bramble := Game.levels[&"bramble"]
		var bar_color := GOLD if bramble > 0 else CORAL
		# Comb below the visor, with teeth ahead of the bumper.
		_rod(Vector3(0, 0.075, -0.327), 0.51 + 0.05 * bramble, 0.028 + 0.005 * bramble, bar_color, true)
		var teeth := 4 + bramble
		for i in range(-teeth, teeth + 1):
			_rod(Vector3(i * 0.055, 0.074, -0.37 - 0.02 * bramble), 0.11 + 0.03 * bramble, 0.018 + 0.003 * bramble, GOLD if bramble >= 2 else STEEL, false, 0.003)
	if Game.levels[&"mulch"]:
		# Ribbed collection drum behind the carry handle.
		_rod(Vector3(0, 0.148, 0.32), 0.38, 0.084, DARK, true)
		_rod(Vector3(0, 0.148, 0.32), 0.33, 0.086, GOLD, true)
		for x in [-0.12, 0.12]:
			_rod(Vector3(x, 0.148, 0.32), 0.024, 0.09, DARK, true)
	var reed := Game.levels[&"reed_cutter"]
	if reed:
		# Marsh skimmer pontoons and front reciprocating reed-cutter sickle bar.
		var bar_w := 0.54 + 0.06 * reed
		_rod(Vector3(0, 0.052, -0.355), bar_w, 0.024, MARSH, true)
		_rod(Vector3(0, 0.066, -0.345), bar_w * 0.92, 0.014, BRASS if reed >= 2 else DARK, true)
		var teeth := 5 + reed * 2
		for i in teeth:
			var x := lerpf(-bar_w * 0.44, bar_w * 0.44, float(i) / (teeth - 1))
			_rod(Vector3(x, 0.050, -0.415), 0.13, 0.015, GOLD if reed >= 3 else STEEL, false, 0.002)
		for side in [-1.0, 1.0]:
			_rod(Vector3(side * (bar_w * 0.48), 0.058, -0.20), 0.34, 0.028, MARSH)
			_rod(Vector3(side * (bar_w * 0.48), 0.072, -0.34), 0.04, 0.020, BRASS)
	var hydro := Game.levels[&"hydro_turbine"]
	if hydro:
		for side in [-1.0, 1.0]:
			var pod := Vector3(side * 0.225, 0.145, 0.21)
			_rod(pod, 0.15 + 0.025 * hydro, 0.044, MARSH)
			_rod(pod + Vector3(0, 0, -0.05), 0.045, 0.048, BRASS if hydro >= 2 else DARK)
			var core := _rod(pod + Vector3(0, 0, 0.065), 0.04, 0.032, AQUA)
			var hmat := core.material_override as StandardMaterial3D
			hmat.emission_enabled = true
			hmat.emission = AQUA
			hmat.emission_energy_multiplier = 1.8 + 0.6 * hydro
	var shears := Game.levels[&"vine_shears"]
	if shears:
		# Dual articulated conservatory vine-shear jaws mounted ahead of the bumper.
		var reach := 0.14 + 0.025 * shears
		for side in [-1.0, 1.0]:
			var pivot := Vector3(side * 0.17, 0.092, -0.355)
			_disc(pivot, 0.028, 0.026, BRASS)
			var arm := _rod(pivot + Vector3(-side * 0.035, 0.0, -reach * 0.55), reach, 0.016, EMERALD)
			arm.rotation = Vector3(-PI / 2, side * 0.34, 0)
			var blade := _rod(pivot + Vector3(-side * 0.065, -0.005, -reach * 0.85), reach * 0.85, 0.011, GOLD if shears >= 3 else STEEL, false, 0.002)
			blade.rotation = Vector3(-PI / 2, side * 0.48, 0)
	var canopy := Game.levels[&"solar_canopy"]
	if canopy:
		# Mount the canopy over the visor so the planter stays open.
		var canopy_z := -0.16
		var canopy_y := 0.395 + 0.01 * mini(canopy, 4)
		var cw := 0.34 + 0.025 * canopy
		var cl := 0.16 + 0.01 * canopy
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var strut := _rod(Vector3(sx * 0.125, (canopy_y + 0.27) * 0.5, sz * (cl * 0.36) + canopy_z), canopy_y - 0.27, 0.011, BRASS)
				strut.rotation = Vector3.ZERO
		var frame := MeshInstance3D.new()
		var fbox := BoxMesh.new()
		fbox.size = Vector3(cw, 0.022, cl)
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = BRASS
		fmat.metallic = 0.72
		fmat.roughness = 0.28
		frame.material_override = fmat
		frame.mesh = fbox
		frame.position = Vector3(0.0, canopy_y, canopy_z)
		add_child(frame)
		var panel := MeshInstance3D.new()
		var pbox := BoxMesh.new()
		pbox.size = Vector3(cw - 0.04, 0.014, cl - 0.04)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = SOLAR
		pmat.metallic = 0.42
		pmat.roughness = 0.16
		pmat.emission_enabled = true
		pmat.emission = GOLD
		pmat.emission_energy_multiplier = 0.7
		panel.material_override = pmat
		panel.mesh = pbox
		panel.position = Vector3(0.0, canopy_y + 0.012, canopy_z)
		add_child(panel)
		_solar_lamps.append(pmat)
	var turbo := Game.levels[&"turbo_mulcher"]
	if turbo:
		# Reinforced front grapevine shredder roller + twin burgundy-and-brass rear mulcher turbines.
		var roller_w := 0.54 + 0.05 * turbo
		_rod(Vector3(0.0, 0.088, -0.40), roller_w, 0.032, BURGUNDY, true)
		_rod(Vector3(0.0, 0.088, -0.40), roller_w * 0.90, 0.035, BRASS, true)
		var tines := 4 + turbo
		for i in tines:
			var tx := lerpf(-roller_w * 0.42, roller_w * 0.42, float(i) / maxf(1.0, float(tines - 1)))
			_rod(Vector3(tx, 0.086, -0.445), 0.095, 0.013, GOLD if turbo >= 2 else STEEL, false, 0.002)
		for side in [-1.0, 1.0]:
			var pod := Vector3(side * 0.245, 0.175, 0.25)
			_rod(pod, 0.16 + 0.024 * turbo, 0.048, BURGUNDY)
			_rod(pod + Vector3(0.0, 0.0, -0.06), 0.045, 0.052, BRASS)
			var vent := _rod(pod + Vector3(0.0, 0.0, 0.075), 0.038, 0.034, LAVENDER)
			var vmat := vent.material_override as StandardMaterial3D
			vmat.emission_enabled = true
			vmat.emission = LAVENDER
			vmat.emission_energy_multiplier = 1.6 + 0.5 * turbo
	var master := Game.levels[&"master_deck"]
	if master > 0:
		# Tier 6 Master Deck: gilded golden chassis trim rails, crown crest & wide golden deck wings.
		for side in [-1.0, 1.0]:
			var rail := _rod(Vector3(side * 0.232, 0.128, -0.04), 0.44 + 0.03 * master, 0.020, ROYAL_GOLD)
			var rmat := rail.material_override as StandardMaterial3D
			rmat.metallic = 0.86
			rmat.roughness = 0.20
			var wing := _rod(Vector3(side * (0.285 + 0.018 * master), 0.062, -0.10), 0.28 + 0.03 * master, 0.024, ESTATE_PLUM)
			var wmat := wing.material_override as StandardMaterial3D
			wmat.metallic = 0.45
			wmat.roughness = 0.28
			var edge := _rod(Vector3(side * (0.305 + 0.018 * master), 0.066, -0.10), 0.26 + 0.03 * master, 0.013, ROYAL_GOLD)
			var emat := edge.material_override as StandardMaterial3D
			emat.metallic = 0.90
			emat.roughness = 0.18
			emat.emission_enabled = true
			emat.emission = ROYAL_GOLD
			emat.emission_energy_multiplier = 0.55 + 0.20 * master
		var crest := _rod(Vector3(0.0, 0.132, -0.315), 0.36 + 0.03 * master, 0.018, ROYAL_GOLD, true)
		var gmat := crest.material_override as StandardMaterial3D
		gmat.metallic = 0.88
		gmat.roughness = 0.20
	var elite_cmd := Game.levels[&"elite_buddy"]
	if elite_cmd > 0:
		# Tier 6 Elite Buddy command crown beacon on the main mower.
		var mast := _rod(Vector3(0.0, 0.255, 0.24), 0.12, 0.016, ROYAL_GOLD)
		mast.rotation = Vector3.ZERO
		var orb := MeshInstance3D.new()
		var smesh := SphereMesh.new()
		smesh.radius = 0.036 + 0.006 * elite_cmd
		smesh.height = smesh.radius * 2.0
		var omat := StandardMaterial3D.new()
		omat.albedo_color = ROYAL_GOLD
		omat.metallic = 0.85
		omat.roughness = 0.18
		omat.emission_enabled = true
		omat.emission = Color("ffd966")
		omat.emission_energy_multiplier = 1.4 + 0.45 * elite_cmd
		orb.material_override = omat
		orb.mesh = smesh
		orb.position = Vector3(0.0, 0.33, 0.24)
		add_child(orb)
	var model := get_parent() as Node3D
	Cosmetics.apply_3d(self, model, model.get_parent() as Node3D if model else null)


func _guard(side: float, level: int) -> void:
	var vis_level := mini(level, 10)
	var radius := 0.076 + vis_level * 0.0055
	var hub := Vector3(side * (0.204 + vis_level * 0.0085), 0.084, -0.116)
	_rod(Vector3(side * 0.2, 0.087, hub.z), 0.14, 0.014, STEEL, true)
	_disc(hub, radius, 0.032, DARK)
	_disc(hub + Vector3.UP * 0.018, radius - 0.006, 0.024, AQUA if level > 11 else (GOLD if level > 8 else CORAL))
	if level >= 4:
		_disc(hub + Vector3.UP * 0.032, radius * 0.73, 0.016, GOLD if level >= 7 else STEEL)
		_disc(hub + Vector3.UP * 0.042, radius * 0.50, 0.016, DARK)
	_disc(hub + Vector3.UP * (0.052 if level >= 4 else 0.032), 0.026, 0.014, AQUA if level > 11 else (GOLD if level > 8 else STEEL))


func _disc(at: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var node := _rod(at, height, radius, color)
	node.rotation = Vector3.ZERO
	return node


func _rod(at: Vector3, length: float, radius: float, color: Color, across := false, tip := -1.0) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.height = length
	shape.top_radius = radius if tip < 0 else tip
	shape.bottom_radius = radius
	shape.radial_segments = 24
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.metallic = 0.65 if color == STEEL else 0.1
	paint.roughness = 0.34
	part.material_override = paint
	part.mesh = shape
	part.position = at
	part.rotation = Vector3(0, 0, PI / 2) if across else Vector3(-PI / 2, 0, 0)
	add_child(part)
	return part
