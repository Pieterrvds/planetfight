extends Node3D
## Runs the match: the clock, touch controls, camera, shots and winning or losing.

enum State { TITLE, PLAYING, OVER }

const TURN_SPEED := 0.0065
const TAP_DISTANCE := 18.0
const PICK_DISTANCE := 75.0
const ZOOM_NEAR := 6.5
const ZOOM_FAR := 15.0
const ZOOM_START := 11.6
## Where your first house is on screen at the start: towards the top, seen from the side.
const HOME_VIEW := Vector3(-0.18, 0.62, 0.76)
## Where the camera flies to while you aim, seen from the enemy planet.
const AIM_VIEW := Vector3(0, -0.9, 12.5)
## The aim point floats above your finger, so your finger never covers it.
const AIM_LIFT := 130.0
## Where a threatened spot turns to when you pick the shield card.
const THREAT_VIEW := Vector3(0, 0.3, 0.95)
const GOLD := Color("ffcf3f")
const BAD := Color("ff8fa8")
const GOOD := Color("b8f28a")

## Set this before loading to always get the same planets (used by the tests).
static var fixed_seed := -1
static var skip_title := false

var state := State.TITLE
var bot: Bot
var shots: Array[Shot] = []
## The chosen card: a building kind, Balance.SHIELD, or -1 for none.
var placing := -1
var time_left := Balance.MATCH_TIME
var overtime := false
## Where you are aiming, in the space of the enemy planet. Zero while pointing next to it.
var aim := Vector3.ZERO

var _zoom := ZOOM_START
var _shake := 0.0
var _spin := Vector2.ZERO
var _fingers := {}
var _moved := 0.0
var _markers: Array[MeshInstance3D] = []
var _marker_material := LowPoly.glow_material(Color(1.0, 0.92, 0.3, 0.9))
var _clock := 0.0
var _volleys := 0
var _aim_finger := -1
var _aim_at_screen := Vector2.INF
var _aim_blend := 0.0
var _aim_ring: MeshInstance3D
var _threat_rings: Array[MeshInstance3D] = []
var _threat_material := LowPoly.glow_material(Color(1.0, 0.2, 0.3, 0.9))
var _turning_to: Shot

@onready var player: Planet = $Player
@onready var enemy: Planet = $Enemy
@onready var camera: Camera3D = $Camera
@onready var hud: Hud = $Hud


func _enter_tree() -> void:
	if fixed_seed >= 0:
		seed(fixed_seed)
	$Player.world_seed = randi() % 100000
	$Enemy.world_seed = randi() % 100000


func _ready() -> void:
	bot = Bot.new(enemy, player)
	enemy.income = Balance.BOT_INCOME
	player.struck.connect(_on_struck.bind(player))
	enemy.struck.connect(_on_struck.bind(enemy))
	player.died.connect(_finish.bind(-1))
	enemy.died.connect(_finish.bind(1))
	player.building_done.connect(_on_player_building_done)
	player.building_lost.connect(_on_player_building_lost)
	enemy.building_lost.connect(_on_enemy_building_lost)
	hud.card_pressed.connect(choose_card)
	hud.start_pressed.connect(start)
	hud.again_pressed.connect(restart)
	player.basis = Basis(Quaternion(player.buildings[0].dir, HOME_VIEW.normalized()))
	_add_markers()
	_update_camera(0.0)
	if skip_title:
		start()
	else:
		hud.show_title()


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	_clock += delta
	if state == State.PLAYING:
		step(delta)
	else:
		_move_shots(delta)
		player.rotate_y(delta * 0.12 if state == State.TITLE else 0.0)
	_turn_with_inertia(delta)
	_turn_to_threat(delta)
	_update_camera(delta)
	_update_markers()
	hud.refresh(self)


## One slice of game time. The balance test calls this directly.
func step(delta: float) -> void:
	player.tick(delta)
	enemy.tick(delta)
	enemy.rotate_object_local(Vector3.UP, delta * 0.1)
	player.aim_cannons(enemy.global_position)
	enemy.aim_cannons(player.global_position)
	var target := bot.tick(delta, incoming(enemy))
	if target != Vector3.ZERO and _launch(enemy, player, target) > 0:
		hud.say("Incoming! Use a shield", BAD)
	_move_shots(delta)
	_tick_clock(delta)


## Shots on their way to a planet.
func incoming(planet: Planet) -> Array[Shot]:
	return shots.filter(func(s: Shot) -> bool: return s.target == planet)


