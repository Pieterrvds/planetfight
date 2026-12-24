class_name Effects
extends RefCounted
## Explosions, smoke and flying rocks, all from one soft puff.

## More than this many explosions at once only costs time on a phone.
const MOST := 10

static var _busy := 0
static var _looks := {}


## The smoke behind a rocket. `fire` makes it glow.
static func trail(color: Color, wide: float, fire := false, amount := 40, life := 1.1) -> CPUParticles3D:
	var p := _particles(color, wide, amount, life, fire)
	p.local_coords = false
	p.direction = Vector3.BACK
	p.spread = 12.0
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.4
	return p


## Smoke that keeps rising from a broken building.
static func smoke() -> CPUParticles3D:
	var p := _particles(Color(0.32, 0.28, 0.34, 0.7), 0.24, 12, 1.9)
	p.position = Vector3(0, 0.4, 0)
	p.direction = Vector3.UP
	p.spread = 14.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 0.75
	return p


## Blue sparks when a shield stops a shot.
static func blocked(parent: Node3D, at: Vector3, up: Vector3) -> void:
	sparks(parent, at, up, Color("8fe6ff"), 1.0)
	ring(parent, at, up, Color("bff4ff"), 0.9, 0.5)


static func sparks(parent: Node3D, at: Vector3, up: Vector3, color: Color, size: float) -> void:
	_burst(parent, at, up, _particles(color, 0.3 * size, 5, 0.35, true), 0.8 * size, 80.0, 1.0)
	_burst(parent, at, up, _particles(color.lightened(0.3), 0.075 * size, 20, 0.7, true), 4.0 * size, 80.0, 3.0)


## A flash, fire, sparks and smoke that lingers.
static func explosion(parent: Node3D, at: Vector3, up: Vector3, size: float) -> void:
	if _busy >= MOST:
		return
	_burst(parent, at, up, _particles(Color(1.0, 0.85, 0.55), 0.7 * size, 3, 0.28, true), 0.2 * size, 65.0, 2.5 * size)
	_burst(parent, at, up, _particles(Color(1.0, 0.45, 0.1), 0.4 * size, 11, 0.75, true), 1.7 * size, 65.0, 2.5 * size)
	_burst(parent, at, up, _particles(Color(1.0, 0.8, 0.4), 0.07 * size, 15, 0.9, true), 4.4 * size, 65.0, 2.5 * size)
	_burst(parent, at, up, _particles(Color(0.34, 0.28, 0.3, 0.75), 0.46 * size, 8, 1.7), 1.0 * size, 65.0, 2.5 * size)
	_busy += 1
	parent.get_tree().create_timer(0.6).timeout.connect(func() -> void: _busy -= 1)


## The super shot lands: a much bigger blast with rings and a column of fire.
static func big_explosion(parent: Node3D, at: Vector3, up: Vector3, size: float, color: Color) -> void:
	for i in 3:
		ring(parent, at + up * (0.1 + 0.25 * i) * size, up, color.lightened(0.6 - 0.25 * i), (1.6 + 0.8 * i) * size, 0.8 + 0.35 * i)
	_burst(parent, at + up * 0.3 * size, up, _particles(Color(1.0, 0.95, 0.75), 1.3 * size, 4, 0.7, true), 0.4, 80.0, 1.0)
	_burst(parent, at, up, _particles(color, 0.6 * size, 18, 1.5, true), 3.0 * size, 45.0, 2.4 * size)
	for i in 6:
		_burst(parent, at + up * 0.22 * i * size, up, _particles(Color(0.93, 0.82, 0.78, 0.85), 0.36 * size, 5, 2.6 + 0.1 * i), 0.4 * size, 40.0, 0.3)
	_burst(parent, at + up * 1.4 * size, up, _particles(Color(0.98, 0.9, 0.86, 0.95), 0.58 * size, 18, 3.0), 1.2 * size, 105.0, 0.9)
	_burst(parent, at, up, _particles(Color(1.0, 0.8, 0.4), 0.09 * size, 26, 1.4, true), 6.0 * size, 70.0, 2.5 * size)


