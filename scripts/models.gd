class_name Models
extends RefCounted
## All the little models, made in code. Replace with Blender models later if you like.


static func house(p: Dictionary) -> ArrayMesh:
	var k := LowPoly.new()
	k.prism(Vector3(0, -0.12, 0), 0.5, 0.46, 0.15, 10, p.sand)
	k.box(Vector3(0, 0.23, 0), Vector3(0.52, 0.42, 0.46), p.wall)
	# Roof: a triangular block with overhang.
	var y := 0.42
	var a := [Vector3(-0.34, y, -0.31), Vector3(0.34, y, -0.31), Vector3(0, y + 0.32, -0.31)]
	var b := [Vector3(-0.34, y, 0.31), Vector3(0.34, y, 0.31), Vector3(0, y + 0.32, 0.31)]
	var mid := Vector3(0, y + 0.1, 0)
	k.tri(a[0], a[1], a[2], p.roof, mid)
	k.tri(b[0], b[1], b[2], p.roof, mid)
	for i in 3:
		var j := (i + 1) % 3
		k.quad(a[i], a[j], b[j], b[i], p.roof, mid)
	k.box(Vector3(0.16, 0.66, -0.12), Vector3(0.1, 0.26, 0.1), p.door)
	k.box(Vector3(-0.1, 0.15, 0.235), Vector3(0.13, 0.26, 0.03), p.door)
	k.box(Vector3(0.13, 0.25, 0.235), Vector3(0.14, 0.14, 0.03), p.trim)
	return k.mesh()


static func solar(p: Dictionary) -> ArrayMesh:
	var k := LowPoly.new()
	k.prism(Vector3(0, -0.12, 0), 0.5, 0.46, 0.15, 10, p.sand)
	k.prism(Vector3.ZERO, 0.08, 0.06, 0.4, 6, p.metal)
	var tilt := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(32)), Vector3(0, 0.44, 0))
	k.box(Vector3.ZERO, Vector3(0.88, 0.05, 0.6), p.wall, tilt)
	for x in 3:
		for z in 2:
			k.box(Vector3((x - 1) * 0.28, 0.03, (z - 0.5) * 0.28), Vector3(0.24, 0.03, 0.24), p.panel, tilt)
	return k.mesh()


static func cannon_base(p: Dictionary) -> ArrayMesh:
	var k := LowPoly.new()
	k.prism(Vector3(0, -0.12, 0), 0.5, 0.46, 0.15, 10, p.sand)
	k.prism(Vector3(0, 0.02, 0), 0.4, 0.34, 0.16, 10, p.metal)
	return k.mesh()


## Barrel points towards -Z, tilted up.
static func cannon_turret(p: Dictionary) -> ArrayMesh:
	var k := LowPoly.new()
	k.ball(Vector3(0, 0.24, 0), 0.25, p.roof)
	var aim := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-48)), Vector3(0, 0.26, 0))
	k.prism(Vector3(0, 0.05, 0), 0.15, 0.13, 0.56, 8, p.metal, aim)
	k.prism(Vector3(0, 0.55, 0), 0.19, 0.19, 0.12, 8, p.trim, aim)
	return k.mesh()


static func person(p: Dictionary, shirt: Color) -> ArrayMesh:
	var k := LowPoly.new()
	k.box(Vector3(-0.035, 0.04, 0), Vector3(0.045, 0.09, 0.05), p.door)
	k.box(Vector3(0.035, 0.04, 0), Vector3(0.045, 0.09, 0.05), p.door)
	k.prism(Vector3(0, 0.07, 0), 0.08, 0.055, 0.15, 7, shirt)
	k.ball(Vector3(0, 0.29, 0), 0.085, p.skin)
	k.prism(Vector3(0, 0.33, 0), 0.09, 0.05, 0.05, 7, p.trim)
	return k.mesh()


static func tree(p: Dictionary) -> ArrayMesh:
	var k := LowPoly.new()
	k.prism(Vector3(0, -0.08, 0), 0.05, 0.04, 0.24, 5, p.trunk)
	k.prism(Vector3(0, 0.12, 0), 0.2, 0.04, 0.24, 7, p.leaf)
	k.prism(Vector3(0, 0.27, 0), 0.15, 0.0, 0.24, 7, p.leaf.lightened(0.12))
	return k.mesh()


## The crystal in the rift.
static func crystal() -> ArrayMesh:
	var k := LowPoly.new()
	k.prism(Vector3(0, -1.0, 0), 0.0, 0.62, 0.8, 6, Color("48d9e8"))
	k.prism(Vector3(0, -0.2, 0), 0.62, 0.0, 1.25, 6, Color("a8fff4"))
	for i in 3:
		var side := Transform3D(Basis(Vector3.UP, TAU * i / 3.0), Vector3.ZERO)
		k.prism(Vector3(0.78, -0.35 + 0.25 * i, 0), 0.13, 0.0, 0.4, 5, Color("ffb3f4"), side)
	return k.mesh()


## Only for the picture on the shield card.
static func shield(p: Dictionary) -> ArrayMesh:
	var k := LowPoly.new()
	k.prism(Vector3(0, -0.12, 0), 0.6, 0.56, 0.15, 12, p.metal)
	k.ball(Vector3(0, 0.03, 0), 0.5, p.air.lightened(0.15), 1.15)
	return k.mesh()


static func building(kind: int, p: Dictionary) -> ArrayMesh:
	match kind:
		Balance.Kind.HOUSE: return house(p)
		Balance.Kind.SOLAR: return solar(p)
		Balance.SHIELD: return shield(p)
		_: return cannon_base(p)
