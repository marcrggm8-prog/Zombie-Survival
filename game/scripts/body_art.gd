class_name BodyArt
## Sculpts people out of code: heads with real faces, clothes with creases,
## tears and patterns, hands with fingers. Humanoid puts the pieces on joints.

const SKIN_Z := [Color("8d9680"), Color("7c8c83"), Color("9c9a86"), Color("83906f"), Color("a39a8c")]
const SKIN_H := [Color("d9a583"), Color("b97f58"), Color("e6bd9c"), Color("8a5a3c")]
const HAIR := [Color("2a211b"), Color("4a3524"), Color("6b6257"), Color("8a6b3f"), Color("1c1c1e"), Color("7a3f22")]
const BLOOD := Color("4a1512")
const DRIED := Color("3a1a14")

## Who they were. top: tee, long, singlet, scrubs, shirt, hoodie, hivis, police, gown, jersey
const WALKERS := [
	{"top": "long", "col": Color("7e4234"), "cloth": LP.CHECKS, "legs": Color("3c4a60"), "leg_cloth": LP.DENIM, "hat": "akubra", "hair": "short", "beard": true},
	{"top": "scrubs", "col": Color("4f8a88"), "legs": Color("4f8a88"), "hair": "bun", "slim": 0.9},
	{"top": "shirt", "col": Color("b9b6aa"), "legs": Color("33363d"), "hair": "bald", "tie": Color("6a2a2c"), "belt": true},
	{"top": "tee", "col": Color("6b5a86"), "legs": Color("44546b"), "leg_cloth": LP.DENIM, "hair": "long", "slim": 0.9},
	{"top": "singlet", "col": Color("5d6a7d"), "legs": Color("5a5038"), "hat": "cap", "hat_col": Color("39506a"), "hair": "short", "boots": Color("8a6a40")},
	{"top": "hoodie", "col": Color("4d5450"), "legs": Color("2f3338"), "hair": "short"},
	{"top": "police", "col": Color("5b7390"), "legs": Color("232a38"), "hair": "short", "hat": "police", "belt": true},
	{"top": "long", "col": Color("4f6b4a"), "cloth": LP.CHECKS, "legs": Color("5b5140"), "hair": "bald", "beard": true, "braces": true},
	{"top": "shirt", "col": Color("9aa58a"), "legs": Color("3b3631"), "hair": "bun", "apron": Color("2f5a45"), "slim": 0.9},
	{"top": "jersey", "col": Color("8d2f33"), "cloth": LP.STRIPES, "legs": Color("d0cabb"), "shorts": true, "hair": "short"},
	{"top": "tee", "col": Color("b58a3c"), "legs": Color("6d5440"), "hair": "long", "slim": 0.88},
	{"top": "singlet", "col": Color("c2bdac"), "legs": Color("44546b"), "leg_cloth": LP.DENIM, "hair": "none", "beard": true},
]
const RUNNERS := [
	{"top": "singlet", "col": Color("b5622f"), "legs": Color("23262c"), "shorts": true, "hair": "short", "slim": 0.88, "boots": Color("b9b6ae")},
	{"top": "hoodie", "col": Color("7c878c"), "legs": Color("30343a"), "hair": "short", "slim": 0.88, "boots": Color("8b2f2b")},
	{"top": "tee", "col": Color("3f6a7a"), "legs": Color("55585c"), "shorts": true, "hair": "long", "slim": 0.84, "boots": Color("b9b6ae")},
]

const CRAWLERS := [
	{"top": "tee", "col": Color("5b6a4c"), "legs": Color("44546b"), "leg_cloth": LP.DENIM, "hair": "long", "slim": 0.86, "dragged": true},
	{"top": "singlet", "col": Color("9a8a6a"), "legs": Color("3b3631"), "hair": "bald", "beard": true, "slim": 0.9, "dragged": true},
	{"top": "scrubs", "col": Color("6f7f8f"), "legs": Color("6f7f8f"), "hair": "short", "slim": 0.86, "dragged": true},
]
const SPITTERS := [
	{"top": "long", "col": Color("6d6a3a"), "legs": Color("44463a"), "hair": "none", "slim": 0.92, "sac": true},
	{"top": "gown", "col": Color("a8ab8c"), "legs": Color("8f907c"), "hair": "bald", "slim": 0.9, "sac": true},
]
const BLOATERS := [
	{"top": "singlet", "col": Color("b8b49c"), "legs": Color("4a4a42"), "hair": "none", "bulk": 1.42, "gut": 0.15, "belt": true},
	{"top": "tee", "col": Color("7a5468"), "legs": Color("56503c"), "shorts": true, "hair": "bald", "bulk": 1.42, "gut": 0.16},
]

static func outfit(zombie: bool, kind: String, variant: int) -> Dictionary:
	var o := {}
	if not zombie:
		var shirt := [Color("c8662e"), Color("2f78b3"), Color("4f9a4a"), Color("b8a03a")][variant % 4] as Color
		o = {"top": "jacket", "col": shirt, "legs": Color("44506a"), "leg_cloth": LP.DENIM, "hair": "short", "hat": "cap", "hat_col": shirt.darkened(0.35), "belt": true, "pack": true}
	elif kind == "brute":
		o = {"top": "hivis", "col": Color("d07a22"), "legs": Color("2f3a52"), "hair": "none", "hat": "hard" if variant % 2 else "", "beard": true, "bulk": 1.45, "belt": true, "boots": Color("8a6a40")}
	elif kind == "screamer":
		o = {"top": "gown", "col": Color("c4c2b6"), "legs": Color("b9b7aa"), "hair": "lank", "slim": 0.8, "barefoot": true}
	elif kind == "crawler":
		o = CRAWLERS[variant % 3].duplicate()
	elif kind == "spitter":
		o = SPITTERS[variant % 2].duplicate()
	elif kind == "bloater":
		o = BLOATERS[variant % 2].duplicate()
	elif kind == "riot":
		o = {"top": "long", "col": Color("272c38"), "legs": Color("20242e"), "hair": "short", "bulk": 1.12, "belt": true, "riot": true, "boots": Color("17181a")}
	elif kind == "runner":
		o = RUNNERS[variant % RUNNERS.size()].duplicate()
	else:
		o = WALKERS[variant % WALKERS.size()].duplicate()
	for k in ["col", "legs"]:      # everything has faded a little
		var c: Color = o[k]
		o[k] = Color.from_hsv(c.h, c.s * (0.72 if zombie else 0.82), c.v * 0.92)
	o.zombie = zombie
	o.kind = kind
	o.bulk = o.get("bulk", o.get("slim", 1.0))
	o.skin = SKIN_H[variant % 4] if not zombie else (Color("b9bcb0") if kind == "screamer" else SKIN_Z[(variant * 7 + 2) % 5])
	if kind == "spitter":
		o.skin = Color("9aa56a")
	elif kind == "bloater":
		o.skin = Color("93a27a")
	o.hair_col = Color("1b1a1a") if kind == "screamer" else HAIR[(variant * 5 + 1) % 6]
	return o

