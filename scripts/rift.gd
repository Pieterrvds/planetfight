class_name Rift
extends Node3D
## The tear in space that opens halfway. Whoever lands the last hit on its crystal gets one super shot,
## fired by the rift itself. So you can use it even when all your cannons are knocked out.

## Stands for "aim at the crystal" where normally a direction on a planet is used.
const TARGET := Vector3.INF

var crystal_hp := Balance.CRYSTAL_HP
## Who broke the crystal and may still fire the super shot. Null before and after that.
var super_owner: Planet
## True while the player points at the crystal.
var aimed_at := false

var _crystal := MeshInstance3D.new()
var _number := Label3D.new()
var _tear: ShaderMaterial
var _open := 0.0
var _closing := false
var _flash := 0.0
var _clock := 0.0


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(3.6, 6.0)
	_tear = ShaderMaterial.new()
	_tear.shader = preload("res://shaders/rift.gdshader")
	_tear.set_shader_parameter("tint", Color("ff8df2"))
	var tear := MeshInstance3D.new()
	tear.mesh = quad
	tear.material_override = _tear
	tear.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tear.position.z = -0.8
	tear.rotation.z = 0.35
	add_child(tear)
	_crystal.mesh = Models.crystal()
	_crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_crystal)
	_number.font = preload("res://fonts/LilitaOne-Regular.ttf")
	_number.font_size = 96
	_number.outline_size = 30
	_number.outline_modulate = Color("170d33")
	_number.pixel_size = 0.011
	_number.no_depth_test = true
	_number.position.z = 0.9
	add_child(_number)
	_process(0.0)


func _process(delta: float) -> void:
	_clock += delta
	_open = move_toward(_open, 0.0 if _closing else 1.0, delta * 1.6)
	_flash = maxf(0.0, _flash - delta * 5.0)
	_tear.set_shader_parameter("open", _open)
	_crystal.visible = is_whole()
	_number.visible = is_whole()
	_number.text = str(crystal_hp)
	_crystal.rotation.y = _clock * 1.3
	_crystal.position.y = sin(_clock * 2.0) * 0.12
	_crystal.scale = Vector3.ONE * _open * (1.0 + 0.3 * _flash + (0.25 if aimed_at else 0.0))
	if _closing and _open <= 0.0:
		queue_free()


## The crystal can still be shot at.
func is_whole() -> bool:
	return crystal_hp > 0


## Returns true for the hit that breaks the crystal.
func take_hit(by: Planet) -> bool:
	if not is_whole():
		return false
	crystal_hp -= 1
	_flash = 1.0
	if is_whole():
		return false
	super_owner = by
	_tear.set_shader_parameter("tint", by.palette.shot)
	return true


## The super shot is gone, so the tear closes.
func close() -> void:
	super_owner = null
	crystal_hp = 0
	_closing = true
