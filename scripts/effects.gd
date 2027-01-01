class_name Effects
## Particle recipes.


static func _ramp(stops: Dictionary[float, Color]) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(stops.keys())
	g.colors = PackedColorArray(stops.values())
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


static func _curve(points: Array[Vector2]) -> CurveTexture:
	var c := Curve.new()
	for p in points: c.add_point(p)
	var t := CurveTexture.new()
	t.curve = c
	return t


static func _soft_dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	return t


## Shredded blades thrown up and out behind the disc.
static func clippings() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 420
	p.lifetime = 1.15
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 4, 8))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3.UP
	m.emission_ring_radius = 0.30
	m.emission_ring_inner_radius = 0.16
	m.emission_ring_height = 0.05
	m.direction = Vector3(0, 1, 0.55)
	m.spread = 48
	m.initial_velocity_min = 0.9
	m.initial_velocity_max = 2.7
	m.gravity = Vector3(0, -5.2, 0)
	m.damping_min = 0.6
	m.damping_max = 1.6
	m.angular_velocity_min = -500
	m.angular_velocity_max = 500
	m.angle_min = -180
	m.angle_max = 180
	m.particle_flag_rotate_y = true
	m.scale_min = 0.5
	m.scale_max = 1.3
	m.scale_curve = _curve([Vector2(0, 0.6), Vector2(0.1, 1), Vector2(0.75, 1), Vector2(1, 0)])
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.6
	m.turbulence_noise_scale = 2.0
	m.turbulence_influence_min = 0.02
	m.turbulence_influence_max = 0.10
	m.color_initial_ramp = _ramp({0.0: Color(0.13, 0.30, 0.05), 0.55: Color(0.30, 0.48, 0.09), 0.85: Color(0.55, 0.60, 0.16), 1.0: Color(0.72, 0.60, 0.28)})
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.0075, 0.048)
	var s := StandardMaterial3D.new()
	s.vertex_color_use_as_albedo = true
	s.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.roughness = 0.7
	s.backlight_enabled = true
	s.backlight = Color(0.35, 0.5, 0.12)
	q.material = s
	p.draw_pass_1 = q
	return p


static func dust() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 26
	p.lifetime = 1.7
	p.local_coords = false
	p.emitting = false
	p.position = Vector3(0, 0.12, 0.2)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.22
	m.direction = Vector3.UP
	m.spread = 60
	m.initial_velocity_min = 0.1
	m.initial_velocity_max = 0.45
	m.gravity = Vector3(0.12, 0.10, 0.08)
	m.scale_min = 0.5
	m.scale_max = 1.2
	m.scale_curve = _curve([Vector2(0, 0.3), Vector2(1, 1)])
	m.color_ramp = _ramp({0.0: Color(1, 0.9, 0.62, 0), 0.2: Color(1, 0.88, 0.58, 0.022), 1.0: Color(1, 0.85, 0.55, 0)})
	p.process_material = m
	p.draw_pass_1 = _sprite(0.55, false)
	return p


static func _sprite(size: float, additive: bool, energy := 0.0) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var s := StandardMaterial3D.new()
	s.albedo_texture = _soft_dot()
	s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.vertex_color_use_as_albedo = true
	s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if additive else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	s.proximity_fade_enabled = not additive
	s.proximity_fade_distance = 0.25
	if additive:
		s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		s.albedo_color = Color.WHITE * (1.0 + energy)
	q.material = s
	return q


## Pollen drifting through the light. Follows the camera target.
static func pollen() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 260
	p.lifetime = 9
	p.preprocess = 9
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-9, -1, -9), Vector3(18, 6, 18))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(7, 1.2, 7)
	m.emission_shape_offset = Vector3(0, 1.1, -1)
	m.gravity = Vector3.ZERO
	m.initial_velocity_min = 0.03
	m.initial_velocity_max = 0.16
	m.direction = Vector3(0.8, 0.1, 0.6)
	m.spread = 60
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.5
	m.turbulence_noise_scale = 3.0
	m.turbulence_influence_min = 0.02
	m.turbulence_influence_max = 0.06
	m.scale_min = 0.4
	m.scale_max = 1.3
	m.color_ramp = _ramp({0.0: Color(1, 0.85, 0.5, 0), 0.25: Color(1, 0.86, 0.52, 0.75), 0.75: Color(1, 0.8, 0.45, 0.7), 1.0: Color(1, 0.8, 0.4, 0)})
	p.process_material = m
	p.draw_pass_1 = _sprite(0.013, true, 0.3)
	return p


