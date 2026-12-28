class_name TownMap
extends Node3D
## The one demo map: a made-up country town. Built from a fixed seed, so every
## player's PC makes exactly the same town and nothing needs sending over.

const L_SOLID := 1 | 32
var rng := RandomNumberGenerator.new()
var solid: Array[Rect2] = []          # areas zombies must walk around
var keep_clear: Array[Rect2] = []     # no trees or grass here
var containers := []                  # {pos, yaw, kind, look}
var harvest := []                     # {pos, yaw, kind, look}
var spawn_point := Vector3(9, 0.1, 19)
var windmill: Node3D
var _colliders: StaticBody3D

func build() -> void:
	rng.seed = 1207
	_colliders = StaticBody3D.new()
	_colliders.collision_layer = L_SOLID
	_colliders.collision_mask = 0
	add_child(_colliders)
	_ground()
	_roads()
	_buildings()
	_props()
	_trees()
	_grass()

func _rect(x0: float, z0: float, x1: float, z1: float) -> Rect2:
	return Rect2(minf(x0, x1), minf(z0, z1), absf(x1 - x0), absf(z1 - z0))

func _ground() -> void:
	var g := StaticBody3D.new()
	g.collision_layer = 1
	g.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	g.add_child(cs)
	for i in 4:
		var e := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(Data.MAP_HALF * 2 + 4, 30, 2)
		e.shape = bs
		e.rotation.y = i * PI / 2
		e.position = Vector3(0, 15, -Data.MAP_HALF - 1).rotated(Vector3.UP, i * PI / 2)
		g.add_child(e)
	add_child(g)
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.018
	var lp := LP.new(3)
	lp.jitter = 0.035
	var step := 7.0
	var cnt := 40
	var hgt := func(x: float, z: float) -> float:
		var d := maxf(absf(x), absf(z)) - 108.0
		if d <= 0.0:
			return 0.0
		return d * 0.10 + maxf(0.0, noise.get_noise_2d(x * 0.55, z * 0.55) + 0.3) * minf(d, 90.0) * 0.42
	for ix in range(-cnt, cnt):
		for iz in range(-cnt, cnt):
			var x := ix * step
			var z := iz * step
			var a := Vector3(x, hgt.call(x, z), z)
			var b := Vector3(x + step, hgt.call(x + step, z), z)
			var c := Vector3(x + step, hgt.call(x + step, z + step), z + step)
			var d := Vector3(x, hgt.call(x, z + step), z + step)
			var k := clampf(noise.get_noise_2d(x * 2.0, z * 2.0) * 1.3 + 0.5, 0.0, 1.0)
			var col := Color("8a5636").lerp(Color("8b8350"), k)
			if maxf(absf(x), absf(z)) > 112.0:
				col = col.lerp(Color("6f7048"), 0.6)
			lp.tri(a, b, c, col)
			lp.tri(a, c, d, col)
	add_child(lp.node())

func _roads() -> void:
	var lp := LP.new(4)
	lp.jitter = 0.02
	var asphalt := Color("4a4a4c")
	for i in range(-18, 18):
		lp.box(Vector3(i * 6 + 3, 0.0, 0), Vector3(6, 0.05, 8), asphalt)
		if absi(i) > 1 or i == 1:
			lp.box(Vector3(i * 6 + 3, 0.02, 0), Vector3(2.4, 0.03, 0.16), Color("c9c3a8"))
		if absf(i * 6 + 3) > 5:
			lp.box(Vector3(0, 0.0, i * 6 + 3), Vector3(7, 0.05, 6), asphalt)
			lp.box(Vector3(0, 0.02, i * 6 + 3), Vector3(0.16, 0.03, 2.4), Color("c9c3a8"))
		for s in [-1.0, 1.0]:
			if absf(i * 6 + 3) > 5:
				lp.box(Vector3(i * 6 + 3, 0.0, 4.9 * s), Vector3(6, 0.09, 1.6), Color("9b958a"))
	add_child(lp.node())
	keep_clear.append(_rect(-110, -7, 110, 7))
	keep_clear.append(_rect(-5, -110, 5, 110))

