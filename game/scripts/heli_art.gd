class_name HeliArt
## The water-bombing helicopter that came down in the north-east paddock. Sized
## to the published figures for a Bell 205: 12.7 m of fuselage, 4.45 m to the top,
## and two blades, 0.53 m wide, on a 14.6 m rotor. Drawn in metres with the mast
## over the origin, the nose towards -Z and the skids on y = 0. Every panel,
## window, door and blade is its own part, so each can come off.

const WHITE := Color("d9d6cb")
const RED := Color("a82c1f")
const GOLD := Color("d6a52c")
const DARK := Color("2c3032")
const STEEL := Color("7f8688")
const ROTOR := Vector3(0, 3.72, 0)
## Along the hull: [z, half width, bottom, top, how square it is]
const HULL := [[-3.95, 0.05, 1.02, 1.12, 2.0], [-3.88, 0.34, 0.84, 1.36, 2.0], [-3.70, 0.62, 0.72, 1.56, 2.1], [-3.35, 0.88, 0.61, 1.72, 2.3], [-3.0, 1.04, 0.55, 1.96, 2.6],
	[-2.5, 1.15, 0.52, 2.27, 3.0], [-2.0, 1.21, 0.51, 2.38, 3.5], [-1.3, 1.24, 0.50, 2.41, 4.2], [0.0, 1.24, 0.50, 2.41, 4.5], [1.05, 1.23, 0.51, 2.41, 4.2], [1.7, 1.08, 0.64, 2.39, 3.4], [2.3, 0.78, 0.92, 2.36, 2.9], [3.0, 0.50, 1.24, 2.31, 2.5],
	[4.2, 0.41, 1.42, 2.27, 2.3], [6.2, 0.28, 1.68, 2.25, 2.2], [7.8, 0.17, 1.90, 2.23, 2.0], [8.2, 0.10, 1.98, 2.20, 2.0]]

var d: Dressing
var town: TownMap
var T: Transform3D
var lp: LP
var soot := 0.0
var noise := FastNoiseLite.new()

func section(z: float) -> Array:
	var n := HULL.size()
	var i := 0
	while i < n - 2 and HULL[i + 1][0] < z:
		i += 1
	var f := clampf((z - HULL[i][0]) / (HULL[i + 1][0] - HULL[i][0]), 0.0, 1.0)
	var out := []
	for q in range(1, 5):
		var a: float = HULL[maxi(i - 1, 0)][q]
		var e: float = HULL[mini(i + 2, n - 1)][q]
		out.append(clampf(cubic_interpolate(HULL[i][q], HULL[i + 1][q], a, e, f), minf(HULL[i][q], HULL[i + 1][q]), maxf(HULL[i][q], HULL[i + 1][q])))
	return out

## A point on the hull. a: 0 at the top, PI/2 on the right-hand side, PI underneath.
func hull(z: float, a: float, out := 0.0) -> Vector3:
	var s := section(z)
	var p := pow(absf(sin(a)), 2.0 / s[3]) * signf(sin(a))
	var q := pow(absf(cos(a)), 2.0 / s[3]) * signf(cos(a))
	var mid: float = (s[1] + s[2]) / 2
	return Vector3(p * (s[0] + out), mid + q * ((s[2] - s[1]) / 2 + out), z)

func paint(p: Vector3) -> Color:
	var col := WHITE
	var wave := p.y - (1.18 + 0.20 * smoothstep(0.5, 3.0, p.z) + 0.55 * smoothstep(3.0, 7.5, p.z) + 0.16 * smoothstep(-2.0, -3.6, p.z))
	if wave < 0.0:
		col = RED
	elif wave < 0.07:
		col = GOLD
	var dirt := clampf(noise.get_noise_3dv(p * 1.3) * 0.9 + 0.12, 0.0, 0.5)
	dirt += 0.30 * smoothstep(0.95, 0.5, p.y)
	dirt += soot * smoothstep(2.6, 0.2, p.distance_to(Vector3(0.1, 2.5, 1.3)) - 0.3 + noise.get_noise_3dv(p * 2.1))
	return col.lerp(Color("1d1916"), clampf(dirt, 0.0, 0.92))

## One panel of the hull with a little thickness. tint left out = painted.
func panel(z0: float, z1: float, a0: float, a1: float, off := 0.0, m := LP.CAR, tint = null, bend := Callable()) -> void:
	var nz := maxi(1, ceili((z1 - z0) / 0.16))
	var na := maxi(1, ceili(absf(a1 - a0) / (0.075 if tint == null else 0.13)))
	var gap := 0.004
	for side in 2:
		var rows := []
		var cols := []
		for j in nz + 1:
			var row := PackedVector3Array()
			var cr := PackedColorArray()
			for i in na + 1:
				var z := lerpf(z0 + gap, z1 - gap, float(j) / nz)
				var a := lerpf(a0 + gap, a1 - gap, float(i) / na)
				var p := hull(z, a, off - 0.022 * side)
				var c: Color = paint(p) if tint == null else tint
				if side == 1 and tint == null:
					c = Color("6f7264").darkened(0.2)
				if bend.is_valid():
					p = bend.call(p)
				row.append(T * p)
				cr.append(c)
			rows.append(row)
			cols.append(cr)
		lp.mat = m if side == 0 or m == LP.EYE else LP.METAL
		var from := lp.v.size()
		lp.sheet(rows, cols, false)
		_face(from, side == 0)
	# the cut edge all the way round
	lp.mat = LP.METAL
	var rim := []
	for j in nz + 1: rim.append([lerpf(z0 + gap, z1 - gap, float(j) / nz), a0 + gap])
	for i in na + 1: rim.append([z1 - gap, lerpf(a0 + gap, a1 - gap, float(i) / na)])
	for j in nz + 1: rim.append([lerpf(z1 - gap, z0 + gap, float(j) / nz), a1 - gap])
	for i in na + 1: rim.append([z0 + gap, lerpf(a1 - gap, a0 + gap, float(i) / na)])
	for i in rim.size() - 1:
		var q := [hull(rim[i][0], rim[i][1], off), hull(rim[i + 1][0], rim[i + 1][1], off), hull(rim[i + 1][0], rim[i + 1][1], off - 0.022), hull(rim[i][0], rim[i][1], off - 0.022)]
		if bend.is_valid():
			q = q.map(func(p): return bend.call(p))
		if q[0].distance_to(q[1]) < 0.0005:
			continue
		var mid := T * hull((z0 + z1) / 2, (a0 + a1) / 2, off - 0.011) if not bend.is_valid() else T * (bend.call(hull((z0 + z1) / 2, (a0 + a1) / 2, off - 0.011)) as Vector3)
		lp.quad_out(T * q[0], T * q[1], T * q[2], T * q[3], mid, Color("4a4d48") if tint == null else tint)
	lp._cut()

