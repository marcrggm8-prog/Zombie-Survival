class_name Frontier
extends Node3D
## The ring of country added round the old map: a quarry with a real pit and ore
## in the walls, old gold diggings, a church, a motel, a rail siding, a sawmill,
## a ranger's lookout and a bunker under the ground.
## Everything here goes on the end of the town's lists, so older saves still fit.

const MINE := Vector3(180, 0, -180)
const DIGGINGS := Vector3(-180, 0, -180)
const BUNKER := Vector3(-183, 0, 186)
const LOOKOUT := Vector3(186, 0, 183)
const DEEP := -6.0                  # the bunker's floor

const PLACES := [["Quarry", 180, -206], ["Old diggings", -180, -205], ["Church", 24, -207], ["Motel", -24, 164], ["Rail siding", -186, -22], ["Sawmill", 190, -40], ["Lookout", 186, 168], ["Bunker?", -183, 172]]

const HAUNTS := [
	{"at": Vector3(180, 0, -176), "who": ["brute", "walker", "walker", "crawler", "riot"]},
	{"at": Vector3(-180, 0, -178), "who": ["crawler", "crawler", "walker", "spitter"]},
	{"at": Vector3(26, 0, -194), "who": ["walker", "walker", "walker", "screamer", "crawler", "walker"]},
	{"at": Vector3(-22, 0, 184), "who": ["runner", "walker", "bloater", "walker"]},
	{"at": Vector3(-186, 0, -14), "who": ["walker", "runner", "walker", "spitter"]},
	{"at": Vector3(192, 0, -14), "who": ["brute", "walker", "walker"]},
	{"at": Vector3(186, 0, 186), "who": ["runner", "runner", "crawler"]},
	{"at": Vector3(-183, -5.85, 186), "who": ["riot", "walker", "riot", "bloater"], "deep": true},
]

var town: TownMap
var d: Dressing

func build() -> void:
	d = town.dressing
	_ground_kept()
	_poles()
	_church()
	_motel()
	_siding()
	_sawmill()
	_quarry()
	_diggings()
	_lookout()
	_bunker()
	d.flush()
	_wild()

## The holes that were here before you. Called when the ground is ready.
func holes() -> void:
	var g := town.dig
	var cut := func(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float) -> void:
		g.edit(false, Dig.BOX, PackedFloat32Array([x0, y0, z0, x1, y1, z1]))
	var ramp := func(x: float, y: float, z: float, r: float) -> void:
		g.edit(false, Dig.RAMP, PackedFloat32Array([x, y, z, r]))
	var scoop := func(x: float, y: float, z: float, r: float) -> void:
		g.edit(false, Dig.BALL, PackedFloat32Array([x, y, z, r]))
	var heap := func(x: float, z: float, r: float) -> void:
		g.edit(true, Dig.BALL, PackedFloat32Array([x, 0.25 - r * 0.45, z, r]))
	# the quarry: two steps down, a ramp on each, and a drive into the far wall
	var m := MINE
	cut.call(m.x - 12, -3, m.z - 12, m.x + 12, 2, m.z + 9)
	cut.call(m.x - 6, -6, m.z - 9, m.x + 9, -2, m.z + 3)
	ramp.call(m.x - 9, -3, m.z + 9, 2)
	ramp.call(m.x + 6, -6, m.z + 2.5, 2)
	cut.call(m.x - 1.5, -6, m.z - 17, m.x + 1.5, -3.2, m.z - 8)
	scoop.call(m.x, -4.4, m.z - 18, 2.3)
	scoop.call(m.x + 3, -4.6, m.z - 17.5, 1.7)
	for q in [[-16, 2, 2.6], [-16.5, -4, 2.2], [17, -8, 2.7]]:
		heap.call(m.x + q[0], m.z + q[1], q[2])
	# the diggings: shafts with what came out of them heaped alongside
	var r := RandomNumberGenerator.new()
	r.seed = 1854
	for i in 9:
		var a := i * 2.4
		var p := DIGGINGS + Vector3(cos(a), 0, sin(a)) * (6.0 + i * 1.5)
		var deep := 1.6 + r.randf() * 2.6
		for k in ceili(deep / 0.9):
			scoop.call(p.x, -k * 0.9, p.z, 1.05)
		scoop.call(p.x + 1.4, -0.3, p.z, 0.95)       # a way out of each of them
		if deep > 1.9:
			scoop.call(p.x + 1.3, -1.2, p.z + 0.5, 0.95)
		var away := Vector3(cos(a + 0.5), 0, sin(a + 0.5)) * 3.4
		heap.call(p.x + away.x, p.z + away.z, 1.6 + r.randf() * 0.7)
	# the bunker: one room, and a long ramp down
	var b := BUNKER
	cut.call(b.x - 6, DEEP, b.z - 6, b.x + 6, -2.4, b.z + 6)
	ramp.call(b.x, DEEP, b.z + 5.9, 2)
	ramp.call(b.x, -3, b.z + 11.8, 2)
	# the motel pool, dry for years
	cut.call(-24, -1.5, 183, -13.5, 1, 188.25)

func _ground_kept() -> void:
	var k := town.keep_clear
	for r in [Rect2(MINE.x - 20, MINE.z - 22, 40, 42), Rect2(DIGGINGS.x - 9, DIGGINGS.z - 9, 18, 18), Rect2(BUNKER.x - 9, BUNKER.z - 9, 18, 30), Rect2(LOOKOUT.x - 9, LOOKOUT.z - 9, 18, 18),
		Rect2(6, -207, 42, 28), Rect2(-42, 168, 39, 24), Rect2(-196, -60, 24, 110), Rect2(177, -39, 36, 32),
		# tracks out to them
		Rect2(5, -196, 8, 6), Rect2(178, -160, 5, 154), Rect2(-182, -172, 5, 166), Rect2(-184, 6, 5, 200), Rect2(183, 6, 5, 170)]:
		k.append(r)

