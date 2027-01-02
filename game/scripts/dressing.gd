class_name Dressing
extends Node3D
## Everything that makes Pinebrook look lived in, and then left in a hurry:
## furniture, fences, bins, barricades, landmarks, street lamps, fires and birds.
## Only looks, plus simple colliders on the big things.

const AREA := 36.0
var town: TownMap
var _areas := {}
var _lamps := []              # {light, bulb, base, faulty}
var _air: Array[GPUParticles3D] = []
var _crows: Array[Node3D] = []
var _dust: GPUParticles3D
var _t := 0.0
var _lit := -1.0
var _lit_from := 0

func build(p_town: TownMap) -> void:
	town = p_town
	_homes()
	_shops()
	_street()
	_outbreak()
	_landmarks()
	_street_lamps()

## Turns what has been drawn so far into meshes.
func flush() -> void:
	for k in _areas:
		add_child(_areas[k].node())
	_areas.clear()

## Called once the outskirts have added their share.
func finish() -> void:
	flush()
	_birds()
	_dust = _leaves_in_wind()
	add_child(_dust)
	_air.append(_dust)
	Gfx.changed.connect(_apply)
	_apply()

func _apply() -> void:
	for p in _air:
		p.emitting = Gfx.v.air > 0
		p.visible = Gfx.v.air > 0

## Shapes near each other share a mesh, so far-off parts of town can be skipped.
func _at(p: Vector3) -> LP:
	if town._prop:
		return town._prop.lp
	var k := Vector2i(floori(p.x / AREA), floori(p.z / AREA))
	if not _areas.has(k):
		_areas[k] = LP.new(k.x * 31 + k.y * 7 + 5000)
	return _areas[k]

## What is drawn between these two is one thing that can be smashed (see Data.PROPS).
func _open(kind: String, p: Vector3) -> void:
	_lit_from = _lamps.size()
	town.open_prop(kind, p)

func _shut() -> Prop:
	var q := town.shut_prop()
	q.lamps = _lamps.slice(_lit_from)
	return q

func _solid(p: Vector3, size: Vector3, yaw := 0.0, walk_round := true) -> void:
	town.block(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, size.y / 2, 0), size)
	if walk_round:
		var w := absf(cos(yaw)) * size.x + absf(sin(yaw)) * size.z
		var d := absf(sin(yaw)) * size.x + absf(cos(yaw)) * size.z
		town.zone(Rect2(p.x - w / 2, p.z - d / 2, w, d))
	town.keep_clear.append(Rect2(p.x - 0.4, p.z - 0.4, 0.8, 0.8).grow(maxf(size.x, size.z) / 2))

## Draws with the front facing +Z before turning, like the containers.
class Kit:
	var lp: LP
	var t: Transform3D
	func _init(p_lp: LP, p: Vector3, yaw_deg: float) -> void:
		lp = p_lp
		t = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), p)
	func slab(m: int, c: Vector3, s: Vector3, col: Color, bevel := 0.015, b := Basis.IDENTITY) -> void:
		lp.mat = m
		lp.slab(t * c, s, col, bevel, t.basis * b)
	func box(m: int, c: Vector3, s: Vector3, col: Color, b := Basis.IDENTITY) -> void:
		lp.mat = m
		lp.box(t * c, s, col, t.basis * b)
	func rod(m: int, a: Vector3, b: Vector3, r: float, col: Color, r2 := -1.0, sides := 8) -> void:
		lp.mat = m
		lp.rod(t * a, t * b, r, r if r2 < 0.0 else r2, col, sides)
	func ball(m: int, c: Vector3, r: Vector3, col: Color, sides := 10) -> void:
		lp.mat = m
		lp.ball(t * c, r, col, sides, sides * 2 / 3, t.basis)
	func tube(m: int, off: Transform3D, rings: Array, col: Color, sides := 14, steps := 8) -> void:
		lp.mat = m
		lp.tube(t * off, rings, sides, steps, col)

func _kit(p: Vector3, yaw := 0.0) -> Kit:
	return Kit.new(_at(p), p, yaw)

# === furniture ============================================================

const F := 0.07        # floor height indoors

func _sofa(x: float, z: float, yaw: float, col: Color) -> void:
	var p := Vector3(x, F, z)
	_open("sofa", p)
	var k := _kit(p, yaw)
	k.slab(LP.CLOTH, Vector3(0, 0.22, 0), Vector3(1.9, 0.26, 0.80), col.darkened(0.12), 0.05)
	for i in 2:
		k.slab(LP.CLOTH, Vector3(-0.41 + i * 0.82, 0.41, 0.06), Vector3(0.79, 0.17, 0.66), col, 0.06, Basis(Vector3.UP, 0.03 * (i * 2 - 1)))
		k.slab(LP.CLOTH, Vector3(-0.41 + i * 0.82, 0.68, -0.24), Vector3(0.78, 0.46, 0.18), col, 0.07, Basis(Vector3.RIGHT, -0.18))
	for s in [-1.0, 1.0]:
		k.slab(LP.CLOTH, Vector3(0.90 * s, 0.38, 0.0), Vector3(0.20, 0.46, 0.82), col.darkened(0.06), 0.07)
		for q in [-0.32, 0.32]:
			k.box(LP.WOOD, Vector3(0.85 * s, 0.05, q), Vector3(0.06, 0.10, 0.06), Color("3b2a1c"))
	k.slab(LP.STRIPES, Vector3(0.62, 0.58, 0.0), Vector3(0.40, 0.36, 0.13), Color("a8763a"), 0.06, Basis(Vector3.RIGHT, -0.5) * Basis(Vector3.BACK, 0.3))
	_solid(p, Vector3(1.9, 0.8, 0.8), deg_to_rad(yaw))
	_shut()

func _tv(x: float, z: float, yaw: float) -> void:
	var p := Vector3(x, F, z)
	_open("tv", p)
	var k := _kit(p, yaw)
	k.slab(LP.WOOD, Vector3(0, 0.26, 0), Vector3(1.2, 0.46, 0.42), Color("6b4a30"))
	for s in [-1.0, 1.0]:
		k.box(LP.WOOD, Vector3(0.30 * s, 0.26, 0.215), Vector3(0.54, 0.36, 0.015), Color("7d5940"))
	# a heavy old set with a cracked tube
	k.slab(LP.PLASTIC, Vector3(0, 0.77, -0.02), Vector3(0.74, 0.56, 0.38), Color("2a2826"), 0.03)
	k.slab(LP.EYE, Vector3(-0.05, 0.79, 0.175), Vector3(0.54, 0.42, 0.02), Color("171c1e"), 0.03)
	for i in 7:
		var a := i * 0.9 + 0.3
		k.rod(LP.ENAMEL, Vector3(-0.11, 0.83, 0.186), Vector3(-0.11 + cos(a) * 0.17, 0.83 + sin(a) * 0.14, 0.186), 0.0015, Color("9aa5a8"), 0.0008, 4)
	for i in 2:
		k.rod(LP.PLASTIC, Vector3(0.30, 0.90 - i * 0.1, 0.17), Vector3(0.30, 0.90 - i * 0.1, 0.195), 0.022, Color("8d8878"))
	for s in [-1.0, 1.0]:
		k.rod(LP.METAL, Vector3(0, 1.05, -0.05), Vector3(0.26 * s, 1.42, -0.12), 0.004, Color("a3a8a8"), 0.003, 5)
	_solid(p, Vector3(1.2, 1.0, 0.42), deg_to_rad(yaw))
	_shut()

func _books(x: float, z: float, yaw: float) -> void:
	var p := Vector3(x, F, z)
	_open("books", p)
	var k := _kit(p, yaw)
	var wood := Color("5f4129")
	for s in [-1.0, 1.0]:
		k.box(LP.WOOD, Vector3(0.58 * s, 0.95, 0), Vector3(0.04, 1.9, 0.28), wood)
	k.box(LP.WOOD, Vector3(0, 0.95, -0.13), Vector3(1.16, 1.9, 0.02), wood.darkened(0.2))
	var cols := [Color("7a2f2a"), Color("2f4f63"), Color("b59a5a"), Color("3f5a3c"), Color("5b3d5a"), Color("c7bda4"), Color("8a5a2c")]
	for i in 6:
		k.box(LP.WOOD, Vector3(0, 0.04 + i * 0.37, 0), Vector3(1.14, 0.03, 0.27), wood)
		if i == 5:
			break
		var at := -0.54
		while at < 0.50:
			var w := k.lp.rng.randf_range(0.022, 0.050)
			var h := k.lp.rng.randf_range(0.18, 0.29)
			if k.lp.rng.randf() < 0.14:
				at += 0.13
				continue
			var lean := k.lp.rng.randf_range(0.1, 0.28) if k.lp.rng.randf() < 0.1 else 0.0
			k.box(LP.LEATHER, Vector3(at + w / 2, 0.055 + i * 0.37 + h / 2, 0.02), Vector3(w * 0.92, h, 0.19), cols[k.lp.rng.randi() % 7], Basis(Vector3.BACK, lean))
			at += w + lean * 0.2
	_solid(p, Vector3(1.2, 1.9, 0.3), deg_to_rad(yaw))
	_shut()

func _wardrobe(x: float, z: float, yaw: float) -> void:
	var p := Vector3(x, F, z)
	_open("wardrobe", p)
	var k := _kit(p, yaw)
	var wood := Color("6d4a2e")
	k.slab(LP.WOOD, Vector3(0, 1.0, 0), Vector3(1.2, 2.0, 0.56), wood)
	k.slab(LP.WOOD, Vector3(0, 2.03, 0), Vector3(1.30, 0.08, 0.64), wood.lightened(0.08))
	k.box(LP.CLOTH, Vector3(0.29, 1.0, 0.285), Vector3(0.52, 1.75, 0.01), Color("0f0d0c"))
	for i in 4:
		k.slab(LP.CLOTH, Vector3(0.12 + i * 0.11, 1.18 - i % 2 * 0.06, 0.30), Vector3(0.08, 1.0, 0.04), [Color("7c4a4a"), Color("4c5a70"), Color("a89a78"), Color("3d4c40")][i], 0.02)
	k.slab(LP.WOOD, Vector3(-0.29, 1.0, 0.30), Vector3(0.55, 1.8, 0.03), wood.lightened(0.05))
	k.slab(LP.WOOD, Vector3(0.78, 1.0, 0.50), Vector3(0.55, 1.8, 0.03), wood.lightened(0.05), 0.01, Basis(Vector3.UP, -0.85))
	k.ball(LP.METAL, Vector3(-0.06, 1.0, 0.33), Vector3.ONE * 0.018, Color("b8a368"), 8)
	_solid(p, Vector3(1.2, 2.0, 0.56), deg_to_rad(yaw))
	_shut()

## Kitchen bench with a sink or a stove, and cupboards on the wall above.
func _bench(x: float, z: float, yaw: float, wide: float, stove: bool) -> void:
	var p := Vector3(x, F, z)
	_open("kitchen", p)
	var k := _kit(p, yaw)
	var paint := Color("9fae9d")
	k.slab(LP.PAINT, Vector3(0, 0.45, 0), Vector3(wide, 0.84, 0.54), paint)
	k.slab(LP.ENAMEL, Vector3(0, 0.89, 0.01), Vector3(wide + 0.04, 0.045, 0.60), Color("cfc7b2"), 0.01)
	var n := maxi(2, int(wide / 0.5))
	for i in n:
		var cx := -wide / 2 + wide * (i + 0.5) / n
		k.slab(LP.PAINT, Vector3(cx, 0.44, 0.275), Vector3(wide / n - 0.03, 0.72, 0.02), paint.lightened(0.10), 0.008)
		k.rod(LP.METAL, Vector3(cx + 0.12, 0.62, 0.30), Vector3(cx + 0.12, 0.72, 0.30), 0.007, Color("8d9292"), -1.0, 6)
	if stove:
		k.slab(LP.ENAMEL, Vector3(-wide / 4, 0.92, 0), Vector3(0.52, 0.02, 0.50), Color("d5d3c8"), 0.006)
		for q in 4:
			k.tube(LP.METAL, Transform3D(Basis(), Vector3(-wide / 4 + (q % 2 - 0.5) * 0.25, 0.935, (q / 2 - 0.5) * 0.24)), [[0.0, 0.085, 0.085], [0.01, 0.085, 0.085], [0.01, 0.03, 0.03]], Color("1b1c1d"), 14, 3)
		k.tube(LP.ENAMEL, Transform3D(Basis(), Vector3(-wide / 4 - 0.12, 0.945, -0.12)), [[0.0, 0.10, 0.10], [0.13, 0.105, 0.105], [0.13, 0.09, 0.09], [0.02, 0.088, 0.088]], Color("a33a2c"), 16, 6)
	else:
		k.box(LP.METAL, Vector3(0, 0.915, 0.0), Vector3(0.56, 0.008, 0.42), Color("a4aaaa"))
		k.box(LP.METAL, Vector3(0, 0.921, 0.0), Vector3(0.44, 0.004, 0.32), Color("4b5152"))
		k.rod(LP.METAL, Vector3(0, 0.91, -0.22), Vector3(0, 1.14, -0.22), 0.013, Color("c3c8c8"))
		k.rod(LP.METAL, Vector3(0, 1.14, -0.22), Vector3(0, 1.10, -0.06), 0.011, Color("c3c8c8"))
	# plates, a bottle, a tin
	k.tube(LP.ENAMEL, Transform3D(Basis(), Vector3(wide / 2 - 0.2, 0.915, 0.08)), [[0.0, 0.05, 0.05], [0.012, 0.11, 0.11], [0.018, 0.115, 0.115], [0.012, 0.04, 0.04]], Color("dcd6c4"), 16, 5)
	k.tube(LP.GLASS, Transform3D(Basis(), Vector3(wide / 2 - 0.12, 0.915, -0.14)), [[0.0, 0.035, 0.035], [0.14, 0.036, 0.036], [0.20, 0.014, 0.014], [0.27, 0.014, 0.014]], Color("35502f"), 10, 8)
	for i in n:
		var cx := -wide / 2 + wide * (i + 0.5) / n
		k.slab(LP.PAINT, Vector3(cx, 1.92, -0.12), Vector3(wide / n - 0.02, 0.62, 0.30), paint.lightened(0.06), 0.012)
		k.rod(LP.METAL, Vector3(cx + 0.12, 1.68, 0.045), Vector3(cx + 0.12, 1.78, 0.045), 0.006, Color("8d9292"), -1.0, 6)
	_solid(p, Vector3(wide, 0.95, 0.58), deg_to_rad(yaw))
	_shut()