static func parts(zombie: bool, kind: String, variant: int) -> Dictionary:
	var o := outfit(zombie, kind, variant)
	var noise := FastNoiseLite.new()
	noise.seed = variant * 17 + kind.hash() % 500
	noise.frequency = 6.0
	o.noise = noise
	var d := {"outfit": o}
	d.torso = _torso(o, variant)
	d.head = _head(o, variant)
	if o.get("riot", false):
		d.helmet = _helmet()
	for s in 2:
		d["arm%d" % s] = _arm(o, variant, s)
		d["fore%d" % s] = _fore(o, variant, s)
		d["leg%d" % s] = _leg(o, variant, s)
		d["shin%d" % s] = _shin(o, variant, s)
	return d

static func _g(x: float, y: float, cx: float, cy: float, sx: float, sy: float) -> float:
	var a := (x - cx) / sx
	var b := (y - cy) / sy
	return exp(-a * a - b * b)

# --- head ---------------------------------------------------------------

## A point on the head. u: round from the face (0) to the back (PI), v: chin (-1) to crown (1).
static func _face(u: float, v: float, o: Dictionary) -> Vector3:
	var b := v * PI / 2
	var dir := Vector3(sin(u) * cos(b), sin(b), -cos(u) * cos(b))
	var p := dir * Vector3(0.076, 0.118, 0.098)
	var low := clampf(-dir.y, 0.0, 1.0)
	p.x *= 1.0 - 0.30 * low
	p.z += 0.018 * clampf(dir.y, 0.0, 1.0) + 0.012 * (1.0 - low)       # skull sits back
	if dir.z > 0.0:
		p.y += low * 0.045 * dir.z                                        # back of the skull rises above the jaw
	if dir.z > 0.35:
		return p
	var f := smoothstep(0.35, -0.35, dir.z)
	var x := absf(p.x)
	var y := p.y
	var z: bool = o.zombie
	var gaunt := 1.0 if z else 0.25
	var out := 0.0
	out += 0.028 * exp(-pow(x / 0.0125, 2.0)) * smoothstep(0.030, -0.028, y) * smoothstep(-0.040, -0.028, y)      # nose
	out += 0.007 * _g(x, y, 0.011, -0.028, 0.007, 0.007)                                                             # nostrils
	out += 0.0085 * _g(x, y, 0.028, 0.030, 0.026, 0.008)                                                             # brow
	out -= (0.013 + 0.004 * gaunt) * _g(x, y, 0.031, 0.009, 0.0165, 0.0115)                                         # eye sockets
	out += 0.007 * _g(x, y, 0.046, -0.016, 0.016, 0.011)                                                             # cheekbones
	out -= 0.012 * gaunt * _g(x, y, 0.044, -0.048, 0.015, 0.018)                                                    # hollow cheeks
	out += 0.011 * _g(x, y, 0.0, -0.098, 0.020, 0.014)                                                               # chin
	out += 0.005 * _g(x, y, 0.0, -0.058, 0.025, 0.013)                                                               # lips
	if z:
		var wide := 0.024 if o.kind == "screamer" else 0.013
		out -= 0.024 * _g(x, y, 0.0, -0.060, 0.020, wide)                                                            # open mouth
	else:
		out -= 0.004 * exp(-pow((y + 0.060) / 0.0025, 2.0)) * smoothstep(0.026, 0.018, x)
	p.z -= out * f
	if z and o.kind == "screamer":
		p.y -= 0.016 * smoothstep(-0.055, -0.09, y) * f                                                            # jaw hangs
	p += dir * float(o.noise.get_noise_3dv(dir * 0.35)) * 0.006
	return p

static func _head(o: Dictionary, variant: int) -> ImporterMesh:
	var lp := LP.new(variant + 9)
	var skin: Color = o.skin
	var z: bool = o.zombie
	var mid := Vector3(0, 0.128, 0.004)
	const A := 40
	const B := 30
	var rows := []
	var cols := []
	for j in B + 1:
		var v := -1.0 + 2.0 * j / B
		var row := PackedVector3Array()
		var cr := PackedColorArray()
		for i in A:
			var q := TAU * i / A
			var u := q - 0.45 * sin(q)              # more points on the face than on the back
			var p := _face(u, v, o)
			row.append(mid + p)
			var x := absf(p.x)
			var c := skin
			if p.z < 0.0:
				c = c.lerp(skin.darkened(0.55).lerp(Color("4a2f38"), 0.4 if z else 0.1), _g(x, p.y, 0.031, 0.008, 0.019, 0.015) * (0.9 if z else 0.3))
				if z:
					var m := _g(p.x, p.y, 0.0, -0.060, 0.023, 0.019 if o.kind == "screamer" else 0.012)
					c = c.lerp(Color("1d0b0b"), smoothstep(0.45, 0.8, m))
					c = c.lerp(BLOOD, smoothstep(0.10, 0.35, m) * (1.0 - smoothstep(0.45, 0.8, m)) * 0.75)
					c = c.lerp(BLOOD, clampf(_g(p.x, p.y, 0.006, -0.090, 0.012, 0.024) * 0.8, 0, 1))
					var cheek := 1.0 if (p.x > 0.0) == (variant % 2 == 0) else 0.0
					c = c.lerp(Color("5a2420"), cheek * smoothstep(0.35, 0.7, _g(x, p.y + p.x * 0.25, 0.045, -0.028, 0.013, 0.018)))
				else:
					c = c.lerp(Color("b06a5c"), _g(p.x, p.y, 0.0, -0.060, 0.020, 0.008) * 0.7)
				if o.get("beard", false):
					var bd := smoothstep(-0.030, -0.052, p.y) * (1.0 - _g(p.x, p.y, 0.0, -0.060, 0.020, 0.009)) + _g(x, p.y, 0.0, -0.041, 0.026, 0.005) * 0.8
					c = c.lerp(o.hair_col, clampf(bd, 0, 1) * 0.85)
			c = c.darkened(clampf(-p.y * 1.2, 0.0, 0.15))
			cr.append(c)
		rows.append(row)
		cols.append(cr)
	lp.mat = LP.SKIN
	lp.sheet(rows, cols)
	for s in [-1.0, 1.0]:
		# eyeballs, ears
		lp.mat = LP.EYE
		var eye := mid + Vector3(0.0305 * s, 0.009, -0.0765)
		lp.ball(eye, Vector3(0.0128, 0.0118, 0.0125), Color("8f8a68") if z else Color("cfc9bd"), 10, 7)
		if not z:
			lp.ball(eye + Vector3(0, 0, -0.0088), Vector3(0.0066, 0.0066, 0.0045), Color("33251c"), 8, 5)
		lp.mat = LP.SKIN
		# lids give the eyes a slant
		lp.ball(eye + Vector3(0.001 * s, 0.0074, 0.0), Vector3(0.0158, 0.0075, 0.0138), skin.darkened(0.30 if z else 0.08), 10, 6, Basis(Vector3.BACK, (0.30 if z else -0.05) * s))
		lp.ball(eye + Vector3(0, -0.0105, 0.0015), Vector3(0.0145, 0.005, 0.0125), skin.darkened(0.35 if z else 0.06), 10, 5)
		if not (z and variant % 5 == 3 and s > 0.0):
			lp.ball(mid + Vector3(0.079 * s, 0.0, 0.012), Vector3(0.008, 0.030, 0.019), skin.darkened(0.12), 8, 7, Basis(Vector3.UP, -0.35 * s))
	if z:
		lp.mat = LP.ENAMEL
		var gape := 0.020 if o.kind == "screamer" else 0.0095
		for row in 2:
			for i in 7:
				if (i * 5 + variant * 3 + row) % 7 == 0:
					continue
				var a := (i - 3) * 0.0062
				var h := 0.0075 if i in [2, 4] else 0.0058
				lp.box(mid + Vector3(a, -0.060 + (gape if row == 0 else -gape - (0.012 if o.kind == "screamer" else 0.0)), -0.0855 + a * a * 26.0), Vector3(0.0050, h, 0.004), Color("a89c72").darkened(lp.rng.randf() * 0.35))
	_hair(lp, o, mid, variant)
	_hat(lp, o, mid)
	return lp.mesh_with_lods()

