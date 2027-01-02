class_name BeastArt
extends Node3D
## The animals: smooth-skinned low-poly bodies on simple joints, built and moved in code.
## Every shape is drawn where it sits on a standing animal, nose along -Z, and then hung
## from its joint. Call animate() every step.

static var _cache := {}
var kind := ""
var joints := {}                  # name -> Node3D
var phase := 0.0
var attack_t := 0.0               # runs down from 1 when it strikes
var alarm := 0.0                  # 1 when it has seen you and is standing tall
var graze := 0.0
var sunk := 0.0                   # how far a crocodile is under the water
var air := 0.0                    # 1 while falling or flying
var dead := false
var _dead_t := 0.0
var _hull: Node3D
var _shine := []
var _gait := 0.0                  # 0 standing, 1 flat out
var _odd := 0.0

static func create(p_kind: String, odd := 0) -> BeastArt:
	var a := BeastArt.new()
	a.kind = p_kind
	a._odd = float(odd % 97) / 97.0
	a.phase = a._odd * 20.0
	var look := p_kind
	if p_kind == "roo" and odd % 3 == 0:
		look = "roo_grey"
	if not _cache.has(look):
		_cache[look] = _make(look)
	a._hull = Node3D.new()
	a.add_child(a._hull)
	var at := {"": Vector3.ZERO}
	a.joints[""] = a._hull
	for q in _cache[look]:             # [name, parent, pivot, mesh, glows]
		var n := Node3D.new()
		n.position = q[2] - at[q[1]]
		a.joints[q[1]].add_child(n)
		a.joints[q[0]] = n
		at[q[0]] = q[2]
		if q[3]:
			var mi := MeshInstance3D.new()
			mi.mesh = q[3]
			mi.visibility_range_end = 190.0
			n.add_child(mi)
			if q[4]:
				mi.material_override = LP.glow(q[4], 1.6)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visible = false
				a._shine.append(mi)
	a.scale = Vector3.ONE * (0.92 + 0.16 * a._odd)
	return a

## Eyes that catch the light after dark.
func night(on: bool) -> void:
	for m in _shine:
		m.visible = on

func _rot(j: String, x: float, y := 0.0, z := 0.0) -> void:
	if joints.has(j):
		joints[j].rotation = Vector3(x, y, z)

func animate(delta: float, speed: float) -> void:
	if dead:
		_dead_t = minf(1.0, _dead_t + delta * 2.2)
		var k := 1.0 - pow(1.0 - _dead_t, 2.0)
		var d: Dictionary = Data.BEASTS[kind]
		_hull.rotation = Vector3(0, 0, k * d.get("roll", 1.5))
		_hull.position.y = lerpf(_hull.position.y, d.get("lie", 0.16), k)
		return
	attack_t = maxf(0.0, attack_t - delta * 2.6)
	var top: float = Data.BEASTS[kind].speed
	_gait = lerpf(_gait, clampf(speed / top, 0.0, 1.0), minf(1.0, delta * 6.0))
	var go := clampf(speed / 0.5, 0.0, 1.0)
	match kind:
		"roo", "boomer": _hop(delta, speed, go)
		"emu", "cassowary": _stride(delta, speed, go)
		"dingo", "boar": _trot(delta, speed, go)
		"croc": _waddle(delta, speed, go)
		"snake": _slither(delta, speed)
		"redback", "huntsman": _scuttle(delta, speed)
		"magpie": _fly(delta, speed)
		"dropbear": _bear(delta, speed, go)

func _hop(delta: float, speed: float, go: float) -> void:
	var fast := clampf((speed - 1.2) / 2.5, 0.0, 1.0)
	phase += delta * (lerpf(1.3, 2.1, _gait) if speed > 0.2 else 0.0) * TAU
	var t := fposmod(phase / TAU, 1.0)
	var up := maxf(0.0, sin(t * TAU)) if go > 0.0 else 0.0          # first half in the air
	var push := maxf(0.0, -sin(t * TAU))
	var strike := sin(attack_t * PI)
	_hull.position.y = up * (0.12 + 0.55 * fast) * go - push * 0.06 * go + strike * 0.25
	var lean := lerpf(0.0, -0.75, fast) - graze * 0.95 * (1.0 - go) + alarm * 0.22
	_rot("trunk", lean + sin(t * TAU) * 0.12 * fast + strike * 0.75)
	_rot("neck", -lean * 0.75 + graze * 0.1 + sin(Time.get_ticks_msec() * 0.003 + _odd * 9.0) * 0.03, sin(Time.get_ticks_msec() * 0.0011 + _odd * 30.0) * 0.35 * (1.0 - go) * (1.0 - graze))
	_rot("tail", lerpf(0.0, -0.42, fast) + sin(t * TAU + 0.8) * 0.28 * fast - strike * 0.25)
	_rot("tail2", lerpf(0.0, -0.22, fast) + sin(t * TAU + 0.2) * 0.22 * fast)
	for s in ["l", "r"]:
		_rot("hip_" + s, lerpf(0.0, up * 0.75 - push * 0.55, go) - strike * 1.25)
		_rot("knee_" + s, lerpf(0.0, -up * 0.35 + push * 0.35, go) + strike * 0.55)
		_rot("foot_" + s, lerpf(0.0, -up * 0.75 + push * 0.5, go) + strike * 0.5)
		_rot("arm_" + s, 0.25 * fast + strike * 1.3 + graze * 0.9)

func _stride(delta: float, speed: float, go: float) -> void:
	phase += delta * lerpf(5.0, 15.0, _gait) * go
	var strike := sin(attack_t * PI)
	var amp := lerpf(0.35, 0.80, _gait) * go
	_hull.position.y = absf(sin(phase)) * 0.06 * go + strike * 0.18
	_rot("trunk", graze * -0.35 * (1.0 - go) + strike * 0.35, 0.0, sin(phase) * 0.05 * go)
	_rot("neck", lerpf(0.0, -1.75, graze * (1.0 - go)) - 0.35 * _gait + sin(phase * 2.0) * 0.08 * go - strike * 0.3 + alarm * 0.1)
	_rot("head", lerpf(0.0, 0.85, graze * (1.0 - go)) + 0.14 * _gait, sin(Time.get_ticks_msec() * 0.0017 + _odd * 30.0) * 0.6 * (1.0 - go) * (1.0 - graze))
	for i in 2:
		var s: String = ["l", "r"][i]
		var p := phase + PI * i
		_rot("hip_" + s, sin(p) * amp + strike * 1.3 * float(i))
		_rot("knee_" + s, -maxf(0.0, cos(p)) * amp * 1.5 - strike * 0.9 * float(i))
		_rot("foot_" + s, maxf(0.0, cos(p)) * amp * 0.9 - minf(0.0, sin(p)) * 0.3 * go)

