class_name Orchard
extends Node3D

const FINDS: Array[Dictionary] = [
	{id = &"pail", model = "wooden_bucket_02", name = "The Picking Pail", line = "One apple in the pail, two for the picker.", reward = 350, spot = Vector2(-2.5, 11.0), shelf = Vector3(-2.0, 0, 18.6), yaw = 40, size = 0.85},
	{id = &"lantern", model = "wooden_lantern_01", name = "The Night Watch", line = "For catching whoever ate the apples.", reward = 650, spot = Vector2(13.0, -2.0), shelf = Vector3(2.0, 0, 18.6), yaw = 15, size = 1.0},
	{id = &"cider", model = "wine_barrel_01", name = "Vintage Cider", line = "So that’s where the rest went.", reward = 1200, spot = Vector2(-13.5, -14.0), shelf = Vector3(-2.85, 0, 18.6), yaw = 15, size = 0.85},
]

var _fallen: Dictionary[Vector2, Node3D] = {}
var _trees: Dictionary[Node3D, Array] = {}
var _skin := _apple_mesh()


## Broader shoulders and a hollow for the stem.
func _apple_mesh() -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 24
	sphere.rings = 19
	var faces := sphere.get_faces()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in faces:
		var width := 1.0 + v.y * 0.18
		var r := Vector2(v.x, v.z).length()
		v.y *= 1.0 - 0.36 * exp(-r * r * 42.0)
		surface.add_vertex(Vector3(v.x * width, v.y, v.z * width))
	surface.generate_normals()
	surface.index()
	return surface.commit()


func _part(parent: Node3D, mesh: Mesh, color: Color, at: Vector3, size: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.32
	node.material_override = mat
	node.mesh = mesh
	node.position = at
	node.scale = size
	parent.add_child(node)
	return node


func _apple(at: Vector3, gold := false) -> Node3D:
	var apple := Node3D.new()
	add_child(apple)
	apple.position = at
	var sphere := SphereMesh.new()
	sphere.radial_segments = 12
	sphere.rings = 7
	var skin := Color("ffb319") if gold else Color("df2419")
	var body := _part(apple, _skin, skin, Vector3.ZERO, Vector3(0.29, 0.26, 0.29))
	if gold: (body.material_override as StandardMaterial3D).metallic = 0.55
	_part(apple, CylinderMesh.new(), Color("694225"), Vector3(0.01, 0.135, 0), Vector3(0.022, 0.063, 0.022)).rotation.z = -0.28
	_part(apple, sphere, Color("86bd31"), Vector3(0.09, 0.18, 0), Vector3(0.18, 0.025, 0.095)).rotation = Vector3(0.55, 0, 0.33)
	return apple


func plant(tree: Node3D, lawn: Lawn) -> void:
	var center := Vector2(tree.position.x, tree.position.z)
	for i in 12:
		var dir := Vector2.from_angle(i * TAU / 12 + center.y)
		var branch := center + dir * (1.1 + 0.32 * sin(i * 5.0))
		var fruit := _apple(Vector3(branch.x, 2.05 + 0.45 * sin(i * 4.0), branch.y))
		fruit.reparent(tree)
		if i % 2: continue
		var p := center + dir * (1.65 + 0.45 * cos(i * 4.0))
		if lawn.is_uncut(p):
			var apple := _apple(Vector3(p.x, 0.14, p.y))
			apple.rotation.z = sin(i + center.y)
			_fallen[p] = apple
	_trees[tree] = tree.find_children("*", "MeshInstance3D", true, false)


func trophy() -> void:
	var base := Vector3(1.1, 0.045, Lawn.ORCHARD_HALF - 1.4)
	_part(self, CylinderMesh.new(), Color("643720"), base, Vector3(0.53, 0.045, 0.53))
	_part(self, CylinderMesh.new(), Color("ffbd38"), base + Vector3.UP * 0.045, Vector3(0.48, 0.008, 0.48))
	var apple := _apple(base + Vector3.UP * 0.26, true)
	apple.scale = Vector3.ONE * 2
	var glow := Effects.glint()
	glow.position = apple.position + Vector3.UP * 0.35
	add_child(glow)


func harvest(lawn: Lawn) -> int:
	var count := 0
	for p: Vector2 in _fallen.keys():
		if lawn.is_uncut(p): continue
		var apple := _fallen[p]
		_fallen.erase(p)
		count += 1
		var t := create_tween()
		t.tween_property(apple, "position:y", 0.72, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(apple, "rotation:z", 4.0, 0.24)
		t.tween_callback(Effects.burst.bind(self, apple.position + Vector3.UP * 0.58, Color("ff4332"), true))
		t.tween_property(apple, "scale", Vector3.ZERO, 0.12)
		t.tween_callback(apple.queue_free)
	return count


func clear_view(eye: Vector3, target: Vector3) -> void:
	for tree: Node3D in _trees:
		var near := Geometry3D.get_closest_point_to_segment(tree.position + Vector3.UP * 1.7, eye, target)
		var obscures := near.y > 0.65 and Vector2(near.x - tree.position.x, near.z - tree.position.z).length() < 1.85
		for part: MeshInstance3D in _trees[tree]:
			part.transparency = 0.87 if obscures else 0.0
