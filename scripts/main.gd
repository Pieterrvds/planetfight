extends Node3D
## Runs the match: the clock, touch controls, camera, shots and winning or losing.

enum State { TITLE, PLAYING, OVER }

const TURN_SPEED := 0.0065
const TAP_DISTANCE := 18.0
const PICK_DISTANCE := 75.0
const ZOOM_NEAR := 6.5
const ZOOM_FAR := 15.0
const ZOOM_START := 11.6
## Closer than this, your people get their finest models.
const ZOOM_FINE := 9.0
## Where your first house is on screen at the start: towards the top, seen from the side.
const HOME_VIEW := Vector3(-0.18, 0.62, 0.76)
## Where the camera flies to while you aim, seen from the enemy planet.
const AIM_VIEW := Vector3(0, -0.9, 12.5)
## The aim point floats above your finger, so your finger never covers it.
const AIM_LIFT := 130.0
## The rift opens beside the enemy planet. Then the aiming camera backs off to show both.
const RIFT_AT_ENEMY := Vector3(-5.4, -1.2, 0.0)
const AIM_VIEW_WITH_RIFT := Vector3(-1.35, -1.9, 16.8)
const CRYSTAL_PICK := 85.0
## Seen from home the rift is far away, so there it is drawn larger.
const RIFT_SIZE_HOME := 1.9
## Where a threatened spot turns to when you pick the shield card.
const THREAT_VIEW := Vector3(0, 0.3, 0.95)
const GOLD := Color("ffcf3f")
const BAD := Color("ff8fa8")
const GOOD := Color("b8f28a")
## How long before landing you hear a rocket coming, in seconds.
const WHISTLE := 1.6
## Each card has its own sound.
const CARD_SOUNDS := ["tap_house", "tap_solar", "tap_cannon", "tap_shield"]

## Set this before loading to always get the same planets (used by the tests).
static var fixed_seed := -1
static var skip_title := false
## Who you fight, see opponents.gd.
static var opponent := 0

var state := State.TITLE
var bot: Bot
var shots: Array[Shot] = []
## The chosen card: a building kind, Balance.SHIELD, or -1 for none.
var placing := -1
var time_left := Balance.MATCH_TIME
var overtime := false
## Where you are aiming, in the space of the enemy planet. Zero while pointing next to it,
## Rift.TARGET while pointing at the crystal.
var aim := Vector3.ZERO
var rift: Rift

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
var _aim_offset := AIM_VIEW
var _aim_ring: MeshInstance3D
var _threat_rings: Array[MeshInstance3D] = []
var _threat_material := LowPoly.glow_material(Color(1.0, 0.2, 0.3, 0.9))
var _turning_to: Shot
var _whistled := 0
var _chatter := 3.0

@onready var player: Planet = $Player
@onready var enemy: Planet = $Enemy
@onready var camera: Camera3D = $Camera
@onready var hud: Hud = $Hud


func _enter_tree() -> void:
	if fixed_seed >= 0:
		seed(fixed_seed)
	$Player.world_seed = randi() % 100000
	$Enemy.world_seed = randi() % 100000
	$Enemy.opponent = opponent
	$Enemy.reality = foe().reality


func _ready() -> void:
	Sound.begin(get_tree())
	Sound.hurry(false)
	bot = Bot.new(enemy, player, foe().skill)
	player.struck.connect(_on_struck.bind(player))
	enemy.struck.connect(_on_struck.bind(enemy))
	player.died.connect(_finish.bind(-1))
	enemy.died.connect(_finish.bind(1))
	player.building_done.connect(_on_player_building_done)
	player.building_lost.connect(_on_player_building_lost)
	enemy.building_lost.connect(_on_enemy_building_lost)
	hud.card_pressed.connect(choose_card)
	hud.again_pressed.connect(restart)
	hud.title_pressed.connect(back_to_title)
	hud.opponent_pressed.connect(choose_opponent)
	for planet: Planet in [player, enemy]:
		planet.shield_raised.connect(func() -> void: Sound.play("shield_up", 0.0 if planet == player else -9.0))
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
	_make_chatter(delta)
	_update_camera(delta)
	_update_markers()
	hud.refresh(self)


