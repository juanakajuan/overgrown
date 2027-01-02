class_name Mower
extends Node3D
## The robot: drives, cuts and emotes. A buddy is the same machine steering itself.

signal mowed(area: float, toughness: float)

const DEFAULT_SHELL := "basil"
const MODEL := "res://assets/models/mower/mower.glb"
const BODY_RADIUS := 0.30
const BLADE_MODEL_RADIUS := 0.262

var lawn: Lawn
var garden: Garden
var weather: Weather
var slot := 0                 ## which grass pusher this mower owns
var active := false
var want := Vector2.ZERO      ## requested direction on the ground plane, length 0..1
var velocity := Vector2.ZERO
var charge := 1.0
var is_buddy := false
var cut_scale := 1.0
var speed_scale := 1.0
var weather_drag := 1.0
var strain := 0.0             ## 0..1, how hard the grass is resisting

var gold_area := 0.0
var _kit: MowerKit
var _heading := 0.0
var _model: Node3D
var shell := ""
var _parts: Dictionary[String, Node3D] = {}
var _teeth: Array[Node3D] = []
var _leds: Array[StandardMaterial3D] = []
var _eye_mat: StandardMaterial3D
var _clippings: GPUParticles3D
var _dust: GPUParticles3D
var _headlight: SpotLight3D
var _spin := 0.0
var _reach := 0.95
var _blink := 2.0
var _joy := 0.0
var _bounce := 0.0
var _wobble := Vector2.ZERO
var _wobble_vel := Vector2.ZERO
var _last_vel := Vector2.ZERO
var _fresh := 0.0
var _target := Vector2.INF
var _retarget := 0.0
var _edge_retry := 0.0


func _ready() -> void:
	_model = (load(MODEL) as PackedScene).instantiate()
	_model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_model)
	for n in ["EyeL", "EyeR", "WheelL", "WheelR", "CasterL", "CasterR", "Blade", "Antenna", "Glass", "Led0", "Led1", "Led2", "Led3", "Led4"]:
		_parts[n] = _model.find_child(n, true, false)
	for i in 4:
		var tooth := _parts.Blade.find_child("Tooth%d" % i, true, false) as Node3D
		if tooth: _teeth.append(tooth)
	_eye_mat = StandardMaterial3D.new()
	_eye_mat.albedo_color = Color.BLACK
	_eye_mat.emission_enabled = true
	_eye_mat.emission = Color(1.0, 0.62, 0.24) if not is_buddy else Color(0.4, 0.9, 1.0)
	_eye_mat.emission_energy_multiplier = 0.0
	(_parts.EyeL as MeshInstance3D).material_override = _eye_mat
	(_parts.EyeR as MeshInstance3D).material_override = _eye_mat
	for i in 5:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.02, 0.03, 0.02)
		m.emission_enabled = true
		(_parts["Led%d" % i] as MeshInstance3D).material_override = m
		_leds.append(m)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.012, 0.014, 0.018)
	glass.roughness = 0.06
	glass.metallic_specular = 0.8
	glass.clearcoat_enabled = true
	(_parts.Glass as MeshInstance3D).material_override = glass
	if not is_buddy: set_shell(DEFAULT_SHELL)
	_kit = MowerKit.new()
	if is_buddy: _kit.buddy_index = slot - 1
	_model.add_child(_kit)
	_headlight = SpotLight3D.new()
	_headlight.position = Vector3(0, 0.19, -0.30)
	_headlight.rotation.x = deg_to_rad(-9)
	_headlight.light_color = _eye_mat.emission
	_headlight.spot_range = 3.2
	_headlight.spot_angle = 38
	_headlight.light_energy = 0
	add_child(_headlight)
	_clippings = Effects.clippings()
	_clippings.position = Vector3(0, 0.07, 0)
	add_child(_clippings)
	_dust = Effects.dust()
	add_child(_dust)


## Keep the live wheel, blade, blink and battery animations across preview shots.
func set_shell(id: String) -> void:
	if shell == id: return
	shell = id
	var path := "res://assets/models/mower/%s.glb" % shell
	var source := (load(path) as PackedScene).instantiate()
	for part in ["Body", "Glass", "EyeL", "EyeR", "Led0", "Led1", "Led2", "Led3", "Led4"]:
		var target := _model.find_child(part, true, false) as MeshInstance3D
		target.mesh = (source.find_child(part, true, false) as MeshInstance3D).mesh
	_parts.Antenna.position = Vector3(-0.175, 0.245, 0.145)
	source.free()
	if _kit: _kit._fit()