## Power lines and wrecks along the rest of the roads.
func _poles() -> void:
	var lp := LP.new(190)
	for side in [-1.0, 1.0]:
		var prev := []
		for i in 4:
			var p := Vector3((side * (150.0 + i * 24.0)) + 6.0, 0, 7.4)
			lp.mat = LP.WOOD
			if absf(p.x) < 226.0 and i > 0:
				lp.cyl(p, p + Vector3(0, 8, 0), 0.16, 0.11, 6, Color("6e5a45"))
				lp.box(p + Vector3(0, 7.4, 0), Vector3(0.12, 0.14, 2.2), Color("6e5a45"))
				BuildKit.add_box_shape(town._colliders, Transform3D(), p + Vector3(0, 4, 0), Vector3(0.3, 8, 0.3))
			var ends := [p + Vector3(0, 7.62, -0.95), p + Vector3(0, 7.62, 0.95)]
			if prev:
				for w in 2:
					var last: Vector3 = prev[w]
					for s in range(1, 9):
						var t := s / 8.0
						var q: Vector3 = prev[w].lerp(ends[w], t) - Vector3(0, sin(t * PI) * 0.8, 0)
						lp.cyl(last, q, 0.015, 0.015, 3, Color("1f1f1f"))
						last = q
			prev = ends
	add_child(lp.node())
	for c in [[160, 1.9, 84, 2], [-164, -1.6, -80, 1], [2.0, -158, 12, 3], [-1.9, 166, 190, 0], [205, -1.8, 95, 0], [-208, 2.0, 70, 3], [1.7, 210, -8, 2], [-1.6, -214, 175, 1], [192, -30, 30, 1], [-8.5, 181, 90, 3], [-31, 181, 88, 0]]:
		town.harvest.append({"pos": Vector3(c[0], 0, c[1]), "yaw": deg_to_rad(c[2]), "kind": "wreck", "look": c[3]})
		town.solid.append(Rect2(c[0] - 1.3, c[1] - 1.3, 2.6, 2.6))
		town.keep_clear.append(Rect2(c[0] - 3, c[1] - 3, 6, 6))

# === church ===============================================================

func _church() -> void:
	town._house(15, -204, 4, 5, {"n": "WNNW", "s": "WNNW", "w": "WNDNW", "e": "WNWNW"}, Color("d6cdb8"), Color("4c4a50"), {"skin": LP.WOOD, "trim": Color("7a6a54"), "lining": Color("c2b79c"), "floor": Color("6d4f34")})
	# bell tower beside the door, with the bell still in it
	var p := Vector3(12.4, 0, -203.0)
	var k := d._kit(p)
	var white := Color("d6cdb8")
	for i in 22:
		k.box(LP.WOOD, Vector3(0, 0.15 + i * 0.3, 0), Vector3(2.4 - (i % 2) * 0.03, 0.3, 2.4 - (i % 2) * 0.03), white.darkened(0.04 * (i % 3)))
	for a in [-1.08, 1.08]:
		for b in [-1.08, 1.08]:
			k.box(LP.WOOD, Vector3(a, 7.6, b), Vector3(0.24, 2.0, 0.24), Color("7a6a54"))
	k.tube(LP.METAL, Transform3D(Basis(), Vector3(0, 7.0, 0)), [[0.0, 0.48, 0.48], [0.12, 0.42, 0.42], [0.55, 0.28, 0.28], [0.72, 0.14, 0.14], [0.74, 0.001, 0.001]], Color("a07c3a"), 18, 8)
	for i in 4:
		var a0 := TAU * i / 4.0 + PI / 4
		var a1 := a0 + PI / 2
		k.lp.mat = LP.TILES
		var c0 := Vector3(cos(a0) * 1.9, 8.6, sin(a0) * 1.9)
		var c1 := Vector3(cos(a1) * 1.9, 8.6, sin(a1) * 1.9)
		k.lp.tri(p + c1, p + c0, p + Vector3(0, 12.2, 0), Color("4c4a50"))
		k.lp.tri(p + c0, p + c1, p + Vector3(0, 8.6, 0), Color("3a383c"))
	k.box(LP.METAL, Vector3(0, 12.9, 0), Vector3(0.10, 1.5, 0.10), Color("c8b06a"))
	k.box(LP.METAL, Vector3(0, 13.1, 0), Vector3(0.10, 0.10, 0.9), Color("c8b06a"))
	d._solid(p, Vector3(2.4, 8.6, 2.4))
	# pews, a pulpit, hymn books on the floor
	for i in 4:
		for s in [-1.0, 1.0]:
			var q := Vector3(21.0 + s * 3.1, Dressing.F, -190.9 - i * 1.9 - 1.6)
			if i >= 2 and s < 0:
				continue
			d._open("pew", q)
			var b := d._kit(q, 180)
			b.slab(LP.WOOD, Vector3(0, 0.45, 0), Vector3(3.0, 0.06, 0.42), Color("6d4a2e"))
			b.slab(LP.WOOD, Vector3(0, 0.75, -0.21), Vector3(3.0, 0.62, 0.05), Color("7b5636"))
			for x in [-1.45, 1.45]:
				b.slab(LP.WOOD, Vector3(x, 0.45, 0), Vector3(0.07, 0.9, 0.5), Color("5f4129"))
			d._solid(q, Vector3(3.0, 0.9, 0.5))
			d._shut()
	d._counter(21.0, -201.5, 0, 1.8, false)
	d._rug(21.0, -196.0, 1.3, 9.0, Color("7a2a2a"))
	d._litter_inside(21, -196, 9, 11, 18)
	d._floor_lamp(18.4, -202.6, true); d._floor_lamp(23.3, -202.7, true)
	town._put("medical", "cupboard", 25.0, -203.2, 0); town._put("bedroom", "crate", 17.4, -191.3, 200)
	# the graveyard, a few of them a little too empty
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for i in 18:
		var g := Vector3(31.5 + (i % 6) * 2.6, 0, -203.0 + (i / 6) * 5.0 + r.randf_range(-0.3, 0.3))
		d._open("headstone", g)
		var h := d._kit(g, r.randf_range(-8, 8))
		var stone := Color("9b978c").darkened(r.randf() * 0.25)
		var lean := Basis(Vector3.RIGHT, r.randf_range(-0.16, 0.1)) * Basis(Vector3.BACK, r.randf_range(-0.1, 0.1))
		if i % 4 == 1:
			h.slab(LP.CONCRETE, lean * Vector3(0, 0.62, 0), Vector3(0.16, 1.24, 0.14), stone, 0.02, lean)
			h.slab(LP.CONCRETE, lean * Vector3(0, 0.88, 0), Vector3(0.72, 0.16, 0.14), stone, 0.02, lean)
		else:
			h.slab(LP.CONCRETE, lean * Vector3(0, 0.42, 0), Vector3(0.66, 0.84, 0.13), stone, 0.05, lean)
			h.slab(LP.CONCRETE, Vector3(0, 0.05, 0), Vector3(0.86, 0.12, 0.34), stone.darkened(0.1), 0.02)
		d._solid(g, Vector3(0.7, 0.95, 0.2), 0.0, false)
		d._shut()
	var lp := LP.new(78)
	for f in [[29.5, -206, 47, -206], [47, -206, 47, -187], [29.5, -187, 47, -187]]:
		town._fence(lp, Vector3(f[0], 0, f[1]), Vector3(f[2], 0, f[3]))
	town._sign_post(Vector3(8.0, 0, -189.5), "ST BARNABAS\nAll are welcome\nSunday 9 am", -90.0)
	d._paint_words(Vector3(14.86, 1.5, -191.2), -90, "THEY WOKE UP", 70, Color("4a1410"), false, 0.05)