## Hair is a second skin over the skull, cut off along a hairline.
static func _hair(lp: LP, o: Dictionary, mid: Vector3, variant: int) -> void:
	var style: String = o.get("hair", "short")
	if style == "none":
		return
	const A := 30
	const B := 22
	var col: Color = o.hair_col
	var rows := []
	var cols := []
	var keep := []
	var thick := 0.010 if style in ["short", "bald"] else 0.014
	for j in B + 1:
		var v := -0.75 + 1.75 * j / B
		var row := PackedVector3Array()
		var cr := PackedColorArray()
		var kr := []
		for i in A:
			var q := TAU * i / A
			var p := _face(q, v, o)
			var n: float = o.noise.get_noise_2d(q * 1.6, v * 0.8)
			var back := absf(wrapf(q, -PI, PI)) / PI          # 0 face, 1 back
			var line := lerpf(0.062, -0.070 if style == "short" else -0.085, smoothstep(0.30, 0.62, back)) + n * 0.02
			if style == "short" and back > 0.38 and back < 0.52:
				line = minf(line, -0.012)                    # sideburns
			var on := p.y > line
			if style == "bald":
				on = on and p.y < 0.052 + n * 0.02 and back > 0.33
			kr.append(on)
			var up := p.normalized()
			row.append(mid + p + up * (thick + n * 0.006) * (1.0 if on else 0.2))
			cr.append(col.lerp(col.lightened(0.25), clampf(n + 0.2, 0, 1)))
		rows.append(row)
		cols.append(cr)
		keep.append(kr)
	lp.mat = LP.HAIR
	lp.sheet(rows, cols, true, func(j: int, i: int) -> bool: return not keep[j][i])
	if style == "bun":
		lp.ball(mid + Vector3(0, 0.075, 0.105), Vector3(0.036, 0.034, 0.032), col, 10, 7)
	if style in ["long", "lank"]:
		var r := lp.rng
		var count := 44 if style == "lank" else 30
		for i in count:
			var a := lerpf(0.36, 1.64, float(i) / (count - 1)) * PI
			if style == "lank" and i % 11 == 0:
				a = r.randf_range(-0.30, 0.30) * PI         # strands across the face
			var top := mid + Vector3(sin(a) * 0.078, r.randf_range(0.03, 0.09), -cos(a) * 0.098 + 0.008)
			var long := r.randf_range(0.20, 0.34) if style == "lank" else r.randf_range(0.14, 0.22)
			var out := Vector3(sin(a), 0, -cos(a))
			var knee := top + out * 0.018 + Vector3(r.randf_range(-0.01, 0.01), -long * 0.45, 0)
			var tip := top + out * r.randf_range(0.0, 0.03) + Vector3(r.randf_range(-0.03, 0.03), -long, r.randf_range(-0.01, 0.02))
			var side := Vector3(cos(a), 0, sin(a)) * r.randf_range(0.007, 0.013)
			var c := col.lerp(col.lightened(0.2), r.randf())
			for flip in [1.0, -1.0]:
				lp.quad(top - side * flip, top + side * flip, knee + side * flip, knee - side * flip, c, Vector3.UP)
				lp.tri(knee - side * flip, knee + side * flip, tip, c, Vector3.UP)

static func _hat(lp: LP, o: Dictionary, mid: Vector3) -> void:
	var c := mid + Vector3(0, 0.0, 0.012)
	match o.get("hat", ""):
		"akubra":
			var felt := Color("6b5338")
			lp.mat = LP.LEATHER
			lp.tube(Transform3D(Basis(Vector3.RIGHT, 0.06), c), [[0.058, 0.090, 0.108], [0.085, 0.089, 0.107], [0.13, 0.080, 0.098], [0.158, 0.060, 0.080], [0.150, 0.020, 0.045], [0.146, 0.001, 0.001]], 20, 12, felt)
			# brim, curled up at the sides
			var brim := func(p: Vector3, _u: float, _a: float) -> Vector3: return p + Vector3(0, absf(p.x) * absf(p.x) * 1.5 - absf(p.z) * absf(p.z) * 0.5, 0)
			lp.tube(Transform3D(Basis(Vector3.RIGHT, 0.06), c), [[0.060, 0.088, 0.106], [0.060, 0.15, 0.172], [0.064, 0.152, 0.174], [0.068, 0.15, 0.172], [0.066, 0.088, 0.106]], 24, 8, felt.darkened(0.1), Callable(), brim)
			lp.mat = LP.CLOTH
			lp.tube(Transform3D(Basis(Vector3.RIGHT, 0.06), c), [[0.066, 0.0925, 0.111], [0.086, 0.0915, 0.110]], 20, 2, Color("2a211a"))
		"cap", "police":
			var police: bool = o.hat == "police"
			var col: Color = Color("1f2838") if police else o.get("hat_col", Color("39506a"))
			lp.mat = LP.CLOTH
			var rings := [[0.040, 0.087, 0.106], [0.075, 0.088, 0.107], [0.112, 0.075, 0.092], [0.134, 0.040, 0.052], [0.138, 0.001, 0.001]]
			if police:
				rings = [[0.052, 0.088, 0.107], [0.084, 0.090, 0.109], [0.098, 0.118, 0.134], [0.112, 0.112, 0.128], [0.122, 0.05, 0.06], [0.122, 0.001, 0.001]]
			lp.tube(Transform3D(Basis(Vector3.RIGHT, 0.10), c), rings, 20, 12, col)
			if police:
				lp.mat = LP.CLOTH
				for i in 20:
					var a0 := TAU * i / 20
					var a1 := TAU * (i + 1) / 20
					for k in 2:
						var pc := Color("d8d8d2") if (i + k) % 2 else Color("22304a")
						var y0 := 0.056 + k * 0.012
						lp.quad_out(c + Vector3(cos(a0) * 0.0905, y0, sin(a0) * 0.110), c + Vector3(cos(a1) * 0.0905, y0, sin(a1) * 0.110), c + Vector3(cos(a1) * 0.0915, y0 + 0.012, sin(a1) * 0.111), c + Vector3(cos(a0) * 0.0915, y0 + 0.012, sin(a0) * 0.111), c, pc)
			# the peak
			lp.mat = LP.PLASTIC if police else LP.CLOTH
			var top := []
			var tc := []
			for j in 5:
				var row := PackedVector3Array()
				var cr := PackedColorArray()
				for i in 11:
					var a := lerpf(-1.05, 1.05, i / 10.0)
					var r := 0.092 + (0.062 * cos(a * 1.2)) * j / 4.0
					row.append(c + Vector3(sin(a) * r * 0.95, 0.050 - j * 0.004 - absf(a) * absf(a) * 0.012, -cos(a) * (r + 0.012)))
					cr.append(Color("15181c") if police else col.darkened(0.15))
				top.append(row)
				tc.append(cr)
			lp.sheet(top, tc, false)
			var under := []
			for row in top:
				var q := (row as PackedVector3Array).duplicate()
				q.reverse()
				for i in q.size():
					q[i].y -= 0.003
				under.append(q)
			lp.sheet(under, tc, false)
			_fix_under(lp, under)
		"hard":
			lp.mat = LP.PLASTIC
			var y := Color("d9d4c4")
			lp.tube(Transform3D(Basis(Vector3.RIGHT, 0.08), c), [[0.042, 0.108, 0.140, 0, -0.012], [0.050, 0.104, 0.130, 0, -0.008], [0.058, 0.096, 0.114], [0.10, 0.092, 0.110], [0.145, 0.060, 0.075], [0.156, 0.001, 0.001]], 22, 14, y)
			lp.box(c + Vector3(0, 0.146, 0.012), Vector3(0.022, 0.02, 0.15), y.darkened(0.08), Basis(Vector3.RIGHT, 0.08))

