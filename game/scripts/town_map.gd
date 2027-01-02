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
var walls: Array[TownWall] = []       # every breakable wall, in the same order on every PC
var houses: Array[House] = []
var props: Array[Prop] = []           # everything else that can be smashed, same order everywhere
var _prop: Prop
var nature: Nature
var dressing: Dressing
var outskirts: Outskirts
var daylight := 1.0                  # kept up to date by the world, for lamps
var _colliders: StaticBody3D
var ground_body: StaticBody3D         # flat, except where somebody has dug
var dig: Dig
var paved: Array[Rect2] = []          # too hard to dig
var frontier: Frontier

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
	dressing = Dressing.new()
	add_child(dressing)
	dressing.build(self)
	outskirts.dress(dressing)
	dressing.finish()
	var wet := Rect2(Nature.DAM.x - Nature.DAM_R, Nature.DAM.z - Nature.DAM_R, Nature.DAM_R * 2, Nature.DAM_R * 2).grow(-2.0)
	keep_clear.append(wet)
	_trees()
	frontier = Frontier.new()
	frontier.town = self
	add_child(frontier)
	frontier.build()
	nature = Nature.new()
	add_child(nature)
	nature.build(self)
	keep_clear.erase(wet)
	nature.plants()
	dig.mark_hard()
	frontier.holes()

## From here until shut_prop(), what is drawn at draw_lp() belongs to one breakable thing.
func open_prop(kind: String, p: Vector3) -> LP:
	_prop = Prop.new()
	_prop.kind = kind
	_prop.id = props.size()
	_prop.position = p
	_prop.lp = LP.new(props.size() * 13 + 101)
	return _prop.lp

func shut_prop() -> Prop:
	var done := _prop
	_prop = null
	add_child(done)
	done.finish()
	props.append(done)
	return done

## A box you bump into. Part of the open prop if there is one.
func block(t: Transform3D, centre: Vector3, size: Vector3) -> void:
	if _prop:
		BuildKit.add_box_shape(_prop, Transform3D(t.basis, t.origin - _prop.position), centre, size)
	else:
		BuildKit.add_box_shape(_colliders, t, centre, size)

func zone(r: Rect2) -> void:
	solid.append(r)
	if _prop:
		_prop.rects.append(r)

func _rect(x0: float, z0: float, x1: float, z1: float) -> Rect2:
	return Rect2(minf(x0, x1), minf(z0, z1), absf(x1 - x0), absf(z1 - z0))

func _ground() -> void:
	var g := StaticBody3D.new()
	g.collision_layer = 1
	g.collision_mask = 0
	for i in 4:
		var e := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(Data.MAP_HALF * 2 + 4, 30, 2)
		e.shape = bs
		e.rotation.y = i * PI / 2
		e.position = Vector3(0, 15, -Data.MAP_HALF - 1).rotated(Vector3.UP, i * PI / 2)
		g.add_child(e)
	add_child(g)
	ground_body = g
	dig = Dig.new()
	add_child(dig)
	dig.setup(self, g)

func _roads() -> void:
	var lp := LP.new(4)
	lp.jitter = 0.02
	lp.mat = LP.ASPHALT
	var asphalt := Color("4a4a4c")
	for i in range(-39, 39):
		lp.box(Vector3(i * 6 + 3, 0.0, 0), Vector3(6, 0.05, 8), asphalt)
		if absi(i) > 1 or i == 1:
			lp.mat = LP.ROADPAINT
			lp.box(Vector3(i * 6 + 3, 0.02, 0), Vector3(2.4, 0.03, 0.16), Color("c9c3a8"))
			lp.mat = LP.ASPHALT
		if absf(i * 6 + 3) > 5:
			lp.box(Vector3(0, 0.0, i * 6 + 3), Vector3(7, 0.05, 6), asphalt)
			lp.mat = LP.ROADPAINT
			lp.box(Vector3(0, 0.02, i * 6 + 3), Vector3(0.16, 0.03, 2.4), Color("c9c3a8"))
			lp.mat = LP.ASPHALT
		for s in [-1.0, 1.0]:
			if absf(i * 6 + 3) > 5:
				lp.mat = LP.CONCRETE
				for k in 4:
					lp.box(Vector3(i * 6 + 0.75 + k * 1.5, 0.0, 4.9 * s), Vector3(1.47, 0.09, 1.6), Color("9b958a"))
				lp.box(Vector3(i * 6 + 3, 0.0, 4.06 * s), Vector3(6, 0.12, 0.14), Color("a8a297"))
				lp.mat = LP.ASPHALT
	add_child(lp.node())
	keep_clear.append(_rect(-240, -7, 240, 7))
	keep_clear.append(_rect(-5, -240, 5, 240))