## sides: n (back, low z), s (high z), w, e. One letter per 3 m: W wall, D doorway, N window
func _house(ox: float, oz: float, w: int, d: int, sides: Dictionary, wall: Color, roof: Color, opts := {}) -> void:
	var lp := LP.new(int(ox * 7 + oz * 13) + 999)
	var trim: Color = opts.get("trim", Color("e4ddcc"))
	var types := {"W": "wall", "D": "door", "N": "window"}
	var o := Vector3(ox, 0, oz)
	var W := w * 3.0
	var D := d * 3.0
	var edges := []
	for i in w:
		edges.append([Vector3(i * 3, 0, 0), 0, sides.n[i]])
		edges.append([Vector3(i * 3, 0, D), 0, sides.s[i]])
	for i in d:
		edges.append([Vector3(0, 0, i * 3), 1, sides.w[i]])
		edges.append([Vector3(W, 0, i * 3), 1, sides.e[i]])
	for e in opts.get("inner", []):
		edges.append([Vector3(e[0] * 3, 0, e[1] * 3), e[2], e[3]])
	for e in edges:
		var type: String = types[e[2]]
		var t := BuildKit.edge_xform(o + e[0], e[1])
		BuildKit.draw_wall(lp, t, type, wall, trim)
		for b in BuildKit.wall_boxes(type):
			BuildKit.add_box_shape(_colliders, t, b[0], b[1])
		var from: Vector3 = o + e[0]
		var to: Vector3 = t * Vector3(3, 0, 0)
		var dir := (to - from) / 3.0
		if type == "door":
			for q in [[0.0, 0.7], [2.3, 3.0]]:
				var a: Vector3 = from + dir * q[0]
				var b2: Vector3 = from + dir * q[1]
				solid.append(_rect(a.x, a.z, b2.x, b2.z).grow(0.05))
		else:
			solid.append(_rect(from.x, from.z, to.x, to.z).grow(0.05))
	# floor, ceiling and corner posts
	lp.box(o + Vector3(W / 2, 0.03, D / 2), Vector3(W, 0.08, D), opts.get("floor", Color("7b6148")))
	lp.box(o + Vector3(W / 2, 3.03, D / 2), Vector3(W, 0.06, D), Color("cfc8b8"))
	BuildKit.add_box_shape(_colliders, Transform3D(), o + Vector3(W / 2, 3.05, D / 2), Vector3(W, 0.1, D))
	BuildKit.add_box_shape(_colliders, Transform3D(), o + Vector3(W / 2, 0.02, D / 2), Vector3(W, 0.1, D))
	for x in [0.0, W]:
		for z in [0.0, D]:
			lp.box(o + Vector3(x, 1.5, z), Vector3(0.28, 3.05, 0.28), trim)
	# corrugated gable roof, ridge along the longer side
	var along_x := W >= D
	var half := (D if along_x else W) / 2 + 0.5
	var length := (W if along_x else D) + 1.0
	var rise := half * 0.42
	var rb := Basis() if along_x else Basis(Vector3.UP, PI / 2)
	var mid := o + Vector3(W / 2, 3.06, D / 2)
	var strips := int(length / 0.5)
	for s in [-1.0, 1.0]:
		for i in strips:
			var x0 := -length / 2 + i * length / strips
			var x1 := x0 + length / strips
			var lift := 0.03 if i % 2 == 0 else 0.0
			var col := roof.darkened(0.06) if i % 2 == 0 else roof
			if lp.rng.randf() < 0.1:
				col = col.lerp(Color("8c4a2a"), 0.5)
			var p := [Vector3(x0, lift, half * s), Vector3(x1, lift, half * s), Vector3(x1, rise + lift, 0), Vector3(x0, rise + lift, 0)]
			for k in 4:
				p[k] = mid + rb * p[k]
			lp.quad_out(p[0], p[1], p[2], p[3], mid + Vector3(0, -5, 0), col)
			lp.quad_out(p[0], p[1], p[2], p[3], mid + Vector3(0, 50, 0), col.darkened(0.35))
	for s in [-1.0, 1.0]:
		var gx: float = (length / 2 - 0.5) * s
		var a := mid + rb * Vector3(gx, 0, half - 0.4)
		var b := mid + rb * Vector3(gx, 0, -half + 0.4)
		var c := mid + rb * Vector3(gx, rise * 0.93, 0)
		lp.tri(a, b, c, wall.darkened(0.08))
		lp.tri(a, c, b, wall.darkened(0.08))
	var hull := CollisionShape3D.new()
	var cp := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for x in [-length / 2, length / 2]:
		pts.append_array([mid + rb * Vector3(x, 0, half), mid + rb * Vector3(x, 0, -half), mid + rb * Vector3(x, rise, 0)])
	cp.points = pts
	hull.shape = cp
	_colliders.add_child(hull)
	# veranda
	if opts.has("veranda"):
		var vz: float = D + 1.25 if opts.veranda == "s" else -1.25
		var tilt := Basis(Vector3.RIGHT, 0.14 if opts.veranda == "s" else -0.14)
		lp.box(o + Vector3(W / 2, 2.72, vz), Vector3(W, 0.07, 2.7), roof.lightened(0.05), tilt)
		BuildKit.add_box_shape(_colliders, Transform3D(tilt, o + Vector3(W / 2, 2.72, vz)), Vector3.ZERO, Vector3(W, 0.1, 2.7))
		var pz := D + 2.4 if opts.veranda == "s" else -2.4
		for i in w + 1:
			var at := o + Vector3(clampf(i * 3.0, 0.1, W - 0.1), 1.25, pz)
			lp.box(at, Vector3(0.13, 2.5, 0.13), trim)
			BuildKit.add_box_shape(_colliders, Transform3D(), at, Vector3(0.13, 2.5, 0.13))
		lp.box(o + Vector3(W / 2, 0.02, vz), Vector3(W, 0.07, 2.5), Color("8b7355"))
	add_child(lp.node())
	keep_clear.append(_rect(ox, oz, ox + W, oz + D).grow(3.5))

func _put(kind: String, look: String, x: float, z: float, yaw := 0.0) -> void:
	containers.append({"pos": Vector3(x, 0.07, z), "yaw": deg_to_rad(yaw), "kind": kind, "look": look})