func _trot(delta: float, speed: float, go: float) -> void:
	phase += delta * lerpf(6.0, 17.0, _gait) * go
	var strike := sin(attack_t * PI)
	var amp := lerpf(0.35, 0.75, _gait) * go
	_hull.position.y = absf(sin(phase)) * 0.05 * go + strike * 0.10
	_rot("trunk", sin(phase * 2.0) * 0.05 * _gait + strike * 0.22)
	_rot("neck", -graze * 0.75 * (1.0 - go) - alarm * 0.18 + 0.2 * _gait - strike * 0.5, sin(Time.get_ticks_msec() * 0.0013 + _odd * 30.0) * 0.35 * (1.0 - go))
	_rot("jaw", -strike * 0.6 - alarm * 0.14)
	_rot("tail", (0.5 if kind == "dingo" else 0.0) * _gait - alarm * 0.3, sin(Time.get_ticks_msec() * 0.006 + _odd * 9.0) * 0.25)
	for q in [["fl", 0.0], ["rr", 0.35], ["fr", PI], ["rl", PI + 0.35]]:
		var p: float = phase + q[1]
		_rot("hip_" + q[0], sin(p) * amp)
		_rot("knee_" + q[0], (-1.0 if q[0][0] == "f" else 1.0) * maxf(0.0, cos(p)) * amp * 1.2)

func _waddle(delta: float, speed: float, go: float) -> void:
	phase += delta * lerpf(4.0, 13.0, _gait) * maxf(go, 0.12)
	var strike := sin(attack_t * PI)
	_hull.position.y = 0.05 * _gait - sunk * 0.0 + strike * 0.10
	_rot("trunk", strike * 0.10, sin(phase) * 0.10 * go, sin(phase) * 0.05 * go)
	_rot("jaw", -0.07 - strike * 0.65 - alarm * 0.38)
	_rot("neck", strike * 0.16 + alarm * 0.08, -sin(phase) * 0.12 * go)
	var wag := 0.10 + 0.25 * maxf(go, sunk)
	_rot("tail", 0.0, sin(phase + 2.6) * wag)
	_rot("tail2", 0.0, sin(phase + 1.8) * wag * 1.3)
	_rot("tail3", 0.0, sin(phase + 1.0) * wag * 1.5)
	for q in [["fl", 0.0, -1.0], ["rr", 0.3, 1.0], ["fr", PI, 1.0], ["rl", PI + 0.3, -1.0]]:
		var p: float = phase + q[1]
		_rot("hip_" + q[0], sin(p) * 0.55 * go, 0.0, maxf(0.0, cos(p)) * 0.35 * go * q[2])

func _slither(delta: float, speed: float) -> void:
	phase += delta * (1.2 + speed * 5.0) * (1.0 if speed > 0.1 else 0.0)
	var strike := sin(attack_t * PI)
	var coil := (1.0 - clampf(speed / 0.5, 0.0, 1.0))
	var at := Vector3(0, 0, -0.62)
	var yaw := 0.0
	var i := 0
	while joints.has("s%d" % i):
		var j: Node3D = joints["s%d" % i]
		var bend := sin(phase - i * 0.62) * 0.55
		yaw = lerpf(bend, 0.75 * sin(i * 0.9 + _odd * 6.0) + (i - 5) * 0.28, coil * 0.8)
		var lift := 0.0
		if i < 5:
			lift = (alarm * 0.34 + strike * 0.22) * (1.0 - i / 5.0)
		j.position = at + Vector3(0, 0.03 + lift, 0) + Vector3(0, 0, -0.45) * strike * (1.0 - clampf(i / 7.0, 0.0, 1.0))
		j.rotation = Vector3((alarm * 0.5 + strike * 0.2) * (1.0 if i in [1, 2, 3, 4] else 0.0), yaw, 0)
		at += Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.115)
		i += 1
	_rot("jaw", -strike * 0.9)

func _scuttle(delta: float, speed: float) -> void:
	phase += delta * (speed * 26.0 + 0.5)
	for i in 8:
		var s := 1.0 if i < 4 else -1.0
		var p := phase + i * 1.9
		_rot("leg%d" % i, 0.0, sin(p) * 0.28 * clampf(speed * 3.0, 0.06, 1.0), maxf(0.0, cos(p)) * 0.3 * s * clampf(speed * 3.0, 0.0, 1.0))
	_hull.position.y = sin(attack_t * PI) * 0.12

func _fly(delta: float, speed: float) -> void:
	phase += delta * (17.0 if air > 0.5 else 0.0)
	var f := sin(phase) * 0.85 * air
	_rot("wing_l", 0.0, lerpf(1.3, 0.0, air), lerpf(0.30, f, air))
	_rot("wing_r", 0.0, lerpf(-1.3, 0.0, air), lerpf(-0.30, -f, air))
	_rot("trunk", lerpf(0.55, 0.0, air) + alarm * 0.0)
	_rot("head", lerpf(-0.45, 0.0, air), sin(Time.get_ticks_msec() * 0.002 + _odd * 30.0) * 0.7 * (1.0 - air))

func _bear(delta: float, speed: float, go: float) -> void:
	_trot(delta, speed, go)
	if air > 0.5:          # arms wide on the way down
		for s in ["fl", "fr", "rl", "rr"]:
			_rot("hip_" + s, 1.0 if s[0] == "f" else -0.8, 0.0, 0.7 * (1.0 if s[1] == "r" else -1.0))
		_rot("jaw", -0.5)
	elif speed < 0.1 and alarm < 0.5:                  # sitting in its tree
		_rot("trunk", 1.05)
		_rot("neck", -0.85, sin(Time.get_ticks_msec() * 0.0008 + _odd * 30.0) * 0.5)
		_rot("hip_fl", 0.5); _rot("hip_fr", 0.5); _rot("hip_rl", 0.2); _rot("hip_rr", 0.2)

# === making them ==========================================================

static func _make(k: String) -> Array:
	match k:
		"roo": return _roo(Color("a0603c"), Color("d9b595"), 1.0)
		"roo_grey": return _roo(Color("867a6c"), Color("cfc6b6"), 1.0)
		"boomer": return _roo(Color("9a4f2e"), Color("dcc0a2"), 1.24)
		"emu": return _bird(false)
		"cassowary": return _bird(true)
		"dingo": return _dingo()
		"boar": return _boar()
		"croc": return _croc()
		"snake": return _snake()
		"redback": return _spider(true)
		"huntsman": return _spider(false)
		"magpie": return _magpie()
		_: return _dropbear()

static func _lp(mat := LP.HAIR) -> LP:
	var lp := LP.new(7)
	lp.jitter = 0.03
	lp.mat = mat
	return lp

## Hang what was drawn from a joint at p.
static func _hang(out: Array, name_: String, under: String, p: Vector3, lp: LP, glow_ = null) -> void:
	var m: ArrayMesh = null
	if lp:
		for i in lp.v.size():
			lp.v[i] -= p
		m = lp.mesh()
	out.append([name_, under, p, m, glow_])