## sides: n (back, low z), s (high z), w, e. One letter per 3 m: W wall, D doorway, N window
func _house(ox: float, oz: float, w: int, d: int, sides: Dictionary, wall: Color, roof: Color, opts := {}) -> void:
	var h := House.new()
	h.wall_col = wall
	h.roof_col = roof
	h.trim_col = opts.get("trim", Color("cfc5b0"))
	h.skin = opts.get("skin", LP.PAINT)
	h.home = opts.get("home", false)
	h.lining = opts.get("lining", Color("b9b6a4"))
	h.position = Vector3(ox, 0, oz)
	h.W = w * 3.0
	h.D = d * 3.0
	add_child(h)
	houses.append(h)
	var types := {"W": "wall", "D": "door", "N": "window"}
	var o := Vector3(ox, 0, oz)
	var W := h.W
	var D := h.D
	var edges := []
	for i in w:
		edges.append([Vector3(i * 3, 0, 0), 0, sides.n[i]])
		edges.append([Vector3(i * 3, 0, D), 0, sides.s[i]])
	for i in d:
		edges.append([Vector3(0, 0, i * 3), 1, sides.w[i]])
		edges.append([Vector3(W, 0, i * 3), 1, sides.e[i]])
	var outside := edges.size()
	for e in opts.get("inner", []):
		edges.append([Vector3(e[0] * 3, 0, e[1] * 3), e[2], e[3]])
	for i in edges.size():
		var t := TownWall.new()
		t.setup(h, walls.size(), BuildKit.edge_xform(o + edges[i][0], edges[i][1]), types[edges[i][2]], i >= outside)
		add_child(t)
		walls.append(t)
		h.walls.append(t)
		solid.append_array(t.solids)
	h.finish(opts, int(ox * 7 + oz * 13) + 999)
	keep_clear.append(_rect(ox, oz, ox + W, oz + D).grow(3.5))

func _put(kind: String, look: String, x: float, z: float, yaw := 0.0) -> void:
	containers.append({"pos": Vector3(x, 0.07, z), "yaw": deg_to_rad(yaw), "kind": kind, "look": look})