## Open sheets guess which side is out; an underside has to face down.
static func _fix_under(lp: LP, under: Array) -> void:
	var count: int = (under.size() - 1) * (under[0].size() - 1) * 6
	var first := lp.v.size() - count
	if lp.n[first].y > 0.0:
		for i in range(first, lp.v.size(), 3):
			var keep := lp.v[i + 1]
			lp.v[i + 1] = lp.v[i + 2]
			lp.v[i + 2] = keep
			var ku := lp.uv[i + 1]
			lp.uv[i + 1] = lp.uv[i + 2]
			lp.uv[i + 2] = ku
			for k in 3:
				lp.n[i + k] = -lp.n[i + k]

# --- body ---------------------------------------------------------------

static func _torso(o: Dictionary, variant: int) -> ImporterMesh:
	var lp := LP.new(variant + 1)
	var I := Transform3D.IDENTITY
	var b: float = o.bulk
	var z: bool = o.zombie
	var skin: Color = o.skin
	var col: Color = o.col
	var noise: FastNoiseLite = o.noise
	var top: String = o.top
	var brute: bool = o.kind == "brute"
	var belly: float = o.gut if o.has("gut") else 0.045 if brute else (0.018 if o.get("beard", false) else 0.0)
	# hips
	lp.mat = o.get("leg_cloth", LP.CLOTH)
	lp.tube(I, [[-0.13, 0.05 * b, 0.05 * b], [-0.10, 0.135 * b, 0.100 * b], [0.0, 0.168 * b, 0.118 * b], [0.10, 0.155 * b, 0.110 * b]], 18, 7, o.legs)
	if o.get("belt", false):
		lp.mat = LP.LEATHER
		lp.tube(I, [[0.070, 0.163 * b, 0.119 * b], [0.108, 0.161 * b, 0.117 * b]], 18, 1, Color("2a1d14"))
		lp.mat = LP.METAL
		lp.box(Vector3(0, 0.089, -0.120 * b), Vector3(0.045, 0.036, 0.008), Color("b8ab84"))
	var body := [[0.06, 0.158 * b, 0.112 * b, 0, -belly * 0.4], [0.16, 0.150 * b, 0.112 * b, 0, -belly], [0.28, 0.158 * b, 0.118 * b, 0, -belly * 0.7], [0.40, 0.188 * b, 0.130 * b, 0, -0.008], [0.485, 0.205 * b, 0.118 * b],
		[0.545, 0.150 * b, 0.088 * b, 0, 0.004], [0.580, 0.082 * minf(b, 1.2), 0.070 * minf(b, 1.2), 0, 0.006], [0.592, 0.062 * minf(b, 1.25), 0.062 * minf(b, 1.25), 0, 0.006]]
	if o.has("gut"):          # swollen all round, tight as a drum
		body = [[0.02, 0.165 * b, 0.125 * b, 0, -belly * 0.5], [0.09, 0.205 * b, 0.175 * b, 0, -belly * 0.75], [0.18, 0.222 * b, 0.200 * b, 0, -belly * 0.8], [0.28, 0.215 * b, 0.185 * b, 0, -belly * 0.6], [0.40, 0.205 * b, 0.150 * b, 0, -belly * 0.25], [0.485, 0.212 * b, 0.128 * b],
			[0.545, 0.180 * b, 0.105 * b, 0, 0.004], [0.580, 0.110 * b, 0.080 * b, 0, 0.006], [0.592, 0.062 * 1.25, 0.062 * 1.25, 0, 0.006]]
	var ribs := func(p: Vector3, _u: float, a: float) -> Vector3:
		var f := smoothstep(0.17, 0.24, p.y) * smoothstep(0.44, 0.38, p.y) * absf(cos(a * 1.0))
		return p * Vector3(0.965, 1, 0.965) + Vector3(p.x, 0, p.z).normalized() * sin(p.y * 190.0) * 0.0035 * f
	var bruise := func(p: Vector3, _u: float, _a: float) -> Color:
		return skin.lerp(Color("5b3f45"), clampf(noise.get_noise_3dv(p * 1.3) * 1.4, 0, 0.7))
	lp.mat = LP.SKIN
	lp.tube(I, body, 20, 20, skin, bruise if z else Callable(), ribs)
	if o.get("sac", false):
		# a swollen throat full of goo
		lp.ball(Vector3(0, 0.575, -0.060), Vector3(0.080, 0.068, 0.070), Color("8a9150"), 16, 11)
		lp.mat = LP.EYE
		for i in 9:
			var a := i * 2.4
			lp.ball(Vector3(cos(a) * 0.055, 0.572 + sin(a * 1.3) * 0.042, -0.108 - 0.016 * cos(a)), Vector3.ONE * (0.009 + 0.005 * (i % 3)), Color("a9b552"), 8, 6)
		lp.mat = LP.SKIN
	if o.has("gut"):
		# boils ready to burst
		lp.mat = LP.EYE
		for i in 26:
			var a := i * 2.399
			var y := 0.10 + 0.40 * fposmod(i * 0.37, 1.0)
			var k := 1
			while body[k][0] < y:
				k += 1
			var t: float = (y - body[k - 1][0]) / (body[k][0] - body[k - 1][0])
			var rx: float = lerpf(body[k - 1][1], body[k][1], t)
			var rz: float = lerpf(body[k - 1][2], body[k][2], t)
			var oz: float = lerpf(body[k - 1][4] if body[k - 1].size() > 4 else 0.0, body[k][4] if body[k].size() > 4 else 0.0, t)
			var big := 0.015 + 0.009 * (i % 3)
			lp.ball(Vector3(cos(a) * rx * 1.05, y, sin(a) * rz * 1.05 + oz), Vector3.ONE * big, Color("8f7a55").lerp(o.skin, 0.4), 9, 6)
			lp.ball(Vector3(cos(a) * (rx * 1.05 + big * 0.55), y, sin(a) * (rz * 1.05 + big * 0.55) + oz), Vector3.ONE * big * 0.6, Color("b3b45c"), 8, 5)
		lp.mat = LP.SKIN
	# neck
	lp.tube(I, [[0.55, 0.066 * minf(b, 1.25), 0.064 * minf(b, 1.25), 0, 0.006], [0.60, 0.054 * minf(b, 1.3), 0.057 * minf(b, 1.3), 0, 0.002], [0.70, 0.050 * minf(b, 1.3), 0.055 * minf(b, 1.3), 0, -0.012]], 14, 7, skin,
		(func(p: Vector3, _u: float, a: float) -> Color: return skin.darkened(0.16 * maxf(0.0, sin(a * 7.0)))) if z else Callable())
	# shirt
	lp.mat = o.get("cloth", LP.CLOTH)
	const S := 30
	const R := 28
	var hem := 0.045
	if top in ["hoodie", "jacket"]:
		hem = 0.030
	elif top == "gown":
		hem = -0.34
	var rings := body.duplicate(true)
	if top == "gown":
		rings = [[-0.42, 0.20, 0.165], [-0.20, 0.185, 0.145], [0.0, 0.165, 0.125]] + body.slice(1)
		hem = -0.38
	var fat := 1.055 if top in ["tee", "singlet", "gown", "jersey"] else 1.075
	if top in ["hoodie", "jacket"]:
		fat = 1.13
	var crease := func(p: Vector3, u: float, a: float) -> Vector3:
		var q := Vector3(p.x * fat, p.y, p.z * fat)
		var n := noise.get_noise_3d(p.x * 1.1, p.y * 2.6 + p.x * 1.4, p.z * 1.1)
		var bunch := smoothstep(0.22, 0.08, p.y)
		q += Vector3(p.x, 0, p.z).normalized() * (n * 0.014 + sin(a * 5.0 + p.y * 30.0) * 0.004 * bunch)
		if u < 0.02:
			q.y += noise.get_noise_2d(a * 3.0, 9.0) * (0.06 if z else 0.01)
		return q
	var stain := func(p: Vector3, _u: float, _a: float) -> Color:
		var c := col
		var n := noise.get_noise_3dv(p * 0.8 + Vector3(4, 0, 0))
		c = c.darkened(clampf(0.10 + n * 0.35, 0.0, 0.4) * (1.0 if z else 0.4))
		if top == "hivis":
			if p.y < 0.17 or p.y > 0.47:
				c = Color("23304a").darkened(0.1 + n * 0.2)
			for y in [0.225, 0.375]:
				if absf(p.y - y) < 0.022:
					c = Color("d6d6c8")
		elif top == "police" and p.y > 0.5:
			c = c.darkened(0.25)
		elif top == "jacket" and (absf(p.x) < 0.016 and p.z < 0.0):
			c = Color("2a2c2e")
		if z:
			var front := smoothstep(0.02, -0.06, p.z)
			var spill := _g(p.x, p.y, 0.01 + 0.03 * sin(variant * 2.0), 0.47, 0.055 * b, 0.10) * front
			c = c.lerp(BLOOD, clampf(spill * 1.1 + n * 0.35 * spill, 0, 0.85))
			c = c.lerp(DRIED, smoothstep(0.30, 0.42, noise.get_noise_3dv(p * 0.55 - Vector3(7, 2, 0))) * 0.7)
			c = c.lerp(Color("4a3b2a"), smoothstep(0.16, 0.0, p.y) * 0.45)       # mud
		return c
	var tear := func(j: int, i: int) -> bool:
		var u := float(j) / R
		var a := TAU * i / S
		var y: float = lerpf(rings[0][0], 0.592, u)
		if y > 0.565 and top != "hoodie":
			return true                                  # neckline
		if top in ["tee", "singlet", "gown", "scrubs", "jersey"] and y > 0.50 and sin(a) < -0.80 + (0.0 if top == "scrubs" else 0.12):
			return true
		if top == "singlet" and y > 0.36 and absf(cos(a)) > 0.86:
			return true
		if top == "singlet" and y > 0.44 and absf(cos(a)) > 0.62 or top == "singlet" and y > 0.43 and absf(cos(a)) < 0.30:
			return true
		if z:
			return noise.get_noise_3d(cos(a) * 0.09, y * 0.55, sin(a) * 0.09 + 5.0) > (0.27 if y < 0.5 else 0.40)
		return false
	lp.tube(I, rings, S, R, col, stain, crease, tear)
	_extras(lp, o, b, fat)
	return lp.mesh_with_lods()

