class_name Person
extends MeshInstance3D
## Someone who lives on a planet. Wanders around, or walks to a site and builds.
## The shader moves the arms, legs and head.

const SIZE := 2.2

var dir: Vector3
var site: Building
var at_work := false

static var _next_change := 0

var _planet: Planet
## Gives the model, fine or simple.
var _looks: Callable
var _fine := false
var _size := SIZE
## Where in the step, and how much this person walks, works and panics right now.
var _act := Vector4(randf() * TAU, 0, 0, 0)
var _target: Vector3
var _pause := 0.0
var _panic := 0.0
var _heading := Vector3.ZERO
var _ground := 0.0
var _ground_goal := 0.0
var _ground_timer := 0.0


func setup(planet: Planet, start: Vector3, looks: Callable, size := 1.0) -> void:
	_planet = planet
	dir = start
	_target = start
	_looks = looks
	mesh = looks.call(false)
	_size = SIZE * size
	_ground = planet.terrain.surface_radius(dir)
	_ground_goal = _ground
	_place(Vector3.ZERO)


func panic() -> void:
	_panic = 2.5
	_pause = 0.0


func tick(delta: float) -> void:
	_panic = maxf(0.0, _panic - delta)
	var goal := _target
	if site != null:
		# Stand beside the building, not inside it.
		goal = _planet.beside(site.dir, dir)
	var angle := dir.angle_to(goal)
	var moving := angle > 0.03
	at_work = site != null and not moving
	var heading := Vector3.ZERO
	if moving:
		var speed := Balance.WALK_SPEED * (2.0 if site != null or _panic > 0.0 else 1.0)
		heading = (goal - dir * goal.dot(dir)).normalized()
		dir = dir.slerp(goal, minf(1.0, speed * delta / Balance.PLANET_RADIUS / angle)).normalized()
	elif site != null:
		heading = (site.dir - dir * site.dir.dot(dir)).normalized()
	else:
		_pause -= delta
		if _pause <= 0.0:
			_pause = randf_range(0.5, 3.0)
			_target = _planet.random_walk_target(dir)
	_ground_timer -= delta
	if _ground_timer <= 0.0:
		_ground_timer = 0.15
		_ground_goal = _planet.terrain.surface_radius(dir)
	_ground = lerpf(_ground, _ground_goal, minf(1.0, delta * 10.0))
	_place(heading)
	_move(delta, moving)
	if _fine != _planet.people_fine and Engine.get_process_frames() >= _next_change:
		# Making a model takes a moment, so only one person at a time gets a new one.
		_next_change = Engine.get_process_frames() + 2
		_fine = not _fine
		mesh = _looks.call(_fine)


## Steps follow the speed, so feet do not slide over the ground.
func _move(delta: float, moving: bool) -> void:
	var pace := 0.0
	if moving:
		pace = 18.0 if _panic > 0.0 or site != null else 9.0
	elif at_work:
		pace = 9.0
	_act.x = fmod(_act.x + pace * delta, TAU * 100.0)
	_act.y = move_toward(_act.y, 1.0 if moving else 0.0, delta * 5.0)
	_act.z = move_toward(_act.z, 1.0 if at_work else 0.0, delta * 4.0)
	_act.w = move_toward(_act.w, 1.0 if _panic > 0.0 else 0.0, delta * 7.0)
	set_instance_shader_parameter("act", _act)


func _place(heading: Vector3) -> void:
	position = dir * _ground
	if heading.length_squared() > 0.5:
		_heading = heading
	# While standing still, keep looking the way we walked.
	heading = _heading - dir * _heading.dot(dir)
	if heading.length_squared() > 0.1:
		heading = heading.normalized()
		basis = Basis(dir.cross(-heading), dir, -heading).orthonormalized().scaled(Vector3.ONE * _size)
	else:
		basis = Planet.upright(dir).scaled(Vector3.ONE * _size)