# === motel ================================================================

func _motel() -> void:
	var inner := []
	for i in [2, 4, 6, 8]:
		inner.append([i, 0, 1, "W"])
		inner.append([i, 1, 1, "W"])
	town._house(-39, 171, 10, 2, {"s": "DNDNDNDNDN", "n": "WNWNWNWNWN", "w": "WW", "e": "WN"}, Color("8fb3ad"), Color("a8643a"), {"veranda": "s", "trim": Color("e6dfca"), "lining": Color("c9b8a0"), "inner": inner})
	for i in 5:
		var x := -39.0 + i * 6.0
		if i < 4:
			town._bed(x + 4.6, 172.6)
			d._picture(x + 1.6, 1.7, 171.13, 0, 0.7, 0.5, 0.05 * (i - 1))
		d._rug(x + 2.4, 174.6, 1.9, 1.4, [Color("7d3a30"), Color("3f5664"), Color("6e5a2c"), Color("4d5f52"), Color("5b3d5a")][i])
		d._litter_inside(x + 3, 174, 4, 4, 4)
	town._put("bedroom", "drawers", -38.3, 174.6, 90); town._put("bedroom", "drawers", -26.3, 174.4, 90); town._put("bedroom", "cupboard", -20.2, 171.6, 0)
	town._put("club", "fridge", -10.2, 171.8, 0); town._put("electronics", "crate", -10.0, 175.6, -60)
	d._counter(-12.6, 173.4, 0, 2.2)
	# neon: half the letters gone
	var s := Vector3(-6.6, 0, 168.4)
	var k := d._kit(s, 90)
	for z in [-1.4, 1.4]:
		k.rod(LP.METAL, Vector3(z, 0, 0), Vector3(z, 6.0, 0), 0.07, Color("6f7676"))
	k.slab(LP.PAINT, Vector3(0, 4.9, 0), Vector3(4.4, 2.2, 0.22), Color("23324a"), 0.03)
	k.slab(LP.PAINT, Vector3(0, 3.4, 0), Vector3(2.6, 0.6, 0.18), Color("7a2a2a"), 0.02)
	d._solid(s, Vector3(0.3, 6, 3.0))
	for yaw in [90.0, -90.0]:
		var out := 0.13 if yaw > 0 else -0.13
		var l := town._sign(s + Vector3(out, 5.1, 0), "STAR  IGHT\nM TEL", Color("ff8fb0"), 110)
		l.rotation_degrees.y = yaw
		l.shaded = false
		var v := town._sign(s + Vector3(out, 3.4, 0), "VACANCY", Color("7fe08a"), 64)
		v.rotation_degrees.y = yaw
		v.shaded = false
	var glow := OmniLight3D.new()
	glow.light_color = Color("ff6a9a")
	glow.omni_range = 11.0
	glow.position = s + Vector3(0, 4.6, 0)
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 70.0
	d.add_child(glow)
	d._lamps.append({"light": glow, "bulb": null, "base": 2.4, "faulty": 1, "seed": 3.3})
	# the pool: tiles round a dry hole
	var pk := d._kit(Vector3(-18.75, 0, 185.6))
	for a in [-1.0, 1.0]:
		pk.slab(LP.TILES, Vector3(0, 0.05, 3.1 * a), Vector3(12.0, 0.12, 0.95), Color("cfd8d6"), 0.02)
		pk.slab(LP.TILES, Vector3(5.7 * a, 0.05, 0), Vector3(0.95, 0.12, 5.3), Color("cfd8d6"), 0.02)
		pk.slab(LP.TILES, Vector3(0, -0.70, 2.55 * a), Vector3(10.5, 1.5, 0.10), Color("6fa6b4"), 0.01)
		pk.slab(LP.TILES, Vector3(5.18 * a, -0.70, 0), Vector3(0.10, 1.5, 5.1), Color("6fa6b4"), 0.01)
	pk.slab(LP.TILES, Vector3(0, -1.42, 0), Vector3(10.4, 0.10, 5.2), Color("7fb0bb"), 0.01)
	town.block(Transform3D(), Vector3(-18.75, -1.42, 185.6), Vector3(10.4, 0.10, 5.2))
	# steps out at the shallow end
	for i in 4:
		pk.slab(LP.TILES, Vector3(-4.9 + i * 0.36, -0.22 - i * 0.34, 0), Vector3(0.40, 0.10, 2.4), Color("cfd8d6"), 0.02)
	BuildKit.add_box_shape(town._colliders, Transform3D(Basis(Vector3.BACK, -0.74), Vector3(-18.75 - 4.35, -0.72, 185.6)), Vector3.ZERO, Vector3(2.1, 0.12, 2.4))
	d._trolley(Vector3(-16.2, -1.37, 186.4), 70, true)
	d._suitcase(Vector3(-27.5, 0, 180.0), Color("7a4a2c")); d._suitcase(Vector3(-14.2, 0, 179.6), Color("2b4356"), false)
	d._bin(Vector3(-6.8, 0, 176.0), 10, true); d._bag(Vector3(-7.6, 0, 177.2), 0.9)
	d._litter(Vector3(-22, 0.02, 180), 9.0, 26)