static func falling_petals() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = Accessibility.scaled_particle_amount(90)
	p.lifetime = 7
	p.preprocess = 7
	p.visibility_aabb = AABB(Vector3(-7, -5, -7), Vector3(14, 8, 14))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(3.6, 0.8, 3.6)
	m.gravity = Vector3(0.05, -0.12, 0.04)
	m.direction = Vector3(0.6, -0.6, 0.4)
	m.initial_velocity_min = 0.15
	m.initial_velocity_max = 0.4
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.8
	m.turbulence_influence_min = 0.03
	m.turbulence_influence_max = 0.09
	m.angle_max = 360
	m.angular_velocity_min = -90
	m.angular_velocity_max = 90
	m.particle_flag_rotate_y = true
	m.scale_min = 0.6
	m.scale_max = 1.2
	m.color = Color(0.66, 0.48, 0.92)
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.03, 0.045)
	q.orientation = PlaneMesh.FACE_Y
	var s := StandardMaterial3D.new()
	s.vertex_color_use_as_albedo = true
	s.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.backlight_enabled = true
	s.backlight = Color(0.5, 0.35, 0.7)
	q.material = s
	p.draw_pass_1 = q
	return p


## One-shot puff: petals from a flower, or sparks from a find. Frees itself.
static func burst(parent: Node, at: Vector3, color: Color, sparks: bool) -> void:
	var p := GPUParticles3D.new()
	p.amount = Accessibility.scaled_particle_amount(60 if sparks else 16, true)
	p.lifetime = 1.5 if sparks else 1.2
	p.one_shot = true
	p.explosiveness = 0.95
	p.position = at
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = 65
	m.initial_velocity_min = 0.8
	m.initial_velocity_max = 3.4 if sparks else 2.0
	m.gravity = Vector3(0, -2.2, 0)
	m.damping_min = 1.0
	m.damping_max = 2.2
	m.angular_velocity_min = -400
	m.angular_velocity_max = 400
	m.scale_min = 0.5
	m.scale_max = 1.4
	m.scale_curve = _curve([Vector2(0, 1), Vector2(0.6, 1), Vector2(1, 0)])
	m.color = color
	p.process_material = m
	if sparks:
		p.draw_pass_1 = _sprite(0.028, true, 1.2)
	else:
		var q := QuadMesh.new()
		q.size = Vector2(0.022, 0.034)
		var s := StandardMaterial3D.new()
		s.vertex_color_use_as_albedo = true
		s.cull_mode = BaseMaterial3D.CULL_DISABLED
		s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		s.backlight_enabled = true
		s.backlight = color * 0.6
		q.material = s
		p.draw_pass_1 = q
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true