func _tick_clock(delta: float) -> void:
	if state != State.PLAYING:
		return
	var before := time_left
	time_left = maxf(0.0, time_left - delta)
	if overtime and player.hp != enemy.hp:
		_finish(1 if player.hp > enemy.hp else -1)
	elif time_left <= 0.0:
		if player.hp != enemy.hp or overtime:
			_finish(signi(roundi((player.hp - enemy.hp) * 10.0)))
		else:
			overtime = true
			time_left = Balance.OVERTIME
			hud.say("Overtime! The next hit on the ground wins", GOLD)
	elif not overtime and before > 30.0 and time_left <= 30.0:
		hud.say("30 seconds left!", GOLD)


# --- Match flow ---

func start() -> void:
	state = State.PLAYING
	hud.show_game()
	hud.say("Build a cannon and strike first!", GOLD)


func restart() -> void:
	skip_title = true
	get_tree().reload_current_scene()


## result: 1 = you win, -1 = you lose, 0 = a draw.
func _finish(result: int) -> void:
	if state == State.OVER:
		return
	state = State.OVER
	placing = -1
	_stop_aiming()
	for s in shots:
		s.queue_free()
	shots.clear()
	if result != 0:
		var loser := enemy if result > 0 else player
		Effects.shatter(self, loser)
		loser.hide()
		_shake = 1.0
	hud.show_end(result, player.hp, enemy.hp)


# --- Player actions ---

func choose_card(card: int) -> void:
	if state != State.PLAYING:
		return
	if placing == card:
		placing = -1
		return
	if card != Balance.SHIELD and player.free_slots().is_empty():
		hud.say("Your planet is full", BAD)
		return
	placing = card
	if card == Balance.SHIELD:
		_turning_to = _nearest_threat()


## You can pick a card before you have the energy. It is only paid for here.
func place_at(slot: int) -> void:
	if not player.start_building(placing, slot):
		hud.say_wait(placing)
		return
	hud.say("Your people are on their way")
	placing = -1


## Raises a shield. Close to an incoming shot it goes exactly where that shot will land.
func shield_at(dir: Vector3) -> void:
	for s in incoming(player):
		if s.target_dir.angle_to(dir) < Balance.SHIELD_SIZE * 1.3 and not player.is_shielded(s.target_dir):
			dir = s.target_dir
			break
	if not player.raise_shield(dir):
		hud.say_wait(Balance.SHIELD)
		return
	placing = -1
	_turning_to = null


## Fires every loaded cannon at one spot on the enemy planet.
func player_fire(target: Vector3) -> void:
	if state == State.PLAYING and _can_fire():
		var count := _launch(player, enemy, target)
		hud.say("Fired!" if count == 1 else "%d shots fired!" % count, GOLD)


func _can_fire() -> bool:
	if player.count(Balance.Kind.CANNON) == 0:
		hud.say("You need a working cannon", BAD)
	elif player.loaded_cannons().is_empty():
		hud.say("Reloading...", BAD)
	elif player.energy < Balance.SHOT_ENERGY:
		hud.say("Not enough energy yet", BAD)
	else:
		return true
	return false


func _launch(from: Planet, to: Planet, target: Vector3) -> int:
	var cannons := from.fire()
	_volleys += 1
	for i in cannons.size():
		var c := cannons[i]
		var shot := Shot.new()
		add_child(shot)
		var aim_at := (target + Planet.random_dir() * randf() * Balance.SHOT_SPREAD).normalized()
		shot.setup(from, c, to, target if i == 0 else aim_at, i * Balance.SHOT_GAP)
		shot.volley = _volleys
		shot.landed.connect(_on_shot_landed)
		shots.append(shot)
		Effects.muzzle(self, c.to_global(Vector3(0, 0.75, 0)), from.global_basis * c.dir)
	return cannons.size()


func _move_shots(delta: float) -> void:
	for s: Shot in shots.duplicate():
		s.tick(delta)


func _on_shot_landed(shot: Shot) -> void:
	shots.erase(shot)
	shot.target.take_hit(shot.target_dir)
	shot.queue_free()


func _on_struck(at: Vector3, result: Planet.Hit, planet: Planet) -> void:
	var up := (at - planet.global_position).normalized()
	if result == Planet.Hit.BLOCKED:
		Effects.blocked(self, at + up * 0.8, up)
		hud.say("Blocked!" if planet == player else "The enemy blocked it", GOOD if planet == player else BAD)
		return
	Effects.explosion(self, at, up, 1.0 if planet == player else 1.8)
	if planet == player:
		_shake = maxf(_shake, 0.5)