func place(at: Vector2, heading: float) -> void:
	var y := Pond.surface_height(at) if lawn and lawn.pond else 0.0
	position = Vector3(at.x, y, at.y)
	_heading = heading
	_target = Vector2.INF
	_edge_retry = 0.0
	rotation.y = heading
	velocity = Vector2.ZERO
	_last_vel = Vector2.ZERO
	reset_physics_interpolation()


func forward() -> Vector2: return Vector2(-sin(_heading), -cos(_heading))
func ground() -> Vector2: return Vector2(position.x, position.z)
func cheer() -> void: _joy = 1.0
func celebrate_upgrade() -> void: _joy = 1.0; _bounce = 1.0


func _physics_process(dt: float) -> void:
	if is_buddy and active: steer_self(dt)
	var max_speed := Game.speed() * speed_scale
	var throttle := minf(want.length(), 1.0) if active else 0.0
	var goal_speed := 0.0
	if throttle > 0.05:
		var target := atan2(-want.x, -want.y)
		var diff := angle_difference(_heading, target)
		var turn_scale := lerpf(0.65, 1.0, throttle)
		_heading += clampf(diff, -5.2 * turn_scale * dt, 5.2 * turn_scale * dt) * (0.35 + 0.65 * minf(absf(diff) * 2.0, 1.0))
		goal_speed = max_speed * throttle * clampf(cos(diff) * 1.1, 0.12, 1.0) * lerpf(1.0, 0.35, strain) * weather_drag
		if lawn.pond and Pond.is_shallow(ground()):
			goal_speed *= Game.shallow_speed()
		if lawn.vineyard and Vineyard.is_lavender(ground()):
			goal_speed *= 1.18
	velocity = velocity.lerp(forward() * goal_speed, 1.0 - exp(-dt * (6.5 if throttle > 0.05 else 4.5)))
	var at := ground() + velocity * dt
	for o in lawn.obstacles:
		var away := at - Vector2(o.x, o.y)
		var gap := o.z * 0.86 + BODY_RADIUS * 0.8
		if away.length() < gap: at = Vector2(o.x, o.y) + away.normalized() * gap
	at = lawn.routes.collide(self, at, dt)
	if lawn.pond:
		at = lawn.pond.collide(self, at, dt)
	if lawn.greenhouse:
		at = lawn.greenhouse.collide(self, at, dt)
	if lawn.vineyard:
		at = lawn.vineyard.collide(self, at, dt)
	if lawn.estate:
		at = lawn.estate.collide(self, at, dt)
	if lawn.is_zen():
		at = lawn.zen_collide(at, BODY_RADIUS)
	var lim := lawn.half - 0.42
	at = at.clamp(Vector2(-lim, -lim), Vector2(lim, lim))
	var y := Pond.surface_height(at) if lawn.pond else 0.0
	position = Vector3(at.x, y, at.y)
	rotation.y = _heading

	var speed := velocity.length()
	gold_area = 0.0
	var got := Vector3.ZERO
	var buddy_penalty := 4 if (lawn.estate or lawn.vineyard) else (3 if lawn.greenhouse else (2 if lawn.pond else 1))
	var power := maxi(1, Game.cut_power() - buddy_penalty + 2 * Game.levels[&"elite_buddy"]) if is_buddy else Game.cut_power()
	if active and speed > 0.08:
		got = lawn.cut(at, Game.cut_radius() * cut_scale, forward(), power)
		gold_area = got.z
	var resist := 0.0
	if got.x > 0:
		var extra_passes := maxi(0, lawn.required_passes_at(at) - power)
		resist = (1.0 - Game.drag(got.y, extra_passes)) / 0.65
		mowed.emit(got.x, got.y)
	strain = lerpf(strain, resist, 1.0 - exp(-dt * 7.0))
	var expect := maxf(speed * dt * Game.cut_radius() * cut_scale * 2.0, 0.0001)
	_fresh = lerpf(_fresh, clampf(got.x / expect, 0, 1), 1.0 - exp(-dt * 9.0))
	lawn.push(slot, position, Game.cut_radius() * cut_scale + 0.42)


func eco_active() -> bool:
	return active and not is_buddy and Game.levels[&"battery"] >= Game.ECO_LEVEL \
		and velocity.length() > 0.15 and _fresh < 0.05


func battery_drain() -> float:
	if velocity.length() <= 0.15: return 0.15
	var env_load := GrandEstate.battery_load(ground()) if lawn.estate else (Greenhouse.battery_load(ground()) if lawn.greenhouse else (Pond.battery_load(ground()) if lawn.pond else 1.0))
	return (0.5 if eco_active() else 1.0) * Game.flow_drain_scale() * env_load


