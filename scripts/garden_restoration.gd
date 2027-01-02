class_name GardenRestoration
extends Node3D
## Cosmetic only. Each garden is rebuilt from its own restored cut map.

const PERCHES := [
	Vector3(0, 1.06, -12.25), Vector3(-12.25, 1.06, 4),
	Vector3(12.25, 1.06, -6), Vector3(6, 1.06, -12.25),
	Vector3(-8, 1.06, -12.25), Vector3(12.25, 1.06, 8),
]
var _lawn: Lawn
var _perches: Array[Vector3] = []
var _flowers: MultiMesh
var _spots: Array[Transform3D] = []
var _opening: Dictionary[int, float] = {}
var _butterflies: MultiMesh
var _butterfly_basis := Basis.IDENTITY
var _birds: MultiMesh
var _bird_basis := Basis.IDENTITY
var _haunts: Array[Vector2] = []
var _time := 0.0


func setup(lawn: Lawn) -> void:
	_lawn = lawn
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var edge := lawn.half + 0.25
	var s := lawn.half / Lawn.HALF
	_perches.assign([
		Vector3(0, 1.06, -edge), Vector3(-edge, 1.06, 4.0 * s),
		Vector3(edge, 1.06, -6.0 * s), Vector3(6.0 * s, 1.06, -edge),
		Vector3(-8.0 * s, 1.06, -edge), Vector3(edge, 1.06, 8.0 * s),
	])
	if Game.is_estate():
		_haunts.assign([Vector2(-12, 12), Vector2(12, 12), Vector2(-12, -10), Vector2(12, -10),
			Vector2(-6, 5), Vector2(6, -5), Vector2(-15, -2), Vector2(15, 2)])
	elif Game.is_vineyard():
		_haunts.assign([Vector2(-11, 10), Vector2(11, 10), Vector2(-11, -1), Vector2(11, -1),
			Vector2(-11, -12), Vector2(11, -12), Vector2(-4, 4), Vector2(4, -4)])
	elif Game.is_greenhouse():
		_haunts.assign([Vector2(-10, 10), Vector2(10, 10), Vector2(-10, -10), Vector2(10, -10),
			Vector2(-4, 6), Vector2(4, -6), Vector2(-13, -2), Vector2(13, 2)])
	elif Game.is_pond():
		_haunts.assign([Vector2(-9, 8), Vector2(9, 8), Vector2(-9, -9), Vector2(9, -9),
			Vector2(0, 7), Vector2(0, -10), Vector2(-12, 4), Vector2(12, -4)])
	else:
		_haunts.assign([Vector2(1.8, 12), Vector2(-12.5, 10), Vector2(5, 0), Vector2(-5, -10),
			Vector2(12.5, 10), Vector2(-12.5, 0), Vector2(12.5, -10), Vector2(0, -6)] if Game.orchard else [
			Vector2(-2, 8), Vector2(6.4, -6.2), Vector2(-7, 2), Vector2(8.6, 4.4),
			Vector2(-7.8, -7.4), Vector2(2, 0), Vector2(-4, -10), Vector2(9, -2)])
	_plant()
	var butterfly_mesh: Mesh = ArrayMesh.new()
	var bird_mesh: Mesh = ArrayMesh.new()
	if DisplayServer.get_name() != "headless":
		var bf := Props.meshes("res://assets/models/butterfly/butterfly.glb")[0]
		butterfly_mesh = bf.mesh
		_butterfly_basis = (bf.basis as Basis).scaled(Vector3.ONE * 3.2)
		var bp := Props.meshes("res://assets/models/songbird/songbird.glb")[0]
		bird_mesh = bp.mesh
		var bsize: Vector3 = bp.size
		var bscale := 0.26 / maxf(bsize.y, 0.05)
		_bird_basis = (bp.basis as Basis).scaled(Vector3.ONE * bscale)
	_butterflies = _batch(butterfly_mesh, _haunts.size())
	_birds = _batch(bird_mesh, _perches.size())
	_process(0.0)


