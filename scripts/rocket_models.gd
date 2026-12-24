class_name RocketModels
extends RefCounted
## Every planet has its own rockets, so you can tell from afar whose they are. They point to -Z.

enum Style { CLASSIC, GUIDED, BOMB, DART }

const INK := Color("2b303a")
const GOLD := Color("f2bd3c")
## How long each kind is.
const LONG := {Style.CLASSIC: 1.0, Style.GUIDED: 1.05, Style.BOMB: 1.0, Style.DART: 1.15}
## Colour and width of the smoke behind it.
const SMOKE := {
	Style.CLASSIC: [Color(1.0, 0.97, 0.9, 0.55), 0.17],
	Style.GUIDED: [Color(0.62, 0.9, 1.0, 0.6), 0.15],
	Style.BOMB: [Color(0.5, 0.42, 0.42, 0.65), 0.24],
	Style.DART: [Color(1.0, 0.72, 0.95, 0.6), 0.13],
}
const SOUND := {Style.CLASSIC: "rocket", Style.GUIDED: "rocket_guided", Style.BOMB: "rocket_heavy", Style.DART: "rocket_fast"}

static var _cache := {}


static func rocket(style: Style, own: Color) -> ArrayMesh:
	var key := "%d %s" % [style, own.to_html()]
	if not _cache.has(key):
		var k := ModelKit.new()
		match style:
			Style.GUIDED: _guided(k, own)
			Style.BOMB: _bomb(k, own)
			Style.DART: _dart(k, own)
			_: _classic(k, own)
		_cache[key] = k.mesh()
	return _cache[key]


## The super shot: a giant with boosters and a nose of crystal from the rift.
static func giant(own: Color) -> ArrayMesh:
	var key := "giant " + own.to_html()
	if not _cache.has(key):
		var k := ModelKit.new()
		var xf := _lying()
		var white := Color("f6f4ff")
		k.look(0.5).prism(Vector3(0, -1.0, 0), 0.26, 0.36, 0.2, 16, INK, xf)
		k.prism(Vector3(0, -0.8, 0), 0.38, 0.38, 1.05, 18, white, xf)
		k.prism(Vector3(0, 0.25, 0), 0.38, 0.3, 0.22, 18, own, xf)
		k.look(0, 0.75).prism(Vector3(0, 0.47, 0), 0.26, 0.3, 0.12, 6, Color("48d9e8"), xf)
		k.prism(Vector3(0, 0.59, 0), 0.3, 0.0, 0.6, 6, Color("a8fff4"), xf)
		for y: float in [-0.55, -0.1]:
			k.look(0, 0.8).ring(Vector3(0, y, 0), 0.38, 0.05, 0.07, own.lightened(0.2), xf, 18)
		_window(k, xf, 0.37, 0.08)
		for i in 4:
			var a := TAU * i / 4 + 0.78
			var side := Vector3(cos(a), 0, sin(a)) * 0.47
			k.look(0.5).prism(side + Vector3(0, -1.05, 0), 0.1, 0.13, 0.1, 10, INK, xf)
			k.prism(side + Vector3(0, -0.95, 0), 0.14, 0.14, 0.6, 12, own, xf)
			k.prism(side + Vector3(0, -0.35, 0), 0.14, 0.0, 0.28, 12, GOLD, xf)
		_fins(k, xf, 4, 0.38, 0.85, -0.6, 0.55, own.darkened(0.15))
		_cache[key] = k.mesh()
	return _cache[key]


## The fire at the back, a separate piece so it can flicker. It starts at zero and points to +Z.
static func flame(style: Style) -> ArrayMesh:
	var key := "flame %d" % style
	if not _cache.has(key):
		var k := ModelKit.new()
		var back := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO)
		var hot := Color("d8f4ff") if style == Style.GUIDED else Color("fff3c4")
		var tail := Color(["ff9a2e", "4ab4ff", "ff5a1e", "ff6fd0"][style])
		k.look(0, 1).prism(Vector3.ZERO, 0.65, 0.95, 0.9, 10, hot, back)
		k.prism(Vector3(0, 0.9, 0), 0.95, 0.0, 3.6, 10, tail, back)
		_cache[key] = k.mesh()
	return _cache[key]


## Radius of the exhaust.
static func exhaust(style: Style) -> float:
	return [0.085, 0.07, 0.13, 0.055][style]


static func _lying() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO)


## A friendly round rocket with a window.
static func _classic(k: ModelKit, own: Color) -> void:
	var xf := _lying()
	var white := Color("fbf8f0")
	var red := Color("ef5b45")
	k.look(0.5).prism(Vector3(0, -0.5, 0), 0.08, 0.1, 0.08, 14, INK, xf)
	k.look(0.3).prism(Vector3(0, -0.42, 0), 0.105, 0.14, 0.2, 14, white, xf)
	k.prism(Vector3(0, -0.22, 0), 0.14, 0.14, 0.24, 14, white, xf)
	k.prism(Vector3(0, 0.02, 0), 0.14, 0.11, 0.16, 14, white, xf)
	k.look(0.4).prism(Vector3(0, 0.18, 0), 0.11, 0.055, 0.17, 14, red, xf)
	k.prism(Vector3(0, 0.35, 0), 0.055, 0.0, 0.1, 14, red.lightened(0.1), xf)
	k.look(0, 0.4).ring(Vector3(0, -0.25, 0), 0.138, 0.025, 0.05, own, xf, 14)
	_window(k, xf, 0.135, 0.045)
	_fins(k, xf, 3, 0.11, 0.3, -0.42, 0.26, red)


