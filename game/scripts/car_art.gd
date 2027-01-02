class_name CarArt
extends Node3D
## Wrecked cars, made of separate parts so they can be stripped one by one.
## No real make is copied; sizes are those of ordinary cars (about 4.6 m long,
## 1.8 m wide). The front points along -Z.

## Which parts come off with each hit of the hatchet.
const STRIP := [["bonnet", "mirror_l"], ["bumper_f", "grille"], ["door_l"], ["boot", "bumper_r"], ["door_r", "mirror_r"], ["wheel_fl", "guard_l"]]
## The last one is the ute that still goes.
const COLOURS := [Color("7c8f96"), Color("9a4a34"), Color("c2b48c"), Color("50685a"), Color("50685a"), Color("b8893a"), Color("3f6f86")]
static var _cache := {}
var parts := {}                # name -> MeshInstance3D
var sizes := {}                # name -> [middle, size]

static func create(look: int) -> CarArt:
	var c := CarArt.new()
	if not _cache.has(look):
		_cache[look] = _build(look)
	for k in _cache[look]:
		var m: ArrayMesh = _cache[look][k]
		var mi := MeshInstance3D.new()
		mi.mesh = m
		c.add_child(mi)
		c.parts[k] = mi
		var box := m.get_aabb()
		c.sizes[k] = [box.get_center(), box.size]
	return c

## Show the car after this many hits. With debris, freshly lost parts fly off.
func strip(hits: int, debris: Debris, from: Vector3) -> void:
	for i in STRIP.size():
		for k in STRIP[i]:
			if not parts.has(k):
				continue
			var mi: MeshInstance3D = parts[k]
			var gone := i < hits
			if gone and mi.visible and debris:
				debris.part(mi.mesh, mi.global_transform, sizes[k][1], from + Vector3(0, -0.8, 0), 2.6, sizes[k][0])
			mi.visible = not gone

static func _part(out: Dictionary, k: String, mat := LP.CAR) -> LP:
	var lp := LP.new(k.hash() % 900)
	lp.jitter = 0.02
	lp.mat = mat
	out[k] = lp
	return lp

## A side panel with a round cut-out for the wheel. s = which side (-1 or 1).
static func _arch(lp: LP, x: float, s: float, z0: float, z1: float, y0: float, y1: float, cz: float, r: float, col: Color) -> void:
	const N := 9
	var inner := []
	var outer := []
	for i in N + 1:
		var a := PI * i / N
		inner.append(Vector3(x * s, 0.34 + sin(a) * r, cz - cos(a) * r))
		var o := Vector2(-cos(a), sin(a))
		var reach := 99.0
		if absf(o.x) > 0.001:
			reach = ((z1 if o.x > 0 else z0) - cz) / o.x
		if o.y > 0.001:
			reach = minf(reach, (y1 - 0.34) / o.y)
		outer.append(Vector3((x - 0.05 * o.y * o.y) * s, 0.34 + o.y * reach, cz + o.x * reach))
	var mid := Vector3(0, 0.6, cz)
	for i in N:
		lp.quad_out(inner[i], inner[i + 1], outer[i + 1], outer[i], mid, col, Vector3.BACK)
		# the rolled lip and the dark well behind it
		var a0: Vector3 = inner[i]
		var a1: Vector3 = inner[i + 1]
		var w := Vector3(-0.3 * s, 0, 0)
		lp.quad(a0, a1, a1 + w, a0 + w, Color("191a1a"))
		lp.quad(a0 + w, a1 + w, a1, a0, Color("191a1a"))
	# corners the fan misses
	for c in [[outer[0], z0, y1], [outer[N], z1, y1]]:
		var corner := Vector3((x - 0.05) * s, c[2], c[1])
		for i in N:
			var p: Vector3 = outer[i]
			var q: Vector3 = outer[i + 1]
			if (absf(p.z - c[1]) < 0.002 and absf(q.y - c[2]) < 0.002) or (absf(q.z - c[1]) < 0.002 and absf(p.y - c[2]) < 0.002):
				lp.quad_out(p, q, corner, corner, mid, col, Vector3.BACK)
	for z in [[z0, cz - r], [cz + r, z1]]:
		if z[1] - z[0] > 0.02:
			lp.quad_out(Vector3(x * s, y0, z[0]), Vector3(x * s, y0, z[1]), Vector3(x * s, 0.34, z[1]), Vector3(x * s, 0.34, z[0]), mid, col, Vector3.BACK)