func _rug(x: float, z: float, w: float, d: float, col: Color, yaw := 0.0) -> void:
	var k := _kit(Vector3(x, F, z), yaw)
	k.box(LP.CARPET, Vector3(0, 0.006, 0), Vector3(w, 0.012, d), col)
	for s in [-1.0, 1.0]:
		k.box(LP.CARPET, Vector3(0, 0.0075, (d / 2 - 0.07) * s), Vector3(w - 0.04, 0.012, 0.06), col.darkened(0.4))
		k.box(LP.CARPET, Vector3((w / 2 - 0.07) * s, 0.0075, 0), Vector3(0.06, 0.012, d - 0.04), col.darkened(0.4))
		for i in int(d / 0.05):
			k.box(LP.CLOTH, Vector3((w / 2 + 0.03) * s, 0.004, -d / 2 + 0.03 + i * 0.05), Vector3(0.07, 0.005, 0.012), Color("cfc4a6"), Basis(Vector3.UP, k.lp.rng.randf_range(-0.4, 0.4)))

## A picture on the wall. The wall is behind it.
func _picture(x: float, y: float, z: float, yaw: float, w: float, h: float, tilt := 0.0) -> void:
	var k := _kit(Vector3(x, y, z), yaw)
	var b := Basis(Vector3.BACK, tilt)
	k.slab(LP.WOOD, Vector3.ZERO, Vector3(w, h, 0.03), Color("4a3220"), 0.01, b)
	# a little painted landscape: sky, hills, paddock
	var r := k.lp.rng
	k.box(LP.PAINT, b * Vector3(0, h * 0.18, 0.016), Vector3(w - 0.09, h * 0.50, 0.004), Color("9db4bd").lerp(Color("d9a878"), r.randf()), b)
	k.box(LP.PAINT, b * Vector3(0, -h * 0.05, 0.018), Vector3(w - 0.09, h * 0.16, 0.004), Color("5f6f7a"), b)
	k.box(LP.PAINT, b * Vector3(0, -h * 0.25, 0.018), Vector3(w - 0.09, h * 0.32, 0.004), Color("8f7f45").lerp(Color("5c6b3c"), r.randf()), b)

func _floor_lamp(x: float, z: float, lit := false) -> void:
	var p := Vector3(x, F, z)
	_open("lamp", p)
	var k := _kit(p)
	k.tube(LP.METAL, Transform3D(), [[0.0, 0.14, 0.14], [0.02, 0.13, 0.13], [0.03, 0.02, 0.02]], Color("5b4a2c"), 14, 3)
	k.rod(LP.METAL, Vector3(0, 0.02, 0), Vector3(0, 1.45, 0), 0.012, Color("7a643c"))
	k.tube(LP.CLOTH, Transform3D(), [[1.36, 0.20, 0.20], [1.66, 0.12, 0.12]], Color("c9b182"), 16, 2)
	if lit:
		_candle_glow(p + Vector3(0, 1.4, 0))
	_shut()

func _candle_glow(p: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color("ffb060")
	l.omni_range = 5.5
	l.position = p
	l.distance_fade_enabled = true
	l.distance_fade_begin = 38.0
	add_child(l)
	_lamps.append({"light": l, "bulb": null, "base": 1.3, "faulty": 2, "seed": p.x})

func _litter_inside(x: float, z: float, w: float, d: float, n: int) -> void:
	for i in n:
		var k := _kit(Vector3(x, F + 0.004, z))
		var r := k.lp.rng
		var p := Vector3(r.randf_range(-w / 2, w / 2), r.randf() * 0.006, r.randf_range(-d / 2, d / 2))
		match r.randi() % 5:
			0, 1, 2:
				k.box(LP.PAPER, p, Vector3(0.21, 0.002, 0.29), Color("cfc8b4").darkened(r.randf() * 0.3), Basis(Vector3.UP, r.randf() * TAU))
			3:
				k.tube(LP.TIN, Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2), p + Vector3(0, 0.035, 0)), [[-0.05, 0.001, 0.001], [-0.05, 0.035, 0.035], [0.05, 0.035, 0.035], [0.05, 0.001, 0.001]], [Color("a84432"), Color("8a9a4a"), Color("b8b4a8")][r.randi() % 3], 10, 6)
			4:
				k.slab(LP.LEATHER, p + Vector3(0, 0.02, 0), Vector3(0.17, 0.035, 0.24), [Color("5a2a2a"), Color("2b4356"), Color("73592e")][r.randi() % 3], 0.004, Basis(Vector3.UP, r.randf() * TAU))

func _homes() -> void:
	# the yellow house over the road from the servo
	_sofa(-26.45, 13.65, 90, Color("7a5440"))
	_tv(-21.42, 13.45, -90)
	_bench(-25.1, 20.62, 180, 1.0, false)
	_books(-19.6, 12.36, 0)
	_wardrobe(-20.55, 19.6, 90)
	_rug(-24.3, 15.0, 2.6, 1.8, Color("7d3a30"))
	_rug(-18.1, 16.4, 2.2, 1.5, Color("3f5664"))
	_picture(-21.13, 1.75, 14.1, -90, 0.8, 0.55, 0.12); _picture(-26.87, 1.75, 19.4, 90, 0.5, 0.65)
	_floor_lamp(-26.5, 12.45, true)
	_litter_inside(-23.8, 17.5, 4.5, 5, 9)
	_litter_inside(-18, 16, 4, 6, 7)
	# the green house
	_sofa(-44.45, 18.0, 90, Color("5c6e50"))
	_tv(-39.45, 13.7, -90)
	_bench(-42.4, 20.62, 180, 1.15, true)
	_books(-46.55, 12.36, 0)
	_wardrobe(-45.42, 19.3, -90)
	_rug(-42.0, 16.4, 2.4, 1.9, Color("4d5f52"))
	_picture(-48.4, 1.7, 20.87, 180, 0.9, 0.6, -0.08)
	_floor_lamp(-39.6, 20.4)
	_litter_inside(-42, 16, 4, 7, 9)
	_litter_inside(-48, 16, 4, 5, 6)
	# the pink one
	_sofa(33.55, 13.7, 90, Color("4d5670"))
	_bench(39.35, 12.42, 0, 1.2, false)
	town._bed(40.7, 19.3)
	_rug(36.6, 15.2, 2.2, 1.6, Color("76603a"))
	_picture(41.87, 1.7, 13.9, -90, 0.6, 0.5)
	_floor_lamp(33.6, 12.5, true)
	_litter_inside(37.5, 16.5, 6, 6, 12)
	# farmhouse
	_sofa(18.55, 64.9, 90, Color("6d3f38"))
	_tv(23.55, 64.6, -90)
	_bench(20.5, 71.62, 180, 1.7, true)
	_books(26.4, 63.36, 0)
	_wardrobe(24.45, 64.6, 90)
	_rug(21.4, 66.6, 2.6, 2.0, Color("6e4a2c"))
	_picture(23.87, 1.75, 70.4, -90, 0.8, 0.6, 0.06)
	_floor_lamp(18.5, 63.5, true)
	_litter_inside(21, 67, 5, 6, 8)
	_litter_inside(27, 67, 4, 6, 6)
	# yards
	for h in [[-27.0, 12.0, 12.0, 9.0], [-51.0, 12.0, 12.0, 9.0], [33.0, 12.0, 9.0, 9.0], [18.0, 63.0, 12.0, 9.0]]:
		_yard(h[0], h[1], h[2], h[3])