func _on_player_building_done(kind: Balance.Kind) -> void:
	hud.say("%s ready!" % Balance.BUILDINGS[kind].name, GOOD)


func _on_player_building_lost(kind: Balance.Kind) -> void:
	hud.say("Your %s is knocked out!" % Balance.BUILDINGS[kind].noun, BAD)


func _on_enemy_building_lost(kind: Balance.Kind) -> void:
	hud.say("Enemy %s knocked out!" % Balance.BUILDINGS[kind].noun, GOOD)


# --- Aiming ---

## Dragging away from the fire button aims. Letting go fires, or cancels when you point next to the planet.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _aim_finger < 0 and state == State.PLAYING and hud.on_fire_button(event.position):
			get_viewport().set_input_as_handled()
			if _can_fire():
				_aim_finger = event.index
				aim = Vector3.ZERO
				placing = -1
				_fingers.clear()
				hud.say("Drag to a spot on the enemy planet", GOLD)
		elif not event.pressed and event.index == _aim_finger:
			get_viewport().set_input_as_handled()
			var target := aim
			_stop_aiming()
			if target != Vector3.ZERO and not event.canceled:
				player_fire(target)
			else:
				hud.say("Drag from FIRE to the enemy planet")
	elif event is InputEventScreenDrag and event.index == _aim_finger:
		get_viewport().set_input_as_handled()
		aim_from_screen(event.position)


func aim_from_screen(at: Vector2) -> void:
	_aim_at_screen = at
	# The aim camera needs a moment to get there. Until then you are not pointing at anything.
	aim = _spot_on(enemy, at - Vector2(0, AIM_LIFT)) if _aim_blend > 0.9 else Vector3.ZERO


func _stop_aiming() -> void:
	_aim_finger = -1
	_aim_at_screen = Vector2.INF
	aim = Vector3.ZERO


## The spot on a planet under a point on screen, in the planet's own space. Zero if it misses.
func _spot_on(planet: Planet, at: Vector2) -> Vector3:
	var from := camera.project_ray_origin(at) - planet.global_position
	var ray := camera.project_ray_normal(at)
	var along := -from.dot(ray)
	var gap := (from + ray * along).length()
	var radius := Balance.PLANET_RADIUS + 0.1
	if along < 0.0 or gap > radius * 1.1:
		return Vector3.ZERO
	var hit := from + ray * (along - sqrt(maxf(0.0, radius * radius - gap * gap)))
	return (planet.global_basis.inverse() * hit).normalized()


# --- Touch ---

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _fingers.is_empty():
				_moved = 0.0
				_spin = Vector2.ZERO
			else:
				_moved = INF
			_fingers[event.index] = event.position
		elif _fingers.has(event.index):
			_fingers.erase(event.index)
			if _fingers.is_empty() and _moved < TAP_DISTANCE and not event.canceled:
				_tap(event.position)
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		if _fingers.size() == 1:
			_moved += event.relative.length()
			if _moved > TAP_DISTANCE:
				_turning_to = null
				_turn(event.relative * TURN_SPEED * _zoom / ZOOM_START)
				_spin = _spin.lerp(event.velocity * TURN_SPEED, 0.5)
			_fingers[event.index] = event.position
		elif _fingers.size() == 2:
			var before := _finger_gap()
			_fingers[event.index] = event.position
			if before > 1.0:
				_set_zoom(_zoom * before / maxf(1.0, _finger_gap()))
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_zoom(_zoom * 0.93)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_zoom(_zoom * 1.07)
	elif event is InputEventMagnifyGesture:
		_set_zoom(_zoom / event.factor)


func _finger_gap() -> float:
	var p := _fingers.values()
	return p[0].distance_to(p[1])


func _set_zoom(value: float) -> void:
	_zoom = clampf(value, ZOOM_NEAR, ZOOM_FAR)


func _turn(amount: Vector2) -> void:
	player.global_basis = (Basis(Vector3.UP, amount.x) * Basis(Vector3.RIGHT, amount.y)
		* player.global_basis).orthonormalized()


func _turn_with_inertia(delta: float) -> void:
	if _fingers.is_empty() and _spin.length() > 0.02:
		_turn(_spin.limit_length(6.0) * delta)
	_spin *= exp(-delta * 4.0)