## A skin stretched along a line of [middle, half width, half height]. Dark on top, pale underneath.
static func _skin(lp: LP, pts: Array, top: Color, under: Color, sides := 12, steps := 0, rough := 0.0) -> void:
	var rows := []
	var cols := []
	var last := pts.size() - 1
	if steps == 0:
		steps = last * 3
	var at := func(f: float) -> Array:
		var k := mini(int(f), last - 1)
		var a: Array = pts[maxi(k - 1, 0)]
		var b: Array = pts[k]
		var c: Array = pts[k + 1]
		var d: Array = pts[mini(k + 2, last)]
		return [b[0].cubic_interpolate(c[0], a[0], d[0], f - k), maxf(0.001, cubic_interpolate(b[1], c[1], a[1], d[1], f - k)), maxf(0.001, cubic_interpolate(b[2], c[2], a[2], d[2], f - k))]
	for j in steps + 1:
		var f := float(j) / steps * last
		var q: Array = at.call(f)
		var t: Vector3 = (at.call(minf(last, f + 0.1))[0] - at.call(maxf(0.0, f - 0.1))[0]).normalized()
		var x := Vector3.RIGHT
		if absf(t.x) > 0.8:
			x = Vector3.BACK
		x = (x - t * x.dot(t)).normalized()
		var y := t.cross(x)
		if y.y < 0.0 or absf(y.y) < 0.05 and y.z > 0.0:
			y = -y
		var row := PackedVector3Array()
		var cr := PackedColorArray()
		for i in sides:
			var a := TAU * i / sides
			var k := 1.0 + lp.rng.randf_range(-rough, rough)
			row.append(q[0] + x * cos(a) * q[1] * k + y * sin(a) * q[2] * k)
			var c := top.lerp(under, smoothstep(0.1, -0.75, sin(a)))
			cr.append(c.darkened(lp.rng.randf_range(0.0, 0.10)))
		rows.append(row)
		cols.append(cr)
	# closed ends
	for e in [0, steps]:
		var mid: Vector3 = at.call(float(e) / steps * last)[0]
		var row := PackedVector3Array()
		for i in sides:
			row.append(mid + (rows[e if e == 0 else rows.size() - 1][i] - mid) * 0.02)
		if e == 0:
			rows.push_front(row)
			cols.push_front(cols[0])
		else:
			rows.append(row)
			cols.append(cols[cols.size() - 1])
	lp.sheet(rows, cols)

static func _eyes(lp: LP, p: Vector3, r: float, col := Color("17100b")) -> void:
	var was := lp.mat
	lp.mat = LP.EYE
	for s in [-1.0, 1.0]:
		lp.ball(Vector3(p.x * s, p.y, p.z), Vector3.ONE * r, col, 8, 6)
	lp.mat = was

static func _lights(out: Array, under: String, p: Vector3, r: float, col: Color) -> void:
	var g := _lp(LP.EYE)
	for s in [-1.0, 1.0]:
		g.ball(Vector3(p.x * s, p.y, p.z), Vector3.ONE * r, col, 6, 4)
	_hang(out, "shine", under, p * Vector3(0, 1, 1), g, col)

## Three-jointed leg: hip, knee, ankle and a foot out to the toe. r = half widths along it.
static func _leg(out: Array, tag: String, s: float, pts: Array, r: Array, col: Color, low: Color, toe_flat := 0.6, hoof := false) -> void:
	var f := Vector3(s, 1, 1)
	var a: Vector3 = pts[0] * f
	var b: Vector3 = pts[1] * f
	var c: Vector3 = pts[2] * f
	var d: Vector3 = pts[3] * f
	var lp := _lp()
	_skin(lp, [[a + (a - b) * 0.12, r[0] * 0.75, r[0] * 0.9], [a.lerp(b, 0.25), r[0], r[0] * 1.15], [a.lerp(b, 0.7), lerpf(r[0], r[1], 0.75), lerpf(r[0], r[1], 0.7)], [b, r[1], r[1]]], col, col, 9)
	_hang(out, "hip_" + tag, "trunk" if pts.size() < 5 else pts[4], a, lp)
	lp = _lp()
	_skin(lp, [[b, r[1], r[1]], [b.lerp(c, 0.3), r[1] * 1.02, r[1] * 1.05], [b.lerp(c, 0.8), r[2], r[2]], [c, r[2], r[2]]], col, col, 8)
	_hang(out, "knee_" + tag, "hip_" + tag, b, lp)
	lp = _lp(LP.HAIR if not hoof else LP.LEATHER)
	_skin(lp, [[c, r[2], r[2]], [c.lerp(d, 0.45), r[2] * 1.05, r[2] * lerpf(1.0, toe_flat, 0.6)], [d, r[2] * 0.85, r[2] * toe_flat]], low, low, 8)
	_hang(out, "foot_" + tag, "knee_" + tag, c, lp)

static func _roo(col: Color, pale: Color, k: float) -> Array:
	var out := []
	var hip := Vector3(0, 0.66, 0.14)
	var lp := _lp()
	_skin(lp, [[Vector3(0, 0.58, 0.34), 0.09, 0.10], [Vector3(0, 0.66, 0.18), 0.185, 0.20], [Vector3(0, 0.80, 0.02), 0.175, 0.195], [Vector3(0, 0.97, -0.10), 0.135, 0.155], [Vector3(0, 1.12, -0.18), 0.105, 0.12], [Vector3(0, 1.20, -0.22), 0.06, 0.07]], col, pale, 14)
	_hang(out, "trunk", "", hip, lp)
	lp = _lp()
	_skin(lp, [[Vector3(0, 1.10, -0.17), 0.075, 0.085], [Vector3(0, 1.22, -0.22), 0.06, 0.07], [Vector3(0, 1.33, -0.25), 0.062, 0.066], [Vector3(0, 1.37, -0.31), 0.058, 0.058], [Vector3(0, 1.35, -0.40), 0.036, 0.038], [Vector3(0, 1.335, -0.46), 0.027, 0.026]], col, pale, 11)
	for s in [-1.0, 1.0]:                  # tall ears
		_skin(lp, [[Vector3(0.035 * s, 1.38, -0.26), 0.016, 0.012], [Vector3(0.055 * s, 1.46, -0.24), 0.030, 0.010], [Vector3(0.066 * s, 1.54, -0.235), 0.022, 0.008], [Vector3(0.072 * s, 1.60, -0.235), 0.004, 0.003]], col.darkened(0.15), pale, 7)
	lp.mat = LP.LEATHER
	lp.ball(Vector3(0, 1.342, -0.468), Vector3(0.020, 0.016, 0.014), Color("1d1815"), 7, 5)
	_eyes(lp, Vector3(0.047, 1.378, -0.335), 0.013)
	_hang(out, "neck", "trunk", Vector3(0, 1.10, -0.17), lp)
	for s in [-1.0, 1.0]:
		lp = _lp()
		_skin(lp, [[Vector3(0.10 * s, 1.07, -0.17), 0.045, 0.05], [Vector3(0.125 * s, 0.95, -0.22), 0.034, 0.036], [Vector3(0.12 * s, 0.86, -0.32), 0.024, 0.024], [Vector3(0.105 * s, 0.82, -0.40), 0.022, 0.016]], col, pale, 8)
		lp.mat = LP.LEATHER
		for c in 3:
			lp.rod(Vector3((0.092 + c * 0.013) * s, 0.818, -0.40), Vector3((0.088 + c * 0.015) * s, 0.795, -0.435), 0.005, 0.001, Color("1d1815"), 4)
		_hang(out, "arm_" + ("l" if s < 0 else "r"), "trunk", Vector3(0.10 * s, 1.07, -0.17), lp)
		_leg(out, "l" if s < 0 else "r", s, [Vector3(0.12, 0.64, 0.14), Vector3(0.17, 0.44, -0.10), Vector3(0.16, 0.12, 0.20), Vector3(0.16, 0.035, -0.20), ""], [0.125, 0.062, 0.036], col, col.darkened(0.45), 0.5)
	lp = _lp()
	_skin(lp, [[Vector3(0, 0.60, 0.26), 0.095, 0.105], [Vector3(0, 0.44, 0.45), 0.078, 0.082], [Vector3(0, 0.24, 0.64), 0.060, 0.062], [Vector3(0, 0.14, 0.78), 0.05, 0.05]], col, pale, 10)
	_hang(out, "tail", "", Vector3(0, 0.60, 0.26), lp)
	lp = _lp()
	_skin(lp, [[Vector3(0, 0.15, 0.76), 0.05, 0.05], [Vector3(0, 0.075, 0.95), 0.043, 0.042], [Vector3(0, 0.045, 1.18), 0.032, 0.032], [Vector3(0, 0.04, 1.38), 0.012, 0.012]], col, pale.lerp(col, 0.5), 9)
	_hang(out, "tail2", "tail", Vector3(0, 0.15, 0.76), lp)
	return _grown(out, k)