func _buildings() -> void:
	var cream := Color("cdbf9d")
	var tin := Color("8f9a9b")
	# --- south side of the main road (doors face the road, at low z)
	_house(-27, 12, 4, 3, {"n": "NDWN", "s": "NWND", "w": "WNW", "e": "WNW"}, cream, Color("9a4b35"),
		{"veranda": "n", "inner": [[2, 0, 1, "W"], [2, 1, 1, "D"], [2, 2, 1, "W"]]})
	_put("kitchen", "fridge", -26.3, 20.3, 180); _put("kitchen", "cupboard", -23.4, 20.4, 180); _put("bedroom", "drawers", -15.7, 13.6, -90)
	_bed(-17.0, 19.4); _table(-24.3, 15.6)
	_house(-51, 12, 4, 3, {"n": "NWDN", "s": "WDWN", "w": "NWW", "e": "WNW"}, Color("8fa79a"), tin,
		{"veranda": "n", "inner": [[2, 0, 1, "D"], [2, 1, 1, "W"], [2, 2, 1, "W"]]})
	_put("bedroom", "drawers", -50.4, 13.6, 90); _put("kitchen", "cupboard", -41.0, 20.4, 180); _put("tools", "toolbox", -44.2, 20.2, 180)
	_bed(-49.6, 19.4); _table(-42, 16.5)
	_house(33, 12, 3, 3, {"n": "NDN", "s": "WNW", "w": "WNW", "e": "WDW"}, Color("b98f7a"), Color("5f6f63"), {"veranda": "n"})
	_put("kitchen", "fridge", 41.2, 13.0, -90); _put("bedroom", "drawers", 33.6, 19.6, 90); _table(37.5, 17.5)
	# --- north side of the main road (doors face the road, at high z)
	# servo
	_house(-36, -24, 4, 3, {"s": "NDNN", "n": "WWDW", "w": "WWW", "e": "WNW"}, Color("d8d4c6"), Color("a83b2c"), {"trim": Color("a83b2c"), "floor": Color("8a8a85")})
	_put("shop", "fridge", -35.2, -22.8, 90); _put("shop", "shelf", -31.0, -20.5, 0); _put("shop", "shelf", -28.5, -20.5, 0); _put("tools", "toolbox", -25.0, -22.9, 0)
	_canopy(-30, -9.6)
	# general store
	_house(9, -24, 5, 4, {"s": "NNDNN", "n": "WDWWW", "w": "WWNW", "e": "WNWW"}, Color("a86f4c"), tin, {"veranda": "s", "trim": Color("3f5b4d")})
	for x in [12.5, 17.0]:
		_put("shop", "shelf", x, -17.5, 90)
	_put("shop", "fridge", 23.1, -22.8, -90); _put("electronics", "crate", 10.2, -23.1, 0); _put("bedroom", "crate", 20.8, -15.0, 40)
	# police station
	_house(36, -24, 4, 3, {"s": "NDWN", "n": "WWWN", "w": "WNW", "e": "WNW"}, Color("9fb0bd"), Color("38506b"),
		{"trim": Color("2f4a72"), "inner": [[2, 0, 1, "W"], [2, 1, 1, "D"], [2, 2, 1, "W"]]})
	_put("police", "locker", 47.2, -22.9, -90); _put("crate", "crate", 43.2, -23.0, 0); _table(38.4, -20.0)
	# mechanic's shed
	_house(-66, -30, 4, 4, {"s": "WDDW", "n": "WNNW", "w": "WWWW", "e": "WNWD"}, Color("7d8a8c"), Color("6d4a3a"), {"trim": Color("4b4f50"), "floor": Color("77736b")})
	_put("tools", "toolbox", -65.0, -28.9, 0); _put("tools", "shelf", -62.0, -29.3, 0); _put("electronics", "crate", -55.2, -28.8, 0)
	# farmhouse and barn in the south
	_house(18, 63, 4, 3, {"n": "NDWN", "s": "NWDN", "w": "WNW", "e": "WNW"}, Color("c9c2b2"), Color("7e4638"),
		{"veranda": "n", "inner": [[2, 0, 1, "W"], [2, 1, 1, "D"], [2, 2, 1, "W"]]})
	_put("kitchen", "fridge", 18.8, 71.2, 180); _put("bedroom", "drawers", 29.3, 64.6, -90); _bed(28.0, 70.4); _table(21.4, 67)
	_house(45, 66, 4, 5, {"n": "WDDW", "s": "WWDW", "w": "WWWWW", "e": "WWNWW"}, Color("8a3f32"), tin, {"trim": Color("d8cfba"), "floor": Color("8b6a45")})
	_put("tools", "toolbox", 46.2, 79.9, 180); _put("crate", "crate", 55.6, 67.2, -90)
	# school in the north
	_house(-15, -75, 6, 3, {"s": "NNDNNW", "n": "WNWDNW", "w": "WNW", "e": "WNW"}, Color("c3a25f"), Color("4c5f55"),
		{"inner": [[3, 0, 1, "W"], [3, 1, 1, "D"], [3, 2, 1, "W"]]})
	_put("electronics", "crate", -14.0, -74.0, 0); _put("electronics", "shelf", 1.7, -73.4, -90); _put("shop", "fridge", 2.1, -67.3, -90)
	_table(-10, -70); _table(-3, -70)
	# your block
	keep_clear.append(_rect(5, 11, 28, 36))
	_put("crate", "crate", 11.8, 17.2, 20); _put("tools", "toolbox", 7.4, 17.8, -15)
	_sign_post(Vector3(7.0, 0, 11.6), "YOUR BLOCK\nBuild here", 0.0)
	_sign(Vector3(-30, 4.4, -5.9), "PINEBROOK SERVO", Color("f4e9d0"), 90)
	_board(Vector3(16.5, 3.05, -9.3), "GENERAL STORE", Color("3f5b4d"), 5.2)
	_board(Vector3(40.5, 2.65, -14.82), "POLICE", Color("2f4a72"), 2.6)
	_board(Vector3(-60, 2.68, -17.82), "MECHANIC", Color("4b4f50"), 3.4)
	_board(Vector3(-6, 2.65, -65.82), "PINEBROOK PRIMARY SCHOOL", Color("4c5f55"), 7.6)
	_sign_post(Vector3(-84, 0, 7.2), "WELCOME TO\nPINEBROOK\nPop. 214", 0.0)
	_sign_post(Vector3(84, 0, -7.2), "PINEBROOK\nDrive safely", 180.0)