func _yard(x: float, z: float, w: float, d: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(x * 3 + z)
	# corrugated rainwater tank beside the house
	var p := Vector3(x + w + 1.35, 0, z + d - 1.4)
	_open("rain_tank", p)
	var k := _kit(p)
	var tin := Color("8f9a94").lerp(Color("7a8a6a"), r.randf())
	var rings := []
	for i in 23:
		rings.append([0.12 + i * 0.09, 0.98 if i % 2 else 0.945, 0.98 if i % 2 else 0.945])
	k.tube(LP.TIN, Transform3D(), rings, tin, 24, 44)
	k.tube(LP.TIN, Transform3D(), [[2.10, 1.0, 1.0], [2.14, 1.0, 1.0], [2.30, 0.5, 0.5], [2.36, 0.001, 0.001]], tin.lightened(0.08), 24, 5)
	k.slab(LP.CONCRETE, Vector3(0, 0.06, 0), Vector3(2.2, 0.12, 2.2), Color("8f8a7f"))
	k.rod(LP.METAL, Vector3(0, 0.35, 0.95), Vector3(0, 0.35, 1.10), 0.02, Color("b08a3a"))
	k.rod(LP.PLASTIC, Vector3(-0.6, 2.2, 0), Vector3(-1.45, 2.75, 0), 0.05, Color("d4cfc0"))
	_solid(p, Vector3(1.75, 2.2, 1.75))
	_shut()
	# clothes line out the back, with washing still on it
	var c := Vector3(x + w * 0.42, 0, z + d + 4.2)
	_open("washing", c)
	k = _kit(c, r.randf() * 90)
	k.rod(LP.METAL, Vector3.ZERO, Vector3(0, 2.05, 0), 0.03, Color("a5abab"))
	for i in 4:
		var b := Basis(Vector3.UP, i * PI / 2)
		k.rod(LP.METAL, Vector3(0, 1.75, 0), b * Vector3(1.65, 2.05, 0), 0.016, Color("a5abab"))
		var b2 := Basis(Vector3.UP, (i + 1) * PI / 2)
		for q in [0.55, 1.0, 1.6]:
			k.rod(LP.PLASTIC, b * Vector3(q, 1.75 + 0.30 * q / 1.65, 0), b2 * Vector3(q, 1.75 + 0.30 * q / 1.65, 0), 0.004, Color("d8d8d0"), -1.0, 4)
		if i != 2:
			var a0 := b * Vector3(1.6, 2.03, 0)
			var a1 := b2 * Vector3(1.6, 2.03, 0)
			_washing(k, a0.lerp(a1, 0.18), a0.lerp(a1, 0.18 + r.randf_range(0.28, 0.5)), r.randf_range(0.6, 1.25), [Color("c9c4b4"), Color("7d8fa0"), Color("a86f5e"), Color("bfa968")][(i + int(absf(x))) % 4])
	_solid(c, Vector3(0.12, 2.0, 0.12))
	_shut()
	# front fence of pickets, half fallen, and a letterbox
	var z0 := z - 4.6
	var gate := -w / 2 + w * 0.42
	for side in [[-w / 2, gate - 1.1], [gate + 1.1, w / 2]]:
		# short lengths, so a hole is as wide as you make it
		var cuts := maxi(1, roundi((side[1] - side[0]) / 1.4))
		for q in cuts:
			var a0: float = lerpf(side[0], side[1], float(q) / cuts)
			var a1: float = lerpf(side[0], side[1], float(q + 1) / cuts)
			var at := Vector3(x + w / 2 + (a0 + a1) / 2, 0, z0)
			_open("pickets", at)
			var kf := _kit(at)
			for y in [0.25, 0.62]:
				kf.box(LP.PAINT, Vector3(0, y, 0.03), Vector3(a1 - a0, 0.07, 0.03), Color("bdb6a3"))
			var px := a0 + 0.085
			while px < a1:
				if r.randf() > 0.10:
					var lean := r.randf_range(-0.05, 0.05) + (0.5 if r.randf() < 0.04 else 0.0)
					var c0 := Color("d3ccba").darkened(r.randf() * 0.25)
					var lx := px - (a0 + a1) / 2
					kf.lp.mat = LP.PAINT
					var tip := kf.t * Vector3(lx, 0.90, 0)
					for s in [-1.0, 1.0]:
						kf.lp.tri(kf.t * Vector3(lx - 0.042 * s, 0.82, 0.011 * s), tip, kf.t * Vector3(lx + 0.042 * s, 0.82, 0.011 * s), Color("c9c2b0"))
					kf.box(LP.PAINT, Vector3(lx, 0.42, 0), Vector3(0.085, 0.80, 0.022), c0, Basis(Vector3.BACK, lean))
				px += 0.17
			_solid(at, Vector3(a1 - a0, 0.85, 0.08))
			_shut()
	_open("letterbox", Vector3(x + w * 0.42 + 1.4, 0, z0 - 0.25))
	var lb := _kit(Vector3(x + w * 0.42 + 1.4, 0, z0 - 0.25), 180)
	lb.box(LP.WOOD, Vector3(0, 0.5, 0), Vector3(0.09, 1.0, 0.09), Color("6e5a45"))
	lb.slab(LP.PAINT, Vector3(0, 1.10, 0.02), Vector3(0.24, 0.22, 0.38), Color("9a3f33").lerp(Color("3f5f7a"), r.randf()))
	lb.box(LP.PAPER, Vector3(0.02, 1.12, 0.24), Vector3(0.16, 0.02, 0.18), Color("d8d2c0"), Basis(Vector3.RIGHT, 0.3))
	_shut()
	# wheelie bin, garden bed, gas bottles
	_bin(Vector3(x + w * 0.42 + 2.4, 0, z0 - 0.7), r.randf_range(-30, 30), r.randf() < 0.5)
	var g := _kit(Vector3(x + w * 0.80, 0, z - 3.3))
	for i in 9:
		g.lp.mat = LP.CONCRETE
		g.lp.blob(g.t * Vector3(-1.0 + i * 0.25, 0.05, 0.3 + sin(i * 1.4) * 0.06), Vector3(0.14, 0.09, 0.11), Color("a89a86").darkened(r.randf() * 0.25), 6)
	for i in 5:
		_shrub(g, Vector3(-0.9 + i * 0.45, 0.0, 0), r.randf_range(0.22, 0.38), r)
	for i in 2:
		_gas_bottle(Vector3(x - 0.35, 0, z + d * 0.75 + i * 0.42), Color("c9c7bd"))
	# things left on the veranda
	var vz := z - 1.6
	_open("chair", Vector3(x + w - 1.6, 0.06, vz + 0.55))
	var ch := _kit(Vector3(x + w - 1.6, 0.06, vz + 0.55), 160)
	ch.box(LP.WOOD, Vector3(0, 0.42, 0), Vector3(0.52, 0.05, 0.50), Color("7b5a3a"))
	for i in 5:
		ch.box(LP.WOOD, Vector3(-0.2 + i * 0.1, 0.78, -0.26), Vector3(0.06, 0.66, 0.02), Color("7b5a3a"), Basis(Vector3.RIGHT, -0.15))
	for s in [-1.0, 1.0]:
		ch.rod(LP.WOOD, Vector3(0.24 * s, 0.0, 0.22), Vector3(0.24 * s, 0.62, 0.22), 0.022, Color("6b4c30"))
		ch.rod(LP.WOOD, Vector3(0.24 * s, 0.0, -0.22), Vector3(0.24 * s, 1.08, -0.31), 0.022, Color("6b4c30"))
		ch.box(LP.WOOD, Vector3(0.26 * s, 0.63, 0.0), Vector3(0.06, 0.03, 0.55), Color("7b5a3a"))
	_solid(Vector3(x + w - 1.6, 0.06, vz + 0.55), Vector3(0.6, 0.9, 0.6), 0.0, false)
	_shut()
	for i in 2:
		var pot := Vector3(x + w - 0.5 - i * 0.42, 0.06, vz - 0.35)
		_open("pot", pot)
		var pk := _kit(pot)
		pk.tube(LP.BRICK if false else LP.CONCRETE, Transform3D(), [[0.0, 0.10, 0.10], [0.24, 0.15, 0.15], [0.27, 0.165, 0.165], [0.27, 0.13, 0.13], [0.22, 0.12, 0.12]], Color("a5593a"), 14, 8)
		_shrub(pk, Vector3(0, 0.20, 0), 0.20, r)
		_shut()

## Full of cooking gas: one good hit and it goes up.
func _gas_bottle(p: Vector3, col: Color) -> void:
	_open("gas", p)
	var k := _kit(p)
	k.tube(LP.ENAMEL, Transform3D(), [[0.0, 0.17, 0.17], [0.05, 0.18, 0.18], [1.05, 0.18, 0.18], [1.18, 0.10, 0.10], [1.20, 0.05, 0.05], [1.28, 0.05, 0.05]], col, 18, 12)
	k.rod(LP.METAL, Vector3(0, 1.26, 0), Vector3(0, 1.34, 0), 0.025, Color("b8a766"))
	k.rod(LP.METAL, Vector3(-0.05, 1.33, 0), Vector3(0.05, 1.33, 0), 0.012, Color("a33a28"))
	k.lp.mat = LP.METAL
	k.lp.tube(k.t, [[1.16, 0.115, 0.115], [1.30, 0.125, 0.125]], 16, 1, col.darkened(0.15), Callable(), Callable(), func(_j, i): return i in [3, 4, 5])
	for s in [-1.0, 1.0]:
		k.box(LP.PAINT, Vector3(0, 0.72, 0.176 * s), Vector3(0.13, 0.13, 0.012), Color("b3261e"), Basis(Vector3.BACK, PI / 4))
	_solid(p, Vector3(0.36, 1.3, 0.36), 0.0, false)
	_shut()

func _washing(k: Kit, a: Vector3, b: Vector3, drop: float, col: Color) -> void:
	k.lp.mat = LP.LEAF                 # so that it stirs in the wind
	var along := b - a
	var out := along.cross(Vector3.UP).normalized()
	for side in [1.0, -1.0]:
		var rows := []
		var cols := []
		for j in 6:
			var row := PackedVector3Array()
			var cr := PackedColorArray()
			for i in 9:
				var q := i / 8.0
				var f := j / 5.0
				row.append(k.t * (a + along * q + Vector3(0, -drop * f + sin(q * 9.0) * 0.02 * f, 0) + out * (sin(q * 11.0 + f * 2.0) * 0.045 * f + side * 0.002)))
				cr.append(col.darkened(0.12 + 0.12 * sin(q * 11.0 + f * 2.0) * side))
			if side < 0.0:
				row.reverse()
				cr.reverse()
			rows.append(row)
			cols.append(cr)
		k.lp.sheet(rows, cols, false)
		var count := 5 * 8 * 6
		var first := k.lp.v.size() - count
		if (k.t.basis * out).dot(k.lp.n[first + 60]) * side < 0.0:
			for i in range(first, k.lp.v.size(), 3):
				var keep := k.lp.v[i + 1]
				k.lp.v[i + 1] = k.lp.v[i + 2]
				k.lp.v[i + 2] = keep
				for q in 3:
					k.lp.n[i + q] = -k.lp.n[i + q]

func _shrub(k: Kit, p: Vector3, size: float, r: RandomNumberGenerator) -> void:
	k.lp.mat = LP.LEAF
	var green := Color("56683a").lerp(Color("7d7a45"), r.randf())
	for i in 46:
		var d := Vector3(r.randf_range(-1, 1), r.randf_range(0.0, 1), r.randf_range(-1, 1)).normalized()
		var q := k.t * (p + d * size * r.randf_range(0.5, 1.0) * Vector3(1, 1.2, 1))
		var s := d.cross(Vector3(r.randf() - 0.5, r.randf() - 0.5, r.randf() - 0.5)).normalized() * size * 0.16
		var t := q + (d + Vector3.UP * 0.4).normalized() * size * 0.55
		var c := green.darkened(r.randf() * 0.3)
		k.lp.tri(q - s, t, q + s, c)
		k.lp.tri(q + s, t, q - s, c)

func _bin(p: Vector3, yaw: float, tipped: bool) -> void:
	_open("bin", p)
	var k := _kit(p, yaw)
	if tipped:
		k.t = k.t * Transform3D(Basis(Vector3.RIGHT, PI / 2 - 0.06), Vector3(0, 0.30, 0))
	var green := Color("35503d")
	for i in 4:
		var h := 0.22 + i * 0.2
		k.slab(LP.PLASTIC, Vector3(0, h, 0), Vector3(0.44 + i * 0.03, 0.21, 0.50 + i * 0.035), green, 0.03)
	k.slab(LP.PLASTIC, Vector3(0, 0.95, 0.0), Vector3(0.58, 0.05, 0.66), Color("b7a23a") if int(absf(p.x)) % 2 else Color("8f2f2a"), 0.02, Basis(Vector3.RIGHT, -0.7 if tipped else 0.06))
	k.rod(LP.PLASTIC, Vector3(-0.22, 0.88, -0.36), Vector3(0.22, 0.88, -0.36), 0.016, green.darkened(0.2))
	for s in [-1.0, 1.0]:
		k.rod(LP.RUBBER, Vector3(0.20 * s, 0.10, -0.24), Vector3(0.26 * s, 0.10, -0.24), 0.10, Color("18191a"), -1.0, 14)
	_solid(p, Vector3(0.6, 0.95, 0.6) if not tipped else Vector3(0.9, 0.55, 0.9))
	_shut()
	if tipped:
		for i in 3:
			_bag(p + Vector3(0.7 - i * 0.5, 0, 0.9 + (i % 2) * 0.3), k.lp.rng.randf_range(0.7, 1.0))

func _bag(p: Vector3, s: float) -> void:
	_open("bag", p)
	var k := _kit(p)
	var r := k.lp.rng
	k.lp.mat = LP.PLASTIC
	var a := r.randf() * 6.0
	k.lp.tube(Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * s), p), [[0.0, 0.20, 0.18], [0.08, 0.27, 0.23], [0.22, 0.25, 0.22], [0.34, 0.10, 0.09], [0.38, 0.03, 0.03], [0.46, 0.06, 0.05]], 12, 12, Color("1d1f20"), Callable(),
		func(q: Vector3, _u: float, an: float) -> Vector3: return q * (1.0 + 0.09 * sin(an * 5.0 + q.y * 20.0)))
	_shut()

# === shops and public buildings ============================================

func _counter(x: float, z: float, yaw: float, wide: float, till := true) -> void:
	var p := Vector3(x, F, z)
	_open("counter", p)
	var k := _kit(p, yaw)
	k.slab(LP.WOOD, Vector3(0, 0.48, 0), Vector3(wide, 0.92, 0.55), Color("7b5a3b"))
	for i in int(wide / 0.28):
		k.box(LP.WOOD, Vector3(-wide / 2 + 0.14 + i * 0.28, 0.48, 0.283), Vector3(0.25, 0.86, 0.016), Color("8a6643").darkened(k.lp.rng.randf() * 0.15))
	k.slab(LP.ENAMEL, Vector3(0, 0.96, 0), Vector3(wide + 0.08, 0.05, 0.64), Color("b9ab8c"), 0.012)
	if till:
		k.slab(LP.PLASTIC, Vector3(wide / 4, 1.06, -0.02), Vector3(0.40, 0.14, 0.40), Color("3a3d3e"), 0.015)
		k.slab(LP.PLASTIC, Vector3(wide / 4, 1.20, -0.10), Vector3(0.34, 0.16, 0.14), Color("46494a"), 0.015, Basis(Vector3.RIGHT, 0.4))
		k.slab(LP.PLASTIC, Vector3(wide / 4, 1.05, 0.30), Vector3(0.38, 0.09, 0.30), Color("2c2e2f"), 0.01)
		for i in 5:
			k.rod(LP.METAL, Vector3(-wide / 4 + i * 0.045, 0.987, 0.1 - i % 2 * 0.06), Vector3(-wide / 4 + i * 0.045, 0.990, 0.1 - i % 2 * 0.06), 0.013, Color("c2a45a"), -1.0, 10)
	_solid(p, Vector3(wide, 1.0, 0.6), deg_to_rad(yaw))
	_shut()

func _rack(x: float, z: float, yaw: float) -> void:
	var p := Vector3(x, F, z)
	_open("rack", p)
	var k := _kit(p, yaw)
	for s in [-1.0, 1.0]:
		k.box(LP.METAL, Vector3(0.72 * s, 0.8, 0), Vector3(0.05, 1.6, 0.45), Color("7d8484"))
	for i in 4:
		k.box(LP.METAL, Vector3(0, 0.12 + i * 0.46, 0), Vector3(1.42, 0.03, 0.45), Color("8b9292"))
		if i < 3:
			_goods(k, Vector3(0, 0.135 + i * 0.46, 0), 1.3, 0.55)
	_solid(p, Vector3(1.5, 1.6, 0.5), deg_to_rad(yaw))
	_shut()