## `sheet` guesses which way is out; a panel always knows.
func _face(from: int, outwards: bool) -> void:
	var axis := T * Vector3(0, 1.45, 0)
	var along := (T.basis * Vector3.BACK).normalized()
	var vote := 0.0
	for i in range(from, lp.v.size(), 3):
		var r := lp.v[i] - axis
		r -= along * r.dot(along)
		vote += r.dot(lp.n[i])
	if (vote > 0.0) == outwards:
		return
	for i in range(from, lp.v.size(), 3):
		for k in 3:
			lp.n[i + k] = -lp.n[i + k]
		var t := lp.v[i + 1]; lp.v[i + 1] = lp.v[i + 2]; lp.v[i + 2] = t
		var nn := lp.n[i + 1]; lp.n[i + 1] = lp.n[i + 2]; lp.n[i + 2] = nn
		var c := lp.c[i + 1]; lp.c[i + 1] = lp.c[i + 2]; lp.c[i + 2] = c
		var u := lp.uv[i + 1]; lp.uv[i + 1] = lp.uv[i + 2]; lp.uv[i + 2] = u

## A panel with a window in it: frame, rubber seal and glass are separate.
func window(z0: float, z1: float, a0: float, a1: float, edge := 0.10, off := 0.0, bend := Callable(), cracked := false) -> void:
	var ae := edge / 1.1
	panel(z0, z1, a0, a0 + ae, off, LP.CAR, null, bend)
	panel(z0, z1, a1 - ae, a1, off, LP.CAR, null, bend)
	panel(z0, z0 + edge, a0 + ae, a1 - ae, off, LP.CAR, null, bend)
	panel(z1 - edge, z1, a0 + ae, a1 - ae, off, LP.CAR, null, bend)
	if cracked:            # some of it is still in the frame
		panel(z0 + edge, lerpf(z0, z1, 0.45), a1 - ae - 0.22, a1 - ae, off - 0.008, LP.EYE, Color("2a3a3d"), bend)
	else:
		panel(z0 + edge, z1 - edge, a0 + ae, a1 - ae, off - 0.008, LP.EYE, Color("1c2a2e"), bend)

func rod(a: Vector3, b: Vector3, r: float, col := STEEL, m := LP.METAL, r2 := -1.0, sides := 12) -> void:
	lp.mat = m
	lp.rod(T * a, T * b, r, r if r2 < 0.0 else r2, col, sides)

func slab(c: Vector3, s: Vector3, col: Color, m := LP.METAL, edge := 0.012, b := Basis.IDENTITY) -> void:
	lp.mat = m
	lp.slab(T * c, s, col, edge, T.basis * b)

func ball(c: Vector3, r: Vector3, col: Color, m := LP.METAL, sides := 18) -> void:
	lp.mat = m
	lp.ball(T * c, r, col, sides, sides * 2 / 3, T.basis)

## Bent pipe through the given points.
func pipe(pts: Array, r: float, col := STEEL, m := LP.METAL, sides := 12) -> void:
	lp.mat = m
	var keep := lp.cuts.duplicate()
	for i in pts.size() - 1:
		lp.rod(T * pts[i], T * pts[i + 1], r, r, col, sides)
		if i > 0:
			lp.ball(T * pts[i], Vector3.ONE * r, col, sides, 8)
	lp.cuts = keep
	lp._cut()

func begin(kind: String) -> void:
	lp = town.open_prop(kind, Vector3(T.origin.x, 0, T.origin.z))

func solid(c: Vector3, s: Vector3, b := Basis.IDENTITY) -> void:
	town.block(T * Transform3D(b, c), Vector3.ZERO, s)

func words(at: Vector3, turn: Basis, text: String, size: int, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.005
	l.modulate = col
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.visibility_range_end = 60.0
	l.transform = Transform3D(T.basis * turn, T * at - town._prop.position)
	town._prop.add_child(l)

func build(p_d: Dressing, at: Vector3, yaw: float) -> void:
	d = p_d
	town = d.town
	noise.seed = 205
	noise.frequency = 0.9
	# it came down flat, broke its left skid, and slumped onto that side
	var lie := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at) * Transform3D(Basis(Vector3.BACK, 0.105) * Basis(Vector3.RIGHT, 0.025), Vector3(0, -0.04, 0))
	T = lie
	soot = 0.9
	_body()
	_engine()
	_doors()
	_tank()
	_skids()
	_winch()
	_camera()
	# main blades: one drooping, one snapped, its other half stuck in the dirt
	_blade(0.52, 9, 0.0)
	_blade(0.52 + PI, 4, 0.0)
	T = Transform3D(Basis(Vector3.UP, 0.9) * Basis(Vector3.BACK, 1.02), at + Vector3(8.9, -0.35, -7.6))
	begin("heli_blade")
	_blade_bits(0.0, 5, 0.0, 0.0)
	solid(Vector3(1.9, 0.0, 0), Vector3(3.8, 0.08, 0.5))
	town.shut_prop()
	# the tail broke off and rolled onto its side further back
	T = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw + 34.0)) * Basis(Vector3.BACK, 1.22), at + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(-3.1, -1.05, 2.6)) * Transform3D(Basis(), Vector3(0, 0, 0))
	T.origin = at + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(-0.6, 0.48, 9.0) - T.basis * Vector3(0, 1.95, 6.2)
	soot = 0.0
	_tail()
	# one pilot's seat was thrown clear
	T = Transform3D(Basis(Vector3.UP, 2.1) * Basis(Vector3.RIGHT, -PI / 2), at + Vector3(-5.3, 0.36, -4.4))
	begin("heli_seat")
	_seat(Vector3(0, -0.45, 0), true)
	solid(Vector3(0, 0.15, 0), Vector3(0.6, 1.2, 0.6))
	town.shut_prop()

# --- the hull --------------------------------------------------------------