static func _grown(out: Array, k: float) -> Array:
	if k != 1.0:
		for q in out:
			q[2] *= k
			if q[3]:
				var arr: Array = q[3].surface_get_arrays(0)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				for i in v.size():
					v[i] *= k
				arr[Mesh.ARRAY_VERTEX] = v
				var m := ArrayMesh.new()
				m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				m.surface_set_material(0, LP.material())
				q[3] = m
	return out

static func _bird(casso: bool) -> Array:
	var out := []
	var col := Color("191718") if casso else Color("5c4a3a")
	var pale := Color("242021") if casso else Color("7c6a54")
	var hip := Vector3(0, 0.98, 0.06)
	var lp := _lp()
	_skin(lp, [[Vector3(0, 0.90, 0.62), 0.05, 0.06], [Vector3(0, 1.00, 0.42), 0.20, 0.20], [Vector3(0, 1.06, 0.14), 0.27, 0.27], [Vector3(0, 1.08, -0.14), 0.23, 0.23], [Vector3(0, 1.10, -0.34), 0.12, 0.13], [Vector3(0, 1.14, -0.42), 0.06, 0.07]], col, pale, 14, 0, 0.03)
	# shaggy plumes hanging off the sides and back
	for i in 110:
		var a := lp.rng.randf() * TAU
		var z := lp.rng.randf_range(-0.28, 0.52)
		var w := 0.27 * sqrt(maxf(0.05, 1.0 - pow((z - 0.12) / 0.52, 2.0)))
		if sin(a) < -0.45:
			continue
		var p := Vector3(cos(a) * w, 1.05 + sin(a) * w * 0.95, z)
		var d := Vector3(cos(a) * 0.35, -0.75 - maxf(0.0, sin(a)) * 0.1, 0.75).normalized() * lp.rng.randf_range(0.16, 0.30)
		var side := d.cross(p - Vector3(0, 1.05, z)).normalized() * 0.018
		var c := col.lerp(pale, lp.rng.randf()).lightened(lp.rng.randf() * 0.08)
		lp.quad(p - side, p + side, p + d + side * 0.3, p + d - side * 0.3, c)
		lp.quad(p + side, p - side, p + d - side * 0.3, p + d + side * 0.3, c)
	_hang(out, "trunk", "", hip, lp)
	lp = _lp()
	var skin_ := Color("2f5f9a") if casso else Color("60727c")
	_skin(lp, [[Vector3(0, 1.10, -0.32), 0.10, 0.11], [Vector3(0, 1.24, -0.46), 0.065, 0.07], [Vector3(0, 1.42, -0.50), 0.042, 0.045], [Vector3(0, 1.62, -0.49), 0.036, 0.038], [Vector3(0, 1.72, -0.50), 0.034, 0.036]], col if not casso else skin_, skin_ if not casso else skin_.darkened(0.2), 10)
	if casso:          # the red wattles
		lp.mat = LP.SKIN
		for s in [-1.0, 1.0]:
			_skin(lp, [[Vector3(0.012 * s, 1.52, -0.535), 0.012, 0.012], [Vector3(0.016 * s, 1.42, -0.555), 0.018, 0.014], [Vector3(0.018 * s, 1.35, -0.555), 0.008, 0.008]], Color("b3261e"), Color("b3261e"), 7)
	_hang(out, "neck", "trunk", Vector3(0, 1.12, -0.36), lp)
	lp = _lp()
	_skin(lp, [[Vector3(0, 1.69, -0.46), 0.03, 0.03], [Vector3(0, 1.735, -0.50), 0.045, 0.043], [Vector3(0, 1.735, -0.56), 0.036, 0.034], [Vector3(0, 1.72, -0.60), 0.02, 0.02]], col.darkened(0.2) if not casso else skin_, skin_, 9)
	lp.mat = LP.LEATHER
	_skin(lp, [[Vector3(0, 1.722, -0.585), 0.022, 0.018], [Vector3(0, 1.712, -0.65), 0.014, 0.011], [Vector3(0, 1.700, -0.70), 0.004, 0.004]], Color("2b2724"), Color("2b2724"), 7)
	if casso:
		_skin(lp, [[Vector3(0, 1.75, -0.56), 0.012, 0.02], [Vector3(0, 1.83, -0.53), 0.015, 0.05], [Vector3(0, 1.88, -0.49), 0.010, 0.04], [Vector3(0, 1.90, -0.47), 0.003, 0.01]], Color("7a6a4c"), Color("7a6a4c"), 7)
	_eyes(lp, Vector3(0.040, 1.745, -0.53), 0.012, Color("b0701c") if not casso else Color("1a1210"))
	_hang(out, "head", "neck", Vector3(0, 1.71, -0.49), lp)
	for s in [-1.0, 1.0]:
		var t := "l" if s < 0 else "r"
		_leg(out, t, s, [Vector3(0.11, 0.96, 0.08), Vector3(0.12, 0.72, -0.04), Vector3(0.12, 0.38, 0.13), Vector3(0.12, 0.06, 0.03), ""], [0.10, 0.045, 0.026], col, Color("4a443c") if not casso else Color("5c5a4a"), 1.0, true)
		lp = _lp(LP.LEATHER)
		for a in [-0.45, 0.0, 0.45]:
			var toe := Vector3(0.12 * s, 0.02, 0.03) + Basis(Vector3.UP, a) * Vector3(0, 0, -0.17 if a == 0.0 else -0.13)
			lp.rod(Vector3(0.12 * s, 0.05, 0.04), toe, 0.022, 0.012, Color("4a443c"), 6)
			lp.rod(toe, toe + Basis(Vector3.UP, a) * Vector3(0, -0.012, -0.07 if casso else -0.03), 0.010, 0.001, Color("1d1a18"), 5)
		_hang(out, "toes_" + t, "foot_" + t, Vector3(0.12 * s, 0.05, 0.03), lp)
	return out

