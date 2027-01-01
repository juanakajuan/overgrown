class_name Orchard
extends Node3D

const FINDS: Array[Dictionary] = [
	{id = &"pail", model = "wooden_bucket_02", name = "The Picking Pail", line = "One apple in the pail, two for the picker.", reward = 350, spot = Vector2(-2.5, 11.0), shelf = Vector3(-2.0, 0, 18.6), yaw = 40, size = 0.85},
	{id = &"lantern", model = "wooden_lantern_01", name = "The Night Watch", line = "For catching whoever ate the apples.", reward = 650, spot = Vector2(13.0, -2.0), shelf = Vector3(2.0, 0, 18.6), yaw = 15, size = 1.0},
	{id = &"cider", model = "wine_barrel_01", name = "Vintage Cider", line = "So that’s where the rest went.", reward = 1200, spot = Vector2(-13.5, -14.0), shelf = Vector3(-2.85, 0, 18.6), yaw = 15, size = 0.85},
]

const APPLE_MODEL := "res://assets/models/food_apple_01/food_apple_01.gltf"

var _fallen: Dictionary[Vector2, Node3D] = {}
var _trees: Dictionary[Node3D, Array] = {}
static var _apple_part: Dictionary = {}
static var _gold_mat: BaseMaterial3D


static func _load_apple() -> Dictionary:
	if _apple_part.is_empty():
		_apple_part = Props.meshes(APPLE_MODEL)[0]
		var mesh: Mesh = _apple_part.mesh
		var src := mesh.surface_get_material(0) as BaseMaterial3D if mesh.get_surface_count() > 0 else null
		var mat := (src.duplicate() as BaseMaterial3D) if src else StandardMaterial3D.new()
		mat.albedo_texture = null
		mat.albedo_color = Color("ffc436")
		mat.metallic = 0.78
		mat.roughness = 0.22
		_gold_mat = mat
	return _apple_part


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
	if DisplayServer.get_name() == "headless":
		return apple
	var p := _load_apple()
	var body := MeshInstance3D.new()
	body.mesh = p.mesh
	body.transform = Transform3D((p.basis as Basis).scaled(Vector3.ONE * 2.5), Vector3.ZERO)
	if gold:
		body.material_override = _gold_mat
	apple.add_child(body)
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
			var apple := _apple(Vector3(p.x, 0.01, p.y))
			apple.rotation = Vector3(0.22 * cos(i), i * 1.3, 0.32 * sin(i + center.y))
			_fallen[p] = apple
	_trees[tree] = tree.find_children("*", "MeshInstance3D", true, false)


func trophy() -> void:
	var base := Vector3(1.1, 0.045, Lawn.ORCHARD_HALF - 1.4)
	_part(self, CylinderMesh.new(), Color("643720"), base, Vector3(0.53, 0.045, 0.53))
	_part(self, CylinderMesh.new(), Color("ffbd38"), base + Vector3.UP * 0.045, Vector3(0.48, 0.008, 0.48))
	var apple := _apple(base + Vector3.UP * 0.05, true)
	apple.scale = Vector3.ONE * 2.0
	var glow := Effects.glint()
	glow.position = apple.position + Vector3.UP * 0.45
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
		t.tween_callback(Effects.apple_squish.bind(self, apple.position + Vector3.UP * 0.35))
		t.tween_property(apple, "scale", Vector3.ZERO, 0.12)
		t.tween_callback(apple.queue_free)
	return count


func clear_view(eye: Vector3, target: Vector3) -> void:
	for tree: Node3D in _trees:
		var near := Geometry3D.get_closest_point_to_segment(tree.position + Vector3.UP * 1.7, eye, target)
		var obscures := near.y > 0.65 and Vector2(near.x - tree.position.x, near.z - tree.position.z).length() < 1.85
		for part: MeshInstance3D in _trees[tree]:
			part.transparency = 0.87 if obscures else 0.0