## Flash and a cloud of smoke when a rocket leaves.
static func launch(parent: Node3D, at: Vector3, up: Vector3, size: float) -> void:
	if _busy >= MOST:
		return
	_burst(parent, at, up, _particles(Color(1.0, 0.8, 0.42), 0.36 * size, 4, 0.3, true), 0.8 * size, 30.0, 1.0)
	_burst(parent, at, up, _particles(Color(0.95, 0.93, 0.9, 0.6), 0.27 * size, 9, 1.3), 1.4 * size, 88.0, 2.4 * size)


## A ring of light that grows and fades.
static func ring(parent: Node3D, at: Vector3, up: Vector3, color: Color, size: float, seconds: float) -> void:
	var m := MeshInstance3D.new()
	var shape := TorusMesh.new()
	shape.inner_radius = 0.88
	shape.outer_radius = 1.0
	shape.rings = 32
	shape.ring_segments = 4
	m.mesh = shape
	var look := LowPoly.glow_material(Color(color, 0.95))
	m.material_override = look
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	m.global_basis = Planet.upright(up).scaled(Vector3.ONE * size * 0.3)
	m.global_position = at
	var grow := m.create_tween().set_parallel()
	grow.tween_property(m, "scale", Vector3(1, 0.3, 1) * size, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	grow.tween_property(look, "albedo_color:a", 0.0, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	grow.chain().tween_callback(m.queue_free)


## The planet bursts into tumbling chunks.
static func shatter(parent: Node3D, planet: Planet) -> void:
	var rng := RandomNumberGenerator.new()
	var center := planet.global_position
	var colors := [planet.palette.grass, planet.palette.hill, planet.palette.scorch, planet.palette.water, planet.palette.sand]
	for i in 34:
		var chunk := MeshInstance3D.new()
		chunk.mesh = LowPoly.new().rock(rng.randf_range(0.35, 1.1), colors[i % colors.size()], rng).mesh()
		parent.add_child(chunk)
		var dir := Planet.random_dir()
		chunk.global_position = center + dir * rng.randf_range(0.6, 2.6)
		var move := chunk.create_tween().set_parallel()
		move.tween_property(chunk, "global_position", center + dir * rng.randf_range(4.0, 9.0), 7.0) \
			.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		move.tween_property(chunk, "rotation", Planet.random_dir() * 7.0, 9.0) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	ring(parent, center, Vector3(0.2, 1.0, 0.3).normalized(), Color("fff1c8"), 9.0, 1.6)
	for i in 5:
		explosion(parent, center + Planet.random_dir() * 2.0, Planet.random_dir(), 3.0)


static func _burst(parent: Node3D, at: Vector3, up: Vector3, p: CPUParticles3D, fastest: float, spread: float, slowdown: float) -> void:
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = up
	p.spread = spread
	p.initial_velocity_min = fastest * 0.35
	p.initial_velocity_max = fastest
	p.damping_min = slowdown * 0.6
	p.damping_max = slowdown
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


static func _soft(fire: bool) -> StandardMaterial3D:
	if not _looks.has(fire):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if fire else BaseMaterial3D.BLEND_MODE_MIX
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = preload("res://textures/puff.png")
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_looks[fire] = m
	return _looks[fire]


static func _particles(color: Color, size: float, amount: int, life: float, fire := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * size * 2.0
	puff.material = _soft(fire)
	p.mesh = puff
	p.amount = amount
	p.lifetime = life
	p.gravity = Vector3.ZERO
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.angle_max = 360.0
	p.scale_amount_min = 0.55
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(0.3, 0.8))
	grow.add_point(Vector2(1, 1))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color.darkened(0.7) if fire else color, 0.0))
	fade.add_point(0.35, Color(color, color.a * 0.85))
	p.color_ramp = fade
	return p