static func _wheel(lp: LP, at: Vector3, s: float, flat: bool) -> void:
	var y := -0.06 if flat else 0.0
	var c := at + Vector3(0, y, 0)
	lp.mat = LP.RUBBER
	const N := 14
	for i in N:
		var a := TAU * i / N
		var b := TAU * (i + 1) / N
		var d0 := Vector3(0, cos(a), sin(a))
		var d1 := Vector3(0, cos(b), sin(b))
		var sq := func(v: Vector3) -> Vector3: return Vector3(v.x, maxf(v.y, -at.y - y + 0.005), v.z)
		for k in [[0.10, 0.215, 0.115, 0.30], [0.115, 0.30, 0.085, 0.335], [0.085, 0.335, -0.085, 0.335], [-0.085, 0.335, -0.11, 0.29]]:
			lp.quad_out(c + sq.call(d0 * k[1] + Vector3(k[0] * s, 0, 0)), c + sq.call(d1 * k[1] + Vector3(k[0] * s, 0, 0)), c + sq.call(d1 * k[3] + Vector3(k[2] * s, 0, 0)), c + sq.call(d0 * k[3] + Vector3(k[2] * s, 0, 0)), c, Color("1b1b1b"))
	lp.mat = LP.METAL
	lp.cyl(c + Vector3(-0.09 * s, 0, 0), c + Vector3(0.07 * s, 0, 0), 0.215, 0.215, 12, Color("6c6f6f"))
	lp.cyl(c + Vector3(0.05 * s, 0, 0), c + Vector3(0.105 * s, 0, 0), 0.06, 0.045, 8, Color("8c9090"))
	for i in 5:
		var q := Vector3(0, cos(TAU * i / 5.0), sin(TAU * i / 5.0))
		lp.box(c + Vector3(0.078 * s, 0, 0) + q * 0.12, Vector3(0.03, 0.16, 0.055), Color("8c9090"), Basis(Vector3.RIGHT, TAU * i / 5.0))

