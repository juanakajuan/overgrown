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
var _wings: MultiMesh
var _birds: MultiMesh
var _haunts: Array[Vector2] = []
var _time := 0.0
var _faces: PackedVector3Array
var _surface := SurfaceTool.new()


func setup(lawn: Lawn) -> void:
	_lawn = lawn
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var sphere := SphereMesh.new()
	sphere.radial_segments = 6
	sphere.rings = 1
	_faces = sphere.get_faces()
	var edge := lawn.half + 0.25
	var s := lawn.half / Lawn.HALF
	_perches.assign([
		Vector3(0, 1.06, -edge), Vector3(-edge, 1.06, 4.0 * s),
		Vector3(edge, 1.06, -6.0 * s), Vector3(6.0 * s, 1.06, -edge),
		Vector3(-8.0 * s, 1.06, -edge), Vector3(edge, 1.06, 8.0 * s),
	])
	if Game.is_pond():
		_haunts.assign([Vector2(-9, 8), Vector2(9, 8), Vector2(-9, -9), Vector2(9, -9),
			Vector2(0, 7), Vector2(0, -10), Vector2(-12, 4), Vector2(12, -4)])
	else:
		_haunts.assign([Vector2(1.8, 12), Vector2(-12.5, 10), Vector2(5, 0), Vector2(-5, -10),
			Vector2(12.5, 10), Vector2(-12.5, 0), Vector2(12.5, -10), Vector2(0, -6)] if Game.orchard else [
			Vector2(-2, 8), Vector2(6.4, -6.2), Vector2(-7, 2), Vector2(8.6, 4.4),
			Vector2(-7.8, -7.4), Vector2(2, 0), Vector2(-4, -10), Vector2(9, -2)])
	_plant()
	sphere.radial_segments = 10
	sphere.rings = 4
	_faces = sphere.get_faces()
	_wings = _batch(_wing(), _haunts.size() * 2)
	_birds = _batch(_songbird(), _perches.size())
	_process(0.0)


func _plant() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 97 if Game.is_pond() else (73 if Game.orchard else 31)
	var trees: Array[Vector3] = []
	if Game.is_pond():
		trees = [Vector3(-6.4, -11.4, 0.65), Vector3(6.8, -11.0, 0.65), Vector3(-7.6, 9.6, 0.65), Vector3(7.4, 10.2, 0.65)]
	else:
		trees = Lawn.FRUIT_TREES if Game.orchard else Lawn.OBSTACLES.slice(0, 1) # jacaranda
	# Interleave the beds so each new wave fills gaps across the garden.
	var span := int(_lawn.half) - 2
	for wave in 12:
		for side in 4:
			for bed in range(-span, span + 1, 2):
				var along := bed + rng.randf_range(-0.84, 0.84)
				if side == 2 and Game.lawn_id in ["orchard", "pond"] and Lawn.at_gate(along): continue
				if side == 0 and Game.lawn_id in ["front", "orchard"] and Lawn.at_gate(along): continue
				var p := Vector2(along, -rng.randf_range(_lawn.half - 0.15, _lawn.half + 0.11)).rotated(side * PI / 2)
				if Game.is_pond() and Pond.is_water(p): continue
				var size := rng.randf_range(0.88, 1.55)
				var turn := Basis(Vector3.UP, rng.randf() * TAU)
				_spots.append(Transform3D(turn.scaled(Vector3.ONE * size), Vector3(p.x, 0, p.y)))
		for tree in trees:
			var offset := Vector2.from_angle(wave * 2.4) * tree.z * 0.68
			_spots.append(Transform3D(Basis(Vector3.UP, wave).scaled(Vector3.ONE * rng.randf_range(0.54, 0.82)),
				Vector3(tree.x + offset.x, 0, tree.y + offset.y)))
	_flowers = _batch(_daisy(), _spots.size())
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
	_wings.visible_instance_count = count * 2
	for i in count:
		var t := _time * (0.86 + i * 0.04) + i * 4
		var center := _haunts[i]
		var at := Vector3(center.x + 1.2 * sin(t), 0.82 + 0.24 * sin(t * 2.6), center.y + 0.8 * cos(t))
		var heading := Basis(Vector3.UP, atan2(-1.2 * cos(t), 0.8 * sin(t)))
		var flap := Basis(Vector3.BACK, 0.46 + 0.82 * sin(t * 31))
		_wings.set_instance_transform(i * 2, Transform3D(heading * flap, at))
		_wings.set_instance_transform(i * 2 + 1, Transform3D(heading * Basis.FLIP_X * flap, at))
	_birds.visible_instance_count = floori(smoothstep(0.33, Game.GOAL, p) * _perches.size())
	for i in _birds.visible_instance_count:
		var t := _time * 2.3 + i * 7
		var perch: Vector3 = _perches[i]
		var yaw := atan2(-perch.x, -perch.z) + 0.65 * sin(t * 0.6)
		var hop := maxf(0, sin(t) - 0.95) * 1.6
		_birds.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw), perch + Vector3.UP * hop))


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