func _body() -> void:
	begin("heli_body")
	# first the bones, which stay whatever happens
	for z in [-2.47, -1.38, 0.98, 1.95, 3.0]:
		var pts := []
		for i in 33:
			pts.append(hull(z, TAU * i / 32.0, -0.055))
		pipe(pts, 0.030, Color("5d6253"), LP.METAL, 6)
	for a in [0.55, 2.55, -0.55, -2.55]:
		var pts := []
		for i in 27:
			pts.append(hull(-3.3 + i * 0.25, a, -0.06))
		pipe(pts, 0.024, Color("5d6253"), LP.METAL, 6)
	slab(Vector3(0, 0.66, -0.85), Vector3(2.14, 0.06, 3.5), Color("55584d"), LP.METAL, 0.01)
	for x in [-0.55, 0.55]:
		slab(Vector3(x, 0.60, -0.9), Vector3(0.10, 0.14, 4.0), Color("4b4e45"))
	slab(Vector3(0, 1.45, 1.0), Vector3(2.0, 1.56, 0.04), Color("6a6c5e"), LP.CLOTH, 0.01)
	town._prop.keep = lp.cuts.size()
	# quilted lining, bench and stretcher straps in the cabin
	for i in 5:
		for j in 3:
			slab(Vector3(-0.80 + i * 0.40, 0.98 + j * 0.44, 0.965), Vector3(0.385, 0.42, 0.03), Color("7d7f6c").darkened(0.07 * ((i + j) % 2)), LP.CLOTH, 0.012)
	slab(Vector3(0, 1.08, 0.66), Vector3(1.9, 0.05, 0.46), Color("7c2f22"), LP.CLOTH, 0.02)
	slab(Vector3(0, 1.40, 0.88), Vector3(1.9, 0.52, 0.05), Color("7c2f22").darkened(0.1), LP.CLOTH, 0.02)
	for x in [-0.9, -0.3, 0.3, 0.9]:
		rod(Vector3(x, 0.69, 0.50), Vector3(x, 1.06, 0.50), 0.014)
		slab(Vector3(x * 0.8, 1.32, 0.63), Vector3(0.05, 0.50, 0.012), Color("b9a05a"), LP.CLOTH, 0.003, Basis(Vector3.RIGHT, -0.35))
	# cockpit: panel with dials, pedestal, sticks, seat
	slab(Vector3(0, 1.38, -3.02), Vector3(1.62, 0.42, 0.10), DARK, LP.PLASTIC, 0.03, Basis(Vector3.RIGHT, -0.22))
	slab(Vector3(0, 1.62, -3.06), Vector3(1.74, 0.05, 0.30), Color("1d1f20"), LP.PLASTIC, 0.02)
	for i in 14:
		var c := Vector3(-0.66 + (i % 7) * 0.22, 1.48 - (i / 7) * 0.19, -2.955 - (i / 7) * -0.04)
		rod(c, c + Vector3(0, 0, 0.014), 0.074, Color("8d9396"), LP.METAL, -1.0, 18)
		rod(c + Vector3(0, 0, 0.014), c + Vector3(0, 0, 0.018), 0.064, Color("101213"), LP.GLASS, -1.0, 18)
		slab(c + Vector3(0.012, 0.012, 0.020), Vector3(0.006, 0.055, 0.003), Color("e9e4d2"), LP.PAINT, 0.001, Basis(Vector3.BACK, i * 1.3))
	slab(Vector3(0, 0.92, -2.55), Vector3(0.30, 0.48, 0.95), Color("3a3e3c"), LP.PLASTIC, 0.02)
	for i in 10:
		slab(Vector3(-0.07 + (i % 2) * 0.14, 1.166, -2.9 + (i / 2) * 0.16), Vector3(0.11, 0.012, 0.13), Color("14161a"), LP.PLASTIC, 0.003)
	for x in [-0.52, 0.52]:
		pipe([Vector3(x, 0.69, -2.35), Vector3(x, 0.95, -2.42), Vector3(x, 1.28, -2.30)], 0.014, DARK)
		ball(Vector3(x, 1.31, -2.29), Vector3(0.026, 0.05, 0.03), Color("17191a"), LP.RUBBER, 10)
		for s in [-0.1, 0.1]:
			slab(Vector3(x + s, 0.84, -2.94), Vector3(0.09, 0.15, 0.02), STEEL, LP.METAL, 0.004, Basis(Vector3.RIGHT, 0.5))
	_seat(Vector3(-0.52, 0.69, -1.85), false)
	for x in [-0.30]:                # overhead switches
		slab(Vector3(0, 2.27, -2.0), Vector3(0.42, 0.06, 0.7), Color("26292a"), LP.PLASTIC, 0.015)
	# nose
	for s in [-1.0, 1.0]:
		panel(-3.945, -3.45, 0.02 * s, 1.15 * s)
		panel(-3.945, -3.45, 1.15 * s, 2.25 * s)
		panel(-3.945, -3.45, 2.25 * s, PI * s)
		# feet windows, then side cheeks
		window(-3.45, -2.95, 2.02 * s, 2.72 * s, 0.07, 0.0, Callable(), s > 0)
		panel(-3.45, -2.95, 1.22 * s, 2.02 * s)
		panel(-2.95, -2.47, 1.05 * s, 1.72 * s)
		panel(-2.95, -2.47, 1.72 * s, 2.45 * s)
		panel(-3.45, -3.20, 0.02 * s, 1.22 * s)
		# windscreens: the right one is smashed in
		window(-3.20, -2.47, 0.05 * s, 1.05 * s, 0.07, 0.0, Callable(), s > 0)
		# green roof windows
		panel(-2.47, -2.36, 0.02 * s, 0.62 * s)
		panel(-2.36, -1.72, 0.17 * s, 0.60 * s, -0.006, LP.EYE, Color("2b4a33"))
		panel(-2.36, -1.72, 0.02 * s, 0.17 * s)
		panel(-1.72, -1.38, 0.02 * s, 0.62 * s)
		# roof, belly and the pillars between the doors
		for q in [[-1.38, -0.60], [-0.60, 0.20], [0.20, 0.98]]:
			panel(q[0], q[1], 0.02 * s, 0.34 * s)
			panel(q[0], q[1], 0.34 * s, 0.62 * s)
		for q in [[-2.95, -2.2], [-2.2, -1.38], [-1.38, -0.6], [-0.6, 0.2], [0.2, 0.98]]:
			panel(q[0], q[1], 2.45 * s, 2.80 * s)
			panel(q[0], q[1], 2.80 * s, PI * s)
		# behind the doors
		for q in [[0.98, 1.5], [1.5, 2.0], [2.0, 2.5], [2.5, 3.0]]:
			for b in [[0.02, 0.7], [0.7, 1.25], [1.25, 1.9], [1.9, 2.5], [2.5, PI]]:
				panel(q[0], q[1], b[0] * s, b[1] * s)
		# the stump of the tail, its skin torn to ragged lengths
		for i in 8:
			panel(3.0, 3.55 + 0.45 * absf(sin(i * 2.3 + s)), (0.02 + i * 0.39) * s, (0.02 + (i + 1) * 0.387) * s)
	# wiper, pitot tube, door hinges, steps, aerials, landing light
	rod(Vector3(0, 1.84, -3.25), hull(-2.75, 0.5, 0.03), 0.008, DARK)
	rod(hull(-3.1, 0.02, 0.0), hull(-3.1, 0.02, 0.0) + Vector3(0, 0.12, -0.32), 0.016)
	rod(hull(-1.9, 0.0, 0.0), hull(-1.9, 0.0, 0.0) + Vector3(0, 0.34, 0.12), 0.012, WHITE, LP.PAINT, 0.005)
	for z in [-0.4, 1.3]:
		slab(hull(z, PI, 0.05), Vector3(0.02, 0.14, 0.2), Color("33373a"), LP.PLASTIC, 0.008)
	rod(Vector3(0.45, 0.60, -3.05), Vector3(0.45, 0.545, -3.10), 0.09, Color("cfd8dc"), LP.EYE, -1.0, 18)
	for s in [-1.0, 1.0]:
		rod(Vector3(1.255 * s, 2.34, -1.45), Vector3(1.255 * s, 2.34, 2.0), 0.014, Color("565b5d"))       # door rails
		words(hull(1.95, 1.52 * s, 0.012), Basis(Vector3.UP, (PI / 2 - 0.42) * s), "7", 120, RED)
	words(hull(-3.62, 0.62, 0.02) + Vector3(-0.3, 0.02, 0), Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.95), "FIRE", 34, RED)
	solid(Vector3(0, 1.42, -0.95), Vector3(2.08, 1.66, 4.5))
	solid(Vector3(0, 1.2, -3.45), Vector3(1.3, 0.9, 0.75))
	solid(Vector3(0, 1.62, 2.2), Vector3(1.0, 1.3, 2.1))
	var yaw := T.basis.get_euler().y
	for q in [[-1.9, 2.5, 4.2], [0.9, 2.3, 3.2], [3.0, 1.2, 1.6]]:
		var c := T * Vector3(0, 0, q[0])
		var w: float = absf(cos(yaw)) * q[1] + absf(sin(yaw)) * q[2]
		var l: float = absf(sin(yaw)) * q[1] + absf(cos(yaw)) * q[2]
		town.zone(Rect2(c.x - w / 2, c.z - l / 2, w, l))
	town.shut_prop()

