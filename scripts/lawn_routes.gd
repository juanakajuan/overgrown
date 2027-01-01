class_name LawnRoutes
extends Node3D
## The cut map's spare byte carries golden grass (high bit) and cleared brush
## (low bit at each pile's centre). Old masks have zeroes in both bits.

const STRIPS: Array[Vector4] = [ # endpoints in metres
	Vector4(-3.0, 7.1, -3.0, 2.3),
	Vector4(5.8, 7.6, 7.0, 2.0),
	Vector4(-8.5, -1.1, -3.6, -3.7),
	Vector4(1.1, -2.0, 3.9, -7.5),
	Vector4(-6.0, -9.0, -1.7, -6.4),
]
const CONTACT := 0.68
const CLEAR_SECONDS := 1.15

var piles: Dictionary[Vector2, Node3D] = {}
var _work: Dictionary[Vector2, float] = {}


func setup(lawn: Lawn) -> void:
	for strip in STRIPS:
		var a := Vector2(strip.x, strip.y)
		var b := Vector2(strip.z, strip.w)
		var center := a.lerp(b, 0.45)
		var index := lawn._index(center)
		# A legacy player who already mowed through here keeps the route open.
		if lawn.cut_data[index + 3] == 0 and lawn.cut_data[index] >= 200:
			lawn.cut_data[index + 3] = 1
		if not (lawn.cut_data[index + 3] & 1):
			var pile := _brush()
			pile.position = Vector3(center.x, 0, center.y)
			pile.rotation.y = -(b - a).angle() + PI / 2
			add_child(pile)
			piles[center] = pile
			_work[center] = 0.0
		var first := Vector2i((a.min(b) - Vector2.ONE + Vector2.ONE * Lawn.SIZE / 2) / Lawn.CELL)
		var last := Vector2i((a.max(b) + Vector2.ONE + Vector2.ONE * Lawn.SIZE / 2) / Lawn.CELL)
		for y in range(first.y, last.y + 1):
			for x in range(first.x, last.x + 1):
				var p := (Vector2(x, y) + Vector2.ONE * 0.5) * Lawn.CELL - Vector2.ONE * Lawn.SIZE / 2
				var edge := (0.48 + 0.075 * sin(p.dot(Vector2(5, 4)))) * Game.prestige.golden_width_scale()
				if p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) < edge:
					lawn.cut_data[(y * Lawn.RES + x) * 4 + 3] |= 128


func collide(mower: Mower, at: Vector2, dt: float) -> Vector2:
	for center in piles:
		var away := at - center
		if away.length_squared() >= CONTACT * CONTACT: continue
		var pile := piles[center]
		if mower.active and mower.want.dot(away) < -0.05:
			var cutter := not mower.is_buddy and Game.levels[&"sharp"] > 0
			_work[center] += 1.0 if cutter else dt / CLEAR_SECONDS
			pile.scale.y = 1.0 - 0.7 * minf(_work[center], 1.0)
			if _work[center] >= 1.0:
				mower.lawn.cut_data[mower.lawn._index(center) + 3] |= 1
				Effects.burst(self, pile.position + Vector3.UP * 0.2, Color("c48a43"), false)
				Sfx.play("cut_4", -9, 0.7)
				pile.queue_free()
				piles.erase(center)
				_work.erase(center)
				return at
		return center + away.normalized() * CONTACT
	return at


func hint(mower: Mower) -> String:
	var at := mower.ground()
	for center in piles:
		if at.distance_squared_to(center) < 1.6:
			return "Brush cutter ready" if Game.levels[&"sharp"] else "Keep pushing to clear brush"
	if mower.gold_area > 0:
		var rate := roundi(8.0 * (2.0 if Game.levels[&"mulch"] else 1.0) * Game.prestige.golden_bonus_multiplier())
		return "Golden grass   +%d / m²" % rate
	return ""


static func _brush() -> Node3D:
	var pile := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	var heart := StandardMaterial3D.new()
	heart.albedo_color = Color("ffd491")
	for i in 15:
		var log_mesh := CylinderMesh.new()
		log_mesh.radial_segments = 8
		log_mesh.top_radius = rng.randf_range(0.022, 0.045)
		log_mesh.bottom_radius = log_mesh.top_radius * 1.35
		log_mesh.height = rng.randf_range(0.62, 0.92)
		var stick := MeshInstance3D.new()
		stick.mesh = log_mesh
		stick.position = Vector3(0, 0.06 + i * 0.022, rng.randf_range(-0.14, 0.14))
		stick.rotation = Vector3(0, rng.randf_range(-0.95, 0.95), PI / 2 + rng.randf_range(-0.14, 0.14))
		var bark := StandardMaterial3D.new()
		bark.albedo_color = Color("784328").lerp(Color("c5884c"), rng.randf())
		stick.material_override = bark
		pile.add_child(stick)
		var end := MeshInstance3D.new()
		var wood := CylinderMesh.new()
		wood.radial_segments = 8
		wood.top_radius = log_mesh.top_radius * 0.79
		wood.bottom_radius = log_mesh.bottom_radius * 0.79
		wood.height = log_mesh.height + 0.003
		end.mesh = wood
		end.material_override = heart
		stick.add_child(end)
		if i % 2 == 0:
			var fork := MeshInstance3D.new()
			var twig := CylinderMesh.new()
			twig.radial_segments = 6
			twig.top_radius = 0.009
			twig.bottom_radius = 0.023
			twig.height = 0.33
			fork.mesh = twig
			fork.material_override = bark
			fork.position = Vector3(0.07, 0.18, 0.09)
			fork.rotation = Vector3(0.65, 0, -0.45)
			stick.add_child(fork)
	return pile