## Visor, shell and neck guard. A mesh of its own, so it can be knocked off.
static func _helmet() -> ImporterMesh:
	var lp := LP.new(8)
	var c := Vector3(0, 0.140, 0.010)
	var shell := Color("1d222c")
	lp.mat = LP.PLASTIC
	lp.tube(Transform3D(Basis(Vector3.RIGHT, 0.08), c), [[-0.075, 0.105, 0.118, 0, 0.012], [-0.03, 0.112, 0.128, 0, 0.006], [0.05, 0.113, 0.132], [0.11, 0.092, 0.110], [0.145, 0.05, 0.062], [0.152, 0.001, 0.001]], 24, 16, shell, Callable(), Callable(),
		func(j: int, i: int) -> bool: return j < 9 and sin(TAU * i / 24.0) < -0.42)
	lp.mat = LP.EYE
	var rows := []
	var cols := []
	for j in 7:
		var row := PackedVector3Array()
		var cr := PackedColorArray()
		for i in 15:
			var a := lerpf(-1.25, 1.25, i / 14.0)
			row.append(c + Vector3(sin(a) * 0.122, 0.092 - j * 0.031, -cos(a) * 0.140 + 0.002))
			cr.append(Color("33424c").darkened(0.25 * absf(sin(i * 1.7 + j))))
		rows.append(row)
		cols.append(cr)
	lp.sheet(rows, cols, false)
	lp.mat = LP.PAINT
	lp.box(c + Vector3(0, 0.092, -0.115), Vector3(0.09, 0.022, 0.012), Color("d8d8d2"), Basis(Vector3.RIGHT, 0.5))
	return lp.mesh_with_lods()

