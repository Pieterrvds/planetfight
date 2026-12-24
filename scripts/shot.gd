class_name Shot
extends Node3D
## A cannonball flying in an arc from one planet to the other, or to the crystal in the rift.

signal landed(shot: Shot)

## Null when the shot is on its way to the crystal.
var target: Planet
var source: Planet
var rift: Rift
var is_super := false
var target_dir: Vector3
## Shots that were fired together share a number.
var volley := 0

var _start: Vector3
var _start_up: Vector3
var _time := 0.0


func setup(from: Planet, cannon: Building, to: Planet, aim: Vector3, delay: float) -> void:
	var color: Color = from.palette.shot
	source = from
	target = to
	target_dir = aim
	_time = -delay / Balance.SHOT_FLIGHT_TIME
	visible = _time >= 0.0
	_start_up = (from.global_basis * cannon.dir).normalized()
	_start = cannon.to_global(Vector3(0, 0.7, 0))
	_add_ball(color, 0.24)


func setup_at_rift(from: Planet, cannon: Building, to: Rift, delay: float) -> void:
	setup(from, cannon, null, Rift.TARGET, delay)
	rift = to


## The rift fires this one itself.
func setup_super(from: Planet, origin: Rift, to: Planet, aim: Vector3) -> void:
	source = from
	target = to
	target_dir = aim
	is_super = true
	_start = origin.global_position
	_start_up = Vector3.BACK
	_add_ball(from.palette.shot, 0.62)


func _add_ball(color: Color, radius: float) -> void:
	var ball := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radius = radius
	shape.height = radius * 2.0
	shape.radial_segments = 10
	shape.rings = 5
	ball.mesh = shape
	ball.material_override = LowPoly.glow_material(color.lightened(0.35))
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	position = _start
	var trail := Effects.trail(color, radius / 0.24)
	add_child(trail)
	trail.emitting = true


func tick(delta: float) -> void:
	_time += delta / Balance.SHOT_FLIGHT_TIME
	if _time < 0.0:
		return
	visible = true
	if _time >= 1.0:
		landed.emit(self)
		return
	var t := _time * _time * (3.0 - 2.0 * _time)
	if target == null:
		var goal := rift.global_position if is_instance_valid(rift) else position
		position = _keep_outside(_start.bezier_interpolate(_start + _start_up * 5.0,
			goal + Vector3(0, -2.0, 6.0), goal, t), source.global_position, 0.7 * smoothstep(0.0, 0.12, _time))
		return
	# Follow the target spot, so a turning planet is still hit in the right place.
	var end := target.to_global(target_dir * Balance.PLANET_RADIUS)
	var end_up := (target.global_basis * target_dir).normalized()
	var p := _start.bezier_interpolate(_start + _start_up * 5.0, end + end_up * 7.0, end, t)
	# Never fly through the planet we came from, or through the one we are heading to.
	if not is_super:
		p = _keep_outside(p, source.global_position, 0.7 * smoothstep(0.0, 0.12, _time))
	p = _keep_outside(p, target.global_position, 0.7 * (1.0 - smoothstep(0.85, 1.0, _time)))
	position = p


## From 0 (just fired) to 1 (landing).
func progress() -> float:
	return clampf(_time, 0.0, 1.0)


func _keep_outside(p: Vector3, center: Vector3, margin: float) -> Vector3:
	var away := p - center
	var least := Balance.PLANET_RADIUS + margin
	return center + away.normalized() * least if away.length() < least else p