func _sign(pos: Vector3, text: String, col: Color, size: int) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.006
	l.modulate = col
	l.outline_size = 14
	l.outline_modulate = Color(0.08, 0.08, 0.08)
	l.position = pos
	l.shaded = true
	add_child(l)

func _board(pos: Vector3, text: String, col: Color, width: float) -> void:
	var lp := LP.new(9)
	lp.box(pos, Vector3(width, 0.6, 0.08), col)
	lp.box(pos + Vector3(0, 0, -0.01), Vector3(width + 0.12, 0.72, 0.06), Color("e4ddcc"))
	add_child(lp.node())
	_sign(pos + Vector3(0, 0, 0.06), text, Color("f4ecd8"), 80)

func _sign_post(pos: Vector3, text: String, yaw: float) -> void:
	var lp := LP.new(8)
	lp.box(Vector3(0, 1.75, 0), Vector3(2.3, 1.1, 0.08), Color("35604a"))
	for x in [-0.9, 0.9]:
		lp.box(Vector3(x, 0.9, -0.07), Vector3(0.1, 1.9, 0.1), Color("8a8378"))
	var m := lp.node()
	m.position = pos
	m.rotation_degrees.y = yaw
	add_child(m)
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = 0.005
	l.position = Vector3(0, 1.75, 0.05)
	l.shaded = true
	m.add_child(l)
	BuildKit.add_box_shape(_colliders, m.transform, Vector3(0, 1.2, 0), Vector3(2.3, 2.4, 0.15))
	keep_clear.append(_rect(pos.x - 1.5, pos.z - 1, pos.x + 1.5, pos.z + 1))

func _bed(x: float, z: float) -> void:
	var lp := LP.new(int(x * 3) + 500)
	lp.box(Vector3(x, 0.3, z), Vector3(1.4, 0.3, 2.0), Color("6b4c33"))
	lp.box(Vector3(x, 0.5, z), Vector3(1.35, 0.18, 1.95), Color("b9b3a6"))
	lp.box(Vector3(x, 0.57, z - 0.3), Vector3(1.38, 0.1, 1.35), Color("5b6f86"))
	lp.box(Vector3(x, 0.64, z + 0.72), Vector3(0.8, 0.12, 0.35), Color("ddd6c6"))
	add_child(lp.node())
	BuildKit.add_box_shape(_colliders, Transform3D(), Vector3(x, 0.35, z), Vector3(1.4, 0.6, 2.0))

func _table(x: float, z: float) -> void:
	var lp := LP.new(int(x * 5) + 700)
	lp.box(Vector3(x, 0.8, z), Vector3(1.5, 0.07, 0.9), Color("8a633f"))
	for a in [-0.65, 0.65]:
		for b in [-0.35, 0.35]:
			lp.box(Vector3(x + a, 0.4, z + b), Vector3(0.07, 0.78, 0.07), Color("6d4d30"))
	var ch := Vector3(x + 0.2, 0, z + 0.95)
	lp.box(ch + Vector3(0, 0.45, 0), Vector3(0.45, 0.06, 0.45), Color("7b5636"))
	lp.box(ch + Vector3(0, 0.8, 0.2), Vector3(0.45, 0.6, 0.05), Color("7b5636"))
	for a in [-0.18, 0.18]:
		for b in [-0.18, 0.18]:
			lp.box(ch + Vector3(a, 0.22, b), Vector3(0.05, 0.44, 0.05), Color("6d4d30"))
	add_child(lp.node())
	BuildKit.add_box_shape(_colliders, Transform3D(), Vector3(x, 0.42, z), Vector3(1.5, 0.84, 0.9))