func _goods(k: Kit, at: Vector3, wide: float, full: float) -> void:
	var r := k.lp.rng
	var x := -wide / 2
	while x < wide / 2:
		if r.randf() > full:
			x += 0.12
			continue
		var c := [Color("a43c2c"), Color("c79a34"), Color("3f7080"), Color("5f7d42"), Color("c9c2ae"), Color("7a4a7a")][r.randi() % 6] as Color
		var q := at + Vector3(x + 0.05, 0, r.randf_range(-0.1, 0.1))
		if r.randf() < 0.5:
			k.tube(LP.TIN, Transform3D(Basis(), q), [[0.0, 0.001, 0.001], [0.0, 0.042, 0.042], [0.12, 0.042, 0.042], [0.12, 0.001, 0.001]], c, 10, 6)
			k.rod(LP.PAPER, q + Vector3(0, 0.025, 0), q + Vector3(0, 0.095, 0), 0.0435, c.lightened(0.35), -1.0, 10)
		else:
			k.slab(LP.PAPER, q + Vector3(0.02, 0.12, 0), Vector3(0.13, 0.24, 0.06), c, 0.004, Basis(Vector3.UP, r.randf_range(-0.3, 0.3)))
			k.box(LP.PAPER, q + Vector3(0.02, 0.15, 0.032), Vector3(0.09, 0.07, 0.003), Color("e0d8c0"), Basis(Vector3.UP, 0.0))
		x += r.randf_range(0.11, 0.2)

func _desk(x: float, z: float, yaw: float, small := false) -> void:
	var p := Vector3(x, F, z)
	_open("desk", p)
	var k := _kit(p, yaw)
	var s := 0.62 if small else 1.0
	k.slab(LP.WOOD, Vector3(0, 0.74 * (0.9 if small else 1.0), 0), Vector3(1.5 * s, 0.045, 0.7 * (0.75 if small else 1.0)), Color("a37d50"), 0.008)
	for a in [-0.68, 0.68]:
		for b in [-0.28, 0.28]:
			k.rod(LP.METAL, Vector3(a * s, 0, b * (0.75 if small else 1.0)), Vector3(a * s, 0.72 * (0.9 if small else 1.0), b * (0.75 if small else 1.0)), 0.016, Color("5d6263"))
	if not small:
		k.slab(LP.PAINT, Vector3(0.5, 0.42, 0), Vector3(0.42, 0.56, 0.6), Color("77807c"))
		k.slab(LP.PLASTIC, Vector3(-0.2, 0.98, -0.1), Vector3(0.44, 0.36, 0.34), Color("bdb79f"), 0.03)
		k.slab(LP.EYE, Vector3(-0.2, 0.99, 0.075), Vector3(0.34, 0.25, 0.01), Color("121617"), 0.01)
		k.box(LP.PLASTIC, Vector3(-0.2, 0.78, 0.2), Vector3(0.42, 0.02, 0.14), Color("aaa48e"))
		_solid(p, Vector3(1.5, 0.8, 0.7), deg_to_rad(yaw))
	else:
		_solid(p, Vector3(0.95, 0.7, 0.55), deg_to_rad(yaw))
	for i in 3:
		k.box(LP.PAPER, Vector3(-0.1 + i * 0.17 * s, 0.766 * (0.92 if small else 1.0) + i * 0.001, 0.12), Vector3(0.2, 0.002, 0.27), Color("d6cfbb"), Basis(Vector3.UP, i * 0.8))
	_shut()

func _tyres(p: Vector3, n: int) -> void:
	_open("tyres", p)
	var k := _kit(p)
	for i in n:
		var off := Vector3(k.lp.rng.randf_range(-0.05, 0.05), 0.11 + i * 0.21, k.lp.rng.randf_range(-0.05, 0.05))
		k.tube(LP.RUBBER, Transform3D(Basis(), off), [[-0.07, 0.20, 0.20], [-0.10, 0.27, 0.27], [-0.06, 0.335, 0.335], [0.06, 0.335, 0.335], [0.10, 0.27, 0.27], [0.07, 0.20, 0.20], [-0.07, 0.20, 0.20]], Color("1c1d1e"), 20, 14)
	_solid(p, Vector3(0.7, 0.21 * n, 0.7))
	_shut()

func _drum(p: Vector3, col: Color, lying := false) -> void:
	_open("fuel_drum" if col.r > col.b * 2.0 else "drum", p)
	var k := _kit(p, k_yaw(p))
	var t := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.29, -0.43)) if lying else Transform3D()
	k.tube(LP.CAR, t, [[0.0, 0.001, 0.001], [0.0, 0.28, 0.28], [0.02, 0.285, 0.285], [0.28, 0.28, 0.28], [0.30, 0.295, 0.295], [0.32, 0.28, 0.28], [0.56, 0.28, 0.28], [0.58, 0.295, 0.295], [0.60, 0.28, 0.28], [0.86, 0.285, 0.285], [0.87, 0.27, 0.27], [0.85, 0.001, 0.001]], col, 20, 33)
	if col.r > col.b * 2.0:             # fuel: a yellow band and a flame diamond, so you know before you shoot
		k.lp.mat = LP.PAINT
		k.lp.tube(k.t * t, [[0.39, 0.2835, 0.2835], [0.49, 0.2835, 0.2835]], 20, 1, Color("d9b02c"))
		for s in [-1.0, 1.0]:
			k.lp.box(k.t * (t * Vector3(0, 0.44, 0.277 * s)), Vector3(0.15, 0.15, 0.02), Color("b3261e"), k.t.basis * t.basis * Basis(Vector3.BACK, PI / 4))
	_solid(p, Vector3(0.6, 0.87, 0.6) if not lying else Vector3(0.6, 0.55, 0.87))
	_shut()

func k_yaw(p: Vector3) -> float:
	return fposmod(p.x * 57.0 + p.z * 31.0, 360.0)

func _hay(p: Vector3, yaw: float, layers: int) -> void:
	_open("hay", p)
	var k := _kit(p, yaw)
	for j in layers:
		for i in 2 - j % 2 * (1 if j == layers - 1 else 0):
			var c := Vector3(0, 0.24 + j * 0.46, -0.27 + i * 0.54)
			k.slab(LP.HAIR, c, Vector3(1.15, 0.45, 0.52), Color("b59b56").darkened(k.lp.rng.randf() * 0.15), 0.04)
			for x in [-0.3, 0.3]:
				k.slab(LP.PLASTIC, c + Vector3(x, 0, 0), Vector3(0.015, 0.462, 0.532), Color("8a3a2c"), 0.04)
	_solid(p, Vector3(1.2, 0.46 * layers, 1.1), deg_to_rad(yaw))
	_shut()

func _paint_words(p: Vector3, yaw: float, text: String, size: int, col: Color, flat_ := false, tilt := 0.0) -> void:
	var l := Label3D.new()
	l.render_priority = 1 if tilt != 0.0 else 0        # graffiti goes over the printed words
	l.text = text
	l.font_size = size
	l.pixel_size = 0.006
	l.modulate = col
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.position = p
	l.rotation = Vector3(-PI / 2 if flat_ else 0.0, deg_to_rad(yaw), tilt)
	l.visibility_range_end = 60.0
	if town._prop:
		l.position -= town._prop.position
		town._prop.add_child(l)
	else:
		add_child(l)

func _poster(p: Vector3, yaw: float, title: String, body: String) -> void:
	var k := _kit(p, yaw)
	var tilt := k.lp.rng.randf_range(-0.07, 0.07)
	k.box(LP.PAPER, Vector3.ZERO, Vector3(0.42, 0.58, 0.006), Color("d9d2bd"), Basis(Vector3.BACK, tilt))
	k.box(LP.PAPER, Vector3(0, 0.02, 0.004), Vector3(0.24, 0.24, 0.004), Color("7d776a"), Basis(Vector3.BACK, tilt))
	k.box(LP.PAPER, Vector3(0, 0.045, 0.006), Vector3(0.09, 0.11, 0.004), Color("c9b9a2"), Basis(Vector3.BACK, tilt))
	k.box(LP.PAPER, Vector3(0, -0.055, 0.006), Vector3(0.17, 0.08, 0.004), Color("4d5560"), Basis(Vector3.BACK, tilt))
	var front := Basis(Vector3.UP, deg_to_rad(yaw))
	for t in [[title, 0.215, 30, Color("8a1f1a")], [body, -0.185, 14, Color("2a2622")]]:
		var l := Label3D.new()
		l.text = t[0]
		l.font_size = t[2]
		l.pixel_size = 0.0028
		l.outline_size = 0
		l.modulate = t[3]
		l.shaded = true
		l.position = p + front * (Basis(Vector3.BACK, tilt) * Vector3(0, t[1], 0.009))
		l.rotation = Vector3(0, deg_to_rad(yaw), tilt)
		l.visibility_range_end = 14.0
		add_child(l)

func _shops() -> void:
	# servo
	_counter(-26.0, -17.2, 180, 2.4)
	_rack(-34.9, -17.6, 90)
	_litter_inside(-30, -18.5, 9, 4, 14)
	_poster(Vector3(-32.95, 1.6, -14.84), 0, "MISSING", "Last seen at\nthe servo")
	_paint_words(Vector3(-27.0, 0.62, -14.84), 0, "NO FUEL", 90, Color("2a1512"), false, 0.05)
	# general store
	_counter(21.6, -18.0, -90, 2.6)
	_rack(14.75, -17.6, 90)
	_rack(10.0, -18.0, 90)
	_litter_inside(16, -17, 11, 8, 22)
	_poster(Vector3(14.6, 1.65, -11.85), 0, "MISSING", "Answers to Bluey\nBrown kelpie")
	_poster(Vector3(18.35, 1.6, -11.85), 0, "STAY INSIDE", "Lock doors at dark\nKeep quiet")
	# police
	_desk(38.6, -17.2, 0)
	_picture(39.2, 1.65, -23.87, 0, 1.6, 0.9)
	for i in 3:
		var fp := Vector3(36.5, F, -23.2 + i * 0.52)
		_open("cabinet", fp)
		var fk := _kit(fp, 90)
		fk.slab(LP.CAR, Vector3(0, 0.66, 0), Vector3(0.48, 1.32, 0.60), Color("6b746f"))
		for d in 4:
			fk.slab(LP.CAR, Vector3(0, 0.18 + d * 0.32, 0.30 + (0.18 if d == 2 and i == 1 else 0.0)), Vector3(0.44, 0.29, 0.03 if not (d == 2 and i == 1) else 0.38), Color("78827c"), 0.008)
			fk.rod(LP.METAL, Vector3(-0.06, 0.18 + d * 0.32, 0.33 + (0.36 if d == 2 and i == 1 else 0.0)), Vector3(0.06, 0.18 + d * 0.32, 0.33 + (0.36 if d == 2 and i == 1 else 0.0)), 0.009, Color("b2b7b4"))
		_solid(fp, Vector3(0.48, 1.3, 0.6), PI / 2)
		_shut()
	_litter_inside(39, -20, 5, 6, 14)
	_litter_inside(45, -19.5, 4, 6, 6)
	# a cell in the back corner
	var ck := _kit(Vector3(45.0, F, -17.4))
	for i in 24:
		if i in [9, 10, 11, 12, 13, 14]:
			continue
		ck.rod(LP.METAL, Vector3(-1.4 + i * 0.185, 0, 0), Vector3(-1.4 + i * 0.185, 2.5, 0), 0.016, Color("51585b"))
	for y in [0.05, 2.45]:
		ck.box(LP.METAL, Vector3(0.75, y, 0), Vector3(4.4, 0.06, 0.06), Color("51585b"))
	_solid(Vector3(44.3, F, -17.4), Vector3(1.4, 2.5, 0.08))
	_solid(Vector3(47.0, F, -17.4), Vector3(1.6, 2.5, 0.08))
	# mechanic
	_tyres(Vector3(-65.2, 0.06, -19.3), 5); _tyres(Vector3(-64.4, 0.06, -19.1), 3)
	_drum(Vector3(-55.0, 0.06, -23.8), Color("3f5f7a")); _drum(Vector3(-55.1, 0.06, -24.6), Color("9a4a2a"))
	var wb := Vector3(-65.4, F, -24.2)
	_open("workshop", wb)
	var wk := _kit(wb, 90)
	wk.slab(LP.WOOD, Vector3(0, 0.86, 0), Vector3(2.8, 0.08, 0.7), Color("6e5236"))
	for a in [-1.3, 1.3]:
		for b in [-0.28, 0.28]:
			wk.box(LP.WOOD, Vector3(a, 0.42, b), Vector3(0.09, 0.84, 0.09), Color("5c452e"))
	wk.box(LP.WOOD, Vector3(0, 1.65, -0.33), Vector3(2.6, 1.0, 0.03), Color("8b7450"))
	for i in 9:
		wk.rod(LP.METAL, Vector3(-1.1 + i * 0.27, 1.92 - (i % 3) * 0.1, -0.30), Vector3(-1.1 + i * 0.27, 1.55 - (i % 2) * 0.12, -0.30), 0.014, [Color("8a9092"), Color("a33a28"), Color("6c7376")][i % 3])
	wk.slab(LP.METAL, Vector3(0.9, 0.98, 0.05), Vector3(0.16, 0.16, 0.30), Color("46606a"))
	_solid(wb, Vector3(2.8, 0.9, 0.7), PI / 2)
	_shut()
	_engine_block(Vector3(-60.0, F, -24.5))
	_litter_inside(-60, -23, 8, 7, 10)
	# barn
	_hay(Vector3(46.4, F, 73.0), 0, 3); _hay(Vector3(46.4, F, 74.4), 0, 2); _hay(Vector3(55.6, F, 73.2), 8, 4)
	_drum(Vector3(55.9, F, 71.0), Color("5f6b45"))
	# school: desks in rows, and the last lesson still on the board
	for i in 3:
		for j in 2:
			_desk(-13.0 + i * 1.7, -72.7 + j * 1.5, 90, true)
	var bb := _kit(Vector3(-6.13, 1.62, -73.4), -90)
	bb.slab(LP.WOOD, Vector3.ZERO, Vector3(2.5, 1.2, 0.05), Color("7a5a38"))
	bb.box(LP.CONCRETE, Vector3(0, 0, 0.028), Vector3(2.36, 1.06, 0.01), Color("26382f"))
	_paint_words(Vector3(-6.18, 1.72, -73.4), -90, "No school today.\nGo home. Lock the door.", 27, Color("d8dcd4"))
	_litter_inside(-10.5, -70, 7, 7, 16)
	_litter_inside(-2, -70, 6, 7, 10)