# === rail siding ==========================================================

func _siding() -> void:
	var x := -186.0
	var r := RandomNumberGenerator.new()
	r.seed = 31
	for i in 64:
		var z := -226.0 + i * 7.2
		if absf(z + 3.6) < 4.5:
			continue
		var k := d._kit(Vector3(x, 0, z + 3.6))
		k.slab(LP.CONCRETE, Vector3(0, 0.05, 0), Vector3(3.3, 0.16, 7.2), Color("8a7f72"), 0.05)
		for q in 11:
			k.box(LP.WOOD, Vector3(0, 0.15, -3.3 + q * 0.655), Vector3(2.5, 0.12, 0.24), Color("5d4a38").darkened(r.randf() * 0.25), Basis(Vector3.UP, r.randf_range(-0.03, 0.03)))
		for s in [-0.75, 0.75]:
			k.box(LP.RUST, Vector3(s, 0.27, 0), Vector3(0.07, 0.14, 7.2), Color("8a5a40"))
	for s in [-0.75, 0.75]:
		d._kit(Vector3(x, 0, 0)).box(LP.METAL, Vector3(s, 0.04, 0), Vector3(0.10, 0.03, 9.0), Color("8f9496"))
	# crossing lights
	for q in [[-181.5, -6.4, 90], [-190.5, 6.4, -90]]:
		var p := Vector3(q[0], 0, q[1])
		var k := d._kit(p, q[2])
		k.rod(LP.METAL, Vector3.ZERO, Vector3(0, 3.2, 0), 0.05, Color("b9bdb8"))
		for a in [-1.0, 1.0]:
			k.box(LP.PAINT, Vector3(0, 2.95, 0.05), Vector3(1.5, 0.17, 0.02), Color("e6e2d2"), Basis(Vector3.BACK, 0.7 * a))
			k.ball(LP.PLASTIC, Vector3(0.34 * a, 2.2, 0.08), Vector3(0.13, 0.13, 0.05), Color("8a1f1a"))
		d._solid(p, Vector3(0.15, 3.2, 0.15))
	# goods wagons: two shut, one you can climb into
	_wagon(Vector3(x, 0, -24), Color("7a3f2f"), false); _wagon(Vector3(x, 0, -36.5), Color("4f5d4a"), true); _wagon(Vector3(x, 0, -49), Color("5d5a54"), false)
	_wagon(Vector3(x, 0, 34), Color("7a3f2f"), true)
	town._put("hardware", "crate", x - 0.9, -38.8, 30); town.containers[-1].pos.y = 1.13
	town._put("crate", "crate", x + 0.9, 31.7, -20); town.containers[-1].pos.y = 1.13
	# the station
	town._house(-180, 12, 4, 2, {"n": "NDWN", "s": "WNNW", "w": "WD", "e": "WN"}, Color("b27a52"), Color("6a4438"), {"veranda": "n", "skin": LP.BRICK, "trim": Color("3f5b4d"), "lining": Color("b9a98a"), "inner": [[2, 0, 1, "W"], [2, 1, 1, "D"]]})
	d._counter(-172.4, 15.0, 90, 2.0); d._rack(-170.0, 17.3, 180)
	town._put("club", "locker", -179.2, 17.3, 180); town._put("electronics", "crate", -169.0, 12.8, -30); town._put("shop", "shelf", -173.0, 17.3, 180)
	d._litter_inside(-174, 15, 10, 4, 14)
	town._board(Vector3(-174, 2.68, 11.84), "PINEBROOK SIDING", Color("3f5b4d"), 4.8)
	for q in [Vector3(-182.5, 0, 9.0), Vector3(-176.5, 0, 9.2)]:
		d._suitcase(q, Color("5a4630"), q.x < -180)
	# sleepers stacked by the line, and a water tower for the old steam engines
	for i in 3:
		_log_stack(Vector3(-191.5, 0, -18.0 - i * 4.2), 90, false)
	var w := Vector3(-192.5, 0, 22)
	var wk := d._kit(w)
	for a in [-1.3, 1.3]:
		for b in [-1.3, 1.3]:
			wk.box(LP.WOOD, Vector3(a, 2.4, b), Vector3(0.24, 4.8, 0.24), Color("6e5a45"))
			d._solid(w + Vector3(a, 0, b), Vector3(0.26, 4.8, 0.26))
	wk.tube(LP.TIN, Transform3D(Basis(), Vector3(0, 4.85, 0)), [[0.0, 0.001, 0.001], [0.0, 1.9, 1.9], [2.2, 1.9, 1.9], [2.2, 2.0, 2.0], [3.0, 0.001, 0.001]], Color("8a5a40"), 22, 12)