func _canopy(x: float, z: float) -> void:
	var lp := LP.new(61)
	lp.box(Vector3(x, 0.03, z), Vector3(14, 0.06, 6), Color("8d8a82"))
	lp.box(Vector3(x, 4.4, z), Vector3(14, 0.5, 7), Color("ddd8c8"))
	lp.box(Vector3(x, 4.4, z), Vector3(14.1, 0.22, 7.1), Color("a83b2c"))
	BuildKit.add_box_shape(_colliders, Transform3D(), Vector3(x, 4.4, z), Vector3(14, 0.5, 7))
	for sx in [-4.0, 4.0]:
		var p := Vector3(x + sx, 0, z)
		lp.box(p + Vector3(0, 2.1, 0), Vector3(0.35, 4.2, 0.35), Color("ccc7b8"))
		lp.box(p + Vector3(1.2, 0.85, 0), Vector3(0.75, 1.6, 0.5), Color("a83b2c"))
		lp.box(p + Vector3(1.2, 1.3, 0.26), Vector3(0.5, 0.35, 0.03), Color("22282a"))
		lp.box(p + Vector3(1.2, 1.3, -0.26), Vector3(0.5, 0.35, 0.03), Color("22282a"))
		BuildKit.add_box_shape(_colliders, Transform3D(), p + Vector3(0, 2.1, 0), Vector3(0.35, 4.2, 0.35))
		BuildKit.add_box_shape(_colliders, Transform3D(), p + Vector3(1.2, 0.85, 0), Vector3(0.75, 1.6, 0.5))
		solid.append(_rect(p.x - 0.2, z - 0.3, p.x + 1.6, z + 0.3))
	add_child(lp.node())
	keep_clear.append(_rect(x - 8, z - 5, x + 8, z + 5))

func _props() -> void:
	# wrecked cars: hit with the hatchet for scrap
	var cars := [[-12, 1.8, 82, 0], [22, -1.7, -96, 1], [-31.5, -13.0, 90, 2], [1.6, 30, 8, 3], [-58, -14, 160, 1], [52, 2.2, 70, 2], [-1.8, -44, -10, 0], [56, 60, 30, 3], [-76, -1.5, 100, 0], [76, -10, 20, 1]]
	for c in cars:
		harvest.append({"pos": Vector3(c[0], 0, c[1]), "yaw": deg_to_rad(c[2]), "kind": "wreck", "look": c[3]})
		solid.append(Rect2(c[0] - 1.3, c[1] - 1.3, 2.6, 2.6))
		keep_clear.append(Rect2(c[0] - 3, c[1] - 3, 6, 6))
	var lp := LP.new(90)
	# power poles and wires along the road
	var prev := []
	for i in range(-4, 5):
		var x := i * 24.0 + 6
		var p := Vector3(x, 0, 7.4)
		lp.cyl(p, p + Vector3(0, 8, 0), 0.16, 0.11, 6, Color("6e5a45"))
		lp.box(p + Vector3(0, 7.4, 0), Vector3(0.12, 0.14, 2.2), Color("6e5a45"))
		BuildKit.add_box_shape(_colliders, Transform3D(), p + Vector3(0, 4, 0), Vector3(0.3, 8, 0.3))
		var ends := [p + Vector3(0, 7.5, -0.95), p + Vector3(0, 7.5, 0.95)]
		if prev:
			for k in 2:
				var last: Vector3 = prev[k]
				for s in range(1, 9):
					var t := s / 8.0
					var q: Vector3 = prev[k].lerp(ends[k], t) - Vector3(0, sin(t * PI) * 0.8, 0)
					lp.cyl(last, q, 0.015, 0.015, 3, Color("1f1f1f"))
					last = q
		prev = ends
	# water tank
	var tp := Vector3(33, 0, 60)
	for a in 4:
		var off := Vector3(1.3, 0, 1.3).rotated(Vector3.UP, a * PI / 2)
		lp.cyl(tp + off * 1.15, tp + off + Vector3(0, 5, 0), 0.11, 0.09, 5, Color("6e5a45"))
		BuildKit.add_box_shape(_colliders, Transform3D(), tp + off + Vector3(0, 2.5, 0), Vector3(0.3, 5, 0.3))
	lp.box(tp + Vector3(0, 5.05, 0), Vector3(3.8, 0.15, 3.8), Color("7b6148"))
	lp.cyl(tp + Vector3(0, 5.1, 0), tp + Vector3(0, 7.6, 0), 1.7, 1.7, 12, Color("93a0a0"))
	lp.cyl(tp + Vector3(0, 7.6, 0), tp + Vector3(0, 8.2, 0), 1.8, 0.2, 12, Color("7f8b8b"))
	# farm windmill
	var wp := Vector3(64, 0, 58)
	for a in 4:
		var off := Vector3(1.1, 0, 1.1).rotated(Vector3.UP, a * PI / 2)
		lp.cyl(wp + off, wp + off * 0.12 + Vector3(0, 9, 0), 0.06, 0.04, 4, Color("8c9090"))
	for y in [2.0, 4.2, 6.2]:
		lp.box(wp + Vector3(0, y, 0), Vector3(1, 0.05, 1) * (2.2 - y * 0.23), Color("8c9090"))
	solid.append(Rect2(wp.x - 1.2, wp.z - 1.2, 2.4, 2.4))
	BuildKit.add_box_shape(_colliders, Transform3D(), wp + Vector3(0, 4, 0), Vector3(1.9, 8, 1.9))
	var fan := LP.new(91)
	for i in 14:
		var bl := Basis(Vector3.BACK, TAU * i / 14)
		fan.box(bl * Vector3(0, 1.05, 0), Vector3(0.28, 1.4, 0.03), Color("a5abab"), bl * Basis(Vector3.UP, 0.5))
	windmill = fan.node()
	windmill.position = wp + Vector3(0, 9, 0.35)
	add_child(windmill)
	# fences: [x0, z0, x1, z1]
	for f in [[-54, 27, -12, 27], [-54, 10, -54, 27], [30, 26, 46, 26], [14, 58, 42, 58], [14, 58, 14, 78], [62, 62, 62, 86], [-22, -60, 10, -60], [-22, -80, -22, -60]]:
		_fence(lp, Vector3(f[0], 0, f[1]), Vector3(f[2], 0, f[3]))
	add_child(lp.node())