func _engine_block(p: Vector3) -> void:
	var k := _kit(p, 20)
	k.slab(LP.WOOD, Vector3(0, 0.10, 0), Vector3(1.0, 0.16, 0.8), Color("6e5236"))
	k.slab(LP.RUST, Vector3(0, 0.42, 0), Vector3(0.62, 0.46, 0.42), Color("5f5a55"), 0.03)
	for i in 4:
		k.rod(LP.METAL, Vector3(-0.22 + i * 0.145, 0.64, 0), Vector3(-0.22 + i * 0.145, 0.74, 0), 0.05, Color("7a7f80"), -1.0, 12)
		k.rod(LP.RUST, Vector3(-0.22 + i * 0.145, 0.5, 0.2), Vector3(-0.22 + i * 0.145, 0.32, 0.34), 0.03, Color("6a4a3a"))
	k.rod(LP.RUBBER, Vector3(-0.33, 0.34, 0), Vector3(-0.38, 0.34, 0), 0.13, Color("26282a"), -1.0, 16)
	_solid(p, Vector3(1.0, 0.75, 0.8), deg_to_rad(20))

# === the street ===========================================================

func _car_seat_bench(p: Vector3, yaw: float) -> void:
	_open("seat", p)
	var k := _kit(p, yaw)
	for i in 4:
		k.box(LP.WOOD, Vector3(0, 0.45, -0.16 + i * 0.11), Vector3(1.6, 0.035, 0.09), Color("7d6040"))
	for i in 3:
		k.box(LP.WOOD, Vector3(0, 0.60 + i * 0.13, -0.24 - i * 0.03), Vector3(1.6, 0.10, 0.03), Color("7d6040"), Basis(Vector3.RIGHT, -0.22))
	for s in [-1.0, 1.0]:
		k.rod(LP.METAL, Vector3(0.65 * s, 0, 0.14), Vector3(0.65 * s, 0.44, 0.14), 0.025, Color("2f3a35"))
		k.rod(LP.METAL, Vector3(0.65 * s, 0, -0.2), Vector3(0.65 * s, 0.92, -0.33), 0.025, Color("2f3a35"))
	_solid(p, Vector3(1.6, 0.8, 0.5), deg_to_rad(yaw))
	_shut()

func _trolley(p: Vector3, yaw: float, tipped := false) -> void:
	_open("trolley", p)
	var k := _kit(p, yaw)
	if tipped:
		k.t = k.t * Transform3D(Basis(Vector3.BACK, PI / 2 - 0.1), Vector3(0.0, 0.30, 0))
	var c := Color("a2a8aa")
	for i in 9:
		var z := -0.42 + i * 0.105
		var lo := 0.46 + i * 0.012
		for s in [-1.0, 1.0]:
			k.rod(LP.METAL, Vector3(0.20 * s, lo, z), Vector3(0.27 * s, 0.94, z * 1.04), 0.004, c, -1.0, 4)
		k.rod(LP.METAL, Vector3(-0.20, lo, z), Vector3(0.20, lo, z), 0.004, c, -1.0, 4)
	for j in 6:
		var y := 0.5 + j * 0.088
		for s in [-1.0, 1.0]:
			k.rod(LP.METAL, Vector3((0.20 + j * 0.014) * s, y, -0.43), Vector3((0.20 + j * 0.014) * s, y, 0.44), 0.004, c, -1.0, 4)
		k.rod(LP.METAL, Vector3(-0.2 - j * 0.014, y, 0.44), Vector3(0.2 + j * 0.014, y, 0.44), 0.004, c, -1.0, 4)
	for s in [-1.0, 1.0]:
		k.rod(LP.METAL, Vector3(0.22 * s, 0.12, -0.42), Vector3(0.22 * s, 0.98, -0.52), 0.012, c)
		k.rod(LP.METAL, Vector3(0.22 * s, 0.14, -0.42), Vector3(0.18 * s, 0.14, 0.40), 0.012, c)
		for z in [-0.4, 0.38]:
			k.rod(LP.RUBBER, Vector3(0.21 * s - 0.012, 0.06, z), Vector3(0.21 * s + 0.012, 0.06, z), 0.06, Color("222426"), -1.0, 12)
	k.rod(LP.PLASTIC, Vector3(-0.27, 0.99, -0.53), Vector3(0.27, 0.99, -0.53), 0.018, Color("8f2f2a"))
	_solid(p, Vector3(0.6, 0.95, 0.95) if not tipped else Vector3(0.95, 0.55, 0.95), deg_to_rad(yaw))
	_shut()

func _cone(p: Vector3, down := false) -> void:
	_open("cone", p)
	var k := _kit(p, k_yaw(p))
	if down:
		k.t = k.t * Transform3D(Basis(Vector3.RIGHT, PI / 2 - 0.22), Vector3(0, 0.15, 0))
	k.slab(LP.RUBBER, Vector3(0, 0.02, 0), Vector3(0.36, 0.04, 0.36), Color("26272a"))
	k.tube(LP.PLASTIC, Transform3D(), [[0.03, 0.13, 0.13], [0.24, 0.088, 0.088]], Color("cf5522"), 14, 2)
	k.tube(LP.PLASTIC, Transform3D(), [[0.24, 0.089, 0.089], [0.42, 0.053, 0.053]], Color("ded9cc"), 14, 2)
	k.tube(LP.PLASTIC, Transform3D(), [[0.42, 0.053, 0.053], [0.60, 0.022, 0.022], [0.61, 0.001, 0.001]], Color("cf5522"), 14, 3)
	_shut()

func _suitcase(p: Vector3, col: Color, open := true) -> void:
	_open("suitcase", p)
	var k := _kit(p, k_yaw(p))
	k.slab(LP.LEATHER, Vector3(0, 0.09, 0), Vector3(0.66, 0.17, 0.44), col, 0.025)
	for x in [-0.2, 0.2]:
		k.box(LP.LEATHER, Vector3(x, 0.09, 0), Vector3(0.04, 0.176, 0.446), col.darkened(0.4))
	if open:
		k.slab(LP.LEATHER, Vector3(0, 0.33, -0.30), Vector3(0.66, 0.44, 0.06), col, 0.02, Basis(Vector3.RIGHT, -0.35))
		var r := k.lp.rng
		for i in 7:
			var c := [Color("7d8fa0"), Color("a86f5e"), Color("c9c4b4"), Color("5f6b45")][i % 4] as Color
			k.lp.mat = LP.CLOTH
			var off := Vector3(r.randf_range(-0.3, 0.3), 0.17, 0.0) if i < 3 else Vector3(r.randf_range(-0.9, 0.9), 0.02, r.randf_range(0.2, 0.9))
			k.lp.blob(k.t * off, Vector3(0.20, 0.035, 0.15), c, 8)
	_shut()

func _litter(p: Vector3, r: float, n: int) -> void:
	for i in n:
		var k := _kit(p)
		var g := k.lp.rng
		var q := Vector3(g.randf_range(-r, r), 0.03, g.randf_range(-r, r))
		if g.randf() < 0.7:
			k.box(LP.PAPER, q, Vector3(g.randf_range(0.15, 0.34), 0.003, g.randf_range(0.2, 0.4)), Color("c4bca6").darkened(g.randf() * 0.35), Basis.from_euler(Vector3(g.randf_range(-0.1, 0.1), g.randf() * TAU, g.randf_range(-0.1, 0.1))))
		else:
			k.tube(LP.TIN, Transform3D(Basis(Vector3.UP, g.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2), q + Vector3(0, 0.02, 0)), [[-0.06, 0.001, 0.001], [-0.06, 0.032, 0.032], [0.06, 0.030, 0.030], [0.06, 0.001, 0.001]], [Color("a84432"), Color("4a7a5a"), Color("b8b4a8")][g.randi() % 3], 9, 5)

func _street() -> void:
	# bus shelter with a bench
	var b := Vector3(-8.5, 0, -6.6)
	var k := _kit(b)
	for x in [-1.5, 1.5]:
		for z in [-0.6, 0.6]:
			k.rod(LP.METAL, Vector3(x, 0, z), Vector3(x, 2.35, z), 0.035, Color("4d6a5a"))
	k.slab(LP.TIN, Vector3(0, 2.42, 0.05), Vector3(3.4, 0.07, 1.7), Color("6d8474"), 0.02, Basis(Vector3.RIGHT, 0.06))
	for i in 12:
		k.box(LP.TIN, Vector3(-1.4 + i * 0.255, 1.25, -0.6), Vector3(0.235, 1.9, 0.02), Color("8fa396").darkened(0.05 * (i % 3)))
	_solid(b + Vector3(0, 0, -0.6), Vector3(3.1, 2.4, 0.1))
	_car_seat_bench(b + Vector3(0, 0, -0.2), 0)
	k.box(LP.PAPER, Vector3(0.7, 1.55, -0.585), Vector3(0.7, 0.9, 0.006), Color("c7b98a"))
	_paint_words(Vector3(-7.8, 1.62, -7.17), 0, "NO BUSES\nCOMING", 34, Color("6a1a16"), false, -0.06)
	# phone box
	var pb := Vector3(29.4, 0, -6.4)
	_open("phone", pb)
	k = _kit(pb, 0)
	k.slab(LP.CONCRETE, Vector3(0, 0.05, 0), Vector3(1.0, 0.1, 1.0), Color("8f8a7f"))
	for x in [-0.44, 0.44]:
		for z in [-0.44, 0.44]:
			k.slab(LP.CAR, Vector3(x, 1.2, z), Vector3(0.08, 2.3, 0.08), Color("b0672a"))
	k.slab(LP.CAR, Vector3(0, 2.38, 0), Vector3(1.04, 0.22, 1.04), Color("b0672a"))
	k.slab(LP.CAR, Vector3(0, 0.45, -0.44), Vector3(0.84, 0.7, 0.04), Color("b0672a"))
	k.slab(LP.PLASTIC, Vector3(0, 1.35, -0.36), Vector3(0.34, 0.5, 0.16), Color("3a3e40"))
	k.rod(LP.RUBBER, Vector3(-0.12, 1.30, -0.26), Vector3(-0.20, 0.62, -0.18), 0.008, Color("17181a"))
	k.slab(LP.PLASTIC, Vector3(-0.20, 0.55, -0.18), Vector3(0.05, 0.22, 0.06), Color("17181a"))
	_paint_words(pb + Vector3(0, 2.38, 0.53), 0, "PHONE", 34, Color("efe6cc"))
	_solid(pb, Vector3(1.0, 2.4, 1.0))
	_shut()
	_car_seat_bench(Vector3(13.2, 0.06, -10.9), 0)
	_trolley(Vector3(22.3, 0.0, -8.0), 40); _trolley(Vector3(7.0, 0.0, -9.6), 200, true)
	_bin(Vector3(24.9, 0, -13.5), 10, false); _bin(Vector3(25.6, 0, -13.4), -6, true)
	_bin(Vector3(-37.2, 0, -16.4), 80, false)
	for q in [Vector3(25.2, 0, -11.9), Vector3(24.5, 0, -11.4), Vector3(-37.4, 0, -18.0), Vector3(-37.0, 0, -17.2)]:
		_bag(q, 1.0)
	_drum(Vector3(-36.9, 0, -20.4), Color("3f5f7a")); _drum(Vector3(-37.5, 0, -21.3), Color("8a4a2a"), true)
	_tyres(Vector3(-52.6, 0, -22.0), 4); _tyres(Vector3(-52.4, 0, -23.0), 2); _tyres(Vector3(-67.4, 0, -19.0), 3)
	# ice box outside the servo
	var ib := Vector3(-34.6, 0.0, -14.2)
	_open("icebox", ib)
	k = _kit(ib)
	k.slab(LP.ENAMEL, Vector3(0, 0.62, 0), Vector3(1.3, 1.1, 0.75), Color("d3d6d2"), 0.03)
	_paint_words(ib + Vector3(0, 0.72, 0.385), 0, "ICE", 110, Color("2f6c96"))
	_solid(ib, Vector3(1.3, 1.2, 0.75))
	_shut()
	for q in [Vector3(-37.9, 0, -17.6), Vector3(-22.9, 0, -18.6), Vector3(-21.9, 0, -19.0), Vector3(61.4, 0, 6.6), Vector3(60.7, 0, 6.2), Vector3(-9.9, 0, 9.0)]:
		_drum(q, Outskirts.RED)
	# paper and tins along the gutters
	for i in range(-15, 16):
		var g := _at(Vector3(i * 9, 0, 5)).rng
		_litter(Vector3(i * 9.0 + g.randf_range(-3, 3), 0.02, 4.8 * (1 if i % 2 else -1)), 1.5, 4)
	_litter(Vector3(16, 0.02, -8.5), 4.0, 16)
	_litter(Vector3(-30, 0.05, -9), 5.0, 14)
	# play equipment behind the school
	var sw := Vector3(-10, 0, -82)
	k = _kit(sw)
	for x in [-2.0, 2.0]:
		for s in [-1.0, 1.0]:
			k.rod(LP.CAR, Vector3(x, 0, 0.9 * s), Vector3(x, 2.4, 0), 0.04, Color("a8432f"))
	k.rod(LP.CAR, Vector3(-2.1, 2.4, 0), Vector3(2.1, 2.4, 0), 0.045, Color("c9a23a"))
	for i in 2:
		var x := -0.9 + i * 1.8
		var hang := 0.25 if i else 0.0
		for s in [-1.0, 1.0]:
			k.rod(LP.METAL, Vector3(x + 0.2 * s, 2.4, 0), Vector3(x + 0.2 * s, 0.55 + hang * 0.4 * (s + 1), hang), 0.008, Color("7d8484"), -1.0, 5)
		k.slab(LP.RUBBER, Vector3(x, 0.55 + hang * 0.4, hang), Vector3(0.46, 0.03, 0.2), Color("2a2b2c"), 0.01, Basis(Vector3.BACK, hang * 1.6))
	_solid(sw + Vector3(-2, 0, 0), Vector3(0.3, 2.4, 1.8)); _solid(sw + Vector3(2, 0, 0), Vector3(0.3, 2.4, 1.8))