func _buildings() -> void:
	var cream := Color("cdbf9d")
	var tin := Color("8f9a9b")
	# --- south side of the main road (doors face the road, at low z)
	_house(-27, 12, 4, 3, {"n": "NDWN", "s": "NWND", "w": "WNW", "e": "WNW"}, cream, Color("9a4b35"),
		{"veranda": "n", "home": true, "lining": Color("a99a72"), "inner": [[2, 0, 1, "W"], [2, 1, 1, "D"], [2, 2, 1, "W"]]})
	_put("kitchen", "fridge", -26.3, 20.3, 180); _put("kitchen", "cupboard", -23.4, 20.4, 180); _put("bedroom", "drawers", -15.7, 13.6, -90)
	_bed(-17.0, 19.4); _table(-24.3, 15.6)
	_house(-51, 12, 4, 3, {"n": "NWDN", "s": "WDWN", "w": "NWW", "e": "WNW"}, Color("8fa79a"), tin,
		{"veranda": "n", "home": true, "lining": Color("7f9480"), "inner": [[2, 0, 1, "D"], [2, 1, 1, "W"], [2, 2, 1, "W"]]})
	_put("bedroom", "drawers", -50.4, 13.6, 90); _put("kitchen", "cupboard", -41.0, 20.4, 180); _put("tools", "toolbox", -44.2, 20.2, 180)
	_bed(-49.6, 19.4); _table(-42, 16.5)
	_house(33, 12, 3, 3, {"n": "NDN", "s": "WNW", "w": "WNW", "e": "WDW"}, Color("b98f7a"), Color("5f6f63"), {"veranda": "n", "home": true, "lining": Color("8593a0")})
	_put("kitchen", "fridge", 41.2, 13.0, -90); _put("bedroom", "drawers", 33.6, 19.6, 90); _table(37.5, 17.5)
	# --- north side of the main road (doors face the road, at high z)
	# servo
	_house(-36, -24, 4, 3, {"s": "NDNN", "n": "WWDW", "w": "WWW", "e": "WNW"}, Color("d8d4c6"), Color("a83b2c"), {"tiles": true, "trim": Color("a83b2c"), "floor": Color("8a8a85")})
	_put("shop", "fridge", -35.2, -22.8, 90); _put("shop", "shelf", -31.0, -20.5, 0); _put("shop", "shelf", -28.5, -20.5, 0); _put("tools", "toolbox", -25.0, -22.9, 0)
	_canopy(-30, -9.6)
	# general store
	_house(9, -24, 5, 4, {"s": "NNDNN", "n": "WDWWW", "w": "WWNW", "e": "WNWW"}, Color("a86f4c"), tin, {"skin": LP.WOOD, "veranda": "s", "lining": Color("c0b18e"), "trim": Color("3f5b4d")})
	for x in [12.5, 17.0]:
		_put("shop", "shelf", x, -17.5, 90)
	_put("shop", "fridge", 23.1, -22.8, -90); _put("electronics", "crate", 10.2, -23.1, 0); _put("bedroom", "crate", 20.8, -15.0, 40)
	# police station
	_house(36, -24, 4, 3, {"s": "NDWN", "n": "WWWN", "w": "WNW", "e": "WNW"}, Color("96543f"), Color("38506b"),
		{"skin": LP.BRICK, "tiles": true, "trim": Color("2f4a72"), "inner": [[2, 0, 1, "W"], [2, 1, 1, "D"], [2, 2, 1, "W"]]})
	_put("police", "locker", 47.2, -22.9, -90); _put("crate", "crate", 43.2, -23.0, 0); _table(38.4, -20.0)
	# mechanic's shed
	_house(-66, -30, 4, 4, {"s": "WDDW", "n": "WNNW", "w": "WWWW", "e": "WNWD"}, Color("7d8a8c"), Color("6d4a3a"), {"skin": LP.TIN, "lining": Color.BLACK, "trim": Color("4b4f50"), "floor": Color("77736b")})
	_put("tools", "toolbox", -65.0, -28.9, 0); _put("tools", "shelf", -62.0, -29.3, 0); _put("electronics", "crate", -55.2, -28.8, 0)
	# farmhouse and barn in the south
	_house(18, 63, 4, 3, {"n": "NDWN", "s": "NWDN", "w": "WNW", "e": "WNW"}, Color("c9c2b2"), Color("7e4638"),
		{"veranda": "n", "home": true, "lining": Color("a98074"), "inner": [[2, 0, 1, "W"], [2, 1, 1, "D"], [2, 2, 1, "W"]]})
	_put("kitchen", "fridge", 18.8, 71.2, 180); _put("bedroom", "drawers", 29.3, 64.6, -90); _bed(28.0, 70.4); _table(21.4, 67)
	_house(45, 66, 4, 5, {"n": "WDDW", "s": "WWDW", "w": "WWWWW", "e": "WWNWW"}, Color("8a3f32"), tin, {"lining": Color.BLACK, "skin": LP.WOOD, "trim": Color("d8cfba"), "floor": Color("8b6a45")})
	_put("tools", "toolbox", 46.2, 79.9, 180); _put("crate", "crate", 55.6, 67.2, -90)
	# school in the north
	_house(-15, -75, 6, 3, {"s": "NNDNNW", "n": "WNWDNW", "w": "WNW", "e": "WNW"}, Color("b27a52"), Color("4c5f55"),
		{"skin": LP.BRICK, "tiles": true, "lining": Color("a9b5a0"), "inner": [[3, 0, 1, "W"], [3, 1, 1, "D"], [3, 2, 1, "W"]]})
	_put("electronics", "crate", -14.0, -74.0, 0); _put("electronics", "shelf", 1.7, -73.4, -90); _put("shop", "fridge", 2.1, -67.3, -90)
	_table(-10, -70); _table(-3, -70)
	outskirts = Outskirts.new()
	outskirts.town = self
	add_child(outskirts)
	outskirts.buildings()
	# your block
	keep_clear.append(_rect(5, 11, 28, 36))
	_put("crate", "crate", 11.8, 17.2, 20); _put("tools", "toolbox", 7.4, 17.8, -15)
	_sign_post(Vector3(7.0, 0, 11.6), "YOUR BLOCK\nBuild here", 0.0)
	_sign(Vector3(-30, 4.4, -5.9), "PINEBROOK SERVO", Color("f4e9d0"), 90)
	_board(Vector3(16.5, 3.05, -9.3), "GENERAL STORE", Color("3f5b4d"), 5.2)
	_board(Vector3(40.5, 2.65, -14.82), "POLICE", Color("2f4a72"), 2.6)
	_board(Vector3(-60, 2.68, -17.82), "MECHANIC", Color("4b4f50"), 3.4)
	_board(Vector3(-6, 2.65, -65.82), "PINEBROOK PRIMARY SCHOOL", Color("4c5f55"), 7.6)
	_sign_post(Vector3(-100, 0, 8.4), "WELCOME TO\nPINEBROOK\nPop. 214", 0.0)
	_sign_post(Vector3(84, 0, -7.2), "PINEBROOK\nDrive safely", 180.0)