static func _extras(lp: LP, o: Dictionary, b: float, fat: float) -> void:
	if o.get("riot", false):
		var black := Color("16191f")
		lp.mat = LP.PLASTIC
		for s in [-1.0, 1.0]:                   # vest, front and back
			for i in 5:
				var y := 0.18 + i * 0.072
				var wide: float = [0.27, 0.29, 0.32, 0.34, 0.26][i]
				lp.slab(Vector3(0, y, 0.152 * s * b), Vector3(wide * b, 0.076, 0.045), black.lightened(0.03 * (i % 2)), 0.014)
			lp.ball(Vector3(0.205 * s * b, 0.515, 0.0), Vector3(0.075, 0.055, 0.085), black, 12, 8)
		lp.mat = LP.PAINT
		lp.box(Vector3(0, 0.42, -0.177 * b), Vector3(0.20, 0.05, 0.004), Color("d8d8d2"))
		lp.mat = LP.CLOTH
		for i in 3:
			lp.slab(Vector3(-0.10 + i * 0.10, 0.20, -0.185 * b), Vector3(0.075, 0.09, 0.03), Color("20242e"), 0.01)
	var col: Color = o.col
	var front := func(x: float, y: float, off := 0.0) -> Vector3:
		var ry := lerpf(0.112, 0.130, smoothstep(0.16, 0.40, y)) * lerpf(1.0, 0.72, smoothstep(0.44, 0.56, y))
		var rx := lerpf(0.152, 0.195, smoothstep(0.2, 0.42, y))
		return Vector3(x, y, -sqrt(maxf(0.05, 1.0 - pow(x / (rx * b), 2.0))) * ry * b * fat - 0.010 - off)
	var top: String = o.top
	if top in ["shirt", "police", "long"]:
		lp.mat = LP.PLASTIC
		for i in 6:
			lp.ball(front.call(0.0, 0.13 + i * 0.066), Vector3(0.0055, 0.0055, 0.003), Color("d8d2c0"), 7, 4)
	if top in ["shirt", "police", "long", "jersey"]:
		lp.mat = o.get("cloth", LP.CLOTH)
		for s in [-1.0, 1.0]:
			lp.box(Vector3(0.037 * s, 0.578, -0.060 * minf(b, 1.2)), Vector3(0.062, 0.034, 0.012), col.lightened(0.08), Basis(Vector3.BACK, -0.55 * s) * Basis(Vector3.RIGHT, 0.5))
	if o.has("tie"):
		lp.mat = LP.CLOTH
		var t: Color = o.tie
		lp.box(front.call(0.0, 0.552, -0.004), Vector3(0.030, 0.034, 0.018), t)
		for i in 6:
			var y := 0.52 - i * 0.055
			lp.box(front.call(sin(i * 0.9) * 0.012, y, 0.006), Vector3(0.026 + i * 0.004, 0.060, 0.007), t.darkened(0.08 * (i % 2)), Basis(Vector3.BACK, sin(i * 1.3) * 0.12))
	if top == "police":
		lp.mat = LP.METAL
		lp.ball(front.call(0.075, 0.43), Vector3(0.018, 0.022, 0.004), Color("c9b46a"), 8, 5)
		lp.mat = LP.CLOTH
		lp.box(front.call(-0.075, 0.425), Vector3(0.075, 0.018, 0.006), Color("1c2433"))
		lp.mat = LP.LEATHER
		for x in [-0.15, 0.15]:
			lp.box(Vector3(x * b, 0.05, -0.02), Vector3(0.05, 0.10, 0.07), Color("17181a"))
		lp.mat = LP.PLASTIC
		lp.box(front.call(-0.115, 0.50, 0.012), Vector3(0.035, 0.06, 0.025), Color("17181a"))
	if o.has("apron"):
		lp.mat = LP.CLOTH
		for i in 8:
			var y := 0.44 - i * 0.075
			lp.box(front.call(0.0, maxf(y, 0.12), 0.012 + maxf(0.0, 0.12 - y) * 0.05) * Vector3(1, 0, 1) + Vector3(0, y, 0), Vector3(0.18 + minf(i, 3) * 0.035, 0.080, 0.008), (o.apron as Color).darkened(lp.rng.randf() * 0.15))
	if o.get("braces", false):
		lp.mat = LP.LEATHER
		for s in [-1.0, 1.0]:
			for i in 8:
				var y := 0.12 + i * 0.053
				lp.box(front.call((0.085 - i * 0.002) * s * b, y, 0.002), Vector3(0.028, 0.058, 0.006), Color("5a2a22"))
	if top == "hoodie":
		lp.mat = LP.CLOTH
		lp.tube(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0.555, 0.075)), [[-0.02, 0.05, 0.03], [0.0, 0.115, 0.055], [0.04, 0.12, 0.062], [0.07, 0.085, 0.045], [0.06, 0.03, 0.02]], 16, 10, col.darkened(0.08))
		for s in [-1.0, 1.0]:
			lp.rod(front.call(0.028 * s, 0.555, -0.01), front.call(0.032 * s, 0.40, 0.004), 0.003, 0.003, Color("c9c4b4"), 5)
		lp.box(front.call(0.0, 0.17, 0.004), Vector3(0.19, 0.11, 0.012), col.darkened(0.12))
	if top == "jacket":
		lp.mat = LP.CLOTH
		lp.tube(Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 0.556, 0.004)), [[0.0, 0.088, 0.082], [0.05, 0.078, 0.078], [0.052, 0.072, 0.072]], 16, 4, col.darkened(0.22))
		for s in [-1.0, 1.0]:
			lp.box(front.call(0.090 * s, 0.40, 0.012), Vector3(0.080, 0.075, 0.014), col.darkened(0.12))
			lp.box(front.call(0.090 * s, 0.445, 0.016), Vector3(0.084, 0.022, 0.016), col.darkened(0.2))
	if o.get("pack", false):
		var canvas := Color("565b3e")
		lp.mat = LP.LEATHER
		lp.tube(Transform3D(Basis(), Vector3(0, 0, 0.215)), [[0.10, 0.10, 0.05], [0.12, 0.145, 0.078], [0.30, 0.150, 0.085], [0.47, 0.140, 0.075], [0.52, 0.09, 0.045], [0.525, 0.001, 0.001]], 18, 14, canvas)
		lp.tube(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0.17, 0.565, 0.20)), [[0.0, 0.001, 0.001], [0.004, 0.05, 0.05], [0.336, 0.05, 0.05], [0.34, 0.001, 0.001]], 14, 9, Color("7a5a3a"))
		lp.box(Vector3(0, 0.24, 0.300), Vector3(0.19, 0.17, 0.045), canvas.darkened(0.12))
		lp.box(Vector3(0, 0.325, 0.306), Vector3(0.20, 0.05, 0.05), canvas.darkened(0.2))
		lp.mat = LP.METAL
		lp.rod(Vector3(-0.165, 0.18, 0.21), Vector3(-0.165, 0.36, 0.21), 0.032, 0.032, Color("7e8f8f"), 12)
		lp.mat = LP.LEATHER
		for s in [-1.0, 1.0]:
			for i in 7:
				lp.box(front.call(0.115 * s, 0.22 + i * 0.05, 0.018), Vector3(0.036, 0.054, 0.010), canvas.darkened(0.25))