## One slice of game time. The balance test calls this directly.
func step(delta: float) -> void:
	var speed := Balance.RUSH_SPEED if is_rush() else 1.0
	player.tick(delta, speed)
	enemy.tick(delta, speed)
	enemy.rotate_object_local(Vector3.UP, delta * 0.1)
	player.aim_cannons(enemy.global_position)
	enemy.aim_cannons(player.global_position)
	var target := bot.tick(delta, incoming(enemy))
	if target != Vector3.ZERO and _launch(enemy, player, target) > 0:
		if target == Rift.TARGET:
			hud.say("%s goes for the crystal!" % foe().name, BAD)
		elif shots.back().is_super:
			hud.say("Super shot incoming! A shield stops half of it", BAD)
		else:
			hud.say("Incoming! Use a shield", BAD)
	_move_shots(delta)
	_tick_clock(delta)


## Shots on their way to a planet.
func incoming(planet: Planet) -> Array[Shot]:
	return shots.filter(func(s: Shot) -> bool: return s.target == planet)


## The last minute and overtime.
func is_rush() -> bool:
	return overtime or time_left <= Balance.RUSH_AT


func open_rift() -> void:
	rift = Rift.new()
	add_child(rift)
	rift.position = enemy.position + RIFT_AT_ENEMY
	bot.rift = rift
	_shake = maxf(_shake, 0.6)
	Sound.play("quake", 2.0)
	Sound.buzz(120)
	hud.banner("THE RIFT", Color("ffa6f5"))
	hud.say("Break the crystal to win a super shot!", GOLD)


## The opponent you chose, from opponents.gd.
func foe() -> Dictionary:
	return Opponents.ALL[opponent]


func has_super(planet: Planet) -> bool:
	return is_instance_valid(rift) and rift.super_owner == planet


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
			Sound.play("siren", -4.0)
			hud.banner("OVERTIME", GOLD)
			hud.say("The next hit on the ground wins", GOLD)
	elif not overtime and before > Balance.RIFT_AT and time_left <= Balance.RIFT_AT:
		open_rift()
	elif not overtime and before > Balance.RUSH_AT and time_left <= Balance.RUSH_AT:
		Sound.play("siren", -4.0)
		Sound.hurry(true)
		hud.banner("LAST MINUTE", GOLD)
		hud.say("Double speed!", GOLD)
	elif not overtime and before > 30.0 and time_left <= 30.0:
		hud.say("30 seconds left!", GOLD)


# --- Match flow ---

func start() -> void:
	state = State.PLAYING
	hud.show_game(foe())
	hud.banner(foe().name.to_upper().replace(" ", "\n"), foe().color)
	hud.say(foe().hello)
	Sound.play("mumble_4", 2.0, 0.85)


func restart() -> void:
	skip_title = true
	get_tree().reload_current_scene()


func back_to_title() -> void:
	skip_title = false
	get_tree().reload_current_scene()


## Picked on the title screen, or by going on to the next one after a win.
func choose_opponent(who: int) -> void:
	if who == opponent and state == State.TITLE:
		start()
		return
	opponent = who
	restart()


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
	if is_instance_valid(rift):
		rift.close()
	Sound.hurry(false)
	if result != 0:
		Sound.play("nuke_hit", 3.0)
		Sound.buzz(400)
		var loser := enemy if result > 0 else player
		Effects.shatter(self, loser)
		loser.hide()
		_shake = 1.0
	hud.show_end(result, player.hp, enemy.hp, opponent)


# --- Player actions ---

func choose_card(card: int) -> void:
	if state != State.PLAYING:
		return
	if placing == card:
		placing = -1
		return
	if card != Balance.SHIELD and player.free_slots().is_empty():
		hud.say("Your planet is full", BAD)
		Sound.play("error")
		return
	placing = card
	Sound.play(CARD_SOUNDS[card])
	if card == Balance.SHIELD:
		_turning_to = _nearest_threat()


## You can pick a card before you have the energy. It is only paid for here.
func place_at(slot: int) -> void:
	if not player.start_building(placing, slot):
		hud.say_wait(placing)
		Sound.play("error")
		return
	hud.say("Your people are on their way")
	Sound.play("place")
	Sound.buzz(15)
	_chatter = 0.35
	placing = -1


## Raises a shield. Close to an incoming shot it goes exactly where that shot will land.
func shield_at(dir: Vector3) -> void:
	for s in incoming(player):
		if s.target_dir.angle_to(dir) < Balance.SHIELD_SIZE * 1.3 and not player.is_shielded(s.target_dir):
			dir = s.target_dir
			break
	if not player.raise_shield(dir):
		hud.say_wait(Balance.SHIELD)
		Sound.play("error")
		return
	Sound.buzz(15)
	placing = -1
	_turning_to = null