# === what went wrong here ==================================================

func _sandbags(p: Vector3, yaw: float, wide: int, high: int) -> void:
	_open("sandbags", p)
	var k := _kit(p, yaw)
	var r := k.lp.rng
	for j in high:
		for i in wide - j % 2:
			var x := (i - (wide - 1 - j % 2) / 2.0) * 0.52
			k.lp.mat = LP.CLOTH
			var c := Color("a08a62").darkened(r.randf() * 0.25)
			k.lp.tube(k.t * Transform3D(Basis(Vector3.UP, r.randf_range(-0.08, 0.08)) * Basis(Vector3.BACK, PI / 2), Vector3(x + 0.27, 0.10 + j * 0.175, r.randf_range(-0.03, 0.03))), [[0.0, 0.02, 0.05], [0.05, 0.09, 0.15], [0.27, 0.105, 0.17], [0.49, 0.09, 0.15], [0.54, 0.02, 0.05]], 10, 9, c)
	_solid(p, Vector3(wide * 0.52, high * 0.175, 0.38), deg_to_rad(yaw))
	_shut()

func _jersey(p: Vector3, yaw: float) -> void:
	var k := _kit(p, yaw)
	k.lp.mat = LP.CONCRETE
	var c := Color("a29d92")
	var prof := [[0.30, 0.0], [0.30, 0.09], [0.16, 0.30], [0.09, 0.82]]
	for i in 3:
		for s in [-1.0, 1.0]:
			k.lp.quad_out(k.t * Vector3(-1.2, prof[i][1], prof[i][0] * s), k.t * Vector3(1.2, prof[i][1], prof[i][0] * s), k.t * Vector3(1.2, prof[i + 1][1], prof[i + 1][0] * s), k.t * Vector3(-1.2, prof[i + 1][1], prof[i + 1][0] * s), k.t * Vector3(0, 0.4, 0), c, k.t.basis.x)
		for e in [-1.2, 1.2]:
			k.lp.quad_out(k.t * Vector3(e, prof[i][1], -prof[i][0]), k.t * Vector3(e, prof[i][1], prof[i][0]), k.t * Vector3(e, prof[i + 1][1], prof[i + 1][0]), k.t * Vector3(e, prof[i + 1][1], -prof[i + 1][0]), k.t * Vector3(0, 0.4, 0), c)
	k.box(LP.CONCRETE, Vector3(0, 0.82, 0), Vector3(2.4, 0.01, 0.18), c)
	for i in 6:
		k.box(LP.PAINT, Vector3(-1.0 + i * 0.4, 0.60, 0.127), Vector3(0.2, 0.16, 0.012), Color("c9a22e") if i % 2 else Color("26272a"), Basis(Vector3.RIGHT, -0.13))
	_solid(p, Vector3(2.4, 0.83, 0.6), deg_to_rad(yaw))

func _fire_drum(p: Vector3) -> void:
	_drum(p, Color("5a4434"))
	var k := _kit(p)
	for i in 5:
		k.rod(LP.WOOD, Vector3(cos(i * 1.3) * 0.1, 0.6, sin(i * 1.3) * 0.1), Vector3(cos(i * 1.3) * 0.24, 1.02, sin(i * 1.3) * 0.24), 0.025, Color("241a14"))
	fire(p + Vector3(0, 0.88, 0), 1.0)

func _outbreak() -> void:
	# army roadblock on the way out of town to the east
	for q in [[63.5, -2.9, 90], [63.6, 0.0, 84], [64.0, 5.0, 100]]:
		_jersey(Vector3(q[0], 0.02, q[1]), q[2])
	_sandbags(Vector3(61.6, 0.02, -5.4), 90, 5, 5); _sandbags(Vector3(60.2, 0.02, -6.7), 0, 5, 4)
	for q in [Vector3(58.5, 0.02, -3.0), Vector3(58.2, 0.02, 0.2), Vector3(58.8, 0.02, 2.9)]:
		_cone(q, q.z > 2.0)
	_cone(Vector3(12.9, 0.02, 2.4)); _cone(Vector3(13.8, 0.02, 3.0), true)
	var s := Vector3(64.2, 0, -5.6)
	var k := _kit(s, -90)
	for x in [-0.8, 0.8]:
		k.box(LP.METAL, Vector3(x, 0.8, 0), Vector3(0.06, 1.6, 0.06), Color("7f8686"))
	k.slab(LP.PAINT, Vector3(0, 1.35, 0.04), Vector3(2.0, 0.95, 0.04), Color("b3372a"), 0.01)
	_paint_words(s + Vector3(-0.075, 1.35, 0), -90, "ROAD CLOSED\nBIOHAZARD AREA", 32, Color("f0e9d6"))
	_solid(s, Vector3(2.0, 1.8, 0.12), PI / 2)
	# olive tent and crates by the block
	_tent(Vector3(68.5, 0, 9.5), 90)
	for q in [Vector3(65.3, 0, 7.9), Vector3(65.4, 0, 9.0), Vector3(65.35, 0.55, 8.4)]:
		_crate(q, k_yaw(q) * 0.1)
	# a barricade of furniture across the side street
	_barricade(Vector3(0.2, 0.02, -14.5))
	_fire_drum(Vector3(3.9, 0.02, -9.4)); _fire_drum(Vector3(60.0, 0.02, -4.4)); _fire_drum(Vector3(-22.4, 0.02, -8.6))
	# people packed and ran
	for q in [[Vector3(-14.6, 0.03, 3.6), Color("7a4a2c")], [Vector3(25.0, 0.03, -3.4), Color("3f5566")], [Vector3(-6.0, 0.03, 1.9), Color("6a2f34")], [Vector3(-55.5, 0.03, -11.6), Color("5b5a3a")], [Vector3(41.8, 0.03, -12.8), Color("7a4a2c")]]:
		_suitcase(q[0], q[1])
	# desperate paint
	_big_letters(Vector3(8.6, 0.04, 3.5), "HELP US")
	_paint_words(Vector3(-41.2, 1.55, 11.80), 180, "DEAD INSIDE", 70, Color("4a1410"), false, 0.05)
	_paint_words(Vector3(34.6, 0.55, 11.80), 180, "KEEP OUT", 64, Color("2a2622"), false, -0.04)
	_paint_words(Vector3(44.0, 1.6, -14.84), 0, "THEY'RE GONE", 64, Color("4a1410"), false, 0.03)
	_paint_words(Vector3(-13.5, 0.5, -65.85), 0, "SAFE ZONE FULL", 70, Color("26302c"), false, 0.02)

## Letters slapped on the road with a wide brush.
func _big_letters(at: Vector3, text: String) -> void:
	const STROKES := {"H": [[0, 0, 0, 4], [2, 0, 2, 4], [0, 2, 2, 2]], "E": [[0, 0, 0, 4], [0, 0, 2, 0], [0, 2, 1.7, 2], [0, 4, 2, 4]], "L": [[0, 0, 0, 4], [0, 4, 2, 4]], "P": [[0, 0, 0, 4], [0, 0, 2, 0], [2, 0, 2, 2], [0, 2, 2, 2]],
		"U": [[0, 0, 0, 4], [2, 0, 2, 4], [0, 4, 2, 4]], "S": [[0, 0, 2, 0], [0, 0, 0, 2], [0, 2, 2, 2], [2, 2, 2, 4], [0, 4, 2, 4]]}
	var k := _kit(at, 90)
	var r := k.lp.rng
	var x := 0.0
	for ch in text:
		for s in STROKES.get(ch, []):
			var a := Vector3(x + s[0] * 0.36, 0, s[1] * 0.58)
			var b := Vector3(x + s[2] * 0.36, 0, s[3] * 0.58)
			for q in 3:                  # three uneven passes of the brush
				var off := Vector3(r.randf_range(-0.04, 0.04), r.randf() * 0.004, r.randf_range(-0.04, 0.04))
				var d := (b - a)
				var turn := Basis(Vector3.UP, atan2(d.x, d.z) + r.randf_range(-0.035, 0.035))
				k.box(LP.ROADPAINT, (a + b) / 2 + off, Vector3(0.11, 0.012, d.length() + r.randf_range(0.0, 0.22)), Color("cfc8b2"), turn)
		x += 1.06 if ch != " " else 0.6

## An army supply crate, nailed together from boards.
func _crate(q: Vector3, yaw: float) -> void:
	_open("crate", q)
	var k := _kit(q, yaw)
	var col := Color("5c6243")
	for s in [-1.0, 1.0]:
		for i in 4:
			k.slab(LP.WOOD, Vector3(0, 0.07 + i * 0.133, 0.30 * s), Vector3(0.98, 0.125, 0.025), col.darkened(k.lp.rng.randf() * 0.16), 0.006)
			k.slab(LP.WOOD, Vector3(0.49 * s, 0.07 + i * 0.133, 0), Vector3(0.025, 0.125, 0.60), col.darkened(k.lp.rng.randf() * 0.16), 0.006)
		for x in [-0.44, 0.44]:
			k.slab(LP.WOOD, Vector3(x, 0.27, 0.318 * s), Vector3(0.07, 0.53, 0.02), col.darkened(0.2), 0.004)
		k.rod(LP.CLOTH, Vector3(0.515 * s, 0.33, -0.1), Vector3(0.515 * s, 0.33, 0.1), 0.012, Color("a08a62"))
	for i in 4:
		k.slab(LP.WOOD, Vector3(0, 0.545, -0.228 + i * 0.152), Vector3(1.02, 0.022, 0.146), col.darkened(k.lp.rng.randf() * 0.16), 0.005)
	k.box(LP.WOOD, Vector3(0, 0.02, 0), Vector3(0.95, 0.03, 0.58), col.darkened(0.3))
	k.box(LP.PAINT, Vector3(0, 0.27, 0.315), Vector3(0.5, 0.12, 0.004), Color("c9c2a4"))
	k.box(LP.DIRT, Vector3(0, 0.2, 0), Vector3(0.9, 0.3, 0.55), Color("2a241c"))
	_solid(q, Vector3(1.0, 0.55, 0.65), deg_to_rad(yaw), q.y == 0.0)
	_shut()