static func _build(look: int) -> Dictionary:
	var o := {}
	var ute := look % 2 == 1
	var wagon := look in [2, 6]
	var col: Color = COLOURS[look]
	var dark := Color("1d2022")
	var black := Color("151617")
	var chrome := Color("a9adad")
	const HX := 0.885
	const FZ := -1.42             # front axle
	const RZ := 1.38              # back axle
	const BELT := 0.92
	var roof_y := 1.47 if not ute else 1.52
	# --- things that never come off: floor, engine, seats, sills, roof
	var b := _part(o, "body", LP.RUST)
	b.box(Vector3(0, 0.33, 0), Vector3(1.5, 0.12, 4.1), Color("3a3230"))
	b.mat = LP.CAR
	for s in [-1.0, 1.0]:
		b.box(Vector3(0.83 * s, 0.32, 0.0), Vector3(0.1, 0.16, 1.95), col.darkened(0.15))
		# door posts and window line
		b.box(Vector3(0.83 * s, 0.62, 0.42 if not ute else 0.55), Vector3(0.07, 0.62, 0.09), col.darkened(0.1))
	# rear quarters
	for s in [-1.0, 1.0]:
		_arch(b, HX, s, 0.62 if ute else 0.95, 2.22, 0.27, BELT if not ute else 1.02, RZ, 0.41, col)
	if not ute:
		for s in [-1.0, 1.0]:
			b.box(Vector3(0.85 * s, 0.6, 0.72), Vector3(0.05, 0.64, 0.5), col)      # shut back door
			b.box(Vector3(0.885 * s, 0.80, 0.62), Vector3(0.02, 0.03, 0.14), chrome)
	# engine bay and firewall
	b.mat = LP.RUST
	b.box(Vector3(0, 0.62, -0.78), Vector3(1.55, 0.6, 0.05), Color("2c2a29"))
	b.box(Vector3(0, 0.58, -1.42), Vector3(0.52, 0.42, 0.72), Color("50483f"))
	b.box(Vector3(0, 0.82, -1.42), Vector3(0.40, 0.08, 0.6), Color("7d3a2a"))
	b.box(Vector3(0, 0.60, -2.0), Vector3(0.95, 0.42, 0.07), Color("33302d"))
	b.mat = LP.RUBBER
	b.box(Vector3(0.48, 0.70, -1.02), Vector3(0.24, 0.2, 0.18), Color("22262a"))
	for q in [[Vector3(-0.2, 0.8, -1.15), Vector3(-0.3, 0.76, -1.95)], [Vector3(0.18, 0.7, -1.1), Vector3(0.32, 0.55, -1.95)]]:
		b.cyl(q[0], q[1], 0.03, 0.03, 6, Color("1a1a1a"))
	b.mat = LP.METAL
	b.cyl(Vector3(0, 0.89, -1.42), Vector3(0, 0.93, -1.42), 0.17, 0.17, 12, Color("8a8d8d"))
	# seats, dash and wheel
	b.mat = LP.CLOTH
	for x in ([-0.38, 0.38] if ute else [-0.38, 0.38, -0.38, 0.38]).size():
		var back := x > 1
		var p := Vector3(-0.38 if x % 2 == 0 else 0.38, 0.55, 0.0 if not back else 0.78)
		if ute:
			p.z += 0.08
		b.box(p, Vector3(0.52, 0.18, 0.5), Color("4b4238"))
		b.box(p + Vector3(0, 0.36 - 0.1 * int(back), 0.25), Vector3(0.5, 0.62 - 0.2 * int(back), 0.13), Color("554b40"), Basis(Vector3.RIGHT, 0.2))
		if not back:       # no room for headrests under the sloping rear window
			b.box(p + Vector3(0, 0.74, 0.33), Vector3(0.26, 0.15, 0.09), Color("4b4238"), Basis(Vector3.RIGHT, 0.2))
	b.mat = LP.RUBBER
	b.box(Vector3(0, 0.84, -0.56), Vector3(1.5, 0.2, 0.34), Color("25282a"))
	for i in 10:
		var a0 := TAU * i / 10.0
		var a1 := TAU * (i + 1) / 10.0
		var tilt := Basis(Vector3.RIGHT, -0.45)
		b.cyl(Vector3(0.38, 0.94, -0.3) + tilt * Vector3(cos(a0), sin(a0), 0) * 0.18, Vector3(0.38, 0.94, -0.3) + tilt * Vector3(cos(a1), sin(a1), 0) * 0.18, 0.014, 0.014, 5, black)
	b.cyl(Vector3(0.38, 0.94, -0.3), Vector3(0.38, 0.84, -0.5), 0.03, 0.03, 5, black)
	# roof on its pillars
	b.mat = LP.CAR
	var back_z := 0.62 if ute else (2.0 if wagon else 1.45)
	var top0 := -0.22
	var top1 := 0.42 if ute else (1.85 if wagon else 0.92)
	var a := [Vector3(0.78, BELT, -0.80), Vector3(0.63, roof_y, top0), Vector3(0.63, roof_y, top1), Vector3(0.78, BELT, back_z)]
	for s in [-1.0, 1.0]:
		var f := Vector3(s, 1, 1)
		b.cyl(a[0] * f, a[1] * f, 0.035, 0.032, 5, col)
		b.cyl(a[1] * f, a[2] * f, 0.035, 0.035, 5, col)
		b.cyl(a[2] * f, a[3] * f, 0.045, 0.05, 5, col)
		if not ute:
			b.cyl(Vector3(0.79 * s, BELT, 0.42), Vector3(0.635 * s, roof_y, 0.38), 0.03, 0.03, 5, dark)
		if wagon:
			b.cyl(Vector3(0.79 * s, BELT, 1.15), Vector3(0.635 * s, roof_y, 1.1), 0.03, 0.03, 5, col)
			b.mat = LP.METAL
			b.cyl(Vector3(0.52 * s, roof_y + 0.09, 0.0), Vector3(0.52 * s, roof_y + 0.09, 1.7), 0.016, 0.016, 5, chrome)
			b.mat = LP.CAR
	for i in 3:
		var x0 := -0.64 + i * 0.4267
		var x1 := x0 + 0.4267
		var y0 := roof_y + (0.03 if i > 0 else 0.0)
		var y1 := roof_y + (0.03 if i < 2 else 0.0)
		b.quad_out(Vector3(x0, y0, top0), Vector3(x1, y1, top0), Vector3(x1, y1, top1), Vector3(x0, y0, top1), Vector3(0, 0, 0), col.lerp(Color("7a4527"), 0.2), Vector3.BACK)
		b.quad_out(Vector3(x0, y0 - 0.02, top0), Vector3(x1, y1 - 0.02, top0), Vector3(x1, y1 - 0.02, top1), Vector3(x0, y0 - 0.02, top1), Vector3(0, 5, 0), Color("8d8576"), Vector3.BACK)
	b.mat = LP.RUST
	if ute:
		# tray
		b.box(Vector3(0, 0.62, 1.42), Vector3(1.45, 0.05, 1.6), Color("4a4038"))
		b.box(Vector3(0, 0.86, 0.66), Vector3(1.6, 0.5, 0.05), col.darkened(0.2))
		for s in [-1.0, 1.0]:
			b.box(Vector3(0.80 * s, 0.84, 1.42), Vector3(0.05, 0.4, 1.58), col.darkened(0.15))
			b.box(Vector3(0.83 * s, 1.03, 1.42), Vector3(0.12, 0.04, 1.62), dark)
		b.box(Vector3(-0.3, 0.73, 1.3), Vector3(0.6, 0.18, 0.45), Color("6b5a3a"))
	elif not wagon:
		b.box(Vector3(0, 0.55, 1.75), Vector3(1.5, 0.05, 0.85), Color("332d29"))
	else:
		b.box(Vector3(0, 0.62, 1.55), Vector3(1.5, 0.05, 1.2), Color("3b342f"))
	# exhaust and axles
	b.cyl(Vector3(0.45, 0.24, 0.4), Vector3(0.45, 0.24, 2.25), 0.03, 0.03, 6, Color("5c4636"))
	for z in [FZ, RZ]:
		b.cyl(Vector3(-0.72, 0.33, z), Vector3(0.72, 0.33, z), 0.035, 0.035, 6, Color("3a3230"))
	# --- glass
	var g := _part(o, "glass", LP.GLASS)
	var tint := Color("2b3436")
	var panes := [[Vector3(-0.76, BELT, -0.79), Vector3(0.76, BELT, -0.79), Vector3(0.61, roof_y - 0.02, -0.23), Vector3(-0.61, roof_y - 0.02, -0.23)],
		[Vector3(-0.76, BELT + 0.02, back_z), Vector3(0.76, BELT + 0.02, back_z), Vector3(0.61, roof_y - 0.02, top1), Vector3(-0.61, roof_y - 0.02, top1)]]
	for q in panes:
		if look == 3 and q == panes[0] or look >= 5:
			continue                      # this one has lost its windscreen
		g.quad(q[0], q[1], q[2], q[3], tint, Vector3.RIGHT)
		g.quad(q[3], q[2], q[1], q[0], tint, Vector3.RIGHT)
	if not ute:
		for s in [-1.0, 1.0]:
			var z1 := 1.13 if wagon else back_z - 0.1
			var q := [Vector3(0.785 * s, BELT, 0.46), Vector3(0.785 * s, BELT, z1), Vector3(0.63 * s, roof_y - 0.03, 1.08 if wagon else top1), Vector3(0.63 * s, roof_y - 0.03, 0.42)]
			g.quad(q[0], q[1], q[2], q[3], tint)
			g.quad(q[3], q[2], q[1], q[0], tint)
	# --- parts that come off
	for s in [-1.0, 1.0]:
		var n := "l" if s < 0 else "r"
		var gd := _part(o, "guard_" + n)
		_arch(gd, HX, s, -2.18, -0.72, 0.27, 0.86, FZ, 0.41, col)
		gd.quad_out(Vector3(0.835 * s, 0.86, -2.18), Vector3(0.835 * s, 0.86, -0.72), Vector3(0.70 * s, 0.90, -0.72), Vector3(0.70 * s, 0.86, -2.18), Vector3(0, 0, -1.4), col, Vector3.BACK)
		gd.mat = LP.LAMP
		gd.box(Vector3(0.89 * s, 0.66, -2.02), Vector3(0.02, 0.07, 0.14), Color("c9762a"))
		var d := _part(o, "door_" + n)
		var z1 := 0.39 if not ute else 0.52
		var dm := (z1 - 0.69) / 2.0
		var dl := z1 + 0.69
		d.box(Vector3(0.855 * s, 0.74, dm), Vector3(0.055, 0.36, dl), col)
		d.box(Vector3(0.845 * s, 0.45, dm), Vector3(0.055, 0.26, dl), col, Basis(Vector3.BACK, 0.10 * s))
		d.box(Vector3(0.888 * s, 0.60, dm), Vector3(0.02, 0.05, dl - 0.04), dark)
		d.mat = LP.METAL
		d.box(Vector3(0.892 * s, 0.82, z1 - 0.16), Vector3(0.03, 0.035, 0.15), chrome)
		d.mat = LP.CLOTH
		d.box(Vector3(0.815 * s, 0.62, dm), Vector3(0.03, 0.5, dl - 0.1), Color("574e43"))
		d.mat = LP.CAR
		d.cyl(Vector3(0.785 * s, BELT, -0.66), Vector3(0.655 * s, roof_y - 0.05, -0.18), 0.018, 0.018, 4, dark)
		d.cyl(Vector3(0.785 * s, BELT, z1), Vector3(0.64 * s, roof_y - 0.05, z1 - 0.04), 0.018, 0.018, 4, dark)
		if s > 0 and look != 5:
			d.mat = LP.GLASS
			var q := [Vector3(0.785 * s, BELT, -0.66), Vector3(0.785 * s, BELT, z1), Vector3(0.64 * s, roof_y - 0.05, z1 - 0.04), Vector3(0.655 * s, roof_y - 0.05, -0.18)]
			d.quad(q[0], q[1], q[2], q[3], tint)
			d.quad(q[3], q[2], q[1], q[0], tint)
		var m := _part(o, "mirror_" + n)
		m.box(Vector3(0.93 * s, 0.99, -0.58), Vector3(0.17, 0.11, 0.07), col.darkened(0.1))
		m.cyl(Vector3(0.82 * s, 0.93, -0.58), Vector3(0.90 * s, 0.98, -0.58), 0.018, 0.018, 4, black)
		m.mat = LP.METAL
		m.box(Vector3(0.93 * s, 0.99, -0.54), Vector3(0.14, 0.085, 0.012), Color("c4cccc"))
		for w in [["f", FZ], ["r", RZ]]:
			_wheel(_part(o, "wheel_%s%s" % [w[0], n]), Vector3(0.76 * s, 0.335, w[1]), s, look < 5 and (s > 0) == (w[1] > 0))
	var bn := _part(o, "bonnet")
	for i in 4:
		var x0 := -0.70 + i * 0.35
		var x1 := x0 + 0.35
		var h0: float = [0.0, 0.035, 0.045, 0.035, 0.0][i]
		var h1: float = [0.0, 0.035, 0.045, 0.035, 0.0][i + 1]
		var q := [Vector3(x0, 0.86 + h0, -2.16), Vector3(x1, 0.86 + h1, -2.16), Vector3(x1, 0.91 + h1, -0.79), Vector3(x0, 0.91 + h0, -0.79)]
		var worn := col.lerp(Color("7a4527"), 0.35)
		bn.quad_out(q[0], q[1], q[2], q[3], Vector3(0, 0, -1.4), worn, Vector3.BACK)
		bn.quad_out(q[0] - Vector3(0, 0.03, 0), q[1] - Vector3(0, 0.03, 0), q[2] - Vector3(0, 0.03, 0), q[3] - Vector3(0, 0.03, 0), Vector3(0, 5, -1.4), worn.darkened(0.4), Vector3.BACK)
		bn.quad_out(q[0], q[1], q[1] - Vector3(0, 0.03, 0), q[0] - Vector3(0, 0.03, 0), Vector3(0, 0.8, 0), worn)
	var gr := _part(o, "grille", LP.RUBBER)
	gr.box(Vector3(0, 0.70, -2.17), Vector3(1.66, 0.28, 0.05), black)
	gr.mat = LP.METAL
	for i in 5:
		gr.box(Vector3(0, 0.61 + i * 0.045, -2.205), Vector3(0.82, 0.014, 0.03), chrome)
	for s in [-1.0, 1.0]:
		if look % 2 == 0:
			gr.box(Vector3(0.62 * s, 0.71, -2.205), Vector3(0.36, 0.2, 0.03), chrome)
			gr.mat = LP.LAMP
			gr.box(Vector3(0.62 * s, 0.71, -2.222), Vector3(0.31, 0.155, 0.03), Color("d9d6c4"))
		else:
			gr.cyl(Vector3(0.6 * s, 0.71, -2.19), Vector3(0.6 * s, 0.71, -2.225), 0.115, 0.115, 12, chrome)
			gr.mat = LP.LAMP
			gr.cyl(Vector3(0.6 * s, 0.71, -2.20), Vector3(0.6 * s, 0.71, -2.24), 0.095, 0.07, 12, Color("d9d6c4"))
		gr.mat = LP.METAL
	for f in [["bumper_f", -2.26, -1.0], ["bumper_r", 2.28, 1.0]]:
		var bp := _part(o, f[0], LP.RUBBER)
		bp.box(Vector3(0, 0.46, f[1]), Vector3(1.6, 0.17, 0.12), Color("3a3d3e"))
		bp.box(Vector3(0, 0.50, f[1] + 0.055 * f[2]), Vector3(1.5, 0.05, 0.03), Color("565a5a"))
		for s in [-1.0, 1.0]:
			bp.box(Vector3(0.84 * s, 0.46, f[1] - 0.12 * f[2]), Vector3(0.11, 0.17, 0.32), Color("3a3d3e"), Basis(Vector3.UP, 0.35 * s * -f[2]))
		bp.mat = LP.PAINT
		bp.box(Vector3(0, 0.47, f[1] + 0.075 * f[2]), Vector3(0.37, 0.13, 0.012), Color("d9d3b8"))
		if look in [1, 5] and f[2] < 0:
			# bull bar
			bp.mat = LP.METAL
			for x in [-0.55, 0.0, 0.55]:
				bp.cyl(Vector3(x, 0.4, -2.36), Vector3(x, 1.0, -2.34), 0.03, 0.03, 7, chrome)
			for y in [0.68, 1.0]:
				bp.cyl(Vector3(-0.72, y, -2.35), Vector3(0.72, y, -2.35), 0.03, 0.03, 7, chrome)
	var bt := _part(o, "boot")
	if ute:
		bt.box(Vector3(0, 0.84, 2.21), Vector3(1.62, 0.40, 0.05), col)
		bt.mat = LP.METAL
		bt.box(Vector3(0, 0.96, 2.245), Vector3(0.22, 0.05, 0.03), chrome)
	else:
		if not wagon:
			bt.quad_out(Vector3(-0.72, 0.93, 1.47), Vector3(0.72, 0.93, 1.47), Vector3(0.72, 0.90, 2.18), Vector3(-0.72, 0.90, 2.18), Vector3.ZERO, col, Vector3.BACK)
			bt.quad_out(Vector3(-0.72, 0.90, 1.47), Vector3(0.72, 0.90, 1.47), Vector3(0.72, 0.87, 2.18), Vector3(-0.72, 0.87, 2.18), Vector3(0, 5, 2), col.darkened(0.4), Vector3.BACK)
		bt.box(Vector3(0, 0.74, 2.2), Vector3(1.5, 0.34, 0.05), col)
		bt.mat = LP.METAL
		bt.box(Vector3(0, 0.80, 2.235), Vector3(0.5, 0.035, 0.02), chrome)
	var tl := _part(o, "tail", LP.LAMP)
	for s in [-1.0, 1.0]:
		tl.box(Vector3(0.79 * s, 0.75, 2.215), Vector3(0.13, 0.26, 0.05), Color("7a1c16"))
		tl.box(Vector3(0.79 * s, 0.66, 2.225), Vector3(0.11, 0.06, 0.05), Color("c98a3a"))
	var out := {}
	for k in o:
		out[k] = o[k].mesh()
	return out