func _wagon(p: Vector3, col: Color, open: bool) -> void:
	var k := d._kit(p)
	k.slab(LP.METAL, Vector3(0, 0.95, 0), Vector3(2.5, 0.22, 11.0), Color("2f3234"), 0.02)
	for z in [-4.0, -2.9, 2.9, 4.0]:
		for s in [-0.75, 0.75]:
			k.tube(LP.METAL, Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(s, 0.62, z)), [[-0.06, 0.001, 0.001], [-0.06, 0.36, 0.36], [0.06, 0.36, 0.36], [0.06, 0.001, 0.001]], Color("3b3f42"), 16, 4)
	var b := func(c: Vector3, s: Vector3, tint: Color) -> void:
		k.box(LP.WOOD, c, s, tint)
	for i in 18:
		var z := -5.2 + i * 0.612
		for s in [-1.0, 1.0]:
			if open and s > 0 and absf(z) < 1.4:
				continue
			b.call(Vector3(1.2 * s, 2.25, z), Vector3(0.07, 2.4, 0.60), col.darkened(0.10 * (i % 3)))
		b.call(Vector3(0, 3.48, z), Vector3(2.5, 0.08, 0.61), Color("6f7676"))
	for e in [-1.0, 1.0]:
		for i in 4:
			b.call(Vector3(-0.9 + i * 0.6, 2.25, 5.47 * e), Vector3(0.59, 2.4, 0.07), col.darkened(0.08 * (i % 2)))
	if open:
		b.call(Vector3(1.28, 2.2, 2.3), Vector3(0.06, 2.3, 1.9), col.darkened(0.25))
		k.box(LP.WOOD, Vector3(2.05, 0.52, 0), Vector3(1.9, 0.07, 1.5), Color("8d7550"), Basis(Vector3.BACK, -0.58))
		BuildKit.add_box_shape(town._colliders, Transform3D(Basis(Vector3.BACK, -0.58), p + Vector3(2.05, 0.52, 0)), Vector3.ZERO, Vector3(2.0, 0.10, 1.5))
	# walls one by one, so the open one can be walked into
	var t := Transform3D(Basis(), p)
	for w in [[Vector3(0, 0.95, 0), Vector3(2.5, 0.24, 11.0)], [Vector3(0, 0.40, 0), Vector3(1.9, 0.8, 10.0)], [Vector3(-1.2, 2.25, 0), Vector3(0.1, 2.5, 11)], [Vector3(0, 2.25, 5.47), Vector3(2.5, 2.5, 0.1)], [Vector3(0, 2.25, -5.47), Vector3(2.5, 2.5, 0.1)], [Vector3(0, 3.48, 0), Vector3(2.5, 0.1, 11)]]:
		town.block(t, w[0], w[1])
	if open:
		for s in [-1.0, 1.0]:
			town.block(t, Vector3(1.2, 2.25, 3.45 * s), Vector3(0.1, 2.5, 4.1))
	else:
		town.block(t, Vector3(1.2, 2.25, 0), Vector3(0.1, 2.5, 11))
	town.zone(Rect2(p.x - 1.2, p.z - 5.5, 2.4, 11.0))

# === sawmill ==============================================================

func _log_stack(p: Vector3, yaw: float, round_ := true) -> void:
	d._open("logs", p)
	var k := d._kit(p, yaw)
	var r := k.lp.rng
	for row in 3:
		for i in 4 - row:
			var c := Vector3(0, 0.24 + row * 0.40, (-0.75 + i * 0.5 + row * 0.25))
			if round_:
				k.rod(LP.BARK, c - Vector3(1.9, 0, 0), c + Vector3(1.9, 0, 0), 0.23, Color("7b6650").darkened(r.randf() * 0.2), 0.21, 12)
				for e in [-1.0, 1.0]:
					k.rod(LP.WOOD, c + Vector3(1.90 * e, 0, 0), c + Vector3(1.91 * e, 0, 0), 0.19, Color("c9a873"), -1.0, 12)
			else:
				k.box(LP.WOOD, c, Vector3(2.6, 0.3, 0.44), Color("5d4a38").darkened(r.randf() * 0.25))
	d._solid(p, Vector3(3.8 if round_ else 2.6, 1.25, 2.0), deg_to_rad(yaw))
	d._shut()