## Fires every loaded cannon at one spot on the enemy planet or at the crystal. A super shot goes first.
func player_fire(target: Vector3) -> void:
	if state == State.PLAYING and _can_fire():
		if has_super(player):
			_launch(player, enemy, target)
			hud.say("Super shot fired!", GOLD)
			return
		var count := _launch(player, enemy, target)
		hud.say("Fired!" if count == 1 else "%d shots fired!" % count, GOLD)


func _can_fire() -> bool:
	if has_super(player):
		return true
	if player.count(Balance.Kind.CANNON) == 0:
		hud.say("You need a working cannon", BAD)
	elif player.loaded_cannons().is_empty():
		hud.say("Reloading...", BAD)
	elif player.energy < Balance.SHOT_ENERGY:
		hud.say("Not enough energy yet", BAD)
	else:
		return true
	Sound.play("error")
	return false


func _launch(from: Planet, to: Planet, target: Vector3) -> int:
	if has_super(from):
		_launch_super(from, to, target)
		return 1
	var at_rift := target == Rift.TARGET
	if at_rift and not (is_instance_valid(rift) and rift.is_whole()):
		return 0
	var cannons := from.fire()
	_volleys += 1
	for i in cannons.size():
		var c := cannons[i]
		var shot := Shot.new()
		add_child(shot)
		if at_rift:
			shot.setup_at_rift(from, c, rift, i * Balance.SHOT_GAP)
		else:
			var stray := (target + Planet.random_dir() * randf() * Balance.SHOT_SPREAD).normalized()
			shot.setup(from, c, to, target if i == 0 else stray, i * Balance.SHOT_GAP)
		_track(shot)
	return cannons.size()


func _launch_super(from: Planet, to: Planet, target: Vector3) -> void:
	_volleys += 1
	var shot := Shot.new()
	add_child(shot)
	shot.setup_super(from, rift, to, target)
	_track(shot)
	Effects.sparks(self, rift.global_position, Vector3.BACK, from.palette.shot, 2.0)
	Sound.play("rocket_heavy", 4.0, 0.8)
	Sound.buzz(120)
	rift.close()


func _track(shot: Shot) -> void:
	shot.volley = _volleys
	shot.launched.connect(_on_shot_launched)
	shot.landed.connect(_on_shot_landed)
	shots.append(shot)


func _move_shots(delta: float) -> void:
	for s: Shot in shots.duplicate():
		s.tick(delta)
		# One whistle for a whole volley.
		if s.target == player and s.volley > _whistled and s.seconds_left() < WHISTLE:
			_whistled = s.volley
			Sound.play("incoming", -3.0 if s.is_super else -7.0, 0.75 if s.is_super else 1.0)


func _on_shot_launched(shot: Shot) -> void:
	if shot.is_super:
		return
	Effects.launch(self, shot.position, (shot.position - shot.source.global_position).normalized(), 1.0)
	Sound.play(RocketModels.SOUND[shot.source.palette.rocket], -2.0 if shot.source == player else -9.0)
	if shot.source == player:
		Sound.buzz(20)


func _on_shot_landed(shot: Shot) -> void:
	shots.erase(shot)
	shot.let_go()
	shot.queue_free()
	if shot.target == null:
		_hit_crystal(shot)
	elif shot.is_super:
		shot.target.take_super_hit(shot.target_dir)
	else:
		shot.target.take_hit(shot.target_dir)


func _hit_crystal(shot: Shot) -> void:
	if not is_instance_valid(rift) or not rift.is_whole():
		return
	var at := rift.global_position
	var broken := rift.take_hit(shot.source)
	Effects.sparks(self, at, Vector3.BACK, Color("a8fff4"), 2.4 if broken else 1.2)
	Sound.play("shatter" if broken else "shield_hit", 1.0 if broken else -3.0, 1.0 if broken else 1.5)
	if broken:
		_shake = maxf(_shake, 0.6)
		if shot.source == player:
			hud.banner("SUPER SHOT!", GOLD)
			hud.say("It is yours. Drag from the button to aim", GOOD)
			Sound.play("upgrade_big")
			Sound.buzz(80)
		else:
			hud.say("%s broke the crystal. Get a shield ready!" % foe().name, BAD)


