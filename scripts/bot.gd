class_name Bot
extends RefCounted
## The computer opponent. Plays by the same rules as you: same energy, same cards.
## Its character comes from opponents.gd.
## The tests also use it as a stand-in for a human player.

## No more cannons than this share of the energy income can keep firing.
const MOST_ON_SHOTS := 0.8

var planet: Planet
var foe: Planet
## Set once the rift has opened.
var rift: Rift
## See opponents.gd for what is in here.
var skill: Dictionary
## Only aims at what is visible from this side. Zero means it can aim anywhere.
var view := Vector3.ZERO

var _build_wait := 1.0
var _fire_wait := 0.0
var _seen := {}
var _shield_wait := -1.0
var _threat: Shot
var _super_wait := -1.0


func _init(own_planet: Planet, other_planet: Planet, how_good: Dictionary) -> void:
	planet = own_planet
	foe = other_planet
	skill = how_good


## Builds and defends. Returns where to fire, in the space of the other planet, Rift.TARGET for the crystal,
## or zero to hold fire.
func tick(delta: float, incoming: Array[Shot]) -> Vector3:
	_defend(delta, incoming)
	_build_wait -= delta
	if _build_wait <= 0.0:
		var free := planet.free_slots()
		var kind := _next_kind()
		if kind >= 0 and not free.is_empty() and planet.start_building(kind, free.pick_random()):
			_build_wait = _pause("think")
	var rift_open := is_instance_valid(rift)
	if rift_open and rift.super_owner == planet:
		if _super_wait < 0.0:
			_super_wait = _pause("react")
		_super_wait -= delta
		return _choose_target() if _super_wait < 0.0 else Vector3.ZERO
	var loaded := planet.loaded_cannons().size()
	# Some save up for a big volley, but never for more cannons than they still have.
	var enough := mini(skill.volley, planet.count(Balance.Kind.CANNON))
	if loaded == 0 or loaded < enough or planet.energy < loaded * Balance.SHOT_ENERGY:
		_fire_wait = _pause("fire")
		return Vector3.ZERO
	_fire_wait -= delta
	if _fire_wait > 0.0:
		return Vector3.ZERO
	if rift_open and rift.is_whole() and randf() < skill.rift:
		return Rift.TARGET
	return _choose_target()


func _defend(delta: float, incoming: Array[Shot]) -> void:
	for s in incoming:
		if _seen.has(s.volley):
			continue
		_seen[s.volley] = true
		if _shield_wait < 0.0 and randf() < skill.shield:
			_shield_wait = _pause("react")
			_threat = s
	if _shield_wait < 0.0:
		return
	_shield_wait -= delta
	if _shield_wait < 0.0 and is_instance_valid(_threat):
		planet.raise_shield(_threat.target_dir)


func _choose_target() -> Vector3:
	if randf() < skill.smart:
		var targets := foe.buildings.filter(func(b: Building) -> bool:
			return b.is_built() and _can_see(b.dir) and not foe.is_shielded(b.dir))
		var cannons := targets.filter(func(b: Building) -> bool: return b.kind == Balance.Kind.CANNON)
		if not cannons.is_empty():
			return cannons.pick_random().dir
		if not targets.is_empty():
			return targets.pick_random().dir
	for attempt in 20:
		var dir := Planet.random_dir()
		if _can_see(dir) and not foe.is_shielded(dir):
			return dir
	return Vector3.ZERO


func _can_see(dir: Vector3) -> bool:
	return view == Vector3.ZERO or (foe.global_basis * dir).normalized().dot(view) > 0.15


## What to build next, or -1 to save energy for shooting.
func _next_kind() -> int:
	var best := -1
	var lowest := INF
	var cannons := planet.count(Balance.Kind.CANNON, false) + 1
	var feeds_cannons := planet.energy_rate() * MOST_ON_SHOTS >= cannons * Balance.SHOT_ENERGY / Balance.RELOAD_TIME
	for kind: int in skill.mix:
		if kind == Balance.Kind.CANNON and not feeds_cannons:
			continue
		var share: float = planet.count(kind, false) / skill.mix[kind]
		if share < lowest:
			lowest = share
			best = kind
	return best


func _pause(what: String) -> float:
	return randf_range(skill[what].x, skill[what].y)