func _tent(p: Vector3, yaw: float) -> void:
	var k := _kit(p, yaw)
	var col := Color("585d40")
	k.lp.mat = LP.CLOTH
	for i in 8:
		var z0 := -2.4 + i * 0.6
		var z1 := z0 + 0.6
		var d0 := 0.10 * absf(sin(i * PI / 2))
		var d1 := 0.10 * absf(sin((i + 1) * PI / 2))
		for s in [-1.0, 1.0]:
			var a := [Vector3(1.8 * s, 0.0, z0), Vector3(1.75 * s, 1.35 - d0, z0), Vector3(0, 2.45 - d0, z0)]
			var b := [Vector3(1.8 * s, 0.0, z1), Vector3(1.75 * s, 1.35 - d1, z1), Vector3(0, 2.45 - d1, z1)]
			for j in 2:
				var c := col.darkened(0.06 * (i % 2) + 0.05 * j)
				k.lp.quad(k.t * a[j], k.t * b[j], k.t * b[j + 1], k.t * a[j + 1], c, k.t.basis.z)
				k.lp.quad(k.t * a[j + 1], k.t * b[j + 1], k.t * b[j], k.t * a[j], c.darkened(0.3), k.t.basis.z)
	for z in [-2.4, 2.4]:
		k.rod(LP.WOOD, Vector3(0, 0, z), Vector3(0, 2.45, z), 0.035, Color("7b6148"))
		for s in [-1.0, 1.0]:
			k.rod(LP.CLOTH, Vector3(1.75 * s, 1.35, z), Vector3(3.0 * s, 0.0, z * 1.15), 0.008, Color("a89c7a"), -1.0, 4)
	for s in [-1.0, 1.0]:
		_solid(p + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(1.8 * s, 0, 0), Vector3(0.12, 1.4, 4.8), deg_to_rad(yaw))
	k.slab(LP.CLOTH, Vector3(1.1, 0.35, -0.6), Vector3(0.75, 0.08, 1.9), Color("7a7a5c"), 0.03)
	for z in [-1.4, 0.2]:
		k.rod(LP.METAL, Vector3(0.75, 0, z), Vector3(1.45, 0.34, z), 0.015, Color("8a8f8c"))
		k.rod(LP.METAL, Vector3(1.45, 0, z), Vector3(0.75, 0.34, z), 0.015, Color("8a8f8c"))
	k.box(LP.PAINT, Vector3(0, 1.75, 2.42), Vector3(0.5, 0.16, 0.02), Color("a83228")); k.box(LP.PAINT, Vector3(0, 1.75, 2.42), Vector3(0.16, 0.5, 0.02), Color("a83228"))

func _barricade(p: Vector3) -> void:
	_open("barricade", p)
	var k := _kit(p)
	var r := k.lp.rng
	for i in 9:
		var x := -2.6 + i * 0.62
		match i % 4:
			0:
				k.slab(LP.WOOD, Vector3(x, 0.45, r.randf_range(-0.2, 0.2)), Vector3(0.9, 0.8, 0.5), Color("7a5235"), 0.02, Basis(Vector3.UP, r.randf_range(-0.6, 0.6)) * Basis(Vector3.BACK, r.randf_range(-0.2, 0.2)))
			1:
				k.slab(LP.PAINT, Vector3(x, 0.75, 0.05), Vector3(0.85, 1.6, 0.06), Color("93a19a"), 0.01, Basis(Vector3.RIGHT, 0.4) * Basis(Vector3.BACK, r.randf_range(-0.3, 0.3)))
			2:
				k.slab(LP.CLOTH, Vector3(x, 0.32, -0.1), Vector3(1.2, 0.5, 0.7), Color("5b4a5c"), 0.06, Basis(Vector3.UP, r.randf_range(-0.4, 0.4)))
			3:
				for q in 3:
					k.box(LP.WOOD, Vector3(x + q * 0.12, 0.7, 0.25), Vector3(0.12, 1.7, 0.03), Color("8b7355"), Basis(Vector3.BACK, 0.5 - q * 0.4))
	for i in 3:
		k.box(LP.WOOD, Vector3(-0.4, 0.75 + i * 0.32, 0.42), Vector3(4.6, 0.16, 0.035), Color("8f7a5c").darkened(i * 0.08), Basis(Vector3.BACK, r.randf_range(-0.09, 0.09)))
	_solid(p + Vector3(-0.35, 0, 0), Vector3(5.2, 1.3, 0.9))
	_shut()

# === landmarks on the skyline ==============================================

func _landmarks() -> void:
	# grain silos
	var s := Vector3(82, 0, -52)
	var k := _kit(s)
	for i in 3:
		var c := Vector3(0, 0, i * 7.2)
		k.tube(LP.CONCRETE, Transform3D(Basis(), c), [[0.0, 3.5, 3.5], [4.0, 3.5, 3.5], [8.0, 3.5, 3.5], [12.0, 3.5, 3.5], [16.0, 3.5, 3.5], [16.2, 3.65, 3.65], [16.5, 3.65, 3.65], [17.6, 0.9, 0.9], [17.7, 0.001, 0.001]], Color("b5aea0").darkened(i * 0.05), 32, 32)
		for y in 8:
			k.tube(LP.RUST, Transform3D(Basis(), c + Vector3(0, 1.5 + y * 1.9, 0)), [[-0.05, 3.51, 3.51], [-0.05, 3.55, 3.55], [0.05, 3.55, 3.55], [0.05, 3.51, 3.51]], Color("7a6a5c"), 32, 3)
		_solid(s + c, Vector3(5.6, 16, 5.6))
		_solid(s + c, Vector3(5.6, 16, 5.6), PI / 4)
		# a painted band across the row: sky, hills and wheat, long faded
		for q in [[5.0, 7.0, Color("b58b45")], [7.0, 8.6, Color("7c6a58")], [8.6, 11.4, Color("7d9aa6")]]:
			k.tube(LP.PAINT, Transform3D(Basis(), c), [[q[0], 3.52, 3.52], [q[1], 3.52, 3.52]], q[2], 32, 1)
	k.box(LP.TIN, Vector3(0, 18.6, 7.2), Vector3(2.4, 2.0, 18.5), Color("8f9a9b"))
	k.box(LP.TIN, Vector3(0, 19.8, 7.2), Vector3(2.8, 0.2, 18.9), Color("7a5a48"))
	k.rod(LP.TIN, Vector3(-3.0, 18.2, 3.6), Vector3(-9.0, 0.2, 3.6), 0.35, Color("9aa3a3"))
	for y in 34:
		k.box(LP.METAL, Vector3(-3.72, 0.5 + y * 0.48, 7.2), Vector3(0.03, 0.03, 0.42), Color("6f7676"))
	_paint_words(s + Vector3(-3.62, 13.4, 7.2), -90, "PINE\nBROOK", 420, Color("e8dfc8"))
	town.keep_clear.append(Rect2(s.x - 10, s.z - 5, 15, 25))
	# radio mast with a dying red light
	var m := Vector3(-70, 0, -62)
	k = _kit(m)
	var last := []
	for y in 23:
		var w := lerpf(0.75, 0.22, y / 22.0)
		var ring := []
		for a in 3:
			ring.append(Vector3(cos(a * TAU / 3) * w, y * 1.2, sin(a * TAU / 3) * w))
		for a in 3:
			k.rod(LP.METAL, ring[a], ring[(a + 1) % 3], 0.018, Color("a8432f") if (y / 4) % 2 else Color("cfcabd"), -1.0, 4)
			if last:
				k.rod(LP.METAL, last[a], ring[a], 0.032, Color("a8432f") if (y / 4) % 2 else Color("cfcabd"), -1.0, 5)
				k.rod(LP.METAL, last[a], ring[(a + 1) % 3], 0.013, Color("9aa0a0"), -1.0, 4)
		last = ring
	for a in 3:
		var foot := Vector3(cos(a * TAU / 3 + 0.5) * 11.0, 0, sin(a * TAU / 3 + 0.5) * 11.0)
		k.rod(LP.METAL, Vector3(0, 24, 0), foot, 0.012, Color("55595a"), -1.0, 4)
		k.rod(LP.METAL, Vector3(0, 13, 0), foot * 0.72, 0.012, Color("55595a"), -1.0, 4)
	k.slab(LP.CONCRETE, Vector3(2.6, 1.2, 0), Vector3(2.2, 2.4, 2.8), Color("a39d90"))
	k.slab(LP.TIN, Vector3(2.6, 2.45, 0), Vector3(2.6, 0.12, 3.2), Color("7a8585"))
	_solid(m, Vector3(1.4, 20, 1.4)); _solid(m + Vector3(2.6, 0, 0), Vector3(2.2, 2.4, 2.8))
	town.keep_clear.append(Rect2(m.x - 5, m.z - 5, 11, 10))
	var red := OmniLight3D.new()
	red.light_color = Color("ff3322")
	red.omni_range = 9.0
	red.light_volumetric_fog_energy = 0.0
	red.position = m + Vector3(0, 27.0, 0)
	add_child(red)
	_lamps.append({"light": red, "bulb": _bulb(red.position, 0.16, Color("ff3a24")), "base": 2.0, "faulty": 3, "seed": 1.0})
	# something is still burning out past the hills
	_smoke_column(Vector3(-186, 8, -96), 1.1)
	_smoke_column(Vector3(96, 10, -205), 1.35)
	# billboard on the way in
	var bb := Vector3(-72, 0, -9.0)
	k = _kit(bb, 62)
	for x in [-2.4, 0.0, 2.4]:
		k.box(LP.WOOD, Vector3(x, 2.1, -0.12), Vector3(0.18, 4.2, 0.18), Color("6e5a45"))
	k.slab(LP.PAINT, Vector3(0, 3.4, 0), Vector3(6.2, 2.6, 0.08), Color("c9b88a"))
	k.box(LP.PAINT, Vector3(0, 2.75, 0.045), Vector3(6.0, 1.2, 0.01), Color("a5673a"))
	k.box(LP.PAINT, Vector3(-1.9, 3.1, 0.055), Vector3(1.6, 1.2, 0.01), Color("7a8f5a"))
	var front := Basis(Vector3.UP, deg_to_rad(62))
	_paint_words(bb + front * Vector3(0.6, 3.95, 0.06), 62, "STAY A WHILE", 100, Color("6a2a1c"))
	_paint_words(bb + front * Vector3(0.6, 3.0, 0.07), 62, "PINEBROOK SHOW\nFamily fun all weekend", 62, Color("f0e4c4"))
	_paint_words(bb + front * Vector3(-0.2, 3.35, 0.09), 62, "RUN", 330, Color(0.32, 0.04, 0.03, 0.92), false, 0.12)
	_solid(bb, Vector3(5.2, 4.4, 0.3), deg_to_rad(62))

# === lamps, fire, smoke ====================================================