func fresh() -> float: return _fresh


func configure_buddy() -> void:
	speed_scale = Game.buddy_scale(&"buddy_motor")
	cut_scale = Game.buddy_scale(&"buddy_blades")
	active = Game.buddy_modes[slot - 1] != "Pause"
	want = Vector2.ZERO
	_target = Vector2.INF
	_edge_retry = 0.0
	if not active:
		velocity = Vector2.ZERO
		if lawn: place(BuddyRoles.dock_spot(lawn, slot - 1), BuddyRoles.dock_heading(slot - 1))


func _target_valid(mode: String, p: Vector2) -> bool:
	if p == Vector2.INF: return false
	if mode == "Sweeper":
		if lawn.routes and lawn.routes.piles.has(p): return true
		if lawn.pond and lawn.pond.reeds.has(p): return true
		if lawn.vineyard and lawn.vineyard.brush.has(p): return true
	return lawn.is_uncut(p)


## Heads for uncut grass, preferring role-specific targets for buddies.
func steer_self(dt: float) -> void:
	if lawn.cut_cells >= lawn.mowable_cells:
		want = Vector2.ZERO
		return
	_retarget -= dt
	_edge_retry -= dt
	var at := ground()
	var mode := Game.buddy_modes[slot - 1] if is_buddy else "Roam"
	if is_buddy and mode != "Roam" and _edge_retry <= 0:
		if _target != Vector2.INF and _target_valid(mode, _target) and _retarget <= 0:
			_edge_retry = 5.0
		elif not _target_valid(mode, _target):
			_target = BuddyRoles.pick_target(self, mode, at)
			_retarget = 5.0
			if _target == Vector2.INF: _edge_retry = 6.0
	var multi_pass := lawn.pond != null or lawn.greenhouse != null or lawn.vineyard != null or lawn.estate != null
	var reach := maxf(0.15, Game.cut_radius() * cut_scale * 0.65) if multi_pass else 0.15
	if _target == Vector2.INF or at.distance_to(_target) < reach or _retarget < 0 or not _target_valid(mode, _target):
		_retarget = 5.0
		_target = Vector2.INF
		# prefer something nearby and ahead, widen the search when the area is done
		for ring in [0.8, 1.6, 3.0, 6.0, 12.0, 20.0, 32.0]:
			if multi_pass and ring < reach * 1.7: continue
			var best := -INF
			for i in 14:
				var d := Vector2.from_angle(randf() * TAU)
				var p: Vector2 = at + d * ring * randf_range(0.6, 1.0)
				if lawn.pond and ring <= 12.0 and Pond.is_blocked_water(at.lerp(p, 0.5)): continue
				if lawn.greenhouse and ring <= 12.0 and Greenhouse.is_planter(at.lerp(p, 0.5)): continue
				if lawn.vineyard and ring <= 12.0 and Vineyard.is_wall(at.lerp(p, 0.5)): continue
				if lawn.estate and ring <= 12.0 and (GrandEstate.is_parterre(at.lerp(p, 0.5)) or GrandEstate.is_fountain(at.lerp(p, 0.5))): continue
				if lawn.is_uncut(p) and d.dot(forward()) > best:
					best = d.dot(forward())
					_target = p
			if _target != Vector2.INF: break
		if _target == Vector2.INF: _target = lawn.nearest_uncut(at)
	var goal := Pond.waypoint(at, _target) if (lawn.pond and _target != Vector2.INF) else _target
	want = Vector2.ZERO if goal == Vector2.INF else (goal - at).normalized()