func _sign(pos: Vector3, text: String, col: Color, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.006
	l.modulate = col
	l.outline_size = 14
	l.outline_modulate = Color(0.08, 0.08, 0.08)
	l.position = pos
	l.shaded = true
	l.double_sided = false
	add_child(l)
	return l

func _board(pos: Vector3, text: String, col: Color, width: float) -> void:
	var lp := LP.new(9)
	lp.bevel = 0.015
	lp.box(pos, Vector3(width, 0.6, 0.08), col)
	lp.box(pos + Vector3(0, 0, -0.01), Vector3(width + 0.12, 0.72, 0.06), Color("e4ddcc"))
	var n := Node3D.new()
	add_child(n)
	n.add_child(lp.node())
	_sign(pos + Vector3(0, 0, 0.06), text, Color("f4ecd8"), 80).reparent(n, false)
	# the sign belongs to the nearest building and comes down with its roof
	var near := func(h: House) -> float: return (h.transform * Vector3(h.W / 2, pos.y, h.D / 2)).distance_to(pos)
	var best: House = houses[0]
	for h in houses:
		if near.call(h) < near.call(best):
			best = h
	best.boards.append(n)

func _sign_post(pos: Vector3, text: String, yaw: float) -> void:
	var lp := LP.new(8)
	lp.bevel = 0.015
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
	var lp := open_prop("bed", Vector3(x, 0.07, z))
	lp.mat = LP.WOOD
	var wood := Color("6b4c33")
	lp.slab(Vector3(x, 0.32, z), Vector3(1.42, 0.14, 2.0), wood)
	for e in [[0.98, 0.62], [-0.98, 0.42]]:
		lp.slab(Vector3(x, 0.07 + e[1] * 0.75, z + e[0]), Vector3(1.46, e[1] * 1.3, 0.06), wood.lightened(0.05), 0.02)
		for s in [-0.68, 0.68]:
			lp.slab(Vector3(x + s, 0.07 + e[1] * 0.75, z + e[0]), Vector3(0.09, e[1] * 1.5, 0.09), wood.darkened(0.1), 0.02)
	lp.mat = LP.STRIPES
	lp.slab(Vector3(x, 0.47, z), Vector3(1.34, 0.20, 1.88), Color("b9b3a6"), 0.05)
	lp.mat = LP.CLOTH
	# a rumpled blanket, thrown back
	var rows := []
	var cols := []
	for j in 13:
		var row := PackedVector3Array()
		var cr := PackedColorArray()
		for i in 15:
			var u := i / 14.0 * 2.0 - 1.0
			var q := j / 12.0
			var over := maxf(0.0, absf(u) - 0.88) / 0.12
			var y := 0.60 - over * 0.24 + sin(u * 7.0 + q * 5.0) * 0.018 + sin(q * 17.0 + u * 3.0) * 0.014 + (0.05 if j == 12 else 0.0)
			row.append(Vector3(x + u * 0.74, y, z - 0.94 + q * 1.25 + sin(u * 4.0) * 0.05 * q))
			cr.append(Color("5b6f86").darkened(0.10 + 0.10 * sin(u * 7.0 + q * 5.0)))
		rows.append(row)
		cols.append(cr)
	lp.sheet(rows, cols, false)
	for s in [-0.33, 0.33]:
		lp.ball(Vector3(x + s, 0.63, z + 0.66), Vector3(0.30, 0.085, 0.20), Color("ddd6c6"), 12, 8)
	block(Transform3D(), Vector3(x, 0.35, z), Vector3(1.4, 0.6, 2.0))
	shut_prop()

func _table(x: float, z: float) -> void:
	var lp := open_prop("table", Vector3(x, 0.07, z))
	lp.bevel = 0.012
	lp.mat = LP.WOOD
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
	block(Transform3D(), Vector3(x, 0.42, z), Vector3(1.5, 0.84, 0.9))
	shut_prop()

func _canopy(x: float, z: float) -> void:
	var lp := LP.new(61)
	lp.bevel = 0.02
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
		for side in [-1.0, 1.0]:
			# nozzle in its holster, and a hose that really hangs
			var q := p + Vector3(1.2 + 0.41 * side, 0, 0)
			lp.mat = LP.METAL
			lp.box(q + Vector3(0, 1.02, 0.1), Vector3(0.06, 0.2, 0.09), Color("33383a"))
			lp.box(q + Vector3(0.05 * side, 1.08, 0.1), Vector3(0.05, 0.15, 0.05), Color("8d9393"), Basis(Vector3.RIGHT, 0.4))
			lp.mat = LP.PAINT
			add_child(Hose.create(q + Vector3(0.02 * side, 1.52, -0.12), q + Vector3(0.06 * side, 0.99, 0.12)))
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
	lp.mat = LP.WOOD
	# power poles and wires along the road
	var prev := []
	for i in range(-6, 7):
		var x := i * 24.0 + 6
		var p := Vector3(x, 0, 7.4)
		lp.cyl(p, p + Vector3(0, 8, 0), 0.16, 0.11, 6, Color("6e5a45"))
		lp.box(p + Vector3(0, 7.4, 0), Vector3(0.12, 0.14, 2.2), Color("6e5a45"))
		BuildKit.add_box_shape(_colliders, Transform3D(), p + Vector3(0, 4, 0), Vector3(0.3, 8, 0.3))
		var ends := [p + Vector3(0, 7.62, -0.95), p + Vector3(0, 7.62, 0.95)]
		lp.mat = LP.GLASS
		for e in ends:
			lp.cyl(e - Vector3(0, 0.16, 0), e, 0.05, 0.035, 7, Color("7a8f86"))
		lp.mat = LP.METAL
		if i % 3 == 0:
			lp.cyl(p + Vector3(0.28, 6.1, 0), p + Vector3(0.28, 6.9, 0), 0.2, 0.2, 10, Color("7f8787"))      # transformer
			lp.box(p + Vector3(0.12, 6.5, 0), Vector3(0.2, 0.1, 0.1), Color("5f6666"))
		lp.mat = LP.WOOD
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
	lp.mat = LP.TIN
	for i in 12:
		lp.cyl(tp + Vector3(0, 5.1 + i * 0.21, 0), tp + Vector3(0, 5.31 + i * 0.21, 0), 1.7 if i % 2 else 1.66, 1.66 if i % 2 else 1.7, 20, Color("93a0a0"))
	lp.cyl(tp + Vector3(0, 7.6, 0), tp + Vector3(0, 8.2, 0), 1.8, 0.2, 20, Color("7f8b8b"))
	lp.mat = LP.METAL
	for y in 14:
		lp.box(tp + Vector3(0, 0.4 + y * 0.52, 1.82), Vector3(0.4, 0.03, 0.03), Color("7f8787"))
	for x in [-0.2, 0.2]:
		lp.box(tp + Vector3(x, 3.9, 1.82), Vector3(0.04, 7.6, 0.04), Color("7f8787"))
	# farm windmill
	var wp := Vector3(64, 0, 58)
	for a in 4:
		var off := Vector3(1.1, 0, 1.1).rotated(Vector3.UP, a * PI / 2)
		lp.cyl(wp + off, wp + off * 0.12 + Vector3(0, 9, 0), 0.06, 0.04, 4, Color("8c9090"))
	for y in [2.0, 4.2, 6.2]:
		lp.box(wp + Vector3(0, y, 0), Vector3(1, 0.05, 1) * (2.2 - y * 0.23), Color("8c9090"))
	solid.append(Rect2(wp.x - 1.2, wp.z - 1.2, 2.4, 2.4))
	BuildKit.add_box_shape(_colliders, Transform3D(), wp + Vector3(0, 4, 0), Vector3(1.9, 8, 1.9))
	lp.mat = LP.WOOD
	var fan := LP.new(91)
	fan.mat = LP.METAL
	fan.cyl(Vector3(0, 0, -0.12), Vector3(0, 0, 0.08), 0.12, 0.09, 10, Color("8c9090"))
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

func _fence(rng_of: LP, a: Vector3, b: Vector3) -> void:
	var length := a.distance_to(b)
	var d := (b - a) / length
	var bas := Basis(Vector3.UP, atan2(-d.z, d.x))
	var n := int(length / 2.4)
	var r := rng_of.rng
	for i in n:
		if r.randf() < 0.22:
			continue      # gap you can walk through
		var m := a + d * (length * (i + 0.5) / n)
		var lp := open_prop("fence", m)
		lp.mat = LP.WOOD
		for e in [-0.5, 0.5]:
			if r.randf() < 0.94:
				lp.box(m + d * (length / n * e * 0.96) + Vector3(0, 0.55, 0), Vector3(0.12, 1.15 + r.randf() * 0.1, 0.12), Color("7a6a57").darkened(r.randf() * 0.15), bas * Basis(Vector3.BACK, r.randf_range(-0.05, 0.05)))
		for y in [0.45, 0.85]:
			lp.box(m + Vector3(0, y, 0), Vector3(length / n, 0.11, 0.05), Color("86745f").darkened(r.randf() * 0.15), bas * Basis(Vector3.BACK, r.randf_range(-0.03, 0.03)))
			lp.mat = LP.RUST
			for e in [-0.46, 0.46]:
				lp.box(m + d * (length / n * e) + Vector3(0, y, 0), Vector3(0.016, 0.016, 0.07), Color("4f4239"), bas)
			lp.mat = LP.WOOD
		block(Transform3D(bas, m), Vector3(0, 0.5, 0), Vector3(length / n, 1.0, 0.12))
		var e0 := a + d * (length * i / n)
		var e1 := a + d * (length * (i + 1) / n)
		zone(_rect(e0.x, e0.z, e1.x, e1.z).grow(0.02))
		shut_prop()

func is_clear(p: Vector2, margin := 0.0) -> bool:
	for r in keep_clear:
		if minf(r.size.x, r.size.y) + margin * 2.0 > 0.0 and r.grow(margin).has_point(p):
			return false
	return true

## Wild berries, at the edges where people seldom went. Kept at the end of the
## list and off the main dice, so trees stay where old saves expect them.
func _berries() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 551
	var spots := PackedVector2Array([Vector2(62, 66), Vector2(99, 88)])      # two by the dam
	var tries := 0
	while spots.size() < 24 and tries < 4000:
		tries += 1
		var p := Vector2(r.randf_range(-135, 135), r.randf_range(-135, 135))
		if p.length() < 34.0 or not is_clear(p, 1.2) or Array(spots).any(func(q): return q.distance_to(p) < 16.0):
			continue
		if harvest.any(func(h): return Vector2(h.pos.x, h.pos.z).distance_to(p) < 2.2):
			continue
		spots.append(p)
	for p in spots:
		harvest.append({"pos": Vector3(p.x, 0, p.y), "yaw": r.randf() * TAU, "kind": "berries", "look": 0})

func _trees() -> void:
	var placed := PackedVector2Array()
	var tries := 0
	while placed.size() < 330 and tries < 9000:
		tries += 1
		var p := Vector2(rng.randf_range(-147, 147), rng.randf_range(-147, 147))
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
	_berries()
	# scenery outside the edge
	var meshes := []
	for i in 5:
		meshes.append(tree_mesh(i, true))
	for m in 5:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[m]
		mm.instance_count = 84
		for i in 84:
			var a := rng.randf() * TAU
			var r := rng.randf_range(238, 300)
			var q := Vector2(cos(a), sin(a))
			q *= r / maxf(absf(q.x), absf(q.y))
			var d := maxf(absf(q.x), absf(q.y)) - Nature.EDGE
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.0, 1.6)), Vector3(q.x, d * 0.12 - 0.2, q.y)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)