static func _dingo() -> Array:
	var out := []
	var col := Color("b9793f")
	var pale := Color("e0c7a0")
	var lp := _lp()
	_skin(lp, [[Vector3(0, 0.50, 0.36), 0.05, 0.07], [Vector3(0, 0.50, 0.28), 0.105, 0.125], [Vector3(0, 0.48, 0.10), 0.095, 0.115], [Vector3(0, 0.47, -0.12), 0.115, 0.145], [Vector3(0, 0.51, -0.26), 0.095, 0.125], [Vector3(0, 0.55, -0.34), 0.06, 0.08]], col, pale, 12)
	_hang(out, "trunk", "", Vector3(0, 0.48, 0.05), lp)
	lp = _lp()
	_skin(lp, [[Vector3(0, 0.52, -0.26), 0.085, 0.10], [Vector3(0, 0.63, -0.36), 0.068, 0.08], [Vector3(0, 0.71, -0.42), 0.066, 0.068], [Vector3(0, 0.72, -0.49), 0.058, 0.056], [Vector3(0, 0.695, -0.56), 0.034, 0.034], [Vector3(0, 0.685, -0.65), 0.024, 0.022]], col, pale, 11)
	for s in [-1.0, 1.0]:
		_skin(lp, [[Vector3(0.036 * s, 0.75, -0.43), 0.022, 0.014], [Vector3(0.050 * s, 0.81, -0.42), 0.020, 0.010], [Vector3(0.058 * s, 0.86, -0.425), 0.003, 0.003]], col.darkened(0.1), pale, 6)
	lp.mat = LP.LEATHER
	lp.ball(Vector3(0, 0.695, -0.66), Vector3(0.016, 0.013, 0.012), Color("161210"), 7, 5)
	_eyes(lp, Vector3(0.038, 0.735, -0.515), 0.011, Color("3a210c"))
	_hang(out, "neck", "trunk", Vector3(0, 0.54, -0.28), lp)
	lp = _lp()
	_skin(lp, [[Vector3(0, 0.675, -0.51), 0.030, 0.014], [Vector3(0, 0.664, -0.58), 0.020, 0.011], [Vector3(0, 0.662, -0.635), 0.013, 0.008]], pale, pale, 7)
	_teeth(lp, 0.014, 0.674, -0.625, 0.022)
	_hang(out, "jaw", "neck", Vector3(0, 0.68, -0.50), lp)
	_lights(out, "neck", Vector3(0.040, 0.737, -0.522), 0.009, Color("d8ff8a"))
	lp = _lp()
	_skin(lp, [[Vector3(0, 0.54, 0.34), 0.030, 0.030], [Vector3(0, 0.47, 0.46), 0.042, 0.042], [Vector3(0, 0.36, 0.56), 0.045, 0.045], [Vector3(0, 0.25, 0.62), 0.012, 0.012]], col.darkened(0.1), pale, 8)
	_hang(out, "tail", "trunk", Vector3(0, 0.54, 0.34), lp)
	for s in [-1.0, 1.0]:
		var t := "l" if s < 0 else "r"
		_leg(out, "f" + t, s, [Vector3(0.058, 0.46, -0.20), Vector3(0.085, 0.25, -0.17), Vector3(0.085, 0.06, -0.20), Vector3(0.085, 0.022, -0.26)], [0.050, 0.027, 0.022], col, pale, 0.8)
		_leg(out, "r" + t, s, [Vector3(0.060, 0.47, 0.25), Vector3(0.085, 0.27, 0.19), Vector3(0.085, 0.12, 0.32), Vector3(0.085, 0.022, 0.25)], [0.068, 0.034, 0.021], col, pale, 0.9)
	return _grown(out, 1.15)

static func _teeth(lp: LP, x: float, y: float, z: float, h: float, col := Color("e9e2cf")) -> void:
	var was := lp.mat
	lp.mat = LP.ENAMEL
	for s in [-1.0, 1.0]:
		lp.cyl(Vector3(x * s, y - 0.003, z), Vector3(x * s, y + h, z), h * 0.25, 0.0006, 5, col)
	lp.mat = was

static func _boar() -> Array:
	var out := []
	var col := Color("3a302a")
	var pale := Color("5a4a40")
	var lp := _lp()
	_skin(lp, [[Vector3(0, 0.50, 0.52), 0.06, 0.08], [Vector3(0, 0.50, 0.42), 0.155, 0.17], [Vector3(0, 0.48, 0.14), 0.19, 0.20], [Vector3(0, 0.53, -0.16), 0.19, 0.235], [Vector3(0, 0.55, -0.36), 0.14, 0.18], [Vector3(0, 0.53, -0.44), 0.09, 0.12]], col, pale, 13, 0, 0.02)
	for i in 46:                          # bristles down the spine
		var z := lerpf(-0.42, 0.40, i / 45.0)
		var y := 0.72 + 0.05 * sin((z + 0.45) * 3.4) - maxf(0.0, z) * 0.10
		var x := lp.rng.randf_range(-0.03, 0.03)
		var e := Vector3(x * 1.5, y + lp.rng.randf_range(0.05, 0.10), z + 0.05)
		lp.quad(Vector3(x, y - 0.03, z - 0.012), Vector3(x, y - 0.03, z + 0.012), e, e, Color("1c1613"))
		lp.quad(Vector3(x, y - 0.03, z + 0.012), Vector3(x, y - 0.03, z - 0.012), e, e, Color("1c1613"))
	_hang(out, "trunk", "", Vector3(0, 0.50, 0.05), lp)
	lp = _lp()
	_skin(lp, [[Vector3(0, 0.54, -0.34), 0.13, 0.16], [Vector3(0, 0.53, -0.50), 0.105, 0.125], [Vector3(0, 0.47, -0.64), 0.066, 0.075], [Vector3(0, 0.42, -0.76), 0.046, 0.047], [Vector3(0, 0.40, -0.82), 0.046, 0.045]], col, pale, 11)
	for s in [-1.0, 1.0]:
		_skin(lp, [[Vector3(0.075 * s, 0.62, -0.47), 0.030, 0.014], [Vector3(0.13 * s, 0.67, -0.49), 0.034, 0.010], [Vector3(0.17 * s, 0.68, -0.52), 0.005, 0.004]], col.darkened(0.2), pale, 6)
		lp.mat = LP.ENAMEL
		lp.rod(Vector3(0.042 * s, 0.395, -0.74), Vector3(0.066 * s, 0.425, -0.775), 0.010, 0.008, Color("e6dcc2"), 6)
		lp.rod(Vector3(0.066 * s, 0.425, -0.775), Vector3(0.066 * s, 0.475, -0.775), 0.008, 0.001, Color("e6dcc2"), 6)
		lp.mat = LP.HAIR
	lp.mat = LP.SKIN
	lp.cyl(Vector3(0, 0.40, -0.815), Vector3(0, 0.398, -0.84), 0.046, 0.042, 10, Color("7a5a50"))
	_eyes(lp, Vector3(0.072, 0.545, -0.575), 0.012)
	_hang(out, "neck", "trunk", Vector3(0, 0.55, -0.36), lp)
	lp = _lp()
	_skin(lp, [[Vector3(0, 0.55, 0.50), 0.014, 0.014], [Vector3(0, 0.46, 0.57), 0.010, 0.010], [Vector3(0, 0.36, 0.57), 0.018, 0.018], [Vector3(0, 0.31, 0.57), 0.003, 0.003]], col, col, 6)
	_hang(out, "tail", "trunk", Vector3(0, 0.55, 0.50), lp)
	for s in [-1.0, 1.0]:
		var t := "l" if s < 0 else "r"
		_leg(out, "f" + t, s, [Vector3(0.11, 0.42, -0.26), Vector3(0.12, 0.23, -0.22), Vector3(0.12, 0.07, -0.25), Vector3(0.12, 0.02, -0.28)], [0.075, 0.038, 0.030], col, Color("1c1815"), 1.0, true)
		_leg(out, "r" + t, s, [Vector3(0.11, 0.42, 0.36), Vector3(0.12, 0.25, 0.30), Vector3(0.12, 0.09, 0.40), Vector3(0.12, 0.02, 0.36)], [0.095, 0.042, 0.029], col, Color("1c1815"), 1.0, true)
	return out