func _process(dt: float) -> void:
	var speed := velocity.length()
	if _kit:
		_kit.show_eco(eco_active())
		_kit.show_solar(lawn != null and lawn.greenhouse != null and Greenhouse.on_solar_pad(ground()) >= 0)
	var fwd := velocity.dot(forward())
	for w: String in ["WheelL", "WheelR"]: _parts[w].rotate_object_local(Vector3.RIGHT, -fwd * dt / 0.118)
	for w: String in ["CasterL", "CasterR"]: _parts[w].rotate_object_local(Vector3.RIGHT, -fwd * dt / 0.05)
	_spin = lerpf(_spin, (34.0 - 16.0 * strain) if active else 0.0, 1.0 - exp(-dt * 3.0))
	_parts.Blade.rotate_y(_spin * dt)
	# blades fold in while parked; extend only the teeth so the hub disc stays tucked under the shell
	_reach = lerpf(_reach, Game.cut_radius() * (cut_scale / scale.x if is_buddy else cut_scale) / BLADE_MODEL_RADIUS if active else 0.95, 1.0 - exp(-dt * 6.0))
	for tooth in _teeth:
		tooth.scale = Vector3(_reach, 1, 1)

	# body language: lean into acceleration
	var accel := (velocity - _last_vel) / maxf(dt, 0.001)
	_last_vel = velocity
	var side := Vector2(cos(_heading), -sin(_heading))
	var t := Time.get_ticks_msec() / 1000.0
	_model.rotation.x = lerpf(_model.rotation.x, clampf(accel.dot(forward()) * 0.012, -0.08, 0.08), dt * 8)
	_model.rotation.z = lerpf(_model.rotation.z, clampf(accel.dot(side) * 0.010, -0.09, 0.09), dt * 8)
	_joy = maxf(0, _joy - dt * 1.4)
	_bounce = maxf(0.0, _bounce - dt * 2.2)
	var hop := absf(sin(_joy * PI * 2.5)) * _joy * 0.12
	var dock_paused := is_buddy and not active
	if _bounce > 0.0:
		var wave := sin(_bounce * PI * 2.0)
		hop = maxf(hop, absf(wave) * _bounce * 0.16)
		var stretch := 1.0 + wave * _bounce * 0.10
		var squash := 1.0 / sqrt(maxf(stretch, 0.5))
		_model.scale = Vector3(squash, stretch, squash)
	elif dock_paused:
		var breath := sin(t * 2.4 + slot * 1.4)
		hop = maxf(hop, (0.5 + 0.5 * breath) * 0.016)
		_model.scale = Vector3(1.0 + breath * 0.018, 1.0 - breath * 0.022, 1.0 + breath * 0.018)
	elif _model.scale != Vector3.ONE:
		_model.scale = _model.scale.lerp(Vector3.ONE, 1.0 - exp(-dt * 16.0))
	_model.position.y = hop

	_wobble_vel += (-_wobble * 190.0 - _wobble_vel * 5.0 - Vector2(accel.dot(side), accel.dot(forward())) * 1.6) * dt
	_wobble += _wobble_vel * dt
	_wobble = _wobble.limit_length(0.6)
	if dock_paused:
		_parts.Antenna.rotation = Vector3(0.20 + sin(t * 1.8 + slot) * 0.05, 0, 0.08 + cos(t * 1.5 + slot) * 0.04)
	else:
		_parts.Antenna.rotation = Vector3(0.24 - _wobble.y, 0, 0.1 - _wobble.x)

	# eyes
	_blink -= dt
	if _blink < -0.13: _blink = randf_range(1.6, 5.0)
	var lid := 0.08 if _blink < 0 else 1.0
	lid *= 1.0 - 0.45 * strain
	if _joy > 0: lid = 0.35
	if not active: lid = 0.12
	for e: String in ["EyeL", "EyeR"]:
		var eye := _parts[e]
		var c := (eye as MeshInstance3D).mesh.get_aabb().get_center()
		var s := lerpf(eye.scale.y, lid, 1.0 - exp(-dt * 26))
		eye.scale = Vector3(1, s, 1)
		eye.position.y = c.y * (1 - s)
	var glow := 1.0 if active else (0.35 + 0.18 * sin(t * 2.4 + slot) if dock_paused else 0.12)
	_eye_mat.emission_energy_multiplier = lerpf(_eye_mat.emission_energy_multiplier, 3.4 * glow, dt * 5)
	_headlight.light_energy = lerpf(_headlight.light_energy, 0.7 if active else 0.0, dt * 4)
	if _kit and is_buddy:
		_kit.set_charge_glow(0.45 + 0.55 * (0.5 + 0.5 * sin(t * 2.4 + slot)) if dock_paused else 0.0)
	for i in 5:
		if dock_paused:
			var charge_wave := 0.30 + 0.70 * (0.5 + 0.5 * sin(t * 3.2 - i * 0.65))
			_leds[i].emission = Color(0.32, 0.96, 0.80)
			_leds[i].emission_energy_multiplier = 2.6 * charge_wave
		else:
			var on := charge > i / 5.0
			var low := charge < 0.25
			var pulse := 1.0 if not low else 0.5 + 0.5 * sin(t * 10)
			_leds[i].emission = Color(1.0, 0.22, 0.10) if low else Color(0.45, 1.0, 0.35)
			_leds[i].emission_energy_multiplier = (2.2 * pulse) if on else 0.03

	var density := Accessibility.particle_scale()
	_clippings.amount_ratio = clampf(_fresh * density, 0.0, 1.0)
	_clippings.emitting = active and _fresh > 0.04
	_dust.amount_ratio = density
	_dust.emitting = active and speed > 0.4 and _fresh > 0.2