## A smooth, bending limb: a string of rounds from a to b with a sideways bow.
static func _limb(lp: LP, a: Vector3, b: Vector3, r0: float, r1: float, bow: Vector3, col: Color, sides := 9, steps := 7) -> void:
	if _far:
		sides = maxi(3, sides / 2)
		steps = maxi(1, steps / 3)
	var rows := []
	var cols := []
	for j in steps + 1:
		var t := j / float(steps)
		var p := a.lerp(b, t) + bow * sin(t * PI)
		var dir := (b - a + bow * PI * cos(t * PI)).normalized()
		var u := dir.cross(Vector3(0.3, 0.1, 1.0)).normalized()
		var w := dir.cross(u)
		var row := PackedVector3Array()
		var cr := PackedColorArray()
		for i in sides + 1:
			var an := TAU * (i % sides) / sides
			var r := lerpf(r0, r1, t) * (1.0 + 0.10 * sin(an * 3.0 + t * 5.0) + 0.06 * sin(an * 2.0 - t * 9.0))
			row.append(p + (u * cos(an) + w * sin(an)) * r)
			# old bark peeling off in patches to show pale new wood
			var peel := sin(an * 2.0 + t * 7.0 + a.x * 3.0) + sin(an * 3.0 - t * 13.0) * 0.7
			cr.append(col.lerp(Color("8a5f47"), 0.42) if peel > 0.75 else col.lightened(0.10) if peel < -0.8 else col)
		rows.append(row)
		cols.append(cr)
	lp.mat = LP.BARK
	lp.sheet(rows, cols, true, Callable(), 1.0)