static func _croc() -> Array:
	var out := []
	var col := Color("4d5138")
	var pale := Color("b3a985")
	var lp := _lp(LP.SKIN)
	_skin(lp, [[Vector3(0, 0.26, 0.80), 0.15, 0.13], [Vector3(0, 0.27, 0.50), 0.27, 0.19], [Vector3(0, 0.27, 0.0), 0.33, 0.21], [Vector3(0, 0.27, -0.42), 0.28, 0.19], [Vector3(0, 0.27, -0.72), 0.18, 0.15]], col, pale, 14, 14, 0.02)
	_scutes(lp, -0.62, 0.78, 0.455, 0.20, 13, col)
	_hang(out, "trunk", "", Vector3(0, 0.26, 0.1), lp)
	# head and top jaw
	lp = _lp(LP.SKIN)
	_skin(lp, [[Vector3(0, 0.27, -0.66), 0.19, 0.15], [Vector3(0, 0.29, -0.86), 0.175, 0.125], [Vector3(0, 0.30, -1.02), 0.155, 0.085], [Vector3(0, 0.275, -1.24), 0.098, 0.050], [Vector3(0, 0.272, -1.42), 0.074, 0.040], [Vector3(0, 0.275, -1.52), 0.068, 0.040], [Vector3(0, 0.27, -1.57), 0.03, 0.02]], col, pale, 12)
	for s in [-1.0, 1.0]:
		lp.ball(Vector3(0.095 * s, 0.385, -0.96), Vector3(0.042, 0.040, 0.055), col.darkened(0.1), 8, 6)
		lp.ball(Vector3(0.030 * s, 0.315, -1.50), Vector3(0.022, 0.016, 0.022), col.darkened(0.25), 7, 5)
		lp.mat = LP.ENAMEL
		for i in 9:
			var z := lerpf(-1.06, -1.53, i / 8.0)
			var x := lerpf(0.128, 0.060, clampf(i / 4.0, 0.0, 1.0))
			lp.cyl(Vector3(x * s, 0.262, z), Vector3(x * 1.04 * s, 0.262 - (0.045 if i % 3 == 1 else 0.028), z), 0.011, 0.001, 5, Color("e6dcc2"))
		lp.mat = LP.SKIN
	_eyes(lp, Vector3(0.128, 0.392, -0.968), 0.019, Color("a89a2c"))
	_scutes(lp, -0.80, -0.62, 0.43, 0.14, 3, col)
	_hang(out, "neck", "trunk", Vector3(0, 0.27, -0.66), lp)
	lp = _lp(LP.SKIN)
	_skin(lp, [[Vector3(0, 0.215, -0.84), 0.15, 0.055], [Vector3(0, 0.215, -1.04), 0.128, 0.038], [Vector3(0, 0.222, -1.26), 0.082, 0.027], [Vector3(0, 0.226, -1.50), 0.058, 0.024], [Vector3(0, 0.228, -1.545), 0.02, 0.012]], pale.darkened(0.25), pale, 10)
	lp.mat = LP.GORE
	lp.ball(Vector3(0, 0.240, -1.14), Vector3(0.075, 0.010, 0.24), Color("a8605a"), 9, 5)
	lp.mat = LP.ENAMEL
	for s in [-1.0, 1.0]:
		for i in 8:
			var z := lerpf(-1.08, -1.50, i / 7.0)
			var x := lerpf(0.112, 0.048, clampf(i / 4.0, 0.0, 1.0))
			lp.cyl(Vector3(x * s, 0.238, z), Vector3(x * s, 0.238 + (0.040 if i % 3 == 0 else 0.024), z), 0.010, 0.001, 5, Color("e6dcc2"))
	_hang(out, "jaw", "neck", Vector3(0, 0.25, -0.86), lp)
	_lights(out, "neck", Vector3(0.131, 0.396, -0.975), 0.014, Color("ff6a3a"))
	# tail in three pieces, with a double row of ridges
	var ring := [[Vector3(0, 0.25, 0.72), 0.18, 0.15], [Vector3(0, 0.23, 1.10), 0.135, 0.14], [Vector3(0, 0.20, 1.45), 0.095, 0.125], [Vector3(0, 0.18, 1.80), 0.055, 0.105], [Vector3(0, 0.16, 2.20), 0.012, 0.05]]
	for i in 3:
		lp = _lp(LP.SKIN)
		var seg: Array = ring.slice(i, i + 2) if i < 2 else ring.slice(2)
		_skin(lp, seg, col, pale, 10, 5)
		for k in 5 if i < 2 else 9:
			var z := lerpf(seg[0][0].z, seg[seg.size() - 1][0].z - 0.05, k / (4.0 if i < 2 else 8.0))
			var y := lerpf(0.40, 0.205, (z - 0.72) / 1.5)
			var w := maxf(0.0, 0.09 - (z - 0.72) * 0.09)
			for s in ([-1.0, 1.0] if w > 0.02 else [0.0]):
				lp.quad_out(Vector3(w * s - 0.008, y - 0.03, z - 0.05), Vector3(w * s - 0.008, y - 0.03, z + 0.04), Vector3(w * s * 1.1, y + 0.055, z + 0.045), Vector3(w * s * 1.1, y + 0.055, z + 0.045), Vector3(w * s + 1.0, y, z), col.darkened(0.25))
				lp.quad_out(Vector3(w * s + 0.008, y - 0.03, z - 0.05), Vector3(w * s + 0.008, y - 0.03, z + 0.04), Vector3(w * s * 1.1, y + 0.055, z + 0.045), Vector3(w * s * 1.1, y + 0.055, z + 0.045), Vector3(w * s - 1.0, y, z), col.darkened(0.25))
		_hang(out, ["tail", "tail2", "tail3"][i], ["trunk", "tail", "tail2"][i], seg[0][0], lp)
	for s in [-1.0, 1.0]:
		var t := "l" if s < 0 else "r"
		for e in [["f", -0.42], ["r", 0.48]]:
			var z: float = e[1]
			_leg(out, e[0] + t, s, [Vector3(0.22, 0.24, z), Vector3(0.42, 0.22, z + 0.06), Vector3(0.47, 0.06, z - 0.02), Vector3(0.50, 0.025, z - 0.17)], [0.085, 0.058, 0.045], col, col.darkened(0.2), 0.45)
	return _grown(out, 1.18)