func _fence(lp: LP, a: Vector3, b: Vector3) -> void:
	var length := a.distance_to(b)
	var d := (b - a) / length
	var bas := Basis(Vector3.UP, atan2(-d.z, d.x))
	var n := int(length / 2.4)
	for i in n + 1:
		if lp.rng.randf() < 0.88:
			lp.box(a + d * (length * i / n) + Vector3(0, 0.55, 0), Vector3(0.12, 1.15 + lp.rng.randf() * 0.1, 0.12), Color("7a6a57"), bas)
	for i in n:
		if lp.rng.randf() < 0.22:
			continue      # gap you can walk through
		var m := a + d * (length * (i + 0.5) / n)
		for y in [0.45, 0.85]:
			lp.box(m + Vector3(0, y, 0), Vector3(length / n, 0.11, 0.05), Color("86745f"), bas * Basis(Vector3.BACK, lp.rng.randf_range(-0.03, 0.03)))
		BuildKit.add_box_shape(_colliders, Transform3D(bas, m), Vector3(0, 0.5, 0), Vector3(length / n, 1.0, 0.12))
		var e0 := a + d * (length * i / n)
		var e1 := a + d * (length * (i + 1) / n)
		solid.append(_rect(e0.x, e0.z, e1.x, e1.z).grow(0.02))

func is_clear(p: Vector2, margin := 0.0) -> bool:
	for r in keep_clear:
		if minf(r.size.x, r.size.y) + margin * 2.0 > 0.0 and r.grow(margin).has_point(p):
			return false
	return true

func _trees() -> void:
	var placed := PackedVector2Array()
	var tries := 0
	while placed.size() < 150 and tries < 4000:
		tries += 1
		var p := Vector2(rng.randf_range(-100, 100), rng.randf_range(-100, 100))
		if p.length() < 55 and rng.randf() < 0.55:
			continue
		if not is_clear(p, 1.0):
			continue
		var ok := true
		for q in placed:
			if q.distance_to(p) < 4.5:
				ok = false
				break
		if ok:
			placed.append(p)
			harvest.append({"pos": Vector3(p.x, 0, p.y), "yaw": rng.randf() * TAU, "kind": "tree", "look": rng.randi() % 5})
	# a few close to the start so wood is easy to find
	for p in [Vector2(30, 31), Vector2(9, 39), Vector2(17, 40), Vector2(25, 39)]:
		harvest.append({"pos": Vector3(p.x, 0, p.y), "yaw": rng.randf() * TAU, "kind": "tree", "look": rng.randi() % 4})
	# scenery outside the edge
	var meshes := []
	for i in 5:
		meshes.append(tree_mesh(i))
	for m in 5:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[m]
		mm.instance_count = 40
		for i in 40:
			var a := rng.randf() * TAU
			var r := rng.randf_range(112, 165)
			var q := Vector2(cos(a), sin(a))
			q *= r / maxf(absf(q.x), absf(q.y))
			var d := maxf(absf(q.x), absf(q.y)) - 108.0
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.0, 1.6)), Vector3(q.x, d * 0.12 - 0.2, q.y)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)

static func tree_mesh(look: int) -> ArrayMesh:
	var lp := LP.new(200 + look)
	var r := lp.rng
	var bark := [Color("b8aa94"), Color("a5947c"), Color("c9bfae"), Color("9c8a72"), Color("8a7a66")][look] as Color
	if look == 4:
		# dead tree
		var top := Vector3(0.3, 4.2, 0.1)
		lp.cyl(Vector3.ZERO, Vector3(0.1, 2.2, 0), 0.24, 0.17, 6, bark)
		lp.cyl(Vector3(0.1, 2.2, 0), top, 0.17, 0.06, 5, bark)
		for i in 5:
			var s := Vector3(0.12, 1.9 + i * 0.45, 0)
			var d := Vector3(cos(i * 2.4), 0.8, sin(i * 2.4)) * r.randf_range(0.9, 1.5)
			lp.cyl(s, s + d, 0.07, 0.02, 4, bark)
		return lp.mesh()
	var lean := Vector3(r.randf_range(-0.5, 0.5), 0, r.randf_range(-0.5, 0.5))
	var h := r.randf_range(3.0, 4.2)
	var a := lean * 0.4 + Vector3(0, h * 0.5, 0)
	var b := lean + Vector3(0, h, 0)
	lp.cyl(Vector3.ZERO, a, 0.26, 0.2, 7, bark)
	lp.cyl(a, b, 0.2, 0.13, 7, bark.lightened(0.06))
	var greens := [Color("6f7d4b"), Color("7c8a55"), Color("5f6f48"), Color("879060")]
	for i in 5:
		var ang := TAU * i / 5.0 + r.randf()
		var out := Vector3(cos(ang), 0, sin(ang)) * r.randf_range(0.9, 1.7)
		var tip := b + out + Vector3(0, r.randf_range(0.5, 1.6), 0)
		lp.cyl(b - Vector3(0, 0.3, 0), tip, 0.09, 0.04, 4, bark)
		lp.blob(tip + Vector3(0, 0.25, 0), Vector3(r.randf_range(0.9, 1.3), r.randf_range(0.5, 0.75), r.randf_range(0.9, 1.3)), greens[(i + look) % 4])
	lp.blob(b + Vector3(0, 1.8, 0), Vector3(1.3, 0.8, 1.3), greens[look % 4])
	return lp.mesh()