# Bake coloured parts into a single surface per species.
func _part(at: Vector3, size: Vector3, color: Color, rotation := Basis.IDENTITY) -> void:
	_surface.set_color(color)
	for v in _faces:
		_surface.set_normal((rotation * (v / size)).normalized())
		_surface.add_vertex(at + rotation * (v * size))


func _finish() -> Mesh:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.85
	_surface.set_material(mat)
	_surface.index()
	return _surface.commit()


func _daisy() -> Mesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_part(Vector3(0, 0.22, 0), Vector3(0.017, 0.49, 0.017), Color("548129"))
	for i in 5:
		var turn := Basis(Vector3.UP, i * 2.4)
		_part(turn * Vector3(0.068, 0.1 + i * 0.051, 0), Vector3(0.21, 0.027, 0.074),
			Color("76a738"), turn * Basis(Vector3.BACK, 0.54))
	var petals := Color("b8f0ff") if Game.is_pond() else (Color("fff5cf") if Game.orchard else Color("f198ff"))
	var tilt := Basis(Vector3.RIGHT, 0.38)
	for i in 9:
		var turn := tilt * Basis(Vector3.UP, i * TAU / 9)
		_part(Vector3.UP * 0.45 + turn * Vector3(0.055, 0, 0), Vector3(0.105, 0.027, 0.048), petals, turn)
	_part(Vector3.UP * 0.46, Vector3(0.078, 0.053, 0.078), Color("ffab0b"), tilt)
	return _finish()


func _wing() -> Mesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ink := Color("241929")
	var tint := Color("59f2c8") if Game.is_pond() else (Color("ff8816") if Game.orchard else Color("4cdcff"))
	_part(Vector3.ZERO, Vector3(0.018, 0.018, 0.115), ink)
	for side in [-1, 1]:
		var at := Vector3(0.068, 0, side * 0.041)
		var turn := Basis(Vector3.UP, -side * 0.52)
		_part(at, Vector3(0.161, 0.012, 0.096), ink, turn)
		_part(at * 0.88, Vector3(0.126, 0.016, 0.073), tint, turn)
		_part(at * 1.75, Vector3(0.018, 0.014, 0.018), Color.WHITE)
	return _finish()


func _songbird() -> Mesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var coat := Color("1f7a8c") if Game.is_pond() else (Color("385f91") if Game.orchard else Color("685043"))
	var bib := Color("ff9e3d") if Game.is_pond() else (Color("ffdc59") if Game.orchard else Color("f77224"))
	_part(Vector3(0, 0.118, 0), Vector3(0.17, 0.19, 0.24), coat)
	_part(Vector3(0, 0.12, 0.06), Vector3(0.155, 0.17, 0.16), bib)
	_part(Vector3(0, 0.221, 0.077), Vector3.ONE * 0.15, coat)
	_part(Vector3(0, 0.21, 0.157), Vector3(0.055, 0.04, 0.086), Color("ffc342"))
	_part(Vector3(0, 0.139, -0.147), Vector3(0.088, 0.034, 0.19), coat, Basis(Vector3.RIGHT, 0.41))
	for side in [-1, 1]:
		_part(Vector3(side * 0.052, 0.235, 0.127), Vector3.ONE * 0.026, Color.BLACK)
		_part(Vector3(side * 0.077, 0.134, -0.02), Vector3(0.051, 0.112, 0.185), coat.darkened(0.3))
		_part(Vector3(side * 0.034, 0.024, 0.016), Vector3(0.017, 0.062, 0.018), Color("b76719"))
	return _finish()