func _bulb(p: Vector3, r: float, col: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2
	sm.radial_segments = 12
	sm.rings = 6
	m.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col.darkened(0.4)
	mat.emission_enabled = true
	mat.emission = col
	m.material_override = mat
	m.position = p
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m

func _street_lamps() -> void:
	for i in range(-6, 7):
		var x := i * 24.0 + 6
		var k := _kit(Vector3(x, 0, 7.4))
		k.rod(LP.METAL, Vector3(0, 5.6, -0.1), Vector3(0, 6.2, -1.6), 0.035, Color("858b8a"))
		k.slab(LP.METAL, Vector3(0, 6.2, -1.9), Vector3(0.28, 0.12, 0.62), Color("9ba19e"), 0.03)
		# posters and staples on the pole
		if i in [-1, 0, 1]:
			_poster(Vector3(x, 1.65, 7.4 - 0.18), 180, ["MISSING", "WARNING", "MISSING"][i + 1], ["Have you seen\nmy brother?", "Do not approach\nthe sick", "Please call\nhome, Tess"][i + 1])
		if i in [-5, -3, 2, 4, 6]:
			continue                 # dead ones
		var l := SpotLight3D.new()
		l.light_color = Color("ffc07a")
		l.spot_range = 13.0
		l.spot_angle = 62.0
		l.spot_attenuation = 0.8
		l.position = Vector3(x, 6.1, 5.5)
		l.rotation.x = -PI / 2
		l.distance_fade_enabled = true
		l.distance_fade_begin = 42.0
		l.distance_fade_length = 14.0     # gone before the haze runs out at 70 m
		l.light_volumetric_fog_energy = 1.1
		add_child(l)
		_lamps.append({"light": l, "bulb": _bulb(l.position + Vector3(0, 0.02, 0), 0.09, Color("ffc98a")), "base": 7.0, "faulty": 1 if i in [-1, 3] else 0, "seed": float(i)})
	# strip light under the servo roof, buzzing
	var s := OmniLight3D.new()
	s.light_color = Color("cfe6ff")
	s.omni_range = 11.0
	s.position = Vector3(-30, 3.9, -9.6)
	s.light_volumetric_fog_energy = 0.35
	s.distance_fade_enabled = true
	s.distance_fade_begin = 42.0
	s.distance_fade_length = 14.0
	add_child(s)
	var tube := _bulb(s.position + Vector3(0, 0.2, 0), 0.1, Color("dcecff"))
	tube.scale = Vector3(9, 0.5, 0.8)
	_lamps.append({"light": s, "bulb": tube, "base": 2.4, "faulty": 1, "seed": 3.3})

static var _puff: GradientTexture2D
static func puff_texture() -> GradientTexture2D:
	if _puff == null:
		_puff = GradientTexture2D.new()
		_puff.width = 64
		_puff.height = 64
		_puff.fill = GradientTexture2D.FILL_RADIAL
		_puff.fill_from = Vector2(0.5, 0.5)
		_puff.fill_to = Vector2(1.0, 0.5)
		_puff.gradient = Gradient.new()
		_puff.gradient.set_color(0, Color(1, 1, 1, 1))
		_puff.gradient.set_color(1, Color(1, 1, 1, 0))
		_puff.gradient.add_point(0.5, Color(1, 1, 1, 0.42))
	return _puff

static func _puffs(count: int, life: float, size: float, glow: bool) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.amount = count
	g.lifetime = life
	g.preprocess = life
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.gravity = Vector3.ZERO
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	g.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = puff_texture()
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qm.material = m
	g.draw_pass_1 = qm
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return g

static func _fade(stops: Array) -> GradientTexture1D:
	var t := GradientTexture1D.new()
	t.gradient = Gradient.new()
	t.gradient.set_color(0, stops[0][1])
	t.gradient.set_color(1, stops[-1][1])
	for s in stops.slice(1, -1):
		t.gradient.add_point(s[0], s[1])
	return t

static func _grow(a: float, b: float) -> CurveTexture:
	var c := Curve.new()
	c.add_point(Vector2(0, a))
	c.add_point(Vector2(1, b))
	var t := CurveTexture.new()
	t.curve = c
	return t

## Flames, sparks, smoke and a flickering light.
func fire(p: Vector3, size: float) -> void:
	var f := _puffs(26, 0.75, 0.42 * size, true)
	var pm: ParticleProcessMaterial = f.process_material
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.16 * size
	pm.spread = 12.0
	pm.initial_velocity_min = 0.7 * size
	pm.initial_velocity_max = 1.5 * size
	pm.color_ramp = _fade([[0.0, Color(1.0, 0.75, 0.30, 0.0)], [0.15, Color(1.0, 0.62, 0.20, 0.75)], [0.5, Color(1.0, 0.30, 0.06, 0.5)], [1.0, Color(0.5, 0.05, 0.0, 0.0)]])
	pm.scale_curve = _grow(1.0, 0.25)
	f.position = p
	f.visibility_range_end = 90.0
	add_child(f)
	_air.append(f)
	var e := _puffs(14, 1.8, 0.022, true)
	pm = e.process_material
	pm.spread = 25.0
	pm.initial_velocity_min = 0.9
	pm.initial_velocity_max = 2.2
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.2
	pm.color_ramp = _fade([[0.0, Color(1.0, 0.8, 0.4, 1)], [0.6, Color(1.0, 0.45, 0.1, 1)], [1.0, Color(0.6, 0.1, 0.0, 0)]])
	e.position = p
	e.visibility_range_end = 40.0
	add_child(e)
	_air.append(e)
	var s := _puffs(18, 4.5, 0.9 * size, false)
	pm = s.process_material
	pm.spread = 9.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 1.3
	pm.gravity = Vector3(0.18, 0.05, 0.08)
	pm.color_ramp = _fade([[0.0, Color(0.10, 0.09, 0.08, 0.0)], [0.2, Color(0.12, 0.11, 0.10, 0.34)], [1.0, Color(0.25, 0.24, 0.23, 0.0)]])
	pm.scale_curve = _grow(0.4, 1.7)
	s.position = p + Vector3(0, 0.5, 0)
	s.visibility_range_end = 90.0
	add_child(s)
	_air.append(s)
	var l := OmniLight3D.new()
	l.light_color = Color("ff9440")
	l.omni_range = 9.0 * size
	l.position = p + Vector3(0, 0.6, 0)
	l.shadow_enabled = true
	l.distance_fade_enabled = true
	l.distance_fade_begin = 40.0
	l.distance_fade_shadow = 22.0
	l.light_volumetric_fog_energy = 0.8
	add_child(l)
	_lamps.append({"light": l, "bulb": null, "base": 2.6 * size, "faulty": 4, "seed": p.x})

func _smoke_column(p: Vector3, size: float) -> void:
	var s := _puffs(44, 46.0, 15.0 * size, false)
	var pm: ParticleProcessMaterial = s.process_material
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 2.5
	pm.spread = 5.0
	pm.initial_velocity_min = 1.3 * size
	pm.initial_velocity_max = 1.7 * size
	pm.gravity = Vector3(0.045, -0.004, 0.02)
	pm.color_ramp = _fade([[0.0, Color(0.05, 0.045, 0.04, 0.0)], [0.06, Color(0.06, 0.055, 0.05, 0.85)], [0.5, Color(0.12, 0.115, 0.11, 0.55)], [1.0, Color(0.25, 0.25, 0.26, 0.0)]])
	pm.scale_curve = _grow(0.35, 2.6)
	s.position = p
	s.visibility_aabb = AABB(Vector3(-60, -10, -60), Vector3(140, 120, 140))
	add_child(s)
	_air.append(s)

## Dust in the light and the odd gum leaf tumbling past. Follows you about.
func _leaves_in_wind() -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.amount = 90
	g.lifetime = 9.0
	g.preprocess = 9.0
	g.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(16, 3.5, 16)
	pm.direction = Vector3(1, 0, 0.4)
	pm.spread = 30.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 2.0
	pm.gravity = Vector3(0.12, -0.16, 0.05)
	pm.angular_velocity_min = -160.0
	pm.angular_velocity_max = 160.0
	pm.particle_flag_rotate_y = true
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.8
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	pm.color_ramp = _fade([[0.0, Color(0.42, 0.36, 0.20, 0)], [0.1, Color(0.46, 0.38, 0.20, 1)], [0.9, Color(0.40, 0.33, 0.18, 1)], [1.0, Color(0.4, 0.33, 0.18, 0)]])
	g.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.075)
	q.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.8
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	g.draw_pass_1 = q
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return g

# === crows ================================================================

func _crow(p: Vector3, perched: bool, i: int) -> void:
	var n := Node3D.new()
	var lp := LP.new(700 + i)
	lp.mat = LP.HAIR
	var c := Color("17181c")
	lp.ball(Vector3(0, 0.0, 0), Vector3(0.055, 0.055, 0.13), c, 9, 6)
	lp.ball(Vector3(0, 0.045, -0.125), Vector3(0.037, 0.037, 0.045), c, 8, 6)
	lp.mat = LP.PLASTIC
	lp.rod(Vector3(0, 0.04, -0.16), Vector3(0, 0.03, -0.215), 0.013, 0.003, Color("2a2a2c"), 6)
	lp.mat = LP.HAIR
	for s in [1.0, -1.0]:
		lp.quad(Vector3(-0.03 * s, 0.01, 0.09), Vector3(0.03 * s, 0.01, 0.09), Vector3(0.05 * s, -0.005, 0.25), Vector3(-0.05 * s, -0.005, 0.25), c)
	for x in [-0.02, 0.02]:
		lp.rod(Vector3(x, -0.05, 0.0), Vector3(x, -0.105, 0.0), 0.005, 0.005, Color("222326"), 4)
	n.add_child(lp.node())
	for s in [-1.0, 1.0]:
		var w := LP.new(800 + i)
		w.mat = LP.HAIR
		for f in [1.0, -1.0]:
			w.quad(Vector3(0, 0, -0.06 * f), Vector3(0, 0, 0.08 * f), Vector3(0.20 * s, 0.0, 0.09 * f), Vector3(0.20 * s, 0.0, -0.07 * f), c)
			w.quad(Vector3(0.20 * s, 0, -0.07 * f), Vector3(0.20 * s, 0, 0.09 * f), Vector3(0.40 * s, -0.01, 0.10 * f), Vector3(0.36 * s, -0.01, -0.02 * f), c)
		var mi := w.node()
		mi.name = "L" if s < 0.0 else "R"
		mi.position = Vector3(0.035 * s, 0.03, -0.01)
		n.add_child(mi)
	n.position = p
	n.rotation.y = i * 1.7
	n.set_meta("home", p)
	n.set_meta("perched", perched)
	n.set_meta("away", 0.0)
	n.set_meta("i", i)
	add_child(n)
	_crows.append(n)

func _birds() -> void:
	for i in 7:
		_crow(Vector3(4, 26 + i * 1.3, -6), false, i)
	var spots := [Vector3(6, 8.2, 7.4), Vector3(-18, 8.2, 7.4), Vector3(-33.0, 4.78, -7.2), Vector3(-26.2, 4.78, -7.5), Vector3(16.6, 3.52, -9.3), Vector3(18.0, 3.52, -9.3), Vector3(63.5, 0.95, -2.5), Vector3(30, 8.2, 7.4), Vector3(-0.8, 1.95, -14.4)]
	for i in spots.size():
		_crow(spots[i], true, i + 7)

func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.ZERO
	if cam and _dust and Gfx.v.air > 0:
		_dust.global_position = eye + Vector3(0, 1.0, 0)
	var dark := 1.0 - smoothstep(0.02, 0.45, town.daylight)
	if absf(town.daylight - _lit) > 0.02:
		_lit = town.daylight
		for h in town.houses:
			h.set_daylight(_lit)
	for l in _lamps:
		var k := 1.0
		var on := dark
		match l.faulty:
			1:   # buzzing, cutting out
				var n := sin(_t * 31.0 + l.seed) + sin(_t * 47.0) + sin(_t * 2.3 + l.seed * 3.0) * 2.2
				k = 0.12 if n > 1.9 else 1.0
			2:   # candle
				k = 0.8 + 0.2 * sin(_t * 7.0 + l.seed) * sin(_t * 11.3)
			3:   # slow blink
				k = 1.0 if fmod(_t, 2.4) < 0.5 else 0.0
			4:   # fire burns by day too
				k = 0.78 + 0.16 * sin(_t * 9.0 + l.seed) + 0.12 * sin(_t * 23.0 + l.seed * 2.0)
				on = maxf(0.35, dark)
		if l.has("always"):
			on = 0.85
		l.light.light_energy = l.base * k * on
		l.light.visible = on * k > 0.02
		if l.bulb:
			l.bulb.material_override.emission_energy_multiplier = 5.0 * k * on
	for c in _crows:
		_fly(c, delta, eye)

func _fly(c: Node3D, delta: float, eye: Vector3) -> void:
	var i: int = c.get_meta("i")
	var away: float = c.get_meta("away")
	var home: Vector3 = c.get_meta("home")
	var flap := 0.0
	if not c.get_meta("perched"):
		# wide lazy circles over town
		var a := _t * (0.16 + i * 0.012) + i * 0.9
		var r := 17.0 + i * 3.0
		var p := home + Vector3(cos(a) * r, sin(_t * 0.4 + i) * 1.5, sin(a) * r)
		c.look_at_from_position(p, p + Vector3(-sin(a), 0, cos(a)))
		c.rotation.z = -0.3
		flap = sin(_t * 8.0 + i) * 0.6 * smoothstep(0.2, 0.7, sin(_t * 0.7 + i * 1.3)) + 0.12
	else:
		if away <= 0.0 and eye.distance_to(home) < 8.0:
			away = 14.0
			if Gfx.screen:
				Game.play_at(self, "crow", home, -6.0, 40.0, randf_range(0.9, 1.1))
		if away > 0.0:
			away = maxf(0.0, away - delta)
			# off, a loop round, and back once it is quiet
			if away < 3.0 and eye.distance_to(home) < 11.0:
				away = 3.0
			var u := 1.0 - away / 14.0
			var lift := sin(clampf(u, 0, 1) * PI)
			var a := i * 1.7 + u * TAU
			var p := home + Vector3(sin(a) - sin(i * 1.7), 0, cos(a) - cos(i * 1.7)) * 12.0 * lift + Vector3(0, 9.0 * lift, 0)
			var dir := p - c.position
			if dir.length() > 0.01:
				c.look_at_from_position(p, p + dir.normalized() * 2.0 + Vector3(0, 0.001, 0.001))
			flap = sin(_t * 17.0 + i) * 0.9
			c.set_meta("away", away)
		else:
			# sits, turns its head, shuffles
			c.position = home
			c.rotation = Vector3(0, i * 1.7 + sin(_t * 0.5 + i * 2.0) * 0.5, 0)
			for w in ["L", "R"]:
				var fold: Node3D = c.get_node(w)
				fold.rotation = Vector3(0, -1.35 if w == "R" else 1.35, -0.25 if w == "R" else 0.25)
				fold.scale = Vector3(0.62, 1, 0.8)
			return
	for w in ["L", "R"]:
		var wing: Node3D = c.get_node(w)
		wing.scale = Vector3.ONE
		wing.rotation = Vector3(0, 0, flap if w == "R" else -flap)