func _on_struck(at: Vector3, result: Planet.Hit, planet: Planet) -> void:
	var up := (at - planet.global_position).normalized()
	if result == Planet.Hit.BLOCKED:
		Effects.blocked(self, at + up * 0.8, up)
		Sound.play("shield_hit", 0.0 if planet == player else -8.0)
		hud.say("Blocked!" if planet == player else "The enemy blocked it", GOOD if planet == player else BAD)
		return
	var size := 1.0 if planet == player else 1.7
	if result == Planet.Hit.SUPER:
		var color: Color = enemy.palette.shot if planet == player else player.palette.shot
		Effects.big_explosion(self, at, up, size, color)
		Sound.play("big_boom", 3.0)
		Sound.buzz(250)
	else:
		Effects.explosion(self, at, up, size)
		Sound.play("explosion", 0.0 if planet == player else -9.0)
	if planet == player:
		Sound.buzz(50)
		Sound.play("aah_%d" % randi_range(1, 3), -5.0, randf_range(0.85, 1.25))
	if result == Planet.Hit.SUPER:
		hud.banner("DIRECT HIT!" if planet == enemy else "BIG HIT!", GOOD if planet == enemy else BAD)
		_shake = 1.0
	elif planet == player:
		_shake = maxf(_shake, 0.5)


func _on_player_building_done(kind: Balance.Kind) -> void:
	hud.say("%s ready!" % Balance.BUILDINGS[kind].name, GOOD)
	Sound.play("built", -2.0)


func _on_player_building_lost(kind: Balance.Kind) -> void:
	hud.say("Your %s is knocked out!" % Balance.BUILDINGS[kind].noun, BAD)
	Sound.buzz(90)


func _on_enemy_building_lost(kind: Balance.Kind) -> void:
	hud.say("Enemy %s knocked out!" % Balance.BUILDINGS[kind].noun, GOOD)


## Your people hammer while they build and mumble while they walk.
func _make_chatter(delta: float) -> void:
	_chatter -= delta
	if _chatter > 0.0 or state != State.PLAYING:
		return
	_chatter = randf_range(0.7, 1.1)
	if player.people.any(func(p: Person) -> bool: return p.at_work):
		Sound.play("hammer", -9.0, randf_range(0.9, 1.15))
	elif player.people.any(func(p: Person) -> bool: return p.site != null) or randf() < 0.12:
		_chatter = 1.6
		Sound.play("mumble_%d" % randi_range(1, 4), -6.0, randf_range(0.9, 1.3))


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
				Sound.play("click")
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
	if _aim_blend <= 0.9:
		aim = Vector3.ZERO
	elif _is_on_crystal(at - Vector2(0, AIM_LIFT)):
		aim = Rift.TARGET
	else:
		aim = _spot_on(enemy, at - Vector2(0, AIM_LIFT))


func _is_on_crystal(at: Vector2) -> bool:
	return is_instance_valid(rift) and rift.is_whole() \
		and camera.unproject_position(rift.global_position).distance_to(at) < CRYSTAL_PICK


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
	player.people_fine = _zoom < ZOOM_FINE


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
			_lay_ring(_threat_rings[i], player, threats[i].target_dir,
				lerpf(2.6, 0.8, threats[i].progress()) * (2.0 if threats[i].is_super else 1.0))
	# The planet keeps turning under your finger, so look again every frame.
	if _aim_finger >= 0 and _aim_at_screen != Vector2.INF:
		aim_from_screen(_aim_at_screen)
	_aim_ring.visible = false
	if is_instance_valid(rift):
		rift.aimed_at = aim == Rift.TARGET
	if aim != Vector3.ZERO and aim != Rift.TARGET:
		_lay_ring(_aim_ring, enemy, aim, (3.6 if has_super(player) else 1.7) * pulse)


func _update_camera(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta * 1.6)
	_aim_blend = move_toward(_aim_blend, 1.0 if _aim_finger >= 0 else 0.0, delta * 5.0)
	# Being a little higher than the planet leaves room for the enemy above it.
	var home := Vector3(0, _zoom * 0.085, _zoom)
	var rift_open := is_instance_valid(rift) and rift.is_whole()
	_aim_offset = _aim_offset.lerp(AIM_VIEW_WITH_RIFT if rift_open else AIM_VIEW, minf(1.0, delta * 6.0))
	if is_instance_valid(rift):
		rift.scale = Vector3.ONE * lerpf(RIFT_SIZE_HOME, 1.0, _aim_blend)
	var at := home.lerp(enemy.position + _aim_offset, smoothstep(0.0, 1.0, _aim_blend))
	var wobble := Vector3(sin(_clock * 47.0), cos(_clock * 39.0), 0) * _shake * _shake * 0.35
	camera.position = at + wobble