static func car_mesh(look: int) -> ArrayMesh:
	var lp := LP.new(300 + look)
	var col := [Color("7c8f96"), Color("9a4a34"), Color("c2b48c"), Color("50685a")][look] as Color
	var rust := Color("7a4527")
	var dark := Color("1d2224")
	lp.box(Vector3(0, 0.62, 0), Vector3(1.75, 0.5, 4.3), col)
	lp.box(Vector3(0, 0.9, -1.5), Vector3(1.68, 0.12, 1.25), rust, Basis(Vector3.RIGHT, 0.04))
	lp.box(Vector3(0, 0.42, 0), Vector3(1.8, 0.14, 4.35), dark)
	var ute := look % 2 == 1
	var cz := -0.25 if ute else 0.25
	var cl := 1.4 if ute else 2.2
	# cabin
	var y0 := 0.87
	var y1 := 1.45
	var bt := [Vector3(-0.8, y0, cz - cl / 2), Vector3(0.8, y0, cz - cl / 2), Vector3(0.8, y0, cz + cl / 2), Vector3(-0.8, y0, cz + cl / 2)]
	var tp := [Vector3(-0.66, y1, cz - cl / 2 + 0.45), Vector3(0.66, y1, cz - cl / 2 + 0.45), Vector3(0.66, y1, cz + cl / 2 - 0.25), Vector3(-0.66, y1, cz + cl / 2 - 0.25)]
	var mid := Vector3(0, 1.1, cz)
	for i in 4:
		var k := (i + 1) % 4
		lp.quad_out(bt[i], bt[k], tp[k], tp[i], mid, dark.lightened(0.08))
		lp.cyl(bt[i], tp[i], 0.05, 0.05, 4, col)
	lp.box(Vector3(0, y1 + 0.03, cz + 0.1), Vector3(1.36, 0.07, cl - 0.66), col.lerp(rust, 0.35))
	if ute:
		lp.box(Vector3(0, 0.9, 1.35), Vector3(1.5, 0.05, 1.5), dark)
		for x in [-0.82, 0.82]:
			lp.box(Vector3(x, 1.0, 1.35), Vector3(0.08, 0.35, 1.6), col)
		lp.box(Vector3(0, 1.0, 2.12), Vector3(1.7, 0.35, 0.07), rust)
	for x in [-0.82, 0.82]:
		for z in [-1.35, 1.35]:
			var flat := -0.07 if x * z > 0 else 0.0
			lp.cyl(Vector3(x - 0.1, 0.34 + flat, z), Vector3(x + 0.1, 0.34 + flat, z), 0.34, 0.34, 9, Color("1a1a1a"))
			lp.cyl(Vector3(x - 0.11, 0.34 + flat, z), Vector3(x + 0.11, 0.34 + flat, z), 0.17, 0.17, 7, Color("7d7f7f"))
	for x in [-0.62, 0.62]:
		lp.box(Vector3(x, 0.68, -2.16), Vector3(0.32, 0.16, 0.04), Color("cfcab0"))
		lp.box(Vector3(x, 0.68, 2.16), Vector3(0.28, 0.14, 0.04), Color("7a201a"))
	lp.box(Vector3(0, 0.6, -2.16), Vector3(0.75, 0.2, 0.04), dark)
	return lp.mesh()

