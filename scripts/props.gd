class_name Props
## Loads imported models and corrects what the glTF import gets wrong for foliage.


static func spawn(id: String, parent: Node, at: Vector3, yaw := 0.0, size := 1.0) -> Node3D:
	return place("res://assets/models/%s/%s.gltf" % [id, id], parent, at, yaw, size)


static func place(path: String, parent: Node, at: Vector3, yaw := 0.0, size := 1.0) -> Node3D:
	var node: Node3D = (load(path) as PackedScene).instantiate()
	node.position = at
	node.rotation.y = deg_to_rad(yaw)
	node.scale = Vector3.ONE * size
	parent.add_child(node)
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		fix_mesh(m.mesh)
	return node


## One child of a set-type model (rock_moss_set_01 and friends), moved to the origin.
static func spawn_part(id: String, part: int, parent: Node, at: Vector3, yaw := 0.0, size := 1.0) -> MeshInstance3D:
	var p := meshes("res://assets/models/%s/%s.gltf" % [id, id])[part]
	var node := MeshInstance3D.new()
	node.mesh = p.mesh
	node.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)).scaled(Vector3.ONE * size) * (p.basis as Basis), at)
	parent.add_child(node)
	return node


## [{mesh, basis, size}] for every mesh in a model file.
static func meshes(path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var root: Node3D = (load(path) as PackedScene).instantiate()
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		fix_mesh(m.mesh)
		var b := m.transform.basis
		var up := m.get_parent()
		while up is Node3D:
			b = (up as Node3D).transform.basis * b
			up = up.get_parent()
		out.append({mesh = m.mesh, basis = b, size = (Transform3D(b, Vector3.ZERO) * m.mesh.get_aabb()).size})
	root.free()
	return out


## Alpha-blended leaves sort badly and cast no shadow: cut them out and let light through instead.
static func fix_mesh(mesh: Mesh) -> void:
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i) as BaseMaterial3D
		if m == null or m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED or "glass" in m.resource_name: continue
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
		m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.metallic = 0.0
		m.metallic_texture = null
		m.metallic_specular = 0.25
		m.backlight_enabled = true
		m.backlight = Color(0.55, 0.55, 0.4)
