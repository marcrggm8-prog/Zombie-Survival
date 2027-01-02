class_name RideArt
extends Node3D
## How the things with wheels look. Cars come from CarArt; the rest is built here.
## The front points along -Z. No real make is copied.

static var _cache := {}
var wheels := []               # [hub, radius, steers]
var bars: Node3D               # handlebars and front fork, when there are any
var lamps := []                # where the headlights sit
var _rake := 0.0

static func create(kind: String) -> RideArt:
	var a := RideArt.new()
	match kind:
		"ute": a._car(5)
		"wagon": a._car(6)
		_: a._own(kind)
	return a

## Wheels rolled on by this many metres, and steering.
func turn(along: float, steer: float) -> void:
	for w in wheels:
		var hub: Node3D = w[0]
		hub.rotation.x = wrapf(hub.rotation.x - along / w[1], -PI, PI)
		if w[2]:
			hub.rotation.y = steer * 0.5
	if bars:
		bars.basis = Basis(Vector3.RIGHT, _rake) * Basis(Vector3.UP, steer * 0.38)

func _car(look: int) -> void:
	var car := CarArt.create(look)
	add_child(car)
	# wheels need to turn about their own middles
	for k in ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]:
		var mi: MeshInstance3D = car.parts[k]
		var hub := Node3D.new()
		hub.position = Vector3(0.76 * (-1.0 if k.ends_with("l") else 1.0), 0.335, -1.42 if k[6] == "f" else 1.38)
		car.add_child(hub)
		mi.reparent(hub, false)
		mi.position = -hub.position
		wheels.append([hub, 0.335, k[6] == "f"])
	lamps = [Vector3(-0.6, 0.75, -2.25), Vector3(0.6, 0.75, -2.25)]

func _own(kind: String) -> void:
	if not _cache.has(kind):
		_cache[kind] = {"fourby": _fourby, "dirtbike": _dirtbike, "quad": _quad, "tractor": _tractor, "pushbike": _pushbike}[kind].call()
	var d: Dictionary = _cache[kind]
	_show(d.body, self, Vector3.ZERO)
	lamps = d.lamps
	if d.has("bars"):
		_rake = d.rake
		bars = Node3D.new()
		bars.position = d.pivot
		add_child(bars)
		_show(d.bars, bars, Vector3.ZERO)
	for w in d.wheels:              # [where, radius, steers, mesh]
		var hub := Node3D.new()
		if w[2] and bars:
			hub.position = Basis(Vector3.RIGHT, -_rake) * (w[0] - d.pivot)
			bars.add_child(hub)
			wheels.append([hub, w[1], false])
		else:
			hub.position = w[0]
			add_child(hub)
			wheels.append([hub, w[1], w[2]])
		_show(w[3], hub, Vector3.ZERO)
	turn(0.0, 0.0)