func _seat(at: Vector3, loose: bool) -> void:
	var red := Color("4a4d45")
	for x in [-0.19, 0.19]:
		rod(at + Vector3(x, 0.0, -0.18), at + Vector3(x, 0.30, -0.14), 0.016)
		rod(at + Vector3(x, 0.0, 0.20), at + Vector3(x, 0.30, 0.16), 0.016)
		if not loose:
			rod(at + Vector3(x, 0.02, -0.34), at + Vector3(x, 0.02, 0.34), 0.018, DARK)
	slab(at + Vector3(0, 0.33, 0), Vector3(0.50, 0.05, 0.48), STEEL)
	slab(at + Vector3(0, 0.41, 0.0), Vector3(0.46, 0.11, 0.45), red, LP.CLOTH, 0.04)
	slab(at + Vector3(0, 0.78, 0.25), Vector3(0.50, 0.80, 0.04), STEEL, LP.METAL, 0.015, Basis(Vector3.RIGHT, 0.16))
	slab(at + Vector3(0, 0.76, 0.20), Vector3(0.45, 0.66, 0.09), red, LP.CLOTH, 0.04, Basis(Vector3.RIGHT, 0.16))
	slab(at + Vector3(0, 1.20, 0.27), Vector3(0.26, 0.17, 0.09), red.darkened(0.1), LP.CLOTH, 0.04, Basis(Vector3.RIGHT, 0.16))
	for x in [-0.13, 0.13]:
		slab(at + Vector3(x, 0.78, 0.145), Vector3(0.045, 0.62, 0.008), Color("b9a05a"), LP.CLOTH, 0.002, Basis(Vector3.RIGHT, 0.16))
	for x in [-0.27, 0.27]:
		slab(at + Vector3(x, 0.55, 0.0), Vector3(0.05, 0.04, 0.36), DARK, LP.PLASTIC, 0.015)

# --- engine, gearbox, mast -------------------------------------------------

func _cowl(z: float, a: float, out := 0.0) -> Vector3:
	var f := (z + 1.05) / 3.6
	var hw: float = lerpf(0.30, 0.52, smoothstep(0.0, 0.28, f)) * lerpf(1.0, 0.66, smoothstep(0.5, 1.0, f)) + out
	var hh: float = lerpf(0.14, 0.66, smoothstep(0.0, 0.24, f)) * lerpf(1.0, 0.74, smoothstep(0.5, 1.0, f)) + out
	return Vector3(signf(sin(a)) * pow(absf(sin(a)), 0.72) * hw, 2.37 + maxf(0.0, pow(maxf(cos(a), 0.0), 0.72)) * hh, z)

func _cowl_panel(z0: float, z1: float, a0: float, a1: float, lift := Vector3.ZERO) -> void:
	var nz := maxi(2, ceili((z1 - z0) / 0.14))
	var na := maxi(2, ceili(absf(a1 - a0) / 0.13))
	for side in 2:
		var rows := []
		var cols := []
		for j in nz + 1:
			var row := PackedVector3Array()
			var cr := PackedColorArray()
			for i in na + 1:
				var p := _cowl(lerpf(z0 + 0.004, z1 - 0.004, float(j) / nz), lerpf(a0 + 0.005, a1 - 0.005, float(i) / na), -0.018 * side)
				cr.append(paint(p).darkened(0.05) if side == 0 else Color("6f7264"))
				row.append(T * (p + lift))
			rows.append(row)
			cols.append(cr)
		lp.mat = LP.CAR if side == 0 else LP.METAL
		var from := lp.v.size()
		lp.sheet(rows, cols, false)
		_face(from, side == 0)
	lp._cut()