## returns [mesh, collision size]
static func container_mesh(look: String, open: bool) -> Array:
	var lp := LP.new(look.hash() % 1000)
	var dark := Color("1c1c1b")
	match look:
		"fridge":
			lp.box(Vector3(0, 0.9, 0), Vector3(0.8, 1.8, 0.7), Color("d5d3c8"))
			if open:
				lp.box(Vector3(0, 1.0, 0.35), Vector3(0.68, 1.5, 0.03), dark)
				lp.box(Vector3(0.62, 1.0, 0.62), Vector3(0.06, 1.55, 0.6), Color("c4c2b6"), Basis(Vector3.UP, 0.5))
			else:
				lp.box(Vector3(0, 1.25, 0.37), Vector3(0.76, 1.0, 0.05), Color("e2e0d6"))
				lp.box(Vector3(0, 0.4, 0.37), Vector3(0.76, 0.62, 0.05), Color("dcdacf"))
				lp.box(Vector3(-0.3, 1.1, 0.42), Vector3(0.04, 0.4, 0.05), Color("6f6f6a"))
			return [lp.mesh(), Vector3(0.8, 1.8, 0.8)]
		"cupboard", "drawers":
			var col := Color("9a7148") if look == "cupboard" else Color("7a5235")
			lp.box(Vector3(0, 0.5, 0), Vector3(1.3, 1.0, 0.55), col)
			lp.box(Vector3(0, 1.02, 0), Vector3(1.38, 0.06, 0.62), col.lightened(0.15))
			for i in 3:
				var out := 0.16 if open and i != 1 else 0.0
				lp.box(Vector3(0, 0.2 + i * 0.3, 0.28 + out / 2), Vector3(1.18, 0.25, 0.04 + out), col.lightened(0.08))
				lp.box(Vector3(0, 0.2 + i * 0.3, 0.32 + out), Vector3(0.3, 0.04, 0.03), Color("3a332c"))
			return [lp.mesh(), Vector3(1.3, 1.05, 0.6)]
		"shelf":
			for x in [-0.72, 0.72]:
				lp.box(Vector3(x, 0.8, 0), Vector3(0.06, 1.6, 0.5), Color("6d7474"))
			for i in 4:
				lp.box(Vector3(0, 0.12 + i * 0.48, 0), Vector3(1.45, 0.05, 0.5), Color("8b9292"))
				if not open and i < 3:
					for k in 5:
						var h := lp.rng.randf_range(0.14, 0.32)
						lp.box(Vector3(-0.56 + k * 0.28, 0.15 + i * 0.48 + h / 2, lp.rng.randf_range(-0.08, 0.08)), Vector3(0.18, h, 0.2),
							[Color("b0452e"), Color("d0a83c"), Color("4d7f8f"), Color("6b8a4a"), Color("c9c2ae")][lp.rng.randi() % 5])
			return [lp.mesh(), Vector3(1.5, 1.6, 0.55)]
		"locker":
			lp.box(Vector3(0, 0.95, 0), Vector3(1.2, 1.9, 0.5), Color("4e6479"))
			for i in 3:
				lp.box(Vector3(-0.4 + i * 0.4, 0.95, 0.26), Vector3(0.36, 1.8, 0.03), dark if open and i > 0 else Color("5d768e"))
				lp.box(Vector3(-0.28 + i * 0.4, 1.0, 0.29), Vector3(0.03, 0.12, 0.03), Color("c8c8c0"))
			return [lp.mesh(), Vector3(1.2, 1.9, 0.55)]
		"toolbox":
			lp.box(Vector3(0, 0.45, 0), Vector3(0.9, 0.85, 0.5), Color("a33a28"))
			for i in 3:
				lp.box(Vector3(0, 0.2 + i * 0.24, 0.26 + (0.08 if open and i == 2 else 0.0)), Vector3(0.82, 0.2, 0.04), Color("b9482f"))
				lp.box(Vector3(0, 0.2 + i * 0.24, 0.29), Vector3(0.4, 0.03, 0.03), Color("c9c9c4"))
			lp.box(Vector3(0, 0.89, 0), Vector3(0.92, 0.04, 0.52), Color("33312f"))
			return [lp.mesh(), Vector3(0.9, 0.9, 0.55)]
	# crate
	var wood := Color("8f6b3f")
	lp.box(Vector3(0, 0.35, 0), Vector3(1.05, 0.68, 0.7), wood)
	for x in [-0.46, 0.46]:
		lp.box(Vector3(x, 0.35, 0), Vector3(0.1, 0.72, 0.76), wood.darkened(0.25))
	if open:
		lp.box(Vector3(0, 0.7, 0), Vector3(0.9, 0.03, 0.56), dark)
		lp.box(Vector3(0.1, 0.42, 0.52), Vector3(1.05, 0.06, 0.72), wood.lightened(0.1), Basis(Vector3.RIGHT, 1.15))
	else:
		lp.box(Vector3(0, 0.72, 0), Vector3(1.08, 0.06, 0.74), wood.lightened(0.1))
	return [lp.mesh(), Vector3(1.05, 0.75, 0.75)]

func _grass() -> void:
	var lp := LP.new(12)
	for i in 6:
		var a := i * 1.05
		var o := Vector3(cos(a) * 0.12, 0, sin(a) * 0.12)
		var s := Vector3(-sin(a), 0, cos(a)) * 0.035
		var tip := o * 2.4 + Vector3(0, lp.rng.randf_range(0.25, 0.5), 0)
		lp.tri(o - s, tip, o + s, Color("a89a5c"))
		lp.tri(o + s, tip, o - s, Color("94894f"))
	# split into tiles so far-away grass is skipped
	var tiles := {}
	for i in 6500:
		var p := Vector2(rng.randf_range(-104, 104), rng.randf_range(-104, 104))
		if not is_clear(p, -2.5 if rng.randf() < 0.3 else 0.0):
			continue
		var key := Vector2i(floori(p.x / 26), floori(p.y / 26))
		if not tiles.has(key):
			tiles[key] = []
		tiles[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.5)), Vector3(p.x, 0, p.y)))
	var m := lp.mesh()
	for key in tiles:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = tiles[key].size()
		for i in tiles[key].size():
			mm.set_instance_transform(i, tiles[key][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = 75.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _process(delta: float) -> void:
	if windmill:
		windmill.rotate_z(delta * 0.5)