func _sawmill() -> void:
	town._house(183, -36, 5, 4, {"s": "DDNDD", "n": "WNWNW", "w": "WNDW", "e": "WNNW"}, Color("9a8a70"), Color("8f9a9b"), {"skin": LP.TIN, "lining": Color.BLACK, "trim": Color("5b4a34"), "floor": Color("7d6a4c")})
	town._board(Vector3(190.5, 2.72, -23.82), "GREENGULLY SAWMILL", Color("5b4a34"), 6.0)
	# the big saw on its bench
	var p := Vector3(191.0, Dressing.F, -30.0)
	d._open("workshop", p)
	var k := d._kit(p)
	k.slab(LP.METAL, Vector3(0, 0.80, 0), Vector3(3.4, 0.10, 1.2), Color("5b6165"), 0.01)
	for x in [-1.5, 1.5]:
		for z in [-0.5, 0.5]:
			k.box(LP.METAL, Vector3(x, 0.4, z), Vector3(0.10, 0.8, 0.10), Color("3b3f42"))
	k.tube(LP.METAL, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.85, 0)), [[-0.006, 0.001, 0.001], [-0.006, 0.52, 0.52], [0.006, 0.52, 0.52], [0.006, 0.001, 0.001]], Color("b5b9b6"), 28, 3)
	k.rod(LP.BARK, Vector3(-1.9, 1.06, 0.3), Vector3(-0.6, 1.06, 0.3), 0.20, Color("7b6650"), -1.0, 12)
	d._solid(p, Vector3(3.4, 1.0, 1.2))
	d._shut()
	for q in [Vector3(188.5, 0.07, -29.0), Vector3(193.6, 0.07, -31.0), Vector3(191.0, 0.07, -28.6)]:
		d._kit(q).ball(LP.DIRT, Vector3.ZERO, Vector3(0.9, 0.22, 0.8), Color("c9a873"), 12)
	town._put("hardware", "toolbox", 184.0, -26.0, 90); town._put("hardware", "shelf", 196.8, -33.0, -90); town._put("tools", "crate", 185.0, -35.0, 15)
	d._litter_inside(190, -30, 12, 9, 10)
	for q in [[201.0, -33.0, 90], [204.4, -33.0, 90], [201.0, -27.6, 90], [204.4, -27.6, 88], [200.5, -18.0, 0], [200.5, -14.6, 4]]:
		_log_stack(Vector3(q[0], 0, q[1]), q[2])
	d._drum(Vector3(181.6, 0, -30.0), Outskirts.RED); d._drum(Vector3(181.4, 0, -28.9), Outskirts.RED)
	d._tyres(Vector3(199.4, 0, -22.4), 4)

# === quarry ===============================================================

func _quarry() -> void:
	var m := MINE
	town._house(156, -207, 3, 2, {"s": "NDW", "n": "WNW", "w": "WW", "e": "WN"}, Color("c79a34"), Color("7d8a8c"), {"skin": LP.TIN, "trim": Color("2f2f2f"), "lining": Color("a9a596"), "floor": Color("77736b")})
	town._board(Vector3(160.5, 2.68, -200.82), "PINEBROOK QUARRY", Color("2f2f2f"), 4.4)
	town._put("tools", "toolbox", 157.0, -202.6, 90); town._put("hardware", "locker", 164.2, -205.4, -90); d._desk(160.2, -205.9, 0)
	town._sign_post(Vector3(174.5, 0, -152.0), "QUARRY\nHard hats on\nBlasting 2 pm", 0.0)
	d._cone(Vector3(168.5, 0, -161.0)); d._cone(Vector3(173.6, 0, -161.4), true)
	# a conveyor over a heap of gravel
	var p := Vector3(199.0, 0, -180.0)
	var k := d._kit(p, 90)
	for s in [-0.45, 0.45]:
		k.box(LP.METAL, Vector3(0, 2.1, s), Vector3(9.4, 0.22, 0.08), Color("c79a34"), Basis(Vector3.BACK, 0.42))
	k.box(LP.RUBBER, Vector3(0, 2.2, 0), Vector3(9.3, 0.05, 0.82), Color("1d1e1f"), Basis(Vector3.BACK, 0.42))
	for x in [-2.6, 2.6]:
		for s in [-0.5, 0.5]:
			k.rod(LP.METAL, Vector3(x, 0, s * 1.6), Vector3(x, 2.1 + x * 0.44, s), 0.05, Color("8a8f8f"))
	for i in 4:
		k.ball(LP.CONCRETE, Vector3(5.2 + i * 0.25 - 0.4, 0.1, i * 0.3 - 0.4), Vector3(2.4, 1.7 - i * 0.2, 2.2), Color("8b857a").darkened(0.05 * i), 14)
	d._solid(p + Vector3(0, 0, -5.0), Vector3(4.0, 1.4, 4.0)); d._solid(p, Vector3(1.0, 2.0, 5.0))
	# an ore cart on the quarry floor, and props holding up the drive
	var c := Vector3(m.x - 1.0, DEEP, m.z - 5.0)
	var ck := d._kit(c, 20)
	ck.slab(LP.RUST, Vector3(0, 0.75, 0), Vector3(1.0, 0.75, 1.6), Color("7a4a34"), 0.04)
	ck.ball(LP.CONCRETE, Vector3(0, 1.08, 0), Vector3(0.45, 0.22, 0.72), Color("8a5a3c"), 10)
	for a in [-0.42, 0.42]:
		for b in [-0.5, 0.5]:
			ck.tube(LP.METAL, Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(a, 0.2, b)), [[-0.04, 0.001, 0.001], [-0.04, 0.2, 0.2], [0.04, 0.2, 0.2], [0.04, 0.001, 0.001]], Color("3b3f42"), 14, 4)
	town.block(Transform3D(Basis(Vector3.UP, deg_to_rad(20)), c), Vector3(0, 0.6, 0), Vector3(1.1, 1.2, 1.7))
	for i in 3:
		var z := m.z - 9.6 - i * 2.9
		var t := d._kit(Vector3(m.x, DEEP, z))
		for s in [-1.25, 1.25]:
			t.box(LP.WOOD, Vector3(s, 1.3, 0), Vector3(0.22, 2.6, 0.22), Color("6e5a45"))
		t.box(LP.WOOD, Vector3(0, 2.66, 0), Vector3(2.9, 0.24, 0.26), Color("6e5a45").darkened(0.1))
	var l := OmniLight3D.new()
	l.light_color = Color("ffb060")
	l.omni_range = 9.0
	l.position = Vector3(m.x, DEEP + 2.3, m.z - 12.0)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	d.add_child(l)
	d._lamps.append({"light": l, "bulb": null, "base": 1.6, "faulty": 2, "seed": 9.1})
	_put_at("hardware", "crate", Vector3(m.x + 3.4, DEEP + 0.02, m.z - 17.6), 200)
	_put_at("tools", "toolbox", Vector3(m.x + 7.6, DEEP + 0.02, m.z - 7.6), -40)
	d._fire_drum(Vector3(m.x - 14.6, 0, m.z + 12.6))