## The shot that lands first and is not covered by a shield yet.
func _nearest_threat() -> Shot:
	var first: Shot = null
	for s in incoming(player):
		if not player.is_shielded(s.target_dir) and (first == null or s.progress() > first.progress()):
			first = s
	return first


## Swings the planet round until the threatened spot faces you.
func _turn_to_threat(delta: float) -> void:
	if not is_instance_valid(_turning_to) or state != State.PLAYING:
		_turning_to = null
		return
	var now := (player.global_basis * _turning_to.target_dir).normalized()
	var swing := Quaternion(now, THREAT_VIEW.normalized())
	if swing.get_angle() < 0.03:
		_turning_to = null
		return
	_spin = Vector2.ZERO
	player.global_basis = (Basis(Quaternion.IDENTITY.slerp(swing, minf(1.0, delta * 9.0)))
		* player.global_basis).orthonormalized()


func _tap(at: Vector2) -> void:
	if state != State.PLAYING or placing < 0:
		return
	if placing == Balance.SHIELD:
		var dir := _spot_on(player, at)
		if dir != Vector3.ZERO:
			shield_at(dir)
		return
	var slot := slot_at(at)
	if slot >= 0:
		place_at(slot)


## The free, visible building spot closest to a point on screen, or -1.
func slot_at(at: Vector2) -> int:
	var best := -1
	var closest := PICK_DISTANCE
	for i in player.free_slots():
		if not slot_visible(i):
			continue
		var d := slot_screen_position(i).distance_to(at)
		if d < closest:
			closest = d
			best = i
	return best


func slot_screen_position(slot: int) -> Vector2:
	return camera.unproject_position(_markers[slot].global_position)


func slot_visible(slot: int) -> bool:
	var at := _markers[slot].global_position
	return (at - player.global_position).normalized().dot((camera.global_position - at).normalized()) > 0.12


# --- Looks ---

func _add_markers() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.3
	ring.outer_radius = 0.42
	ring.rings = 20
	ring.ring_segments = 6
	_marker_material.cull_mode = BaseMaterial3D.CULL_BACK
	_aim_ring = _ring(enemy, ring, _marker_material)
	for dir in player.terrain.slots:
		var m := _ring(player, ring, _marker_material)
		m.basis = Planet.upright(dir)
		_markers.append(m)
	for i in 12:
		_threat_rings.append(_ring(player, ring, _threat_material))


func _ring(parent: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visible = false
	parent.add_child(m)
	return m


func _lay_ring(ring: MeshInstance3D, planet: Planet, dir: Vector3, size: float) -> void:
	ring.basis = Planet.upright(dir).scaled(Vector3.ONE * size)
	ring.position = dir * (planet.terrain.surface_radius(dir) + 0.15)
	ring.visible = true


func _update_markers() -> void:
	var free := player.free_slots() if placing in Balance.BUILDINGS else ([] as Array[int])
	var pulse := 1.0 + 0.12 * sin(_clock * 6.0)
	for i in _markers.size():
		var m := _markers[i]
		m.visible = i in free
		if m.visible:
			var dir := player.terrain.slots[i]
			m.position = dir * (player.terrain.surface_radius(dir) + 0.12)
			m.scale = Vector3.ONE * pulse


	# Red rings close in on the spots where shots are about to land.
	var threats := incoming(player)
	for i in _threat_rings.size():
		_threat_rings[i].visible = false
		if i < threats.size():
			_lay_ring(_threat_rings[i], player, threats[i].target_dir, lerpf(2.6, 0.8, threats[i].progress()))
	# The planet keeps turning under your finger, so look again every frame.
	if _aim_finger >= 0 and _aim_at_screen != Vector2.INF:
		aim_from_screen(_aim_at_screen)
	_aim_ring.visible = false
	if aim != Vector3.ZERO:
		_lay_ring(_aim_ring, enemy, aim, 1.7 * pulse)


func _update_camera(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta * 1.6)
	_aim_blend = move_toward(_aim_blend, 1.0 if _aim_finger >= 0 else 0.0, delta * 5.0)
	# Being a little higher than the planet leaves room for the enemy above it.
	var home := Vector3(0, _zoom * 0.085, _zoom)
	var at := home.lerp(enemy.position + AIM_VIEW, smoothstep(0.0, 1.0, _aim_blend))
	var wobble := Vector3(sin(_clock * 47.0), cos(_clock * 39.0), 0) * _shake * _shake * 0.35
	camera.position = at + wobble