func _engine() -> void:
	begin("heli_engine")
	# what you see once the covers are off: gearbox, turbine, pipes
	slab(Vector3(0, 2.50, 0.0), Vector3(0.62, 0.22, 0.66), Color("60665e"), LP.METAL, 0.05)
	rod(Vector3(0, 2.55, 0), Vector3(0, 2.96, 0), 0.25, Color("757b74"), LP.METAL, 0.15, 24)
	for i in 10:
		var a := TAU * i / 10.0
		rod(Vector3(cos(a) * 0.235, 2.60, sin(a) * 0.235), Vector3(cos(a) * 0.235, 2.64, sin(a) * 0.235), 0.016, Color("b8bcb8"), LP.METAL, -1.0, 6)
	rod(Vector3(0, 2.9, 0), ROTOR, 0.052, Color("a4a9aa"), LP.METAL, -1.0, 18)
	var turbine := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 2.66, 0.62))
	lp.mat = LP.METAL
	lp.tube(T * turbine, [[0.0, 0.05, 0.05], [0.02, 0.17, 0.17], [0.22, 0.20, 0.20], [0.30, 0.25, 0.25], [0.46, 0.25, 0.25], [0.52, 0.20, 0.20], [0.80, 0.22, 0.22], [0.86, 0.27, 0.27], [1.15, 0.27, 0.27], [1.22, 0.22, 0.22], [1.40, 0.20, 0.20]], 26, 40, Color("8a8378"))
	for i in 9:
		var a := TAU * i / 9.0
		pipe([Vector3(cos(a) * 0.23, 2.66 + sin(a) * 0.23, 0.95), Vector3(cos(a) * 0.29, 2.66 + sin(a) * 0.29, 1.15), Vector3(cos(a) * 0.29, 2.66 + sin(a) * 0.29, 1.5)], 0.011, Color("b56a35") if i % 3 == 0 else STEEL, LP.METAL, 7)
	# the exhaust, blued by heat
	lp.mat = LP.METAL
	lp.tube(T * Transform3D(Basis(Vector3.RIGHT, PI / 2 - 0.12), Vector3(0, 2.66, 1.98)), [[0.0, 0.20, 0.20], [0.3, 0.24, 0.24], [0.95, 0.20, 0.20], [0.955, 0.185, 0.185], [0.4, 0.19, 0.19], [0.38, 0.001, 0.001]], 26, 24, Color("4a4038"), func(p: Vector3, up: float, _a: float) -> Color: return Color("6a5a50").lerp(Color("2a2625"), up + 0.2 * sin(p.z * 30.0)))
	rod(Vector3(0, 2.44, 0.55), Vector3(0, 2.36, 4.1), 0.022, Color("a4a9aa"))      # the shaft to the tail, out in the open
	for z in [1.9, 3.0]:
		slab(Vector3(0, 2.36, z), Vector3(0.14, 0.14, 0.05), Color("60665e"))
	# rotor head: yoke, grips, stabiliser bar with its weights, pitch links
	var turn := Basis(Vector3.UP, -0.52)
	slab(ROTOR, Vector3(1.30, 0.085, 0.20), Color("8d9396"), LP.METAL, 0.03, turn)
	rod(ROTOR - Vector3(0, 0.12, 0), ROTOR + Vector3(0, 0.16, 0), 0.085, Color("757b74"), LP.METAL, 0.06, 20)
	ball(ROTOR + Vector3(0, 0.17, 0), Vector3(0.07, 0.05, 0.07), Color("b9413a"), LP.PAINT, 14)
	for s in [-1.0, 1.0]:
		rod(ROTOR + turn * Vector3(0.42 * s, 0, 0), ROTOR + turn * Vector3(0.95 * s, 0, 0), 0.075, Color("6b7172"), LP.METAL, 0.065, 18)
		rod(ROTOR + turn * Vector3(0, 0.02, 0.05 * s), ROTOR + turn * Vector3(0, 0.05, 1.32 * s), 0.014)
		ball(ROTOR + turn * Vector3(0, 0.05, 1.36 * s), Vector3(0.05, 0.05, 0.08), DARK, LP.METAL, 12)
		rod(ROTOR + turn * Vector3(0.16 * s, -0.05, 0.16), Vector3(0, 3.18, 0) + turn * Vector3(0.20 * s, 0, 0.10), 0.014, Color("b8bcb8"))
	rod(Vector3(0, 3.14, 0), Vector3(0, 3.19, 0), 0.24, Color("757b74"), LP.METAL, -1.0, 24)
	# covers
	for s in [-1.0, 1.0]:
		_cowl_panel(-1.05, -0.42, 0.01 * s, 0.85 * s)
		_cowl_panel(-1.05, -0.42, 0.85 * s, PI / 2 * s)
		_cowl_panel(-0.42, 0.42, 0.42 * s, 1.0 * s)
		_cowl_panel(-0.42, 0.42, 1.0 * s, PI / 2 * s)
		if s < 0.0:                        # the right-hand one burst open
			_cowl_panel(0.42, 1.25, 0.01 * s, 0.85 * s)
			_cowl_panel(0.42, 1.25, 0.85 * s, PI / 2 * s)
		_cowl_panel(1.25, 1.95, 0.01 * s, 0.85 * s)
		_cowl_panel(1.25, 1.95, 0.85 * s, PI / 2 * s)
		for i in 6:                        # air intake slats
			slab(_cowl(-0.10 + i * 0.09, 1.28 * s, 0.01), Vector3(0.02, 0.20, 0.05), DARK, LP.METAL, 0.005, Basis(Vector3.UP, 0.5 * s))
	solid(Vector3(0, 2.72, 0.5), Vector3(0.9, 0.66, 2.9))
	solid(Vector3(0, 3.35, 0), Vector3(0.25, 0.8, 0.25))
	town.shut_prop()