func _plant() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 163 if Game.is_estate() else (157 if Game.is_vineyard() else (131 if Game.is_greenhouse() else (97 if Game.is_pond() else (73 if Game.orchard else 31))))
	var trees: Array[Vector3] = []
	if Game.is_greenhouse() or Game.is_vineyard() or Game.is_estate():
		trees = []
	elif Game.is_pond():
		trees = [Vector3(-6.4, -11.4, 0.65), Vector3(6.8, -11.0, 0.65), Vector3(-7.6, 9.6, 0.65), Vector3(7.4, 10.2, 0.65)]
	else:
		trees = Lawn.FRUIT_TREES if Game.orchard else Lawn.OBSTACLES.slice(0, 1) # jacaranda
	var bed_mesh: Mesh
	var bed_basis := Basis.IDENTITY
	var bed_scale := 1.0
	if DisplayServer.get_name() == "headless":
		bed_mesh = ArrayMesh.new()
	else:
		var part: Dictionary
		if Game.is_greenhouse() or Game.is_vineyard() or Game.is_estate():
			part = Props.meshes("res://assets/models/periwinkle_plant/periwinkle_plant.gltf")[0]
			bed_scale = 1.35
		elif Game.is_pond():
			part = Props.meshes("res://assets/models/fern_02/fern_02.gltf")[2]
			bed_scale = 1.15
		elif Game.orchard:
			part = Props.meshes("res://assets/models/celandine_01/celandine_01.gltf")[3]
			bed_scale = 2.0
		else:
			part = Props.meshes("res://assets/models/flower_gazania/flower_gazania.gltf")[6]
			bed_scale = 1.25
		bed_mesh = part.mesh
		bed_basis = part.basis
	# Interleave the beds so each new wave fills gaps across the garden.
	var span := int(_lawn.half) - 2
	for wave in 12:
		for side in 4:
			for bed in range(-span, span + 1, 2):
				var along := bed + rng.randf_range(-0.84, 0.84)
				if side == 2 and Game.lawn_id in ["orchard", "pond", "greenhouse", "vineyard", "estate"] and Lawn.at_gate(along): continue
				if side == 0 and Game.lawn_id in ["front", "orchard", "pond", "greenhouse", "vineyard"] and Lawn.at_gate(along): continue
				var p := Vector2(along, -rng.randf_range(_lawn.half - 0.15, _lawn.half + 0.11)).rotated(side * PI / 2)
				if Game.is_pond() and Pond.is_water(p): continue
				if Game.is_greenhouse() and (Greenhouse.is_on_walkway(p) or Greenhouse.is_planter(p)): continue
				if Game.is_vineyard() and (Vineyard.is_on_stone(p) or Vineyard.is_wall(p)): continue
				if Game.is_estate() and (GrandEstate.is_on_walkway(p) or GrandEstate.is_parterre(p) or GrandEstate.is_fountain(p)): continue
				var size := rng.randf_range(0.88, 1.55) * bed_scale
				var turn := Basis(Vector3.UP, rng.randf() * TAU)
				_spots.append(Transform3D(turn.scaled(Vector3.ONE * size) * bed_basis, Vector3(p.x, 0, p.y)))
		for tree in trees:
			var offset := Vector2.from_angle(wave * 2.4) * tree.z * 0.68
			_spots.append(Transform3D(Basis(Vector3.UP, wave).scaled(Vector3.ONE * rng.randf_range(0.54, 0.82) * bed_scale) * bed_basis,
				Vector3(tree.x + offset.x, 0, tree.y + offset.y)))
	_flowers = _batch(bed_mesh, _spots.size())
	for i in _spots.size(): _flowers.set_instance_transform(i, _spots[i])


func _bloom(p: float, dt: float) -> void:
	var count := floori(_spots.size() * minf(1.0, p / Game.GOAL))
	# Restore existing beds instantly. Only animate fresh cuts.
	if count != _flowers.visible_instance_count:
		if dt > 0:
			for i in range(_flowers.visible_instance_count, count):
				_opening[i] = 0.0
		_flowers.visible_instance_count = count
	if _opening.is_empty(): return
	for i: int in _opening.keys():
		var growth := minf(1.0, _opening[i] + dt * 1.8)
		_flowers.set_instance_transform(i, _spots[i].scaled_local(Vector3.ONE * smoothstep(0, 1, growth)))
		if growth >= 1.0: _opening.erase(i)
		else: _opening[i] = growth


func _process(dt: float) -> void:
	_time += dt
	var p := _lawn.progress()
	_bloom(p, dt)
	var count := 0
	if p >= 0.1:
		count = floori(remap(minf(p, Game.GOAL), 0.1, Game.GOAL, 1, _haunts.size()))
	_butterflies.visible_instance_count = count
	for i in count:
		var t := _time * (0.86 + i * 0.04) + i * 4
		var center := _haunts[i]
		var at := Vector3(center.x + 1.2 * sin(t), 0.78 + 0.24 * sin(t * 2.6), center.y + 0.8 * cos(t))
		var heading := Basis(Vector3.UP, atan2(-1.2 * cos(t), 0.8 * sin(t)))
		var flutter := Basis(Vector3.FORWARD, 0.38 * sin(t * 24.0)) * Basis(Vector3.RIGHT, 0.14 * cos(t * 12.0))
		_butterflies.set_instance_transform(i, Transform3D(heading * flutter * _butterfly_basis, at))
	_birds.visible_instance_count = floori(smoothstep(0.33, Game.GOAL, p) * _perches.size())
	for i in _birds.visible_instance_count:
		var t := _time * 2.3 + i * 7
		var perch: Vector3 = _perches[i]
		var yaw := atan2(-perch.x, -perch.z) + 0.65 * sin(t * 0.6)
		var hop := maxf(0, sin(t) - 0.95) * 1.6
		_birds.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw) * _bird_basis, perch + Vector3.UP * hop))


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