static var _far := false
## far: the same tree with fewer, bigger leaves, for the distance.
static func tree_mesh(look: int, far := false) -> ArrayMesh:
	_far = far
	var lp := LP.new(200 + look)
	var r := lp.rng
	var bark := [Color("c4b8a4"), Color("b09f88"), Color("d2c9b9"), Color("a08c74"), Color("8a7a66")][look] as Color
	# roots flare into the ground
	for i in 6:
		var ra := TAU * i / 6.0 + 0.4
		_limb(lp, Vector3(cos(ra) * 0.06, 0.65, sin(ra) * 0.06), Vector3(cos(ra) * 0.55, -0.06, sin(ra) * 0.55), 0.15, 0.04, Vector3(0, -0.12, 0), bark.darkened(0.12), 6, 4)
	if look == 4:
		# dead tree, bleached and bare
		_limb(lp, Vector3.ZERO, Vector3(0.45, 5.2, 0.15), 0.25, 0.05, Vector3(-0.22, 0, 0.12), bark)
		for i in 7:
			var s := Vector3(0.02 + i * 0.04, 1.8 + i * 0.45, 0.05 + i * 0.02)
			var d := Vector3(cos(i * 2.4), 0.75, sin(i * 2.4)) * r.randf_range(0.8, 1.7)
			_limb(lp, s, s + d, 0.075, 0.018, Vector3(0, -0.14, 0), bark, 6, 5)
			for q in 2:
				var m := s + d * (0.55 + q * 0.3)
				_limb(lp, m, m + Vector3(r.randf_range(-0.5, 0.5), 0.5, r.randf_range(-0.5, 0.5)), 0.025, 0.006, Vector3.ZERO, bark, 4, 2)
		return lp.mesh()
	var lean := Vector3(r.randf_range(-0.6, 0.6), 0, r.randf_range(-0.6, 0.6))
	var h: float = [3.3, 4.4, 5.2, 3.7][look]
	var b := lean + Vector3(0, h, 0)
	_limb(lp, Vector3.ZERO, b, 0.29, 0.15, Vector3(-lean.z, 0, lean.x) * 0.5, bark, 11, 12)
	var greens := [Color("66754a"), Color("768353"), Color("586946"), Color("838b5c")]
	var n := 6 + look % 2
	for i in n:
		var ang := TAU * i / n + r.randf() * 0.7
		var out := Vector3(cos(ang), 0, sin(ang)) * r.randf_range(1.1, 2.2)
		var from := b - Vector3(0, r.randf_range(0.0, h * 0.28), 0)
		from = from.lerp(Vector3(b.x * from.y / h, from.y, b.z * from.y / h), 1.0)
		var tip := b + out + Vector3(0, r.randf_range(0.2, 2.0), 0)
		_limb(lp, from, tip, 0.10, 0.03, Vector3(0, -0.2, 0) + out * 0.12, bark, 7, 6)
		# sprays hang off the ends of twigs, with sky showing between them
		for q in 2:
			var c := tip + Vector3(r.randf_range(-0.7, 0.7), r.randf_range(-0.15, 0.6), r.randf_range(-0.7, 0.7)) * (0.35 + q)
			_limb(lp, tip.lerp(from, 0.25), c, 0.03, 0.012, Vector3.ZERO, bark, 4, 2)
			_leaves(lp, c, Vector3(r.randf_range(0.7, 1.05), r.randf_range(0.42, 0.62), r.randf_range(0.7, 1.05)), greens[(i + look) % 4])
	for q in 2:
		_leaves(lp, b + Vector3(r.randf_range(-0.5, 0.5), 1.7 + q * 0.7, r.randf_range(-0.5, 0.5)), Vector3(1.0, 0.65, 1.0), greens[(look + q) % 4])
	return lp.mesh()