## Root at the head, running out along +X. Made of short lengths so it breaks by degrees.
func _blade_bits(turn: float, bits: int, droop: float, from: float) -> void:
	var b := Basis(Vector3.UP, -turn)
	var step := 0.70
	for i in bits:
		var x0 := from + i * step
		var rows := []
		var cols := []
		for j in 4:
			var x := x0 + step * j / 3.0 * 0.995
			var row := PackedVector3Array()
			var cr := PackedColorArray()
			var sag := -droop * x * x
			for q in [[0.18, 0.0], [0.165, 0.018], [0.10, 0.030], [0.0, 0.031], [-0.18, 0.016], [-0.35, 0.002], [-0.35, -0.002], [-0.18, -0.012], [0.0, -0.022], [0.10, -0.022], [0.165, -0.014]]:
				row.append(T * (b * Vector3(x, sag + q[1], -q[0])))
				var col := Color("33373a") if q[0] < 0.15 else Color("8d9396")
				if x > 6.9:
					col = GOLD
				cr.append(col.darkened(0.12 * absf(noise.get_noise_2d(x * 3.0, q[0] * 9.0))))
			rows.append(row)
			cols.append(cr)
		lp.mat = LP.CAR
		lp.sheet(rows, cols)
		for e in [0, 3]:
			var c: Vector3 = (rows[e][3] + rows[e][8]) / 2
			var back: Vector3 = (rows[0][3] + rows[3][3]) / 2
			for i2 in 11:
				var p: Vector3 = rows[e][i2]
				var q: Vector3 = rows[e][(i2 + 1) % 11]
				if (q - c).cross(p - c).dot(c - back) > 0.0:
					lp.tri(c, p, q, Color("b9a05a"))
				else:
					lp.tri(c, q, p, Color("b9a05a"))
		lp._cut()

func _blade(turn: float, bits: int, _x: float) -> void:
	begin("heli_blade")
	var was := T
	T = T * Transform3D(Basis(), ROTOR)
	var droop := 0.030
	_blade_bits(turn, bits, droop, 0.92)
	var long := bits * 0.70
	for i in 3:
		var x := 0.92 + long * (i + 0.5) / 3.0
		var b := Basis(Vector3.UP, -turn) * Basis(Vector3.BACK, -2.0 * droop * x)
		solid(Basis(Vector3.UP, -turn) * Vector3(x, -droop * x * x, 0.085), Vector3(long / 3.0 + 0.1, 0.07, 0.54), b)
	T = was
	town.shut_prop()

# --- doors, tank, skids, winch, camera --------------------------------------

func _doors() -> void:
	for s in [-1.0, 1.0]:
		# cockpit: the left one is shut, the right one hangs off its hinges
		begin("heli_door")
		var bend := Callable()
		if s > 0.0:
			var hinge := Vector3(1.17, 1.4, -2.45)
			var open := Basis(Vector3.UP, -1.12) * Basis(Vector3.BACK, -0.10)
			bend = func(p: Vector3) -> Vector3: return hinge + Vector3(0.05, -0.06, 0.0) + open * (p - hinge)
		window(-2.45, -1.40, 0.64 * s, 1.50 * s, 0.08, 0.004, bend, s > 0.0)
		panel(-2.45, -1.93, 1.50 * s, 2.43 * s, 0.004, LP.CAR, null, bend)
		panel(-1.93, -1.40, 1.50 * s, 2.43 * s, 0.004, LP.CAR, null, bend)
		var grip := [hull(-1.62, 1.62 * s, 0.02), hull(-1.62, 1.62 * s, 0.045), hull(-1.50, 1.62 * s, 0.045)]
		if bend.is_valid():
			grip = grip.map(func(p): return bend.call(p))
		pipe(grip, 0.010, STEEL, LP.METAL, 8)
		if s > 0.0:
			solid(bend.call(Vector3(1.20, 1.42, -1.93)), Vector3(0.10, 1.6, 1.05), Basis(Vector3.UP, -1.12))
		else:
			solid(Vector3(-1.20, 1.42, -1.93), Vector3(0.12, 1.6, 1.0))
		town.shut_prop()
		# cabin: sliding doors, the right one run back along its rail
		begin("heli_door")
		var slide := Callable()
		if s > 0.0:
			slide = func(p: Vector3) -> Vector3: return Vector3(p.x + 0.085, p.y, p.z + 1.42)
		for q in [[-1.36, -0.20], [-0.20, 0.96]]:
			window(q[0], q[1], 0.64 * s, 1.52 * s, 0.10, 0.012, slide, false)
			panel(q[0], q[1], 1.52 * s, 1.98 * s, 0.012, LP.CAR, null, slide)
			panel(q[0], q[1], 1.98 * s, 2.43 * s, 0.012, LP.CAR, null, slide)
		var z := 1.42 if s > 0.0 else 0.0
		solid(Vector3((1.325 if s > 0.0 else 1.21) * s, 1.42, -0.2 + z), Vector3(0.10, 1.6, 2.3))
		words(Vector3((1.36 if s > 0.0 else 1.27) * s, 1.10, -0.2 + z), Basis(Vector3.UP, PI / 2 * s), "RURAL FIRE", 62, WHITE)
		town.shut_prop()