static func _arm(o: Dictionary, variant: int, s: int) -> ImporterMesh:
	var lp := LP.new(variant + 20 + s)
	var b: float = o.bulk
	var noise: FastNoiseLite = o.noise
	var skin: Color = o.skin
	var I := Transform3D.IDENTITY
	var rings := [[-0.335, 0.012 * b, 0.012 * b], [-0.305, 0.036 * b, 0.038 * b], [-0.27, 0.040 * b, 0.043 * b], [-0.14, 0.049 * b, 0.053 * b], [-0.02, 0.055 * b, 0.062 * b], [0.03, 0.044 * b, 0.052 * b], [0.055, 0.015 * b, 0.018 * b]]
	lp.mat = LP.SKIN
	lp.tube(I, rings, 12, 12, skin, func(p: Vector3, _u: float, _a: float) -> Color: return skin.lerp(Color("5b3f45"), clampf(noise.get_noise_3dv(p * 1.5 + Vector3(s * 9, 0, 0)) * 1.4, 0, 0.6) if o.zombie else 0.0))
	var top: String = o.top
	if top == "singlet":
		return lp.mesh_with_lods()
	var cut := -0.40
	if top in ["tee", "scrubs", "jersey", "gown", "police"]:
		cut = -0.17
	_sleeve(lp, o, rings, cut, s, 1.0)
	if o.get("riot", false):
		lp.mat = LP.PLASTIC
		lp.tube(I, [[-0.31, 0.056 * b, 0.060 * b], [-0.27, 0.066 * b, 0.070 * b], [-0.22, 0.060 * b, 0.064 * b]], 14, 5, Color("16191f"))
	return lp.mesh_with_lods()

## A loose tube of cloth over a limb, frayed and holed on the dead.
static func _sleeve(lp: LP, o: Dictionary, rings: Array, cut: float, s: int, loose: float, col := Color(0, 0, 0, 0), cloth := -1) -> void:
	var noise: FastNoiseLite = o.noise
	var base: Color = o.col if col.a == 0.0 else col
	if o.top == "hivis" and col.a == 0.0 and s >= 0:
		base = Color("23304a")
	lp.mat = o.get("cloth", LP.CLOTH) if cloth < 0 else cloth
	var grow := (0.010 if o.top in ["tee", "scrubs", "gown", "police", "shirt", "long"] else 0.013) * loose
	var z: bool = o.zombie
	const N := 16
	const M := 14
	var y0: float = rings[0][0]
	var y1: float = rings[-1][0]
	lp.tube(Transform3D.IDENTITY, rings, N, M, base,
		func(p: Vector3, _u: float, _a: float) -> Color:
			var n := noise.get_noise_3dv(p * 0.9 + Vector3(s * 5, 0, 3))
			var c := base.darkened(clampf(0.10 + n * 0.35, 0.0, 0.4) * (1.0 if z else 0.4))
			return c.lerp(DRIED, smoothstep(0.32, 0.45, n) * 0.6) if z else c,
		func(p: Vector3, _u: float, a: float) -> Vector3:
			var n := noise.get_noise_3d(p.x, p.y * 3.2 + sin(a) * 0.15, p.z + s * 3.0)
			return p + Vector3(p.x, 0, p.z).normalized() * (grow + n * 0.010 * loose) if Vector2(p.x, p.z).length() > 0.002 else p,
		func(j: int, i: int) -> bool:
			var y := lerpf(y0, y1, float(j) / M)
			var ragged := noise.get_noise_2d(i * 0.13 + s * 4.0, 20.0) * (0.10 if z else 0.0)
			if y < cut + ragged - 0.01:
				return true
			return z and noise.get_noise_3d(cos(TAU * i / N) * 0.045 + s * 2.0, y * 0.55, sin(TAU * i / N) * 0.045) > 0.30)

static func _fore(o: Dictionary, variant: int, s: int) -> ImporterMesh:
	var lp := LP.new(variant + 30 + s)
	var b: float = o.bulk
	var skin: Color = o.skin
	var z: bool = o.zombie
	var noise: FastNoiseLite = o.noise
	var wound := z and s == variant % 2
	var rings := [[-0.262, 0.023 * b, 0.029 * b], [-0.22, 0.026 * b, 0.032 * b], [-0.10, 0.037 * b, 0.041 * b], [-0.02, 0.040 * b, 0.042 * b], [0.03, 0.036 * b, 0.038 * b], [0.045, 0.012 * b, 0.012 * b]]
	lp.mat = LP.SKIN
	lp.tube(Transform3D.IDENTITY, rings, 12, 12, skin,
		func(p: Vector3, _u: float, a: float) -> Color:
			var c := skin.lerp(Color("5b3f45"), clampf(noise.get_noise_3dv(p * 1.5 + Vector3(s * 9 + 3, 0, 0)) * 1.4, 0, 0.6) if z else 0.0)
			if wound:
				c = c.lerp(Color("5e1a16"), smoothstep(0.3, 0.7, _g(sin(a * 0.5), p.y, 0.8, -0.13, 0.30, 0.045)))
			if z:
				c = c.lerp(BLOOD, smoothstep(-0.20, -0.27, p.y) * 0.45)
			return c,
		func(p: Vector3, _u: float, a: float) -> Vector3:
			return p * (1.0 - 0.18 * _g(sin(a * 0.5), p.y, 0.8, -0.13, 0.30, 0.045)) + Vector3(0, p.y * 0.18 * _g(sin(a * 0.5), p.y, 0.8, -0.13, 0.30, 0.045), 0) if wound else p)
	hand(lp, Transform3D(Basis(), Vector3(0, -0.262, 0)), skin, 1.0 if s else -1.0, 0.55 if z else 0.8, minf(b, 1.35), z)
	var top: String = o.top
	if top in ["long", "shirt", "hoodie", "hivis", "jacket"]:
		_sleeve(lp, o, rings, -0.235 if not wound else -0.06, s, 0.9)
	elif top == "police":
		lp.mat = LP.METAL
		lp.tube(Transform3D.IDENTITY, [[-0.245, 0.030, 0.035], [-0.222, 0.031, 0.036]], 12, 1, Color("8d8f8c"))
	return lp.mesh_with_lods()

## A hand hanging from the wrist, palm facing in. side: which way the thumb goes round. curl: 0 flat, 1.5 fist.
static func hand(lp: LP, t: Transform3D, skin: Color, side: float, curl: float, size := 1.0, claws := false) -> void:
	lp.mat = LP.SKIN
	var tip_col := skin.lerp(Color("8a4a44"), 0.25) if not claws else skin.darkened(0.35)
	var T := t * Transform3D(Basis().scaled(Vector3.ONE * size), Vector3.ZERO)
	lp.tube(T, [[0.012, 0.022, 0.028], [-0.02, 0.019, 0.034], [-0.055, 0.017, 0.042], [-0.085, 0.015, 0.041], [-0.098, 0.008, 0.034]], 12, 8, skin)
	for f in 4:
		var z := -0.030 + f * 0.0195
		var long: float = [0.040, 0.045, 0.042, 0.034][f]
		var at := Vector3(0, -0.088, z)
		var bend := curl * (0.75 + 0.12 * f)
		var dir := Vector3(0, -1, (z - 0.0) * 1.2).normalized()
		for k in 3:
			var turn := Basis(Vector3.BACK, bend * (k + 0.4) * -side * 0.62)
			var next: Vector3 = at + turn * dir * long * [1.0, 0.72, 0.55][k]
			var r: float = [0.0098, 0.0088, 0.0078][k]
			lp.ball(T * at, Vector3.ONE * r * 1.04 * size, skin.darkened(0.06), 7, 5)
			lp.rod(T * at, T * next, r * size, r * 0.92 * size, skin if k < 2 else tip_col, 7)
			at = next
		lp.ball(T * at, Vector3.ONE * 0.0074 * size, tip_col, 7, 5)
		if claws:
			lp.mat = LP.ENAMEL
			lp.box(T * (at + Vector3(0, -0.003, 0)), Vector3(0.004, 0.014, 0.009) * size, Color("4a4334"), T.basis.orthonormalized())
			lp.mat = LP.SKIN
	var th := Vector3(-0.004 * side, -0.022, -0.034)
	var knee := th + Vector3(-0.012 * side * curl, -0.034, -0.020)
	var tip := knee + Vector3(-0.016 * side * curl, -0.032, -0.002)
	lp.ball(T * th, Vector3.ONE * 0.013 * size, skin, 8, 5)
	lp.rod(T * th, T * knee, 0.0125 * size, 0.0105 * size, skin, 8)
	lp.ball(T * knee, Vector3.ONE * 0.0108 * size, skin.darkened(0.06), 8, 5)
	lp.rod(T * knee, T * tip, 0.0105 * size, 0.0090 * size, tip_col, 8)
	lp.ball(T * tip, Vector3.ONE * 0.0092 * size, tip_col, 8, 5)