## A clump of long, drooping gum leaves. Lit as if it were round, so it looks
## soft instead of like broken glass.
static func _leaves(lp: LP, c: Vector3, size: Vector3, col: Color) -> void:
	lp.mat = LP.LEAF
	var r := lp.rng
	var wide := 2.1 if _far else 1.0
	for i in (30 if _far else 125):
		var d := Vector3(r.randf_range(-1, 1), r.randf_range(-0.9, 1), r.randf_range(-1, 1)).normalized()
		var deep := r.randf_range(0.35, 1.1)
		var p := c + d * size * deep
		var side := d.cross(Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1))).normalized() * r.randf_range(0.045, 0.085) * wide
		var hang := (d * 0.6 + Vector3(r.randf_range(-0.6, 0.6), -0.8, r.randf_range(-0.6, 0.6))).normalized() * r.randf_range(0.24, 0.44) * (1.0 + (wide - 1.0) * 0.6)
		var k := (col.lerp(Color("aeb27c"), r.randf() * 0.5) if d.y > 0.0 else col.darkened(r.randf() * 0.25)).darkened((1.0 - deep) * 0.55 if deep < 1.0 else 0.0)
		var mid := p + hang * 0.4
		for s in [1.0, -1.0]:
			lp.tri(p, mid + side * s, mid - side * s, k)
			lp.tri(mid + side * s, p + hang, mid - side * s, k)
		var nn := (d + Vector3.UP * 0.35).normalized()
		for q in range(lp.n.size() - 12, lp.n.size()):
			lp.n[q] = (lp.n[q] * 0.25 + nn).normalized()

## returns [mesh, collision size]
static func container_mesh(look: String, open: bool) -> Array:
	var lp := LP.new(look.hash() % 1000)
	lp.bevel = 0.012
	var dark := Color("1c1c1b")
	lp.mat = {"cupboard": LP.WOOD, "drawers": LP.WOOD, "shelf": LP.PAINT, "locker": LP.CAR, "toolbox": LP.CAR, "crate": LP.WOOD}.get(look, LP.PAINT)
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

func _process(delta: float) -> void:
	if windmill:
		windmill.rotate_z(delta * 0.5)