## 1400 litres in a carbon-fibre box between the skids.
func _tank() -> void:
	begin("heli_tank")
	var shell := Color("c9a22a")
	for z in [-1.15, -0.25, 0.65]:
		slab(Vector3(0, 0.285, z), Vector3(1.50, 0.33, 0.885), shell, LP.PAINT, 0.06)
		for x in [-0.45, 0.45]:             # a strap up to the belly on each side: the tank never touches the hull
			slab(Vector3(x, 0.470, z), Vector3(0.10, 0.05, 0.10), STEEL, LP.METAL, 0.008)
	for s in [-1.0, 1.0]:                   # drop doors underneath, hinged open a little
		for z in [-0.7, 0.2]:
			slab(Vector3(0.34 * s, 0.100, z), Vector3(0.62, 0.02, 0.84), DARK, LP.METAL, 0.005, Basis(Vector3.BACK, 0.05 * s))
	# the filler pipe runs out past the skid and up to a swivel on the left side
	var low := [Vector3(-0.72, 0.36, 1.02), Vector3(-0.72, 0.36, 1.62), Vector3(-1.50, 0.50, 1.72), Vector3(-1.52, 1.90, 1.72), Vector3(-1.72, 2.02, 1.72)]
	pipe(low, 0.055, Color("8d9396"), LP.METAL, 14)
	for y in [0.9, 1.6]:
		rod(Vector3(-1.10, y, 1.72), Vector3(-1.47, y, 1.72), 0.016, DARK)
		rod(Vector3(-1.52, y - 0.03, 1.72), Vector3(-1.52, y + 0.03, 1.72), 0.068, DARK, LP.METAL, -1.0, 14)
	rod(low[4] - Vector3(0.0, 0.0, 0), low[4] + Vector3(-0.10, -0.03, 0), 0.075, Color("a8402a"), LP.PAINT, -1.0, 16)
	solid(Vector3(0, 0.285, -0.25), Vector3(1.52, 0.36, 2.72))
	solid(Vector3(-1.52, 1.2, 1.72), Vector3(0.14, 1.5, 0.14))
	words(Vector3(0.765, 0.29, -0.25), Basis(Vector3.UP, PI / 2), "1400 L", 40, Color("2a2622"))
	var at: Vector3 = T * (low[4] + Vector3(-0.12, -0.05, 0)) - town._prop.position
	# thick suction hose, hanging free with the pump on its end
	var pump := LP.new(4)
	pump.mat = LP.METAL
	pump.rod(Vector3(0, 0.02, 0), Vector3(0, -0.10, 0), 0.060, 0.075, STEEL, 16)
	pump.rod(Vector3(0, -0.10, 0), Vector3(0, -0.34, 0), 0.115, 0.115, Color("a8402a"), 20)
	for i in 14:
		var a := TAU * i / 14.0
		pump.rod(Vector3(cos(a) * 0.10, -0.34, sin(a) * 0.10), Vector3(cos(a) * 0.10, -0.43, sin(a) * 0.10), 0.006, 0.006, STEEL, 6)
	pump.rod(Vector3(0, -0.43, 0), Vector3(0, -0.45, 0), 0.115, 0.115, DARK, 20)
	town._prop.add_child(Hose.hang(at, 1.28, 0.052, Color("20211f"), pump.node(), 0.45))
	town.shut_prop()

func _skids() -> void:
	# right: still under it
	begin("heli_skid")
	_skid(1.0)
	solid(Vector3(1.32, 0.05, -0.3), Vector3(0.12, 0.12, 3.9))
	town.shut_prop()
	# left: snapped off, lying beside
	var was := T
	T = Transform3D(was.basis.orthonormalized(), was.origin)
	var flat_ := Basis(Vector3.UP, was.basis.get_euler().y + 0.38)
	T = Transform3D(flat_ * Basis(Vector3.BACK, -0.42), was * Vector3(-1.5, 0, -1.0))
	T.origin.y = 0.06
	T = T * Transform3D(Basis(), Vector3(1.32, -0.05, 0))
	begin("heli_skid")
	_skid(-1.0)
	solid(Vector3(-1.32, 0.05, -0.3), Vector3(0.12, 0.12, 3.9))
	town.shut_prop()
	T = was

func _skid(s: float) -> void:
	pipe([Vector3(1.32 * s, 0.30, -2.62), Vector3(1.32 * s, 0.14, -2.45), Vector3(1.32 * s, 0.05, -2.2), Vector3(1.32 * s, 0.05, -0.8)], 0.048, DARK, LP.METAL, 14)
	rod(Vector3(1.32 * s, 0.05, -0.8), Vector3(1.32 * s, 0.05, 0.5), 0.048, DARK, LP.METAL, -1.0, 14)
	rod(Vector3(1.32 * s, 0.05, 0.5), Vector3(1.32 * s, 0.05, 1.65), 0.048, DARK, LP.METAL, -1.0, 14)
	for z in [-1.48, 0.90]:                 # the tank ends short of both cross tubes
		pipe([Vector3(1.32 * s, 0.09, z), Vector3(1.20 * s, 0.24, z), Vector3(0.95 * s, 0.40, z + 0.14 * signf(z)), Vector3(0.84 * s, 0.45, z + 0.14 * signf(z))], 0.038, DARK, LP.METAL, 12)
		rod(Vector3(1.32 * s, 0.05, z - 0.08), Vector3(1.32 * s, 0.05, z + 0.08), 0.060, Color("3f4446"), LP.METAL, -1.0, 14)
	slab(Vector3(1.32 * s, 0.11, -1.15), Vector3(0.14, 0.02, 0.36), STEEL, LP.METAL, 0.004)

func _winch() -> void:
	begin("heli_winch")
	# on a post outside the right-hand cabin door, clear of the rail
	rod(Vector3(1.36, 2.46, -1.30), Vector3(1.36, 2.92, -1.30), 0.045, Color("8d9396"), LP.METAL, -1.0, 16)
	slab(Vector3(1.18, 2.47, -1.30), Vector3(0.42, 0.05, 0.16), Color("60665e"))
	slab(Vector3(1.52, 2.90, -1.30), Vector3(0.44, 0.10, 0.12), Color("8d9396"), LP.METAL, 0.02)
	slab(Vector3(1.86, 2.90, -1.30), Vector3(0.38, 0.24, 0.24), Color("c9a22a"), LP.PAINT, 0.03)
	rod(Vector3(1.86, 2.90, -1.43), Vector3(1.86, 2.90, -1.17), 0.145, Color("60665e"), LP.METAL, -1.0, 22)
	rod(Vector3(1.90, 2.76, -1.30), Vector3(1.90, 2.68, -1.30), 0.035, DARK, LP.RUBBER, 0.022, 12)
	pipe([Vector3(1.70, 2.98, -1.24), Vector3(1.50, 3.03, -1.24), Vector3(1.36, 2.94, -1.24), Vector3(1.20, 2.52, -1.24)], 0.012, DARK, LP.RUBBER, 8)
	solid(Vector3(1.70, 2.88, -1.30), Vector3(0.75, 0.30, 0.3))
	var hook := LP.new(5)
	hook.mat = LP.METAL
	hook.rod(Vector3(0, 0.0, 0), Vector3(0, -0.07, 0), 0.020, 0.032, Color("c9a22a"), 14)
	hook.rod(Vector3(0, -0.07, 0), Vector3(0, -0.11, 0), 0.032, 0.014, STEEL, 14)
	var last := Vector3(0, -0.11, 0)
	for i in range(1, 15):
		var a := PI / 2 - i * TAU * 0.78 / 14.0
		var p := Vector3(cos(a) * 0.055, -0.168 + sin(a) * 0.058, 0)
		hook.rod(last, p, 0.0125, 0.0125 if i < 12 else 0.008, STEEL, 9)
		last = p
	hook.rod(Vector3(0.0, -0.112, 0.006), Vector3(-0.046, -0.145, 0.006), 0.004, 0.004, Color("b8a766"), 6)
	town._prop.add_child(Hose.hang(T * Vector3(1.90, 2.67, -1.30) - town._prop.position, 1.62, 0.0065, Color("9aa0a2"), hook.node(), 0.24))
	town.shut_prop()