static func _leg(o: Dictionary, variant: int, s: int) -> ImporterMesh:
	var lp := LP.new(variant + 40 + s)
	var b: float = o.bulk
	var rings := [[-0.445, 0.044 * b, 0.050 * b], [-0.40, 0.050 * b, 0.058 * b], [-0.22, 0.063 * b, 0.072 * b], [-0.04, 0.078 * b, 0.088 * b], [0.04, 0.074 * b, 0.084 * b], [0.075, 0.03 * b, 0.035 * b]]
	var skin: Color = o.skin
	lp.mat = LP.SKIN
	lp.tube(Transform3D.IDENTITY, rings, 12, 10, skin.darkened(0.08))
	if o.top == "gown":
		return lp.mesh_with_lods()
	_sleeve(lp, o, rings, -0.33 if o.get("shorts", false) else -0.46, s - 6, 1.25, o.legs, o.get("leg_cloth", LP.CLOTH))
	return lp.mesh_with_lods()

static func _shin(o: Dictionary, variant: int, s: int) -> ImporterMesh:
	var lp := LP.new(variant + 50 + s)
	var b: float = o.bulk
	var z: bool = o.zombie
	var skin: Color = o.skin
	var rings := [[-0.42, 0.034 * b, 0.040 * b], [-0.36, 0.035 * b, 0.042 * b], [-0.16, 0.049 * b, 0.060 * b, 0, 0.010], [-0.02, 0.046 * b, 0.052 * b], [0.03, 0.040 * b, 0.046 * b], [0.045, 0.012 * b, 0.012 * b]]
	lp.mat = LP.SKIN
	if o.get("dragged", false) and s == variant % 2:
		# this one has lost a foot: a ragged end and a trailing trouser leg
		lp.tube(Transform3D.IDENTITY, [[-0.17, 0.004, 0.004], [-0.15, 0.030 * b, 0.034 * b], [-0.10, 0.045 * b, 0.052 * b], [-0.02, 0.046 * b, 0.052 * b], [0.03, 0.040 * b, 0.046 * b], [0.045, 0.012 * b, 0.012 * b]], 12, 10, skin.darkened(0.08),
			func(p: Vector3, _u: float, _a: float) -> Color: return skin.darkened(0.08).lerp(BLOOD, smoothstep(-0.09, -0.14, p.y)))
		_sleeve(lp, o, rings, -0.20, s - 9, 1.15, o.legs, o.get("leg_cloth", LP.CLOTH))
		return lp.mesh_with_lods()
	lp.tube(Transform3D.IDENTITY, rings, 12, 12, skin.darkened(0.08))
	var torn := z and s != variant % 2
	if not o.get("shorts", false) and o.top != "gown":
		_sleeve(lp, o, rings, -0.43 if not torn else -0.20, s - 9, 1.15, o.legs, o.get("leg_cloth", LP.CLOTH))
	if o.get("riot", false):
		lp.mat = LP.PLASTIC
		lp.tube(Transform3D.IDENTITY, [[-0.34, 0.052 * b, 0.058 * b], [-0.18, 0.062 * b, 0.072 * b], [0.0, 0.066 * b, 0.072 * b], [0.045, 0.045 * b, 0.05 * b]], 14, 8, Color("16191f"))
	# foot: rings running from heel to toe
	var bare: bool = o.get("barefoot", false) or (z and variant % 7 == 5 and s == 0)
	var fb := minf(b, 1.25)
	var along := Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, -0.465, 0.0))      # local y runs towards the toes
	var shoe: Color = o.get("boots", Color("2b221c"))
	if bare:
		lp.tube(along, [[-0.072, 0.012, 0.012, 0, 0.004], [-0.055, 0.028 * fb, 0.030, 0, 0.006], [0.0, 0.033 * fb, 0.040, 0, 0.018], [0.09, 0.040 * fb, 0.022, 0, 0.0], [0.15, 0.040 * fb, 0.013, 0, -0.008], [0.172, 0.018, 0.006, 0, -0.010]], 12, 14, skin.darkened(0.15))
		return lp.mesh_with_lods()
	var sock := Color("b8b2a2") if o.get("shorts", false) else shoe
	lp.mat = LP.CLOTH if o.get("shorts", false) else LP.LEATHER
	lp.tube(Transform3D.IDENTITY, [[-0.46, 0.042 * fb, 0.050 * fb], [-0.40, 0.043 * fb, 0.050 * fb], [-0.325, 0.045 * fb, 0.052 * fb], [-0.320, 0.036 * fb, 0.042 * fb]], 12, 6, sock)
	lp.mat = LP.LEATHER
	lp.tube(along, [[-0.085, 0.010, 0.010, 0, 0.0], [-0.078, 0.036 * fb, 0.034, 0, 0.006], [-0.02, 0.041 * fb, 0.046, 0, 0.022], [0.05, 0.043 * fb, 0.040, 0, 0.012], [0.11, 0.050 * fb, 0.030, 0, 0.0], [0.17, 0.046 * fb, 0.025, 0, -0.004], [0.195, 0.020, 0.012, 0, -0.008]], 14, 16, shoe)
	lp.mat = LP.RUBBER
	lp.tube(Transform3D(Basis(), Vector3(0, -0.492, -0.055)), [[-0.010, 0.050 * fb, 0.142], [-0.008, 0.054 * fb, 0.147], [0.010, 0.053 * fb, 0.146], [0.012, 0.046 * fb, 0.140]], 18, 4, Color("191614") if shoe.v < 0.6 else Color("d5d1c6"))
	lp.mat = LP.CLOTH
	for i in 4:
		lp.box(Vector3(0, -0.430 - i * 0.006, -0.062 - i * 0.020), Vector3(0.050 * fb, 0.005, 0.007), Color("8f8878"), Basis(Vector3.RIGHT, 0.3))
	return lp.mesh_with_lods()