static func _droplet_mesh(size: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var s := StandardMaterial3D.new()
	s.albedo_texture = _soft_dot()
	s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.vertex_color_use_as_albedo = true
	s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	s.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = s
	return q


## One-shot woody splinters from a smashed bramble. Frees itself.
static func bramble_debris(parent: Node, at: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = Accessibility.scaled_particle_amount(42, true)
	p.lifetime = 0.95
	p.one_shot = true
	p.explosiveness = 0.92
	p.position = at
	p.local_coords = false
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.24
	m.direction = Vector3.UP
	m.spread = 68.0
	m.initial_velocity_min = 1.4
	m.initial_velocity_max = 3.6
	m.gravity = Vector3(0, -6.4, 0)
	m.damping_min = 0.8
	m.damping_max = 1.8
	m.angular_velocity_min = -540
	m.angular_velocity_max = 540
	m.particle_flag_rotate_y = true
	m.scale_min = 0.65
	m.scale_max = 1.45
	m.scale_curve = _curve([Vector2(0, 0.8), Vector2(0.15, 1.0), Vector2(0.78, 0.9), Vector2(1, 0)])
	m.color_initial_ramp = _ramp({0.0: Color("3b2414"), 0.4: Color("6e4425"), 0.75: Color("4a5d22"), 1.0: Color("9e7844")})
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.085)
	var s := StandardMaterial3D.new()
	s.vertex_color_use_as_albedo = true
	s.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.roughness = 0.85
	s.backlight_enabled = true
	s.backlight = Color(0.32, 0.20, 0.09)
	q.material = s
	p.draw_pass_1 = q
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true
	return p


## One-shot reed shreds flung from a sliced clump. Frees itself.
static func reed_debris(parent: Node, at: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = Accessibility.scaled_particle_amount(48, true)
	p.lifetime = 1.15
	p.one_shot = true
	p.explosiveness = 0.90
	p.position = at
	p.local_coords = false
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.22
	m.direction = Vector3.UP
	m.spread = 58.0
	m.initial_velocity_min = 1.6
	m.initial_velocity_max = 3.8
	m.gravity = Vector3(0, -4.6, 0)
	m.damping_min = 1.0
	m.damping_max = 2.4
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.55
	m.turbulence_noise_scale = 2.2
	m.turbulence_influence_min = 0.04
	m.turbulence_influence_max = 0.12
	m.angular_velocity_min = -420
	m.angular_velocity_max = 420
	m.particle_flag_rotate_y = true
	m.scale_min = 0.6
	m.scale_max = 1.35
	m.scale_curve = _curve([Vector2(0, 0.8), Vector2(0.15, 1.0), Vector2(0.8, 0.85), Vector2(1, 0)])
	m.color_initial_ramp = _ramp({0.0: Color("3b752c"), 0.4: Color("6da642"), 0.75: Color("6b3f22"), 1.0: Color("e4d9b0")})
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.016, 0.11)
	var s := StandardMaterial3D.new()
	s.vertex_color_use_as_albedo = true
	s.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.roughness = 0.68
	s.backlight_enabled = true
	s.backlight = Color(0.45, 0.58, 0.22)
	q.material = s
	p.draw_pass_1 = q
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true
	return p


## One-shot emerald ivy leaves flung from a sheared vine clump. Frees itself.
static func ivy_debris(parent: Node, at: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = Accessibility.scaled_particle_amount(46, true)
	p.lifetime = 1.1
	p.one_shot = true
	p.explosiveness = 0.90
	p.position = at
	p.local_coords = false
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.24
	m.direction = Vector3.UP
	m.spread = 62.0
	m.initial_velocity_min = 1.5
	m.initial_velocity_max = 3.6
	m.gravity = Vector3(0, -4.4, 0)
	m.damping_min = 1.0
	m.damping_max = 2.4
	m.angular_velocity_min = -420
	m.angular_velocity_max = 420
	m.particle_flag_rotate_y = true
	m.scale_min = 0.65
	m.scale_max = 1.35
	m.scale_curve = _curve([Vector2(0, 0.8), Vector2(0.15, 1.0), Vector2(0.8, 0.85), Vector2(1, 0)])
	m.color_initial_ramp = _ramp({0.0: Color("1a5e3a"), 0.45: Color("328c54"), 0.8: Color("66b868"), 1.0: Color("d9f2b8")})
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.036, 0.068)
	var s := StandardMaterial3D.new()
	s.vertex_color_use_as_albedo = true
	s.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.roughness = 0.62
	s.backlight_enabled = true
	s.backlight = Color(0.28, 0.62, 0.34)
	q.material = s
	p.draw_pass_1 = q
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true
	return p


## Looping warm golden solar motes rising from an active solar recharge pad.
static func solar_motes() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = Accessibility.scaled_particle_amount(28)
	p.lifetime = 1.25
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3.UP
	m.emission_ring_radius = 1.15
	m.emission_ring_inner_radius = 0.15
	m.emission_ring_height = 0.06
	m.direction = Vector3.UP
	m.spread = 14.0
	m.initial_velocity_min = 0.65
	m.initial_velocity_max = 1.35
	m.gravity = Vector3(0, 0.2, 0)
	m.scale_min = 0.5
	m.scale_max = 1.1
	m.scale_curve = _curve([Vector2(0, 0.0), Vector2(0.2, 1.0), Vector2(0.85, 0.8), Vector2(1, 0.0)])
	m.color_initial_ramp = _ramp({0.0: Color(1.0, 0.86, 0.36, 0.9), 0.6: Color(1.0, 0.95, 0.62, 0.95), 1.0: Color(0.7, 1.0, 0.86, 0.85)})
	p.process_material = m
	p.draw_pass_1 = _droplet_mesh(0.085)
	return p


## One-shot water droplet ring from the mower splashing in the shallows. Frees itself.
static func water_splash(parent: Node, at: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = Accessibility.scaled_particle_amount(44, true)
	p.lifetime = 0.72
	p.one_shot = true
	p.explosiveness = 0.90
	p.position = at
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3.UP
	m.emission_ring_radius = 0.34
	m.emission_ring_inner_radius = 0.14
	m.emission_ring_height = 0.06
	m.direction = Vector3.UP
	m.spread = 54.0
	m.initial_velocity_min = 1.4
	m.initial_velocity_max = 3.2
	m.gravity = Vector3(0, -7.8, 0)
	m.damping_min = 0.4
	m.damping_max = 1.0
	m.scale_min = 0.55
	m.scale_max = 1.45
	m.scale_curve = _curve([Vector2(0, 0.5), Vector2(0.15, 1.1), Vector2(0.75, 0.8), Vector2(1, 0)])
	m.color_initial_ramp = _ramp({0.0: Color(0.52, 0.86, 0.98, 0.92), 0.55: Color(0.78, 0.95, 1.0, 0.95), 1.0: Color(0.98, 1.0, 1.0, 0.96)})
	m.color_ramp = _ramp({0.0: Color(1, 1, 1, 0.95), 0.7: Color(1, 1, 1, 0.85), 1.0: Color(1, 1, 1, 0.0)})
	p.process_material = m
	p.draw_pass_1 = _droplet_mesh(0.072)
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true
	return p


## One-shot juicy flesh and drop burst from a squashed apple. Frees itself.
static func apple_squish(parent: Node, at: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = Accessibility.scaled_particle_amount(36, true)
	p.lifetime = 0.75
	p.one_shot = true
	p.explosiveness = 0.95
	p.position = at
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.16
	m.direction = Vector3.UP
	m.spread = 72.0
	m.initial_velocity_min = 1.2
	m.initial_velocity_max = 3.0
	m.gravity = Vector3(0, -6.2, 0)
	m.scale_min = 0.5
	m.scale_max = 1.35
	m.scale_curve = _curve([Vector2(0, 0.6), Vector2(0.15, 1.0), Vector2(0.8, 0.7), Vector2(1, 0)])
	m.color_initial_ramp = _ramp({0.0: Color("d91e18"), 0.45: Color("ff442b"), 0.8: Color("ffe5a0"), 1.0: Color("86bd31")})
	m.color_ramp = _ramp({0.0: Color(1, 1, 1, 0.95), 0.75: Color(1, 1, 1, 0.85), 1.0: Color(1, 1, 1, 0.0)})
	p.process_material = m
	p.draw_pass_1 = _droplet_mesh(0.058)
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true
	return p


## One-shot upgrade celebration: warm sparks and confetti. Frees itself.
static func upgrade_celebration(parent: Node, at: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = at
	var sparks := GPUParticles3D.new()
	sparks.amount = Accessibility.scaled_particle_amount(72, true)
	sparks.lifetime = 1.35
	sparks.one_shot = true
	sparks.explosiveness = 0.94
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ParticleProcessMaterial.new()
	sm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	sm.emission_ring_axis = Vector3.UP
	sm.emission_ring_radius = 0.35
	sm.emission_ring_inner_radius = 0.08
	sm.emission_ring_height = 0.05
	sm.direction = Vector3.UP
	sm.spread = 65.0
	sm.initial_velocity_min = 1.8
	sm.initial_velocity_max = 4.2
	sm.gravity = Vector3(0, -3.2, 0)
	sm.damping_min = 1.2
	sm.damping_max = 2.4
	sm.scale_min = 0.6
	sm.scale_max = 1.5
	sm.scale_curve = _curve([Vector2(0, 1), Vector2(0.65, 1), Vector2(1, 0)])
	sm.color_initial_ramp = _ramp({0.0: Color(1.0, 0.92, 0.45), 0.5: Color(1.0, 0.72, 0.22), 1.0: Color(0.55, 0.95, 0.65)})
	sparks.process_material = sm
	sparks.draw_pass_1 = _sprite(0.048, true, 1.4)
	var confetti := GPUParticles3D.new()
	confetti.amount = Accessibility.scaled_particle_amount(44, true)
	confetti.lifetime = 1.55
	confetti.one_shot = true
	confetti.explosiveness = 0.92
	var cm := ParticleProcessMaterial.new()
	cm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	cm.emission_sphere_radius = 0.25
	cm.direction = Vector3.UP
	cm.spread = 70.0
	cm.initial_velocity_min = 1.5
	cm.initial_velocity_max = 3.6
	cm.gravity = Vector3(0, -2.4, 0)
	cm.damping_min = 1.4
	cm.damping_max = 2.6
	cm.turbulence_enabled = true
	cm.turbulence_noise_strength = 0.6
	cm.turbulence_noise_scale = 2.0
	cm.turbulence_influence_min = 0.04
	cm.turbulence_influence_max = 0.12
	cm.angular_velocity_min = -480
	cm.angular_velocity_max = 480
	cm.particle_flag_rotate_y = true
	cm.scale_min = 0.6
	cm.scale_max = 1.3
	cm.scale_curve = _curve([Vector2(0, 1), Vector2(0.75, 1), Vector2(1, 0)])
	cm.color_initial_ramp = _ramp({0.0: Color("ffd642"), 0.35: Color("ff7849"), 0.7: Color("66e0a3"), 1.0: Color("7cc8ff")})
	confetti.process_material = cm
	var cq := QuadMesh.new()
	cq.size = Vector2(0.028, 0.048)
	var cs := StandardMaterial3D.new()
	cs.vertex_color_use_as_albedo = true
	cs.cull_mode = BaseMaterial3D.CULL_DISABLED
	cs.backlight_enabled = true
	cs.backlight = Color(0.6, 0.6, 0.6)
	cq.material = cs
	confetti.draw_pass_1 = cq
	root.add_child(sparks)
	root.add_child(confetti)
	parent.add_child(root)
	confetti.finished.connect(root.queue_free)
	sparks.emitting = true
	confetti.emitting = true
	return root


## Slow glints above something hidden in the grass.
static func glint() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 9
	p.lifetime = 2.2
	p.preprocess = 2
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.22
	m.direction = Vector3.UP
	m.spread = 15
	m.initial_velocity_min = 0.15
	m.initial_velocity_max = 0.4
	m.gravity = Vector3.ZERO
	m.scale_min = 0.5
	m.scale_max = 1.4
	m.scale_curve = _curve([Vector2(0, 0), Vector2(0.3, 1), Vector2(1, 0)])
	m.color = Color(1.0, 0.72, 0.30)
	p.process_material = m
	p.draw_pass_1 = _sprite(0.034, true, 0.9)
	return p


## Warm rising shimmer and soft sunlit wisp marking a stray uncut patch.
static func patch_beacon() -> Node3D:
	var root := Node3D.new()
	var p := GPUParticles3D.new()
	p.amount = 14
	p.lifetime = 1.6
	p.preprocess = 1.5
	p.position = Vector3(0, 0.08, 0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3.UP
	m.emission_ring_radius = 0.24
	m.emission_ring_inner_radius = 0.04
	m.emission_ring_height = 0.06
	m.direction = Vector3.UP
	m.spread = 12
	m.initial_velocity_min = 0.45
	m.initial_velocity_max = 0.85
	m.gravity = Vector3.ZERO
	m.scale_min = 0.6
	m.scale_max = 1.3
	m.scale_curve = _curve([Vector2(0, 0), Vector2(0.25, 1), Vector2(0.75, 0.85), Vector2(1, 0)])
	m.color_ramp = _ramp({0.0: Color(1.0, 0.82, 0.41, 0), 0.25: Color(1.0, 0.78, 0.38, 0.85), 0.7: Color(0.95, 0.48, 0.25, 0.65), 1.0: Color(0.95, 0.42, 0.22, 0)})
	p.process_material = m
	p.draw_pass_1 = _sprite(0.06, true, 0.85)
	root.add_child(p)
	var glow := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.42, 1.35)
	var s := StandardMaterial3D.new()
	s.albedo_texture = _soft_dot()
	s.albedo_color = Color(1.0, 0.76, 0.38, 0.38)
	s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = s
	glow.mesh = q
	glow.position = Vector3(0, 0.72, 0)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	root.add_child(glow)
	return root


## Cool sparkling dew motes drifting over uncut morning grass.
static func dew_sparkles() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 140
	p.lifetime = 3.2
	p.preprocess = 3.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-10, -1, -10), Vector3(20, 4, 20))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(8.0, 0.25, 8.0)
	m.emission_shape_offset = Vector3(0, 0.32, 0)
	m.gravity = Vector3.ZERO
	m.direction = Vector3(0.2, 1.0, 0.1)
	m.spread = 35.0
	m.initial_velocity_min = 0.03
	m.initial_velocity_max = 0.12
	m.scale_min = 0.5
	m.scale_max = 1.4
	m.scale_curve = _curve([Vector2(0, 0), Vector2(0.3, 1), Vector2(0.7, 0.9), Vector2(1, 0)])
	m.color_ramp = _ramp({0.0: Color(0.78, 0.96, 1.0, 0), 0.35: Color(0.86, 0.98, 1.0, 0.9), 0.75: Color(0.95, 1.0, 0.85, 0.8), 1.0: Color(0.8, 0.95, 1.0, 0)})
	p.process_material = m
	p.draw_pass_1 = _sprite(0.032, true, 0.9)
	return p


## Gentle falling rain streaks following the camera target.
static func rain() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 460
	p.lifetime = 0.85
	p.preprocess = 1.2
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-12, -2, -12), Vector3(24, 14, 24))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(9.5, 0.5, 9.5)
	m.emission_shape_offset = Vector3(0, 7.2, 0)
	m.direction = Vector3(0.14, -1.0, 0.08)
	m.spread = 4.0
	m.initial_velocity_min = 10.5
	m.initial_velocity_max = 13.0
	m.gravity = Vector3(0, -4.0, 0)
	m.scale_min = 0.75
	m.scale_max = 1.2
	m.color_ramp = _ramp({0.0: Color(0.78, 0.88, 0.98, 0.0), 0.15: Color(0.82, 0.91, 1.0, 0.52), 0.85: Color(0.76, 0.88, 0.98, 0.45), 1.0: Color(0.76, 0.88, 0.98, 0.0)})
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.014, 0.44)
	var s := StandardMaterial3D.new()
	s.albedo_texture = _soft_dot()
	s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.vertex_color_use_as_albedo = true
	s.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = s
	p.draw_pass_1 = q
	return p


## Subtle ground impact specks during gentle rain.
static func rain_splashes() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 110
	p.lifetime = 0.35
	p.preprocess = 0.5
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-10, -1, -10), Vector3(20, 3, 20))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(8.5, 0.04, 8.5)
	m.emission_shape_offset = Vector3(0, 0.08, 0)
	m.direction = Vector3.UP
	m.spread = 48.0
	m.initial_velocity_min = 0.35
	m.initial_velocity_max = 0.85
	m.gravity = Vector3(0, -4.5, 0)
	m.scale_min = 0.5
	m.scale_max = 1.1
	m.scale_curve = _curve([Vector2(0, 0.4), Vector2(0.35, 1.0), Vector2(1, 0)])
	m.color_ramp = _ramp({0.0: Color(0.84, 0.93, 1.0, 0.45), 1.0: Color(0.84, 0.93, 1.0, 0.0)})
	p.process_material = m
	p.draw_pass_1 = _droplet_mesh(0.036)
	return p
