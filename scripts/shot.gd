class_name Shot
extends Node3D
## A rocket flying in an arc from one planet to the other, or to the crystal in the rift.

## It leaves the ground. Rockets of one volley leave shortly after each other.
signal launched(shot: Shot)
signal landed(shot: Shot)

## Only this many rockets leave smoke at once. More is too heavy for a phone.
const MOST_TRAILS := 14

static var _trails := 0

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
var _gone := false
var _body := MeshInstance3D.new()
var _flame := MeshInstance3D.new()
var _flame_size := 0.0
var _trail: CPUParticles3D


func setup(from: Planet, cannon: Building, to: Planet, aim: Vector3, delay: float) -> void:
	source = from
	target = to
	target_dir = aim
	_time = -delay / Balance.SHOT_FLIGHT_TIME
	_start_up = (from.global_basis * cannon.dir).normalized()
	_start = cannon.to_global(Vector3(0, 0.7, 0))
	var style: RocketModels.Style = from.palette.rocket
	_dress(RocketModels.rocket(style, from.palette.shot), style, RocketModels.exhaust(style), RocketModels.LONG[style] * 0.5)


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
	_dress(RocketModels.giant(from.palette.shot), from.palette.rocket, 0.34, 1.0)


func _dress(mesh: ArrayMesh, style: RocketModels.Style, exhaust: float, tail: float) -> void:
	visible = false
	position = _start
	for m: MeshInstance3D in [_body, _flame]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	_body.mesh = mesh
	_flame.mesh = RocketModels.flame(style)
	_flame.position.z = tail
	_flame_size = exhaust
	if _trails >= MOST_TRAILS and not is_super:
		return
	_trails += 1
	var smoke: Array = RocketModels.SMOKE[style]
	_trail = Effects.trail(smoke[0], smoke[1] * 3.0, false, 60, 1.8) if is_super else Effects.trail(smoke[0], smoke[1])
	tree_exiting.connect(func() -> void: _trails -= 1)
	_trail.position.z = tail + 0.2
	add_child(_trail)


func tick(delta: float) -> void:
	_time += delta / Balance.SHOT_FLIGHT_TIME
	if _time < 0.0:
		return
	if not _gone:
		_gone = true
		visible = true
		if _trail:
			_trail.emitting = true
		launched.emit(self)
	if _time >= 1.0:
		landed.emit(self)
		return
	var p := _path()
	var move := p - position
	position = p
	if move.length_squared() > 0.000001:
		basis = Basis.looking_at(move, Vector3.UP if absf(move.normalized().y) < 0.98 else Vector3.RIGHT)
	_body.rotate_z(delta * (1.0 if is_super else 2.5))
	scale = Vector3.ONE * lerpf(0.45, 1.0, smoothstep(0.0, 0.1, _time))
	_flame.scale = Vector3(1.0, 1.0, randf_range(0.65, 1.15)) * _flame_size


func _path() -> Vector3:
	var t := _time * _time * (3.0 - 2.0 * _time)
	if target == null:
		var goal := rift.global_position if is_instance_valid(rift) else position
		return _keep_outside(_start.bezier_interpolate(_start + _start_up * 5.0,
			goal + Vector3(0, -2.0, 6.0), goal, t), source.global_position, 0.7 * smoothstep(0.0, 0.12, _time))
	# Follow the target spot, so a turning planet is still hit in the right place.
	var end := target.to_global(target_dir * Balance.PLANET_RADIUS)
	var end_up := (target.global_basis * target_dir).normalized()
	var p := _start.bezier_interpolate(_start + _start_up * 5.0, end + end_up * 7.0, end, t)
	# Never fly through the planet we came from, or through the one we are heading to.
	if not is_super:
		p = _keep_outside(p, source.global_position, 0.7 * smoothstep(0.0, 0.12, _time))
	return _keep_outside(p, target.global_position, 0.7 * (1.0 - smoothstep(0.85, 1.0, _time)))


## Leaves the last smoke hanging in the air when the rocket itself is gone.
func let_go() -> void:
	if _trail == null or not is_inside_tree():
		return
	_trail.emitting = false
	_trail.reparent(get_parent())
	get_tree().create_timer(_trail.lifetime).timeout.connect(_trail.queue_free)
	_trail = null


## From 0 (just fired) to 1 (landing).
func progress() -> float:
	return clampf(_time, 0.0, 1.0)


func seconds_left() -> float:
	return (1.0 - _time) * Balance.SHOT_FLIGHT_TIME


func _keep_outside(p: Vector3, center: Vector3, margin: float) -> Vector3:
	var away := p - center
	var least := Balance.PLANET_RADIUS + margin
	return center + away.normalized() * least if away.length() < least else p