func _put_at(kind: String, look: String, p: Vector3, yaw: float) -> void:
	town._put(kind, look, p.x, p.z, yaw)
	town.containers[-1].pos.y = p.y

# === gold diggings ========================================================

func _diggings() -> void:
	var p := DIGGINGS
	d._tent(p + Vector3(-2.5, 0, -1.0), 30)
	d._fire_drum(p + Vector3(2.0, 0, 1.5))
	# a windlass over the deepest shaft
	var k := d._kit(p + Vector3(3.2, 0, -3.6), 20)
	for s in [-1.0, 1.0]:
		for z in [-0.5, 0.5]:
			k.rod(LP.WOOD, Vector3(s, 0, z), Vector3(s, 1.3, 0), 0.05, Color("6e5a45"))
	k.rod(LP.WOOD, Vector3(-1.3, 1.25, 0), Vector3(1.3, 1.25, 0), 0.10, Color("7b6148"))
	k.rod(LP.CLOTH, Vector3(0, 1.15, 0), Vector3(0, 0.3, 0), 0.015, Color("b8a06e"))
	k.tube(LP.WOOD, Transform3D(), [[0.05, 0.13, 0.13], [0.32, 0.17, 0.17]], Color("7b6148"), 12, 4)
	town._put("tools", "crate", p.x - 4.8, p.z + 2.6, 50); town._put("camp", "crate", p.x + 1.0, p.z - 2.4, -15)
	town._sign_post(Vector3(-174.5, 0, -150.0), "OLD DIGGINGS\n1854\nMind the holes", 0.0)

# === lookout ==============================================================

func _lookout() -> void:
	var p := LOOKOUT
	town.outskirts._watchtower(p)
	d._tent(p + Vector3(-5.5, 0, 2.0), 90)
	d._crate(p + Vector3(4.2, 0, 1.0), 10)
	town._put("camp", "crate", p.x - 4.0, p.z - 3.6, 30); town._put("club", "locker", p.x + 5.4, p.z - 2.2, -90)
	_put_at("army", "crate", p + Vector3(-0.9, 3.0, -0.9), 20)
	town._sign_post(Vector3(181.0, 0, 173.0), "RANGER LOOKOUT\nFire danger:\nEXTREME", 180.0)
	_log_stack(p + Vector3(6.0, 0, 4.0), 40)

# === bunker ===============================================================