static func _scutes(lp: LP, z0: float, z1: float, y: float, w: float, n: int, col: Color) -> void:
	for i in n:
		var z := lerpf(z0, z1, i / maxf(1.0, n - 1.0))
		for k in 4:
			var x := (k - 1.5) / 1.5 * w * (1.0 - 0.35 * absf(z) / 0.8)
			var h := y - x * x * 1.1 - z * z * 0.06
			var p := Vector3(x, h, z)
			for d in [[Vector3(-0.022, -0.01, 0), Vector3(-1, 0, 0)], [Vector3(0.022, -0.01, 0), Vector3(1, 0, 0)]]:
				lp.quad_out(p + d[0] + Vector3(0, 0, -0.035), p + d[0] + Vector3(0, 0, 0.035), p + Vector3(0, 0.042, 0.03), p + Vector3(0, 0.02, -0.02), p - d[1], col.darkened(0.22))

static func _snake() -> Array:
	var out := []
	var col := Color("7d5b34")
	var pale := Color("cbb583")
	for i in 13:
		var lp := _lp(LP.SKIN)
		var r: float = [0.020, 0.024, 0.027, 0.031, 0.034, 0.035, 0.035, 0.034, 0.031, 0.027, 0.021, 0.014, 0.006][i]
		var r2: float = [0.022, 0.026, 0.030, 0.033, 0.035, 0.035, 0.035, 0.033, 0.029, 0.024, 0.018, 0.010, 0.002][i]
		var c := col.darkened(0.12 if i % 2 else 0.0)
		if i == 0:
			_skin(lp, [[Vector3(0, 0, -0.085), 0.008, 0.006], [Vector3(0, 0.004, -0.07), 0.019, 0.012], [Vector3(0, 0.006, -0.03), 0.029, 0.017], [Vector3(0, 0, 0.02), 0.021, 0.018], [Vector3(0, 0, 0.07), r2, r2]], c, pale, 9)
			_eyes(lp, Vector3(0.020, 0.015, -0.052), 0.005, Color("c9862a"))
			lp.mat = LP.GORE
			for s in [-1.0, 1.0]:
				lp.rod(Vector3(0, -0.002, -0.08), Vector3(0.006 * s, 0.0, -0.125), 0.0015, 0.0008, Color("8a2a2a"), 4)
		else:
			_skin(lp, [[Vector3(0, 0, -0.03), r * 0.94, r * 0.94], [Vector3(0, 0, 0.0), r, r], [Vector3(0, 0, 0.10), r2, r2], [Vector3(0, 0, 0.135), r2 * 0.9, r2 * 0.9]], c, pale, 9, 4)
		_hang(out, "s%d" % i, "", Vector3.ZERO, lp)
		if i == 0:
			var j := _lp(LP.SKIN)
			_skin(j, [[Vector3(0, -0.006, -0.01), 0.022, 0.006], [Vector3(0, -0.005, -0.045), 0.020, 0.006], [Vector3(0, -0.004, -0.08), 0.007, 0.004]], pale, pale, 7)
			_hang(out, "jaw", "s0", Vector3(0, -0.006, -0.01), j)
	return _grown(out, 1.25)

static func _spider(red: bool) -> Array:
	var out := []
	var col := Color("151314") if red else Color("6e5b46")
	var lp := _lp(LP.LEATHER if red else LP.HAIR)
	if red:
		lp.ball(Vector3(0, 0.050, 0.040), Vector3(0.036, 0.036, 0.042), col, 12, 8)
		lp.ball(Vector3(0, 0.040, -0.018), Vector3(0.018, 0.013, 0.022), col, 9, 6)
		lp.mat = LP.PAINT
		for i in 5:
			var z := 0.012 + i * 0.014
			var y := 0.050 + 0.0365 * sqrt(maxf(0.0, 1.0 - pow((z - 0.040) / 0.0425, 2.0)))
			lp.ball(Vector3(0, y, z), Vector3(0.007 + 0.003 * sin(i * 1.2), 0.0025, 0.010), Color("d3241a"), 7, 4)
	else:
		_skin(lp, [[Vector3(0, 0.040, 0.085), 0.008, 0.006], [Vector3(0, 0.044, 0.050), 0.026, 0.017], [Vector3(0, 0.042, 0.010), 0.018, 0.013]], col, col.lightened(0.2), 9)
		lp.ball(Vector3(0, 0.042, -0.018), Vector3(0.026, 0.013, 0.026), col.darkened(0.1), 9, 6)
	_eyes(lp, Vector3(0.007, 0.050, -0.040), 0.0035)
	for s in [-1.0, 1.0]:
		lp.mat = LP.LEATHER
		lp.rod(Vector3(0.008 * s, 0.036, -0.036), Vector3(0.006 * s, 0.018, -0.046), 0.005, 0.001, Color("2a1712"), 5)
	_hang(out, "trunk", "", Vector3(0, 0.04, 0), lp)
	for i in 8:
		var s := 1.0 if i < 4 else -1.0
		var k := i % 4
		var a: float = [0.95, 0.35, -0.30, -0.95][k]
		var reach: float = ([0.11, 0.085, 0.080, 0.11][k] if red else [0.15, 0.16, 0.15, 0.13][k])
		var d := Vector3(cos(a) * s, 0, -sin(a))
		var root := Vector3(0.014 * s, 0.040, -0.018 - sin(a) * 0.012)
		lp = _lp(LP.LEATHER if red else LP.HAIR)
		var thick := 0.0040 if red else 0.0055
		var knee := root + d * reach * 0.42 + Vector3(0, 0.055 if red else 0.030, 0)
		var toe := root + d * reach
		toe.y = 0.002
		lp.rod(root, knee, thick, thick * 0.85, col, 5)
		lp.rod(knee, toe, thick * 0.85, thick * 0.3, col.lightened(0.05), 5)
		_hang(out, "leg%d" % i, "trunk", root, lp)
	return _grown(out, 1.7 if red else 2.0)

