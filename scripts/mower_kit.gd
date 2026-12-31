class_name MowerKit
extends Node3D
## Fittings live on the sprung shell so they follow its lean and bounce.

const CORAL := Color("e9532a")
const DARK := Color("303339")
const STEEL := Color("aab8b9")
const GOLD := Color("ffb838")


func _ready() -> void:
	Game.upgraded.connect(_fit)
	_fit()


func _fit(_id := &"") -> void:
	for part in get_children(): part.queue_free()
	var power := Game.levels[&"battery"]
	var motor := Game.levels[&"motor"]
	for side in [-1.0, 1.0]:
		var wheel := get_parent().find_child("WheelL" if side < 0 else "WheelR", true, false) as Node3D
		wheel.scale.x = 1.0 + 0.055 * motor
		if power:
			var length := 0.10 + 0.016 * power
			_rod(Vector3(side * 0.186, 0.157, -0.088), length, 0.041, DARK)
			_rod(Vector3(side * 0.186, 0.157, -0.088), length - 0.034, 0.043, CORAL)
	if Game.levels[&"sharp"]:
		# Comb below the visor, with teeth ahead of the bumper.
		_rod(Vector3(0, 0.075, -0.327), 0.51, 0.028, CORAL, true)
		for i in range(-4, 5):
			_rod(Vector3(i * 0.055, 0.074, -0.37), 0.11, 0.018, STEEL, false, 0.003)
	if Game.levels[&"mulch"]:
		# Ribbed collection drum behind the carry handle.
		_rod(Vector3(0, 0.148, 0.32), 0.38, 0.084, DARK, true)
		_rod(Vector3(0, 0.148, 0.32), 0.33, 0.086, GOLD, true)
		for x in [-0.12, 0.12]:
			_rod(Vector3(x, 0.148, 0.32), 0.024, 0.09, DARK, true)


func _rod(at: Vector3, length: float, radius: float, color: Color, across := false, tip := -1.0) -> void:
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
	shape.material = paint
	part.mesh = shape
	part.position = at
	part.rotation = Vector3(0, 0, PI / 2) if across else Vector3(-PI / 2, 0, 0)
	add_child(part)