## Slim and white-blue, with small wings at the front.
static func _guided(k: ModelKit, own: Color) -> void:
	var xf := _lying()
	k.look(0.5).prism(Vector3(0, -0.52, 0), 0.065, 0.085, 0.07, 12, INK, xf)
	k.look(0.6).prism(Vector3(0, -0.45, 0), 0.1, 0.1, 0.66, 14, Color("e9f6ff"), xf)
	k.look(0.4).prism(Vector3(0, 0.21, 0), 0.1, 0.07, 0.17, 14, own, xf)
	k.look(0, 0.9).ball(xf * Vector3(0, 0.39, 0), 0.068, Color("8ff0ff"))
	for y: float in [-0.3, 0.0]:
		k.look(0, 0.7).ring(Vector3(0, y, 0), 0.1, 0.02, 0.04, own, xf, 14)
	_fins(k, xf, 4, 0.09, 0.27, -0.45, 0.2, own)
	_fins(k, xf, 4, 0.09, 0.2, 0.02, 0.12, own.darkened(0.1))


## Short, fat and black, with a warning band.
static func _bomb(k: ModelKit, own: Color) -> void:
	var xf := _lying()
	k.look(0.6).prism(Vector3(0, -0.48, 0), 0.12, 0.16, 0.1, 14, Color("8d969e"), xf)
	k.look(0.5).prism(Vector3(0, -0.38, 0), 0.16, 0.225, 0.2, 16, INK, xf)
	k.prism(Vector3(0, -0.18, 0), 0.225, 0.225, 0.26, 16, INK, xf)
	for i in 10:
		var a := TAU * i / 10
		var turn := xf * Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)
		k.look(0.2).box(Vector3(0.222, -0.05, 0), Vector3(0.022, 0.12, 0.1), Color("ffd23a") if i % 2 else INK, turn)
	k.look(0.45).prism(Vector3(0, 0.08, 0), 0.225, 0.16, 0.2, 16, own, xf)
	k.prism(Vector3(0, 0.28, 0), 0.16, 0.05, 0.12, 16, own.lightened(0.12), xf)
	k.look(0, 0.8).ring(Vector3(0, 0.08, 0), 0.222, 0.025, 0.035, Color("ffb02e"), xf, 16)
	_fins(k, xf, 4, 0.17, 0.42, -0.4, 0.24, own)


## Long, thin and golden.
static func _dart(k: ModelKit, own: Color) -> void:
	var xf := _lying()
	k.look(0.6).prism(Vector3(0, -0.57, 0), 0.05, 0.07, 0.07, 12, INK, xf)
	k.look(0.95).prism(Vector3(0, -0.5, 0), 0.075, 0.085, 0.66, 14, GOLD, xf)
	k.look(0.5).prism(Vector3(0, 0.16, 0), 0.085, 0.0, 0.42, 14, own, xf)
	for i in 4:
		k.look(0, 0.7).ring(Vector3(0, -0.38 + 0.15 * i, 0), 0.08, 0.02, 0.03, own.lightened(0.25), xf, 12)
	_fins(k, xf, 3, 0.07, 0.3, -0.52, 0.34, own)


static func _window(k: ModelKit, xf: Transform3D, radius: float, size: float) -> void:
	for side: int in [-1, 1]:
		k.look(0.6).ball(xf * Vector3(0, 0, radius * side), size * 1.35, GOLD)
		k.look(0.2, 0.5).ball(xf * Vector3(0, 0, radius * 1.12 * side), size, Color("7fdcff"))


## Swept back fins from `low` up, `tall` high.
static func _fins(k: ModelKit, xf: Transform3D, amount: int, near: float, far: float, low: float, tall: float, color: Color) -> void:
	for i in amount:
		var turn := xf * Transform3D(Basis(Vector3.UP, TAU * i / amount), Vector3.ZERO)
		var thick := turn.basis * Vector3(0, 0, near * 0.12 + 0.004)
		var a := turn * Vector3(near * 0.9, low + tall, 0)
		var b := turn * Vector3(near * 0.9, low, 0)
		var c := turn * Vector3(far, low - tall * 0.25, 0)
		var d := turn * Vector3(far, low + tall * 0.2, 0)
		var mid := (a + b + c + d) * 0.25
		k.look(0.4).quad(a + thick, b + thick, c + thick, d + thick, color, mid)
		k.quad(a - thick, b - thick, c - thick, d - thick, color, mid)
		k.quad(a + thick, d + thick, d - thick, a - thick, color.lightened(0.15), mid)
		k.quad(d + thick, c + thick, c - thick, d - thick, color.lightened(0.15), mid)
