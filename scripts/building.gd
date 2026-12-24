class_name Building
extends Node3D
## A house, solar panel or cannon. It starts as a building site.

var kind: Balance.Kind
var slot: int
var dir: Vector3
var progress := 0.0
var reload := 0.0
## Hit by a shot: out of action until your people have repaired it.
var knocked_out := false
var turret: MeshInstance3D
var _body := Node3D.new()
var _recoil := 0.0
var _smoke: CPUParticles3D


func setup(new_kind: Balance.Kind, new_slot: int, new_dir: Vector3, palette: Dictionary) -> void:
	kind = new_kind
	slot = new_slot
	dir = new_dir
	add_child(_body)
	var base := MeshInstance3D.new()
	base.mesh = Models.building(kind, palette)
	_body.add_child(base)
	if kind == Balance.Kind.CANNON:
		turret = MeshInstance3D.new()
		turret.mesh = Models.cannon_turret(palette)
		_body.add_child(turret)
	_show_progress()


func is_built() -> bool:
	return progress >= 1.0


func is_loaded() -> bool:
	return kind == Balance.Kind.CANNON and is_built() and reload <= 0.0


func work(amount: float) -> void:
	var needed: float = Balance.REPAIR_TIME if knocked_out else Balance.BUILDINGS[kind].time
	progress = minf(1.0, progress + amount / needed)
	if is_built() and knocked_out:
		knocked_out = false
		_smoke.queue_free()
	_show_progress()


func fired() -> void:
	reload = Balance.RELOAD_TIME
	_recoil = 1.0


## Turns the barrel towards a point given in the planet's own space.
func aim_at(local_target: Vector3) -> void:
	if turret == null:
		return
	var t := basis.inverse() * (local_target - position)
	if Vector2(t.x, t.z).length() > 0.05:
		turret.rotation.y = atan2(-t.x, -t.z)


func knock_out() -> void:
	knocked_out = true
	progress = 0.0
	reload = Balance.RELOAD_TIME * 0.5
	_recoil = 0.0
	_smoke = Effects.smoke()
	add_child(_smoke)
	_smoke.emitting = true
	_show_progress()


func tick(delta: float) -> void:
	reload = maxf(0.0, reload - delta)
	if _recoil > 0.0:
		_recoil = maxf(0.0, _recoil - delta * 3.0)
		_body.scale = Vector3(1.0 + 0.2 * _recoil, 1.0 - 0.3 * _recoil, 1.0 + 0.2 * _recoil)


func _show_progress() -> void:
	# Broken buildings lean over and straighten up while they are being repaired.
	_body.rotation = Vector3(0.3, 0.0, 0.38) * (1.0 - progress) if knocked_out else Vector3.ZERO
	if is_built():
		_body.scale = Vector3.ONE
		var pop := create_tween() if is_inside_tree() else null
		if pop:
			_body.scale = Vector3.ONE * 1.3
			pop.tween_property(_body, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif knocked_out:
		_body.scale = Vector3(1.0, 0.65 + 0.3 * progress, 1.0)
	else:
		_body.scale = Vector3(1.0, 0.12 + 0.8 * progress, 1.0)