static func _show(m: ArrayMesh, under: Node3D, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = at
	under.add_child(mi)

static func _lp(mat := LP.CAR) -> LP:
	var lp := LP.new(40)
	lp.jitter = 0.015
	lp.mat = mat
	return lp

## A wheel standing on the origin's axle, turning about X. r = outside, w = half width.
static func _tyre(r: float, w: float, rim: float, knobs := 0, col := Color("6c6f6f"), spokes := 0) -> ArrayMesh:
	var lp := _lp(LP.RUBBER)
	var n := 22 if r > 0.5 or spokes else 16
	var tread := Color("1b1b1b")
	for i in n:
		var d0 := Vector3(0, cos(TAU * i / n), sin(TAU * i / n))
		var d1 := Vector3(0, cos(TAU * (i + 1) / n), sin(TAU * (i + 1) / n))
		var x := Vector3.RIGHT
		for k in [[w * 0.85, rim, w, lerpf(rim, r, 0.6)], [w, lerpf(rim, r, 0.6), w * 0.72, r], [w * 0.72, r, -w * 0.72, r], [-w * 0.72, r, -w, lerpf(rim, r, 0.6)], [-w, lerpf(rim, r, 0.6), -w * 0.85, rim]]:
			lp.quad_out(d0 * k[1] + x * k[0], d1 * k[1] + x * k[0], d1 * k[3] + x * k[2], d0 * k[3] + x * k[2], (d0 + d1) * rim * 0.45, tread)
		lp.quad_out(d0 * rim + x * w * 0.85, d1 * rim + x * w * 0.85, d1 * rim - x * w * 0.85, d0 * rim - x * w * 0.85, (d0 + d1) * r, tread)
	for i in knobs:
		var a := TAU * i / knobs
		var s := 1.0 if i % 2 else -1.0
		var b := Basis(Vector3.RIGHT, -a)
		lp.box(b * Vector3(w * 0.38 * s, r, 0), Vector3(w * 0.85, r * 0.075, r * 0.13), tread.lightened(0.03), b * Basis(Vector3.UP, 0.55 * s if r > 0.6 else 0.0))
	lp.mat = LP.METAL
	if spokes:
		for i in spokes:
			var a := TAU * i / spokes
			var q := Vector3(0, cos(a), sin(a))
			lp.cyl(Vector3(0.018 * (1.0 if i % 2 else -1.0), 0, 0) + q.rotated(Vector3.RIGHT, 0.5) * 0.02, q * (rim + 0.004), 0.0022, 0.0022, 3, Color("b9bdbd"))
		for i in n:
			var d0 := Vector3(0, cos(TAU * i / n), sin(TAU * i / n)) * rim
			var d1 := Vector3(0, cos(TAU * (i + 1) / n), sin(TAU * (i + 1) / n)) * rim
			lp.cyl(d0, d1, w * 0.5, w * 0.5, 5, col)
		lp.cyl(Vector3(-0.045, 0, 0), Vector3(0.045, 0, 0), 0.02, 0.02, 8, Color("8c9090"))
	else:
		for s in [-1.0, 1.0]:
			lp.cyl(Vector3(w * 0.15 * s, 0, 0), Vector3(w * 0.55 * s, 0, 0), rim * 1.01, rim * 1.01, n, col)
			lp.cyl(Vector3(w * 0.5 * s, 0, 0), Vector3(w * 0.72 * s, 0, 0), rim * 0.42, rim * 0.34, 10, col.darkened(0.25))
			for i in 5:
				var q := Vector3(0, cos(TAU * i / 5.0), sin(TAU * i / 5.0)) * rim * 0.3
				lp.cyl(Vector3(w * 0.7 * s, 0, 0) + q, Vector3(w * 0.8 * s, 0, 0) + q, rim * 0.05, rim * 0.05, 5, Color("c0c4c4"))
	return lp.mesh()

## The same tube on both sides.
static func _pair(lp: LP, a: Vector3, b: Vector3, r: float, col: Color, sides := 7) -> void:
	for s in [Vector3(1, 1, 1), Vector3(-1, 1, 1)]:
		lp.rod(a * s, b * s, r, r, col, sides)

static func _fourby() -> Dictionary:
	var col := Color("b9ab86")
	var dark := Color("1d2022")
	var chrome := Color("a9adad")
	const HX := 0.90
	# the arches sit a little higher than a car's: the whole body is lifted by UP
	const UP := 0.08
	var b := _lp()
	for s in [-1.0, 1.0]:
		CarArt._arch(b, HX, s, -2.18, -0.70, 0.34, 0.98, -1.40, 0.47, col)
		CarArt._arch(b, HX, s, 0.68, 2.20, 0.34, 1.06, 1.36, 0.47, col)
		b.slab(Vector3(0.87 * s, 0.70, -0.01), Vector3(0.07, 0.72, 1.38), col, 0.015)
		b.box(Vector3(0.91 * s, 0.70, -0.13), Vector3(0.012, 0.68, 0.014), dark)           # door gap
		b.box(Vector3(0.91 * s, 0.94, 0.10), Vector3(0.03, 0.035, 0.15), chrome)
		b.box(Vector3(0.91 * s, 0.94, -0.28), Vector3(0.03, 0.035, 0.15), chrome)
		b.mat = LP.RUBBER                                                               # flares and steps
		for cz in [-1.40, 1.36]:
			for i in 8:
				var a0 := PI * i / 8
				var a1 := PI * (i + 1) / 8
				b.quad_out(Vector3(HX * s, 0.34 + sin(a0) * 0.47, cz - cos(a0) * 0.47), Vector3(HX * s, 0.34 + sin(a1) * 0.47, cz - cos(a1) * 0.47), Vector3((HX + 0.07) * s, 0.34 + sin(a1) * 0.50, cz - cos(a1) * 0.50), Vector3((HX + 0.07) * s, 0.34 + sin(a0) * 0.50, cz - cos(a0) * 0.50), Vector3(HX * s, 0.34, cz), dark)
		b.box(Vector3(0.96 * s, 0.34, -0.02), Vector3(0.16, 0.04, 1.35), dark)
		b.mat = LP.CAR
	# bonnet and wings
	b.slab(Vector3(0, 1.00, -1.44), Vector3(1.50, 0.10, 1.42), col, 0.03)
	b.slab(Vector3(0, 1.05, -1.40), Vector3(0.60, 0.05, 1.0), col.darkened(0.06), 0.015)
	for s in [-1.0, 1.0]:
		b.slab(Vector3(0.83 * s, 0.97, -1.44), Vector3(0.20, 0.10, 1.46), col, 0.03)
	# tub, floor and firewall
	b.box(Vector3(0, 0.38, 0), Vector3(1.6, 0.10, 4.2), Color("2c2a29"))
	b.box(Vector3(0, 0.75, -0.72), Vector3(1.66, 0.62, 0.05), Color("2c2a29"))
	b.slab(Vector3(0, 0.72, 2.20), Vector3(1.72, 0.70, 0.07), col, 0.015)
	b.box(Vector3(0, 0.72, 2.24), Vector3(0.012, 0.66, 0.012), dark)
	# posts and a white roof to keep the sun off
	var roof := Color("d8d4c6")
	const TOP := 1.90
	for s in [-1.0, 1.0]:
		for q in [[Vector3(0.84, 1.05, -0.74), Vector3(0.78, TOP, -0.50), 0.035], [Vector3(0.86, 1.05, -0.08), Vector3(0.80, TOP, -0.08), 0.03], [Vector3(0.86, 1.05, 0.62), Vector3(0.80, TOP, 0.62), 0.035], [Vector3(0.86, 1.05, 2.18), Vector3(0.80, TOP, 2.10), 0.045]]:
			b.rod(q[0] * Vector3(s, 1, 1), q[1] * Vector3(s, 1, 1), q[2], q[2], col, 6)
		b.box(Vector3(0.865 * s, 1.06, 0.72), Vector3(0.05, 0.05, 2.96), col.darkened(0.1))
	b.slab(Vector3(0, TOP + 0.03, 0.80), Vector3(1.66, 0.09, 2.70), roof, 0.035)
	# rack, swag and jerry cans
	b.mat = LP.METAL
	for s in [-1.0, 1.0]:
		b.rod(Vector3(0.72 * s, TOP + 0.20, -0.35), Vector3(0.72 * s, TOP + 0.20, 1.95), 0.016, 0.016, dark, 6)
		for z in [-0.35, 0.4, 1.2, 1.95]:
			b.rod(Vector3(0.72 * s, TOP + 0.06, z), Vector3(0.72 * s, TOP + 0.20, z), 0.012, 0.012, dark, 5)
	for z in [-0.35, 0.1, 0.55, 1.0, 1.5, 1.95]:
		b.rod(Vector3(-0.72, TOP + 0.12, z), Vector3(0.72, TOP + 0.12, z), 0.012, 0.012, dark, 5)
	b.mat = LP.CLOTH
	b.rod(Vector3(-0.55, TOP + 0.27, 0.15), Vector3(0.45, TOP + 0.27, 0.15), 0.15, 0.15, Color("6f7350"), 10)
	b.mat = LP.RUBBER
	for x in [-0.25, 0.05]:
		b.rod(Vector3(x, TOP + 0.27, -0.002), Vector3(x, TOP + 0.27, 0.302), 0.0, 0.0, dark, 3)
		b.box(Vector3(x, TOP + 0.27, 0.15), Vector3(0.03, 0.31, 0.31), dark)
	b.mat = LP.CAR
	for z in [1.25, 1.50]:
		b.slab(Vector3(0.42, TOP + 0.30, z), Vector3(0.34, 0.34, 0.16), Color("5c6a3c"), 0.025)
	# spare wheel on the back door, snorkel up the post
	b.mat = LP.RUBBER
	b.cyl(Vector3(-0.30, 0.92, 2.26), Vector3(-0.30, 0.92, 2.46), 0.40, 0.38, 16, Color("1b1b1b"))
	b.mat = LP.METAL
	b.cyl(Vector3(-0.30, 0.92, 2.44), Vector3(-0.30, 0.92, 2.475), 0.22, 0.2, 12, Color("8f9494"))
	b.mat = LP.RUBBER
	b.rod(Vector3(0.95, 0.95, -1.05), Vector3(0.95, 1.10, -0.80), 0.045, 0.045, dark, 8)
	b.rod(Vector3(0.95, 1.10, -0.80), Vector3(0.87, 1.98, -0.52), 0.045, 0.045, dark, 8)
	b.slab(Vector3(0.87, 2.03, -0.56), Vector3(0.12, 0.13, 0.16), dark, 0.02)
	# nose: grille, round lamps, steel bull bar with a winch
	b.slab(Vector3(0, 0.80, -2.19), Vector3(1.70, 0.34, 0.06), Color("2a2d2e"), 0.02)
	b.mat = LP.METAL
	for i in 7:
		b.box(Vector3(-0.33 + i * 0.11, 0.80, -2.225), Vector3(0.025, 0.25, 0.02), chrome)
	for s in [-1.0, 1.0]:
		b.cyl(Vector3(0.62 * s, 0.82, -2.20), Vector3(0.62 * s, 0.82, -2.245), 0.125, 0.125, 14, chrome)
		b.mat = LP.LAMP
		b.cyl(Vector3(0.62 * s, 0.82, -2.22), Vector3(0.62 * s, 0.82, -2.265), 0.105, 0.075, 14, Color("d9d6c4"))
		b.box(Vector3(0.84 * s, 0.86, -2.20), Vector3(0.07, 0.10, 0.06), Color("c9762a"))
		b.box(Vector3(0.80 * s, 0.80, 2.245), Vector3(0.12, 0.26, 0.04), Color("7a1c16"))
		b.mat = LP.METAL
		b.rod(Vector3(0.42 * s, 0.42, -2.44), Vector3(0.42 * s, 1.14, -2.40), 0.035, 0.035, chrome, 8)
		b.rod(Vector3(0.42 * s, 1.14, -2.40), Vector3(0.80 * s, 1.02, -2.34), 0.03, 0.03, chrome, 8)
		b.rod(Vector3(0.80 * s, 1.02, -2.34), Vector3(0.84 * s, 0.56, -2.34), 0.03, 0.03, chrome, 8)
		b.slab(Vector3(1.02 * s, 1.15, -0.58), Vector3(0.20, 0.17, 0.08), dark, 0.02)
		b.rod(Vector3(0.86 * s, 1.08, -0.60), Vector3(0.98 * s, 1.13, -0.58), 0.014, 0.014, dark, 5)
		b.box(Vector3(1.02 * s, 1.15, -0.535), Vector3(0.16, 0.13, 0.012), Color("c4cccc"))
	for y in [0.86, 1.14]:
		b.rod(Vector3(-0.42, y, -2.42), Vector3(0.42, y, -2.42), 0.03, 0.03, chrome, 8)
	b.slab(Vector3(0, 0.50, -2.36), Vector3(1.78, 0.20, 0.20), Color("3a3d3e"), 0.02)
	b.cyl(Vector3(-0.18, 0.63, -2.38), Vector3(0.18, 0.63, -2.38), 0.07, 0.07, 10, Color("7e7a70"))
	b.slab(Vector3(0, 0.46, 2.28), Vector3(1.6, 0.14, 0.14), Color("3a3d3e"), 0.02)
	b.mat = LP.PAINT
	b.box(Vector3(0, 0.50, -2.465), Vector3(0.37, 0.12, 0.012), Color("d9d3b8"))
	b.box(Vector3(0.45, 0.62, 2.25), Vector3(0.37, 0.12, 0.012), Color("d9d3b8"))
	# red dust up the sides, the way they all end up
	b.mat = LP.RUST
	for s in [-1.0, 1.0]:
		b.box(Vector3(0.908 * s, 0.44, -0.02), Vector3(0.01, 0.16, 1.34), Color("8a5033"))
	# inside
	b.mat = LP.CLOTH
	for q in [Vector3(0.40, 0.72, -0.05), Vector3(-0.40, 0.72, -0.05), Vector3(0.40, 0.72, 0.86), Vector3(-0.40, 0.72, 0.86)]:
		b.slab(q, Vector3(0.54, 0.16, 0.50), Color("5a5142"), 0.03)
		b.slab(q + Vector3(0, 0.36, 0.26), Vector3(0.52, 0.60, 0.12), Color("645a49"), 0.03, Basis(Vector3.RIGHT, 0.16))
	b.mat = LP.RUBBER
	b.slab(Vector3(0, 1.02, -0.60), Vector3(1.62, 0.20, 0.26), Color("25282a"), 0.02)
	_wheel_ring(b, Vector3(0.40, 1.14, -0.36), 0.19, 0.5)
	b.cyl(Vector3(0.40, 1.14, -0.36), Vector3(0.40, 1.00, -0.55), 0.03, 0.03, 6, dark)
	b.mat = LP.GLASS
	for s in [-1.0, 1.0]:          # the back windows only: the driver looks out through clear air
		for z in [[0.66, 2.12]]:
			var q := [Vector3(0.855 * s, 1.08, z[0]), Vector3(0.855 * s, 1.08, z[1]), Vector3(0.80 * s, TOP - 0.03, z[1] - 0.06), Vector3(0.80 * s, TOP - 0.03, z[0])]
			b.quad(q[0], q[1], q[2], q[3], Color("2b3436"))
			b.quad(q[3], q[2], q[1], q[0], Color("2b3436"))
	for i in b.v.size():
		b.v[i].y += UP
	var tyre := _tyre(0.42, 0.13, 0.22, 18, Color("c9c5b8"))
	return {"body": b.mesh(), "lamps": [Vector3(-0.62, 0.9, -2.5), Vector3(0.62, 0.9, -2.5)],
		"wheels": [[Vector3(-0.79, 0.42, -1.40), 0.42, true, tyre], [Vector3(0.79, 0.42, -1.40), 0.42, true, tyre], [Vector3(-0.79, 0.42, 1.36), 0.42, false, tyre], [Vector3(0.79, 0.42, 1.36), 0.42, false, tyre]]}

static func _wheel_ring(lp: LP, c: Vector3, r: float, tilt: float) -> void:
	var t := Basis(Vector3.RIGHT, -tilt)
	for i in 14:
		var a0 := TAU * i / 14.0
		var a1 := TAU * (i + 1) / 14.0
		lp.cyl(c + t * Vector3(cos(a0), sin(a0), 0) * r, c + t * Vector3(cos(a1), sin(a1), 0) * r, 0.015, 0.015, 6, Color("151617"))
	for a in [0.4, PI - 0.4, -PI / 2]:
		lp.cyl(c, c + t * Vector3(cos(a), sin(a), 0) * r, 0.012, 0.012, 5, Color("151617"))

## Grips, levers and a bar across, for anything steered with handlebars. y and z from the pivot.
static func _handlebar(lp: LP, at: Vector3, half: float, rise: float, back: float, col := Color("26292a")) -> void:
	lp.mat = LP.METAL
	lp.rod(at - Vector3(0.10, 0, 0), at + Vector3(0.10, 0, 0), 0.013, 0.013, col, 7)
	for s in [-1.0, 1.0]:
		var k := at + Vector3(0.10 * s, 0, 0)
		var e := at + Vector3(half * 0.62 * s, rise, back * 0.35)
		var g := at + Vector3(half * s, rise * 1.1, back)
		lp.rod(k, e, 0.013, 0.013, col, 7)
		lp.rod(e, g, 0.013, 0.013, col, 7)
		lp.mat = LP.RUBBER
		lp.rod(e.lerp(g, 0.45), g, 0.018, 0.019, Color("1a1a1a"), 8)
		lp.mat = LP.METAL
		lp.rod(e.lerp(g, 0.35) + Vector3(0, -0.005, -0.03), g + Vector3(0, -0.02, -0.07), 0.005, 0.005, Color("9a9e9e"), 5)

static func _dirtbike() -> Dictionary:
	var b := _lp(LP.METAL)
	var red := Color("c2402c")
	var steel := Color("5f6568")
	var dark := Color("1f2223")
	var alloy := Color("a6abab")
	# cradle frame
	var head := Vector3(0, 0.98, -0.42)
	_pair(b, Vector3(0.03, 0.96, -0.40), Vector3(0.11, 0.36, -0.28), 0.018, dark)
	_pair(b, Vector3(0.11, 0.36, -0.28), Vector3(0.11, 0.33, 0.18), 0.018, dark)
	_pair(b, Vector3(0.11, 0.33, 0.18), Vector3(0.10, 0.78, 0.22), 0.018, dark)
	_pair(b, Vector3(0.02, 0.92, -0.38), Vector3(0.09, 0.80, 0.22), 0.020, dark)
	_pair(b, Vector3(0.09, 0.80, 0.18), Vector3(0.09, 0.90, 0.86), 0.013, dark)
	_pair(b, Vector3(0.10, 0.48, 0.20), Vector3(0.09, 0.86, 0.66), 0.012, dark)
	b.rod(head + Vector3(0, -0.08, -0.02), head + Vector3(0, 0.08, 0.04), 0.032, 0.032, dark, 9)
	# engine: crankcase, finned barrel, pipe
	b.slab(Vector3(0, 0.44, -0.02), Vector3(0.24, 0.22, 0.34), alloy.darkened(0.25), 0.04)
	b.cyl(Vector3(-0.145, 0.43, 0.04), Vector3(0.145, 0.43, 0.04), 0.095, 0.095, 14, alloy)
	for i in 6:
		b.slab(Vector3(0, 0.575 + i * 0.032, -0.10 - i * 0.006), Vector3(0.19, 0.014, 0.19), steel, 0.004)
	b.slab(Vector3(0, 0.66, -0.115), Vector3(0.14, 0.24, 0.14), steel.darkened(0.3), 0.01)
	b.slab(Vector3(0, 0.79, -0.13), Vector3(0.18, 0.06, 0.19), alloy, 0.02)
	var pipe := [Vector3(0.05, 0.68, -0.22), Vector3(0.10, 0.55, -0.37), Vector3(0.15, 0.42, -0.26), Vector3(0.155, 0.52, 0.06), Vector3(0.15, 0.70, 0.34)]
	for i in pipe.size() - 1:
		b.rod(pipe[i], pipe[i + 1], 0.024, 0.024, Color("7d6d5a"), 8)
	b.rod(Vector3(0.15, 0.69, 0.32), Vector3(0.15, 0.82, 0.84), 0.045, 0.040, alloy, 10)
	# swing arm, shock and chain
	_pair(b, Vector3(0.10, 0.40, 0.16), Vector3(0.095, 0.34, 0.72), 0.022, alloy)
	b.rod(Vector3(-0.0, 0.44, 0.34), Vector3(0.0, 0.76, 0.24), 0.035, 0.035, Color("d3a62c"), 9)
	for y in [0.0, 0.07]:
		b.rod(Vector3(-0.085, 0.37 + y, 0.14), Vector3(-0.085, 0.315 + y * 0.9, 0.72), 0.006, 0.006, dark, 4)
	for s in [-1.0, 1.0]:          # pegs
		b.rod(Vector3(0.11 * s, 0.36, 0.14), Vector3(0.25 * s, 0.36, 0.14), 0.013, 0.013, steel, 6)
	b.rod(Vector3(-0.15, 0.34, 0.10), Vector3(-0.20, 0.03, 0.22), 0.011, 0.011, steel, 5)        # stand
	# tank, shrouds, seat and tail
	b.mat = LP.CAR
	b.ball(Vector3(0, 0.93, -0.14), Vector3(0.145, 0.125, 0.25), red, 12, 8)
	for s in [-1.0, 1.0]:
		b.slab(Vector3(0.155 * s, 0.84, -0.30), Vector3(0.02, 0.24, 0.30), red, 0.008, Basis(Vector3.UP, 0.25 * s) * Basis(Vector3.RIGHT, 0.35))
		b.slab(Vector3(0.115 * s, 0.76, 0.44), Vector3(0.02, 0.18, 0.30), Color("e2dfd6"), 0.008, Basis(Vector3.RIGHT, -0.12))
	b.slab(Vector3(0, 0.935, 0.92), Vector3(0.19, 0.025, 0.42), red, 0.01, Basis(Vector3.RIGHT, -0.18))
	b.mat = LP.CLOTH
	b.slab(Vector3(0, 0.94, 0.22), Vector3(0.21, 0.10, 0.56), Color("2b2b2d"), 0.035, Basis(Vector3.RIGHT, -0.02))
	b.slab(Vector3(0, 0.955, 0.66), Vector3(0.20, 0.08, 0.38), Color("2b2b2d"), 0.03, Basis(Vector3.RIGHT, -0.06))
	b.mat = LP.METAL
	b.cyl(Vector3(0, 1.04, -0.20), Vector3(0, 1.07, -0.20), 0.035, 0.035, 9, dark)
	b.mat = LP.LAMP
	b.box(Vector3(0, 0.93, 1.125), Vector3(0.10, 0.05, 0.02), Color("7a1c16"))
	# what turns: fork, guard, lamp and bars
	var f := _lp(LP.METAL)
	_pair(f, Vector3(0.095, 0.10, 0), Vector3(0.095, -0.36, 0), 0.024, Color("c9a23a"), 9)
	_pair(f, Vector3(0.095, -0.34, 0), Vector3(0.095, -0.72, 0.0), 0.030, alloy.darkened(0.2), 9)
	for y in [0.08, -0.07]:
		f.slab(Vector3(0, y, 0.01), Vector3(0.25, 0.035, 0.08), dark, 0.01)
	_handlebar(f, Vector3(0, 0.15, 0.02), 0.40, 0.09, 0.10)
	f.mat = LP.CAR
	f.slab(Vector3(0, -0.24, -0.11), Vector3(0.15, 0.022, 0.62), red, 0.01, Basis(Vector3.RIGHT, -0.28))
	f.slab(Vector3(0, 0.02, -0.11), Vector3(0.25, 0.25, 0.05), Color("e2dfd6"), 0.03, Basis(Vector3.RIGHT, -0.15))
	f.mat = LP.LAMP
	f.cyl(Vector3(0, 0.01, -0.12), Vector3(0, 0.005, -0.155), 0.07, 0.055, 12, Color("d9d6c4"))
	return {"body": b.mesh(), "bars": f.mesh(), "pivot": head, "rake": 0.44, "lamps": [Vector3(0, 0.95, -0.75)],
		"wheels": [[head + Basis(Vector3.RIGHT, 0.44) * Vector3(0, -0.71, 0), 0.335, true, _tyre(0.335, 0.045, 0.255, 26, Color("8e9393"), 28)], [Vector3(0, 0.325, 0.72), 0.325, false, _tyre(0.325, 0.058, 0.235, 24, Color("8e9393"), 28)]]}

static func _pushbike() -> Dictionary:
	var b := _lp(LP.CAR)
	var green := Color("2f6f63")
	var dark := Color("1f2223")
	var alloy := Color("b4b9b9")
	var head := Vector3(0, 0.86, -0.36)
	var crank := Vector3(0, 0.29, 0.06)
	var seat := Vector3(0, 0.80, 0.24)
	var rear := Vector3(0, 0.34, 0.53)
	b.rod(head + Vector3(0, -0.10, -0.035), head + Vector3(0, 0.07, 0.025), 0.022, 0.022, green, 9)
	b.rod(head + Vector3(0, -0.07, -0.02), crank, 0.019, 0.019, green, 9)
	b.rod(head + Vector3(0, 0.03, 0.01), seat + Vector3(0, -0.12, -0.03), 0.017, 0.017, green, 9)
	b.rod(crank, seat, 0.017, 0.017, green, 9)
	_pair(b, Vector3(0.012, 0.72, 0.22), Vector3(0.06, 0.34, 0.53), 0.009, green)
	_pair(b, Vector3(0.012, 0.29, 0.08), Vector3(0.06, 0.34, 0.53), 0.010, green)
	b.mat = LP.METAL
	b.rod(seat, seat + Vector3(0, 0.12, 0.04), 0.013, 0.013, alloy, 8)
	b.rod(crank - Vector3(0.06, 0, 0), crank + Vector3(0.06, 0, 0), 0.022, 0.022, alloy, 9)
	b.cyl(crank + Vector3(0.055, 0, 0), crank + Vector3(0.062, 0, 0), 0.095, 0.095, 18, alloy)
	for s in [-1.0, 1.0]:
		var e := crank + Vector3(0.085 * s, 0.12 * s, 0.12 * s)
		b.rod(crank + Vector3(0.07 * s, 0, 0), e, 0.009, 0.009, alloy, 6)
		b.mat = LP.RUBBER
		b.slab(e + Vector3(0.05 * s, 0, 0), Vector3(0.085, 0.02, 0.085), dark, 0.005)
		b.mat = LP.METAL
	for q in [[0.088, 0.03], [-0.088, -0.03]]:
		b.rod(crank + Vector3(0.058, q[0], 0), rear + Vector3(0.058, q[1], 0), 0.004, 0.004, dark, 4)
	# a carrier with a milk crate on it
	b.rod(Vector3(-0.05, 0.72, 0.38), Vector3(-0.05, 0.72, 0.82), 0.006, 0.006, alloy, 5)
	b.rod(Vector3(0.05, 0.72, 0.38), Vector3(0.05, 0.72, 0.82), 0.006, 0.006, alloy, 5)
	_pair(b, Vector3(0.07, 0.34, 0.54), Vector3(0.05, 0.72, 0.74), 0.005, alloy, 5)
	b.mat = LP.PAINT
	for s in [-1.0, 1.0]:
		for y in [0.75, 0.83, 0.91]:
			b.box(Vector3(0.15 * s, y, 0.64), Vector3(0.012, 0.05, 0.31), Color("c65a2a"))
			b.box(Vector3(0, y, 0.64 + 0.15 * s), Vector3(0.31, 0.05, 0.012), Color("c65a2a"))
		for k in [-1.0, 1.0]:
			b.box(Vector3(0.15 * s, 0.83, 0.64 + 0.15 * k), Vector3(0.02, 0.21, 0.02), Color("a84a20"))
	b.box(Vector3(0, 0.735, 0.64), Vector3(0.30, 0.01, 0.30), Color("a84a20"))
	# mudguard, saddle
	b.mat = LP.CAR
	for i in 7:
		var a0 := -0.5 + i * 0.32
		var a1 := a0 + 0.32
		var p0 := rear + Vector3(0, cos(a0), sin(a0)) * 0.375
		var p1 := rear + Vector3(0, cos(a1), sin(a1)) * 0.375
		for s in [-1.0, 1.0]:
			b.quad_out(p0 + Vector3(0.028 * s, -0.005, 0), p1 + Vector3(0.028 * s, -0.005, 0), p1, p0, rear, green)
			b.quad_out(p0 + Vector3(0.028 * s, -0.005, 0), p1 + Vector3(0.028 * s, -0.005, 0), p1, p0, p0 + (p0 - rear), green.darkened(0.3))
	b.mat = LP.CLOTH
	b.ball(seat + Vector3(0, 0.135, 0.09), Vector3(0.095, 0.035, 0.09), Color("4a2f20"), 10, 6)
	b.ball(seat + Vector3(0, 0.13, -0.03), Vector3(0.035, 0.03, 0.13), Color("4a2f20"), 8, 6)
	var f := _lp(LP.METAL)
	_pair(f, Vector3(0.035, -0.12, 0), Vector3(0.05, -0.56, -0.02), 0.011, green)
	f.rod(Vector3(-0.045, -0.12, 0), Vector3(0.045, -0.12, 0), 0.014, 0.014, green, 7)
	f.rod(Vector3(0, -0.02, 0), Vector3(0, 0.17, 0), 0.013, 0.013, alloy, 8)
	_handlebar(f, Vector3(0, 0.17, -0.03), 0.30, 0.035, 0.16, alloy)
	f.cyl(Vector3(-0.12, 0.19, -0.02), Vector3(-0.12, 0.225, -0.02), 0.026, 0.018, 10, alloy)          # bell
	f.mat = LP.LAMP
	f.cyl(Vector3(0, 0.10, -0.05), Vector3(0, 0.10, -0.12), 0.025, 0.038, 10, Color("d9d6c4"))
	return {"body": b.mesh(), "bars": f.mesh(), "pivot": head, "rake": 0.32, "lamps": [Vector3(0, 1.0, -0.55)],
		"wheels": [[head + Basis(Vector3.RIGHT, 0.32) * Vector3(0, -0.55, -0.02), 0.34, true, _tyre(0.34, 0.021, 0.31, 0, alloy, 32)], [rear, 0.34, false, _tyre(0.34, 0.021, 0.31, 0, alloy, 32)]]}

static func _quad() -> Dictionary:
	var b := _lp(LP.CAR)
	var col := Color("3c6b3a")
	var dark := Color("1f2223")
	var steel := Color("5f6568")
	b.mat = LP.METAL
	b.slab(Vector3(0, 0.40, 0), Vector3(0.34, 0.24, 0.95), dark, 0.04)
	b.slab(Vector3(0, 0.50, 0.02), Vector3(0.40, 0.20, 0.34), steel, 0.03)
	for z in [-0.62, 0.62]:
		for s in [-1.0, 1.0]:
			b.rod(Vector3(0.12 * s, 0.34, z * 0.8), Vector3(0.40 * s, 0.28, z), 0.022, 0.022, steel, 7)
			b.rod(Vector3(0.14 * s, 0.56, z * 0.85), Vector3(0.34 * s, 0.30, z), 0.03, 0.03, Color("d3a62c"), 8)
	b.rod(Vector3(0.19, 0.42, 0.30), Vector3(0.22, 0.50, 0.86), 0.05, 0.045, Color("8d9292"), 10)
	# plastic: nose, tank cover, guards
	b.mat = LP.CAR
	b.slab(Vector3(0, 0.72, -0.56), Vector3(0.52, 0.18, 0.50), col, 0.06, Basis(Vector3.RIGHT, 0.18))
	b.slab(Vector3(0, 0.78, -0.18), Vector3(0.30, 0.20, 0.44), col, 0.06)
	for z in [-0.62, 0.62]:
		for s in [-1.0, 1.0]:
			for i in 5:
				var a0 := -0.95 + i * 0.38
				var a1 := a0 + 0.38
				var p0 := Vector3(0, 0.30 + cos(a0) * 0.37, z + sin(a0) * 0.37)
				var p1 := Vector3(0, 0.30 + cos(a1) * 0.37, z + sin(a1) * 0.37)
				var q := [p0 + Vector3(0.22 * s, 0.02, 0), p1 + Vector3(0.22 * s, 0.02, 0), p1 + Vector3(0.56 * s, 0, 0), p0 + Vector3(0.56 * s, 0, 0)]
				var c := Vector3(0.4 * s, 0.30, z)
				b.quad_out(q[0], q[1], q[2], q[3], c, col)
				b.quad_out(q[0], q[1], q[2], q[3], c + (p0 - c) * Vector3(0, 3, 3), col.darkened(0.45))
				b.quad_out(q[3], q[2], q[2] - Vector3(0, 0.03, 0), q[3] - Vector3(0, 0.03, 0), c - Vector3(1.0 * s, 0, 0), col.darkened(0.15))
	# racks front and back, with a crate and rope
	b.mat = LP.METAL
	for z in [-0.66, 0.74]:
		for k in 4:
			b.rod(Vector3(-0.36, 0.80, z - 0.2 + k * 0.133), Vector3(0.36, 0.80, z - 0.2 + k * 0.133), 0.009, 0.009, dark, 5)
		for s in [-1.0, 1.0]:
			b.rod(Vector3(0.36 * s, 0.80, z - 0.21), Vector3(0.36 * s, 0.80, z + 0.21), 0.012, 0.012, dark, 6)
			b.rod(Vector3(0.22 * s, 0.60, z), Vector3(0.28 * s, 0.80, z), 0.012, 0.012, dark, 6)
	b.rod(Vector3(-0.30, 0.42, -0.98), Vector3(0.30, 0.42, -0.98), 0.02, 0.02, dark, 7)
	for s in [-1.0, 1.0]:
		b.rod(Vector3(0.30 * s, 0.42, -0.98), Vector3(0.24 * s, 0.74, -0.92), 0.018, 0.018, dark, 7)
		b.rod(Vector3(0.20 * s, 0.42, -0.98), Vector3(0.14 * s, 0.42, -0.5), 0.018, 0.018, dark, 7)
		b.mat = LP.RUBBER
		b.slab(Vector3(0.34 * s, 0.33, 0.0), Vector3(0.24, 0.03, 0.55), Color("25282a"), 0.01)
		b.mat = LP.METAL
	b.mat = LP.CLOTH
	b.slab(Vector3(0, 0.84, 0.24), Vector3(0.30, 0.12, 0.62), Color("29292b"), 0.045)
	b.rod(Vector3(-0.26, 0.90, 0.80), Vector3(0.26, 0.90, 0.80), 0.085, 0.085, Color("7a6a48"), 10)
	b.mat = LP.LAMP
	for s in [-1.0, 1.0]:
		b.slab(Vector3(0.19 * s, 0.68, -0.815), Vector3(0.12, 0.08, 0.05), Color("d9d6c4"), 0.02)
		b.box(Vector3(0.40 * s, 0.66, 0.97), Vector3(0.08, 0.05, 0.03), Color("7a1c16"))
	var f := _lp(LP.METAL)
	f.rod(Vector3(0, -0.20, 0), Vector3(0, 0.05, 0), 0.02, 0.02, dark, 8)
	_handlebar(f, Vector3(0, 0.05, 0), 0.38, 0.06, 0.12)
	f.mat = LP.RUBBER
	f.slab(Vector3(0, 0.07, -0.04), Vector3(0.16, 0.08, 0.10), dark, 0.02)
	var tyre := _tyre(0.285, 0.115, 0.13, 20, Color("3a3d3e"))
	return {"body": b.mesh(), "bars": f.mesh(), "pivot": Vector3(0, 0.96, -0.30), "rake": 0.35, "lamps": [Vector3(-0.19, 0.68, -1.0), Vector3(0.19, 0.68, -1.0)],
		"wheels": [[Vector3(-0.42, 0.285, -0.62), 0.285, false, tyre], [Vector3(0.42, 0.285, -0.62), 0.285, false, tyre], [Vector3(-0.42, 0.285, 0.62), 0.285, false, tyre], [Vector3(0.42, 0.285, 0.62), 0.285, false, tyre]]}

static func _tractor() -> Dictionary:
	var b := _lp(LP.CAR)
	var col := Color("a8402a")
	var dark := Color("232627")
	var cream := Color("d6ceb4")
	# engine and bonnet
	b.mat = LP.METAL
	b.slab(Vector3(0, 0.72, -0.75), Vector3(0.44, 0.50, 1.50), Color("3c3f3f"), 0.04)
	b.slab(Vector3(0, 0.78, 0.45), Vector3(0.54, 0.56, 1.00), Color("3c3f3f"), 0.06)
	b.mat = LP.CAR
	b.slab(Vector3(0, 1.10, -0.80), Vector3(0.56, 0.36, 1.50), col, 0.07)
	b.slab(Vector3(0, 0.98, -1.57), Vector3(0.54, 0.62, 0.10), cream, 0.03)
	b.mat = LP.RUBBER
	for i in 6:
		b.box(Vector3(0, 0.78 + i * 0.075, -1.625), Vector3(0.40, 0.03, 0.02), dark)
	for s in [-1.0, 1.0]:
		for i in 4:
			b.box(Vector3(0.283 * s, 1.08, -1.25 + i * 0.13), Vector3(0.01, 0.18, 0.05), dark)
		b.mat = LP.LAMP
		b.cyl(Vector3(0.36 * s, 1.10, -1.50), Vector3(0.36 * s, 1.10, -1.60), 0.07, 0.09, 12, Color("d9d6c4"))
		b.mat = LP.METAL
		b.rod(Vector3(0.27 * s, 1.06, -1.48), Vector3(0.36 * s, 1.10, -1.52), 0.015, 0.015, dark, 6)
		b.rod(Vector3(0.1 * s, 0.50, -1.35), Vector3(0.58 * s, 0.42, -1.35), 0.045, 0.045, dark, 8)
		b.rod(Vector3(0.2 * s, 0.75, 0.60), Vector3(0.62 * s, 0.75, 0.60), 0.09, 0.09, dark, 10)
		b.mat = LP.RUBBER
	# exhaust stack and air filter
	b.mat = LP.METAL
	b.rod(Vector3(0.16, 1.25, -0.95), Vector3(0.16, 1.95, -0.95), 0.03, 0.03, Color("6b4a35"), 8)
	b.rod(Vector3(0.16, 1.45, -0.95), Vector3(0.16, 1.80, -0.95), 0.055, 0.055, Color("6b4a35"), 10)
	b.rod(Vector3(-0.14, 1.25, -0.7), Vector3(-0.14, 1.50, -0.7), 0.05, 0.07, dark, 10)
	# platform, guards over the back wheels
	b.mat = LP.RUST
	b.slab(Vector3(0, 0.58, 0.25), Vector3(1.10, 0.05, 0.75), dark, 0.01)
	b.mat = LP.CAR
	for s in [-1.0, 1.0]:
		for i in 6:
			var a0 := -1.25 + i * 0.36
			var a1 := a0 + 0.36
			var p0 := Vector3(0, 0.78 + cos(a0) * 0.86, 0.60 + sin(a0) * 0.86)
			var p1 := Vector3(0, 0.78 + cos(a1) * 0.86, 0.60 + sin(a1) * 0.86)
			var q := [p0 + Vector3(0.46 * s, 0, 0), p1 + Vector3(0.46 * s, 0, 0), p1 + Vector3(0.94 * s, 0, 0), p0 + Vector3(0.94 * s, 0, 0)]
			var c := Vector3(0.7 * s, 0.78, 0.60)
			b.quad_out(q[0], q[1], q[2], q[3], c, col)
			b.quad_out(q[0], q[1], q[2], q[3], c + (p0 - c) * Vector3(0, 3, 3), col.darkened(0.4))
			b.quad_out(q[0], q[1], Vector3(0.46 * s, 0.78, 0.60), Vector3(0.46 * s, 0.78, 0.60), c, col.darkened(0.1))
			b.quad_out(q[0], q[1], Vector3(0.46 * s, 0.78, 0.60), Vector3(0.46 * s, 0.78, 0.60), Vector3(0, 0.78, 0.60) - c, col.darkened(0.1))
	# seat, wheel, roll bar with a tin roof
	b.mat = LP.METAL
	b.rod(Vector3(0, 0.95, 0.68), Vector3(0, 1.28, 0.72), 0.04, 0.04, dark, 8)
	b.mat = LP.CLOTH
	b.slab(Vector3(0, 1.32, 0.70), Vector3(0.48, 0.10, 0.44), Color("2b2b2d"), 0.04)
	b.slab(Vector3(0, 1.52, 0.92), Vector3(0.46, 0.36, 0.08), Color("2b2b2d"), 0.03, Basis(Vector3.RIGHT, 0.15))
	b.mat = LP.RUBBER
	b.rod(Vector3(0, 1.20, -0.05), Vector3(0, 1.50, 0.20), 0.025, 0.025, dark, 8)
	_wheel_ring(b, Vector3(0, 1.52, 0.22), 0.22, 1.0)
	b.mat = LP.METAL
	for s in [-1.0, 1.0]:
		b.rod(Vector3(0.44 * s, 0.9, 1.12), Vector3(0.44 * s, 2.55, 1.18), 0.032, 0.032, dark, 8)
		b.rod(Vector3(0.44 * s, 2.55, 1.18), Vector3(0.44 * s, 2.55, -0.15), 0.025, 0.025, dark, 8)
	b.rod(Vector3(-0.44, 2.55, 1.18), Vector3(0.44, 2.55, 1.18), 0.032, 0.032, dark, 8)
	b.mat = LP.CAR
	b.slab(Vector3(0, 2.60, 0.48), Vector3(1.20, 0.05, 1.50), cream, 0.02)
	# three-point hitch and a toolbox
	b.mat = LP.RUST
	for s in [-1.0, 1.0]:
		b.rod(Vector3(0.20 * s, 0.50, 0.95), Vector3(0.34 * s, 0.44, 1.55), 0.025, 0.025, dark, 7)
	b.rod(Vector3(-0.36, 0.44, 1.55), Vector3(0.36, 0.44, 1.55), 0.025, 0.025, dark, 7)
	b.slab(Vector3(-0.38, 0.72, -0.10), Vector3(0.20, 0.20, 0.42), Color("6b5a3a"), 0.02)
	var big := _tyre(0.78, 0.21, 0.42, 30, cream)
	var small := _tyre(0.42, 0.10, 0.22, 0, cream)
	return {"body": b.mesh(), "lamps": [Vector3(-0.36, 1.1, -1.75), Vector3(0.36, 1.1, -1.75)],
		"wheels": [[Vector3(-0.62, 0.42, -1.35), 0.42, true, small], [Vector3(0.62, 0.42, -1.35), 0.42, true, small], [Vector3(-0.71, 0.78, 0.60), 0.78, false, big], [Vector3(0.71, 0.78, 0.60), 0.78, false, big]]}