func _bunker() -> void:
	var b := BUNKER
	var grey := Color("8b8a84")
	var k := d._kit(Vector3(b.x, DEEP, b.z))
	var slab := func(c: Vector3, s: Vector3) -> void:
		k.slab(LP.CONCRETE, c, s, grey.darkened(0.04 * (int(c.x * 3 + c.z) % 3)), 0.02)
		town.block(Transform3D(Basis(), Vector3(b.x, DEEP, b.z)), c, s)
	slab.call(Vector3(0, 0.02, 0), Vector3(11.9, 0.12, 11.9))
	slab.call(Vector3(0, 3.40, 0), Vector3(11.9, 0.30, 11.9))
	slab.call(Vector3(-5.8, 1.7, 0), Vector3(0.25, 3.4, 11.9)); slab.call(Vector3(5.8, 1.7, 0), Vector3(0.25, 3.4, 11.9)); slab.call(Vector3(0, 1.7, -5.8), Vector3(11.9, 3.4, 0.25))
	for s in [-1.0, 1.0]:
		slab.call(Vector3(3.55 * s, 1.7, 5.8), Vector3(4.7, 3.4, 0.25))
		slab.call(Vector3(1.6 * s, 1.55, 0), Vector3(0.35, 3.1, 0.35))
	slab.call(Vector3(0, 3.05, 5.8), Vector3(2.5, 0.7, 0.25))
	# a wall across the back, with a gap: the store room
	slab.call(Vector3(-3.6, 1.7, -2.4), Vector3(4.2, 3.4, 0.2)); slab.call(Vector3(3.2, 1.7, -2.4), Vector3(5.0, 3.4, 0.2))
	# bunks, a radio desk, drums
	for i in 2:
		for y in [0.45, 1.5]:
			k.slab(LP.METAL, Vector3(-4.6, y, 0.4 + i * 2.5), Vector3(0.95, 0.06, 2.0), Color("4b5239"), 0.01)
			k.slab(LP.CLOTH, Vector3(-4.6, y + 0.10, 0.4 + i * 2.5), Vector3(0.9, 0.14, 1.9), Color("6b6f55"), 0.04)
		for z in [-0.98, 0.98]:
			for x in [-5.05, -4.15]:
				k.rod(LP.METAL, Vector3(x, 0, 0.4 + i * 2.5 + z), Vector3(x, 1.9, 0.4 + i * 2.5 + z), 0.025, Color("3b3f42"))
		town.block(Transform3D(Basis(), Vector3(b.x, DEEP, b.z)), Vector3(-4.6, 0.95, 0.4 + i * 2.5), Vector3(1.0, 1.9, 2.0))
	k.slab(LP.WOOD, Vector3(4.6, 0.78, 1.5), Vector3(0.9, 0.06, 2.2), Color("7b6b48"))
	for z in [0.6, 2.4]:
		k.box(LP.WOOD, Vector3(4.6, 0.4, z), Vector3(0.8, 0.76, 0.06), Color("6b5c3e"))
	k.slab(LP.PLASTIC, Vector3(4.8, 1.0, 1.2), Vector3(0.35, 0.38, 0.7), Color("454b38"), 0.02)
	k.slab(LP.EYE, Vector3(4.61, 1.05, 1.1), Vector3(0.02, 0.14, 0.3), Color("2a5a3a"), 0.01)
	town.block(Transform3D(Basis(), Vector3(b.x, DEEP, b.z)), Vector3(4.6, 0.5, 1.5), Vector3(0.9, 1.0, 2.2))
	d._paint_words(Vector3(b.x + 3.0, DEEP + 1.9, b.z - 2.28), 0, "DAY 9\nTHE DOOR HELD\nWE DIDN'T", 54, Color("4a1410"), false, 0.04)
	_put_at("army", "locker", Vector3(b.x - 4.4, DEEP + 0.09, b.z - 5.3), 0); _put_at("army", "crate", Vector3(b.x - 1.0, DEEP + 0.09, b.z - 4.9), 10); _put_at("police", "locker", Vector3(b.x + 2.6, DEEP + 0.09, b.z - 5.3), 0)
	_put_at("medical", "crate", Vector3(b.x + 4.8, DEEP + 0.09, b.z - 3.6), -80); _put_at("kitchen", "cupboard", Vector3(b.x + 5.2, DEEP + 0.09, b.z + 4.2), -90); _put_at("electronics", "crate", Vector3(b.x + 3.4, DEEP + 0.09, b.z + 4.9), 170)
	for q in [Vector3(0, 2.9, 2.0), Vector3(-2.0, 2.9, -4.2)]:
		var l := OmniLight3D.new()
		l.light_color = Color("ff4a30")
		l.omni_range = 9.0
		l.position = Vector3(b.x, DEEP, b.z) + q
		l.distance_fade_enabled = true
		l.distance_fade_begin = 40.0
		d.add_child(l)
		d._lamps.append({"light": l, "bulb": null, "base": 1.5, "faulty": 1 if q.x == 0.0 else 0, "seed": q.z, "always": true})
		k.slab(LP.LAMP, q + Vector3(0, 0.28, 0), Vector3(0.3, 0.1, 0.16), Color("c23a24"), 0.03)
	# above ground: a hatchway of sandbags and a mast
	for s in [-1.0, 1.0]:
		d._sandbags(Vector3(b.x + 2.4 * s, 0, b.z + 14.0), 90, 7, 4)
	var mast := Vector3(b.x + 7.0, 0, b.z + 2.0)
	var mk := d._kit(mast)
	for i in 3:
		var a := TAU * i / 3.0
		mk.rod(LP.METAL, Vector3(cos(a) * 0.45, 0, sin(a) * 0.45), Vector3(cos(a) * 0.12, 14.0, sin(a) * 0.12), 0.035, Color("a33a28"), 0.025, 6)
	for y in 13:
		for i in 3:
			var a := TAU * i / 3.0
			var b0 := Vector3(cos(a), 0, sin(a)) * (0.45 - y * 0.024)
			var b1 := Vector3(cos(a + TAU / 3), 0, sin(a + TAU / 3)) * (0.45 - y * 0.024)
			mk.rod(LP.METAL, b0 + Vector3(0, 0.5 + y, 0), b1 + Vector3(0, 1.1 + y, 0), 0.014, Color("c9c4b4"), -1.0, 4)
	d._solid(mast, Vector3(0.9, 14, 0.9))
	d._jersey(Vector3(b.x - 5, 0, b.z + 20), 15); d._jersey(Vector3(b.x + 4.5, 0, b.z + 20.6), -20)
	town._sign_post(Vector3(-177.0, 0, 176.0), "KEEP OUT\nGovernment land", 180.0)

# === trees, berries =======================================================

func _wild() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 2207
	var far := Data.MAP_HALF - 4.0
	var cells := {}
	for h in town.harvest:
		cells[Vector2i(floori(h.pos.x / 5.0), floori(h.pos.z / 5.0))] = true
	var made := 0
	var tries := 0
	while made < 400 and tries < 9000:
		tries += 1
		var p := Vector2(r.randf_range(-far, far), r.randf_range(-far, far))
		if maxf(absf(p.x), absf(p.y)) < 149.0 or not town.is_clear(p, 1.0):
			continue
		var c := Vector2i(floori(p.x / 5.0), floori(p.y / 5.0))
		if cells.has(c):
			continue
		cells[c] = true
		made += 1
		var berry := made % 22 == 0
		town.harvest.append({"pos": Vector3(p.x, 0, p.y), "yaw": r.randf() * TAU, "kind": "berries" if berry else "tree", "look": 0 if berry else r.randi() % 5})
