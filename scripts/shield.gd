class_name Shield
extends MeshInstance3D
## A dome of light that stops shots for a few seconds. It bursts after a handful of them.

var dir: Vector3
var time_left := Balance.SHIELD_TIME
var strength := Balance.SHIELD_SHOTS
var _material: ShaderMaterial
var _age := 0.0


func setup(where: Vector3, color: Color) -> void:
	dir = where
	var ball := SphereMesh.new()
	ball.radius = 2.0 * sin(Balance.SHIELD_SIZE * 0.5) * Balance.PLANET_RADIUS
	ball.height = ball.radius * 2.0
	ball.radial_segments = 24
	ball.rings = 12
	mesh = ball
	_material = ShaderMaterial.new()
	_material.shader = preload("res://shaders/shield.gdshader")
	_material.set_shader_parameter("tint", color)
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	basis = Planet.upright(dir)
	position = dir * Balance.PLANET_RADIUS
	scale = Vector3.ONE * 0.1


func covers(other: Vector3) -> bool:
	return time_left > 0.0 and strength > 0 and dir.angle_to(other) < Balance.SHIELD_SIZE


func absorb() -> void:
	strength -= 1
	if strength <= 0:
		time_left = 0.0


func tick(delta: float) -> void:
	time_left -= delta
	_age += delta
	# Pops up in a blink, flickers just before it runs out.
	scale = Vector3.ONE * lerpf(0.1, 1.0, ease(minf(1.0, _age / 0.18), 0.3))
	var fading := time_left < 1.0 and fmod(time_left, 0.2) < 0.08
	_material.set_shader_parameter("strength", 0.35 if fading else 1.0)