static func _magpie() -> Array:
	var out := []
	var black := Color("17171b")
	var white := Color("e9e7e0")
	var lp := _lp()
	_skin(lp, [[Vector3(0, 0, 0.13), 0.018, 0.016], [Vector3(0, 0, 0.06), 0.045, 0.045], [Vector3(0, 0, -0.03), 0.056, 0.058], [Vector3(0, 0.012, -0.10), 0.038, 0.040]], white, black, 10)
	lp.quad_out(Vector3(-0.02, 0.0, 0.11), Vector3(0.02, 0.0, 0.11), Vector3(0.045, -0.005, 0.27), Vector3(-0.045, -0.005, 0.27), Vector3(0, -1, 0.2), white, Vector3.BACK)
	lp.quad_out(Vector3(-0.02, -0.002, 0.11), Vector3(0.02, -0.002, 0.11), Vector3(0.045, -0.007, 0.27), Vector3(-0.045, -0.007, 0.27), Vector3(0, 1, 0.2), black, Vector3.BACK)
	lp.mat = LP.LEATHER
	for s in [-1.0, 1.0]:
		lp.rod(Vector3(0.022 * s, -0.045, 0.02), Vector3(0.024 * s, -0.10, 0.045), 0.005, 0.003, black, 5)
	_hang(out, "trunk", "", Vector3.ZERO, lp)
	lp = _lp()
	_skin(lp, [[Vector3(0, 0.005, -0.08), 0.034, 0.036], [Vector3(0, 0.022, -0.12), 0.034, 0.034], [Vector3(0, 0.022, -0.155), 0.020, 0.020]], black, black, 9)
	lp.mat = LP.ENAMEL
	_skin(lp, [[Vector3(0, 0.020, -0.155), 0.012, 0.011], [Vector3(0, 0.016, -0.185), 0.008, 0.008], [Vector3(0, 0.010, -0.215), 0.002, 0.002]], Color("a9b0b8"), Color("8d949c"), 6)
	_eyes(lp, Vector3(0.028, 0.030, -0.13), 0.006, Color("a3391c"))
	_hang(out, "head", "trunk", Vector3(0, 0.012, -0.09), lp)
	for s in [-1.0, 1.0]:
		lp = _lp()
		var w := [[0.03, -0.055, 0.055, white], [0.14, -0.075, 0.075, white], [0.26, -0.055, 0.085, black], [0.38, -0.005, 0.085, black]]
		for i in 3:
			for side in [1.0, -1.0]:
				lp.quad_out(Vector3(w[i][0] * s, 0.022, w[i][1]), Vector3(w[i][0] * s, 0.018, w[i][2]), Vector3(w[i + 1][0] * s, 0.018, w[i + 1][2]), Vector3(w[i + 1][0] * s, 0.022, w[i + 1][1]), Vector3(0.2 * s, -side, 0), w[i][3] if side > 0 else black, Vector3.BACK)
		_hang(out, "wing_" + ("l" if s < 0 else "r"), "trunk", Vector3(0.03 * s, 0.02, 0), lp)
	return _grown(out, 1.25)

## Everybody in Australia knows about these.
static func _dropbear() -> Array:
	var out := []
	var col := Color("77706a")
	var pale := Color("c9c2b8")
	var lp := _lp()
	_skin(lp, [[Vector3(0, 0.36, 0.34), 0.10, 0.11], [Vector3(0, 0.38, 0.22), 0.20, 0.20], [Vector3(0, 0.39, 0.0), 0.215, 0.215], [Vector3(0, 0.42, -0.18), 0.18, 0.18], [Vector3(0, 0.46, -0.28), 0.11, 0.11]], col, pale, 13, 0, 0.035)
	_hang(out, "trunk", "", Vector3(0, 0.36, 0.20), lp)
	lp = _lp()
	_skin(lp, [[Vector3(0, 0.48, -0.20), 0.13, 0.13], [Vector3(0, 0.55, -0.32), 0.168, 0.155], [Vector3(0, 0.54, -0.42), 0.145, 0.13], [Vector3(0, 0.50, -0.50), 0.075, 0.065]], col, pale, 13, 0, 0.025)
	for s in [-1.0, 1.0]:                 # big fluffy ears
		lp.ball(Vector3(0.165 * s, 0.68, -0.30), Vector3(0.085, 0.085, 0.035), col.darkened(0.1), 10, 7)
		lp.ball(Vector3(0.165 * s, 0.675, -0.325), Vector3(0.055, 0.055, 0.020), pale, 9, 6)
		for i in 9:
			var a := lerpf(-0.6, 2.6, i / 8.0)
			var d := Vector3(cos(a) * s, sin(a), 0)
			var p := Vector3(0.165 * s, 0.68, -0.31) + d * 0.075
			lp.quad(p + d.cross(Vector3.BACK) * 0.018, p - d.cross(Vector3.BACK) * 0.018, p + d * 0.05, p + d * 0.05, pale)
			lp.quad(p - d.cross(Vector3.BACK) * 0.018, p + d.cross(Vector3.BACK) * 0.018, p + d * 0.05, p + d * 0.05, pale)
	lp.mat = LP.LEATHER
	lp.ball(Vector3(0, 0.545, -0.535), Vector3(0.036, 0.052, 0.030), Color("1b1817"), 9, 7)
	_eyes(lp, Vector3(0.075, 0.590, -0.462), 0.017, Color("c8641c"))
	lp.mat = LP.ENAMEL
	for s in [-1.0, 1.0]:
		lp.cyl(Vector3(0.034 * s, 0.475, -0.520), Vector3(0.036 * s, 0.415, -0.525), 0.011, 0.001, 6, Color("efe8d6"))
	_hang(out, "neck", "trunk", Vector3(0, 0.48, -0.22), lp)
	lp = _lp()
	_skin(lp, [[Vector3(0, 0.455, -0.40), 0.07, 0.028], [Vector3(0, 0.450, -0.50), 0.045, 0.018], [Vector3(0, 0.455, -0.53), 0.012, 0.008]], col, pale, 8)
	_teeth(lp, 0.022, 0.462, -0.505, 0.03)
	_hang(out, "jaw", "neck", Vector3(0, 0.47, -0.38), lp)
	_lights(out, "neck", Vector3(0.076, 0.592, -0.472), 0.013, Color("ff8a2a"))
	for s in [-1.0, 1.0]:
		var t := "l" if s < 0 else "r"
		_leg(out, "f" + t, s, [Vector3(0.15, 0.40, -0.16), Vector3(0.19, 0.23, -0.12), Vector3(0.19, 0.07, -0.18), Vector3(0.19, 0.03, -0.27)], [0.078, 0.058, 0.046], col, col.darkened(0.3), 0.7)
		_leg(out, "r" + t, s, [Vector3(0.15, 0.34, 0.20), Vector3(0.20, 0.20, 0.10), Vector3(0.20, 0.07, 0.22), Vector3(0.20, 0.03, 0.12)], [0.100, 0.065, 0.046], col, col.darkened(0.3), 0.7)
		lp = _lp(LP.ENAMEL)
		for c in 4:
			var x: float = (0.160 + c * 0.021) * s
			lp.rod(Vector3(x, 0.035, -0.29), Vector3(x, 0.008, -0.355), 0.008, 0.001, Color("211c19"), 5)
		_hang(out, "claws_f" + t, "foot_f" + t, Vector3(0.19 * s, 0.03, -0.27), lp)
	return out