func _camera() -> void:
	begin("heli_camera")
	# hung from a bracket off the front left of the nose, well below the skin
	slab(Vector3(-0.50, 0.60, -3.32), Vector3(0.20, 0.03, 0.24), Color("60665e"), LP.METAL, 0.006)
	rod(Vector3(-0.50, 0.59, -3.32), Vector3(-0.50, 0.50, -3.32), 0.055, DARK, LP.METAL, 0.08, 18)
	for s in [-1.0, 1.0]:
		slab(Vector3(-0.50 + 0.155 * s, 0.37, -3.32), Vector3(0.03, 0.24, 0.10), WHITE, LP.PAINT, 0.012)
	slab(Vector3(-0.50, 0.49, -3.32), Vector3(0.34, 0.035, 0.12), WHITE, LP.PAINT, 0.012)
	ball(Vector3(-0.50, 0.345, -3.32), Vector3.ONE * 0.138, WHITE, LP.PAINT, 24)
	for q in [[0.0, 0.052], [0.085, 0.030], [-0.080, 0.026]]:
		var c := Vector3(-0.50 + q[0], 0.345 + (0.0 if q[0] == 0.0 else 0.03), -3.32 - 0.118)
		rod(c, c + Vector3(0, 0, -0.030), q[1], DARK, LP.METAL, -1.0, 18)
		rod(c + Vector3(0, 0, -0.030), c + Vector3(0, 0, -0.033), q[1] * 0.84, Color("3b2a4a"), LP.EYE, -1.0, 18)
	pipe([Vector3(-0.42, 0.58, -3.26), Vector3(-0.36, 0.50, -3.24), Vector3(-0.40, 0.44, -3.24)], 0.008, DARK, LP.RUBBER, 7)
	solid(Vector3(-0.50, 0.40, -3.32), Vector3(0.36, 0.44, 0.34))
	town.shut_prop()

# --- the tail --------------------------------------------------------------

func _tail() -> void:
	begin("heli_tail")
	for z in [4.6, 5.6, 6.6, 7.6]:
		var pts := []
		for i in 21:
			pts.append(hull(z, TAU * i / 20.0, -0.04))
		pipe(pts, 0.016, Color("5d6253"), LP.METAL, 6)
	for s in [-1.0, 1.0]:
		for i in 6:                          # torn front edge
			panel(4.55 - 0.35 * absf(sin(i * 1.9 + s * 2.0)), 5.1, (0.02 + i * 0.52) * s, (0.02 + (i + 1) * 0.519) * s)
		for q in [[5.1, 5.75], [5.75, 6.4], [6.4, 7.1], [7.1, 7.7], [7.7, 8.18]]:
			for b in [[0.02, 1.05], [1.05, 2.1], [2.1, PI]]:
				panel(q[0], q[1], b[0] * s, b[1] * s)
		# elevators
		for i in 3:
			slab(Vector3((0.42 + i * 0.36) * s, 2.0, 6.15 + 0.03 * i), Vector3(0.355, 0.045, 0.62 - 0.05 * i), WHITE if i < 2 else RED, LP.CAR, 0.02)
	# fin, swept back, in four pieces
	for i in 4:
		var y := 2.28 + i * 0.44
		slab(Vector3(0, y + 0.10, 7.78 + i * 0.30), Vector3(0.10 - 0.012 * i, 0.47, 0.84 - 0.09 * i), [WHITE, RED, GOLD, RED][i], LP.CAR, 0.035, Basis(Vector3.RIGHT, 0.60))
	var hub := Vector3(0.17, 3.72, 8.62)
	rod(hub - Vector3(0.24, 0, 0), hub, 0.085, Color("757b74"), LP.METAL, 0.06, 16)
	rod(Vector3(0, 2.28, 4.6), Vector3(0, 2.26, 7.5), 0.020, Color("a4a9aa"))
	rod(Vector3(0, 2.26, 7.5), hub - Vector3(0.17, 0.08, 0.1), 0.020, Color("a4a9aa"))
	slab(hub + Vector3(0.02, 0, 0), Vector3(0.05, 0.42, 0.10), STEEL, LP.METAL, 0.012, Basis(Vector3.RIGHT, 0.7))
	for s in [-1.0, 1.0]:                    # tail rotor, one blade bent
		var b := Basis(Vector3.RIGHT, 0.7)
		for i in 3:
			var bent := (0.10 * i * i if s > 0 else 0.0)
			slab(hub + b * Vector3(0.02 + bent, (0.36 + i * 0.33) * s, 0), Vector3(0.022, 0.33, 0.21), [DARK, DARK, GOLD][i], LP.CAR, 0.009, b * Basis(Vector3.BACK, -0.3 * i if s > 0 else 0.0))
	pipe([Vector3(0, 1.94, 8.0), Vector3(0, 1.62, 8.45), Vector3(0, 1.62, 8.75)], 0.018, DARK, LP.METAL, 8)      # tail skid
	words(hull(6.05, 1.35, 0.01), Basis(Vector3.UP, PI / 2), "VH-Z07", 50, RED)
	solid(Vector3(0, 1.98, 6.2), Vector3(0.62, 0.66, 3.7))
	solid(Vector3(0, 2.95, 8.25), Vector3(0.14, 1.7, 0.95), Basis(Vector3.RIGHT, 0.60))
	var c := T * Vector3(0, 2.0, 6.4)
	var along := T.basis * Vector3.BACK
	for i in 5:
		var q := c + along * (i - 2) * 0.9
		town.zone(Rect2(q.x - 0.5, q.z - 0.5, 1.0, 1.0))
	town.shut_prop()
