class_name House
extends Node3D
## A town building: walls that can be broken one by one, a tin roof with
## gutters and fittings, and a roof that comes down when too little holds it.

var wall_col: Color
var trim_col: Color
var roof_col: Color
var skin := LP.WOOD
var walls: Array[TownWall] = []
var boards: Array[Node3D] = []         # shop signs that fall with the roof
var W := 0.0
var D := 0.0
var fallen := false
var veranda := ""
var home := false
var lining := Color.BLACK              # inside wall colour; black for bare boards
var _roof: MeshInstance3D
var _roof_body: StaticBody3D
var _indoors: ReflectionProbe

func outer_left() -> float:
	var n := 0
	var up := 0
	for w in walls:
		if not w.inner:
			n += 1
			up += 0 if w.broken() else 1
	return float(up) / maxf(1.0, n)

## Called once the walls are in. Position is the low corner of the building.
func finish(opts: Dictionary, seed_value: int) -> void:
	veranda = opts.get("veranda", "")
	var lp := LP.new(seed_value)
	# slab, floor and corner posts stay whatever happens
	lp.mat = LP.CONCRETE
	lp.box(Vector3(W / 2, 0.02, D / 2), Vector3(W + 0.3, 0.06, D + 0.3), Color("8f8a7f"))
	var floor_col: Color = opts.get("floor", Color("7b6148"))
	lp.mat = LP.TILES if opts.has("tiles") else LP.WOOD if not opts.has("floor") else LP.CONCRETE
	if lp.mat == LP.WOOD:
		for i in int(D / 0.5):
			lp.box(Vector3(W / 2, 0.035, 0.25 + i * 0.5), Vector3(W - 0.2, 0.07, 0.497), floor_col.darkened(lp.rng.randf() * 0.1))
	else:
		lp.box(Vector3(W / 2, 0.035, D / 2), Vector3(W - 0.2, 0.07, D - 0.2), floor_col if lp.mat != LP.TILES else Color("a59f90"))
	lp.mat = LP.PAINT
	for x in [0.0, W]:
		for z in [0.0, D]:
			lp.box(Vector3(x, 1.5, z), Vector3(0.28, 3.05, 0.28), trim_col)
	if veranda != "":
		_deck(lp)
	add_child(lp.node())
	_roof_body = StaticBody3D.new()
	_roof_body.collision_layer = 1 | 32
	_roof_body.collision_mask = 0
	add_child(_roof_body)
	BuildKit.add_box_shape(_roof_body, Transform3D(), Vector3(W / 2, 3.05, D / 2), Vector3(W, 0.1, D))
	var rl := LP.new(seed_value + 1)
	_draw_roof(rl, opts)
	_roof = rl.node()
	add_child(_roof)
	# the open sky should not light a room evenly: indoors is dim, lit by the windows
	_indoors = ReflectionProbe.new()
	_indoors.interior = true
	_indoors.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	_indoors.size = Vector3(W, 3.06, D)
	_indoors.position = Vector3(W / 2, 1.52, D / 2)
	_indoors.blend_distance = 0.02
	_indoors.cull_mask = 0
	_indoors.intensity = 0.25
	add_child(_indoors)
	set_daylight(1.0)

## How much of the day gets in. 0 is full night.
func set_daylight(light: float) -> void:
	if _indoors:
		_indoors.ambient_color = Color("5b6f9a").lerp(Color("c9b79c"), light)
		_indoors.ambient_color_energy = lerpf(0.08, 0.50, light)

func _deck(lp: LP) -> void:
	var s := veranda == "s"
	var vz := D + 1.25 if s else -1.25
	var pz := D + 2.4 if s else -2.4
	lp.mat = LP.WOOD
	for i in 6:
		lp.box(Vector3(W / 2, 0.03, vz - 1.05 + i * 0.42), Vector3(W, 0.07, 0.40), Color("8b7355").darkened(lp.rng.randf() * 0.12))
	lp.mat = LP.PAINT
	var n := int(W / 3.0)
	for i in n + 1:
		var x := clampf(i * 3.0, 0.1, W - 0.1)
		lp.box(Vector3(x, 1.25, pz), Vector3(0.13, 2.5, 0.13), trim_col)
		lp.box(Vector3(x, 0.12, pz), Vector3(0.2, 0.16, 0.2), trim_col.darkened(0.1))
		for d in [-1.0, 1.0]:
			if x + d * 0.4 > 0.0 and x + d * 0.4 < W:
				lp.box(Vector3(x + d * 0.2, 2.28, pz), Vector3(0.05, 0.5, 0.05), trim_col, Basis(Vector3.BACK, -d * 0.8))

func _tin(lp: LP, p: Callable, length: float, base: Color) -> void:
	# corrugated: narrow strips that step up and down
	var strips := int(length / 0.26)
	for i in strips:
		var x0 := -length / 2 + i * length / strips
		var x1 := x0 + length / strips
		var y0 := 0.0 if i % 2 == 0 else 0.045
		var y1 := 0.045 - y0
		var col := base.darkened(0.05 if (i / 4) % 2 == 0 else 0.0)
		lp.quad_out(p.call(x0, 0.0, y0), p.call(x1, 0.0, y1), p.call(x1, 1.0, y1), p.call(x0, 1.0, y0), p.call(0.0, 0.5, -6.0), col, p.call(x0, 1.0, 0.0) - p.call(x0, 0.0, 0.0))
	lp.quad_out(p.call(-length / 2, 0.0, -0.01), p.call(length / 2, 0.0, -0.01), p.call(length / 2, 1.0, -0.01), p.call(-length / 2, 1.0, -0.01), p.call(0.0, 0.5, 40.0), base.darkened(0.4))

func _draw_roof(lp: LP, opts: Dictionary) -> void:
	var along_x := W >= D
	var half := (D if along_x else W) / 2 + 0.5
	var length := (W if along_x else D) + 1.0
	var rise := half * 0.42
	var rb := Basis() if along_x else Basis(Vector3.UP, PI / 2)
	var mid := Vector3(W / 2, 3.06, D / 2)
	lp.mat = LP.PAINT
	lp.box(Vector3(W / 2, 3.03, D / 2), Vector3(W, 0.06, D), Color("cfc8b8"))
	lp.mat = LP.TIN
	for s in [-1.0, 1.0]:
		_tin(lp, func(x: float, up: float, lift: float) -> Vector3: return mid + rb * Vector3(x, up * rise + lift, half * s * (1.0 - up)), length, roof_col)
	lp.box(mid + Vector3(0, rise + 0.05, 0), Vector3(length + 0.05, 0.05, 0.34), roof_col.lightened(0.06), rb)
	# gable ends
	lp.mat = skin
	for s in [-1.0, 1.0]:
		var gx: float = (length / 2 - 0.5) * s
		for i in 5:
			var y0 := rise * 0.93 * i / 5.0
			var y1 := rise * 0.93 * (i + 1) / 5.0
			var w0 := (half - 0.4) * (1.0 - i / 5.0)
			var w1 := (half - 0.4) * (1.0 - (i + 1) / 5.0)
			var q := [Vector3(gx, y0, w0), Vector3(gx, y0, -w0), Vector3(gx, y1, -w1), Vector3(gx, y1, w1)]
			for k in 4:
				q[k] = mid + rb * q[k]
			var c := wall_col.darkened(0.06 + 0.04 * (i % 2))
			lp.quad(q[0], q[1], q[2], q[3], c, rb.z)
			lp.quad(q[3], q[2], q[1], q[0], c, rb.z)
	# fascia, gutters and downpipes
	lp.mat = LP.PAINT
	for s in [-1.0, 1.0]:
		lp.box(mid + rb * Vector3(0, -0.03, (half - 0.03) * s), Vector3(length, 0.16, 0.04), trim_col, rb)
		var slope := Basis(Vector3.RIGHT, 0.0)
		for e in [-1.0, 1.0]:
			slope = rb * Basis(Vector3.RIGHT, atan2(rise, half) * s)
			lp.box(mid + rb * Vector3(length / 2 * e, rise / 2 - 0.02, half / 2 * s), Vector3(0.05, 0.17, Vector2(half, rise).length()), trim_col, slope)
	lp.mat = LP.TIN
	for s in [-1.0, 1.0]:
		var z: float = (half + 0.07) * s
		lp.box(mid + rb * Vector3(0, -0.09, z), Vector3(length, 0.02, 0.13), roof_col.lightened(0.1), rb)
		lp.box(mid + rb * Vector3(0, -0.04, z + 0.065 * s), Vector3(length, 0.11, 0.015), roof_col.lightened(0.1), rb)
		var px: float = (length / 2 - 0.42) * s
		lp.cyl(mid + rb * Vector3(px, -0.1, z), mid + rb * Vector3(px, -0.45, (half - 0.42) * s), 0.04, 0.04, 6, roof_col.lightened(0.1))
		lp.cyl(mid + rb * Vector3(px, -0.45, (half - 0.42) * s), mid + rb * Vector3(px, -3.0, (half - 0.42) * s), 0.04, 0.04, 6, roof_col.lightened(0.1))
	# rafter tails under the gutter, straps holding the pipes, a louvred vent and finial on each gable
	lp.mat = LP.WOOD
	for s in [-1.0, 1.0]:
		for i in int(length / 0.6):
			lp.box(mid + rb * Vector3(-length / 2 + 0.3 + i * 0.6, -0.055, (half - 0.22) * s), Vector3(0.05, 0.09, 0.42), trim_col.darkened(0.25), rb)
	lp.mat = LP.METAL
	for s in [-1.0, 1.0]:
		var px2: float = (length / 2 - 0.42) * s
		for y in [-0.8, -1.7, -2.6]:
			lp.box(mid + rb * Vector3(px2, y, (half - 0.42) * s), Vector3(0.12, 0.03, 0.095), roof_col.darkened(0.2), rb)
		for i in int(length / 0.9):
			lp.box(mid + rb * Vector3(-length / 2 + 0.45 + i * 0.9, -0.03, (half + 0.07) * s), Vector3(0.025, 0.014, 0.15), roof_col.darkened(0.25), rb)
		var gv: float = (length / 2 - 0.47) * s
		lp.box(mid + rb * Vector3(gv, rise * 0.38, 0), Vector3(0.05, rise * 0.34, 0.62), trim_col, rb)
		for i in 6:
			lp.box(mid + rb * Vector3(gv + 0.035 * s, rise * (0.25 + i * 0.05), 0), Vector3(0.012, rise * 0.045, 0.52), trim_col.darkened(0.3), rb * Basis(Vector3.BACK, 0.5 * s))
		if home:
			lp.box(mid + rb * Vector3((length / 2 + 0.01) * s, rise + 0.02, 0), Vector3(0.06, 0.62, 0.06), trim_col, rb)
			lp.ball(mid + rb * Vector3((length / 2 + 0.01) * s, rise + 0.36, 0), Vector3.ONE * 0.055, trim_col, 10, 7)
	_fittings(lp, mid, rb, length, half, rise, opts)
	var hull := CollisionShape3D.new()
	var cp := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for x in [-length / 2, length / 2]:
		pts.append_array([mid + rb * Vector3(x, 0, half), mid + rb * Vector3(x, 0, -half), mid + rb * Vector3(x, rise, 0)])
	cp.points = pts
	hull.shape = cp
	_roof_body.add_child(hull)
	if veranda != "":
		var s := veranda == "s"
		var vz := D + 1.25 if s else -1.25
		var tilt := Basis(Vector3.RIGHT, 0.14 if s else -0.14)
		lp.mat = LP.TIN
		_tin(lp, func(x: float, up: float, lift: float) -> Vector3: return Vector3(W / 2, 2.74, vz) + tilt * Vector3(x, lift, (up - 0.5) * 2.7 * (-1.0 if s else 1.0)), W, roof_col.lightened(0.05))
		BuildKit.add_box_shape(_roof_body, Transform3D(tilt, Vector3(W / 2, 2.72, vz)), Vector3.ZERO, Vector3(W, 0.1, 2.7))
		lp.mat = LP.WOOD
		for i in int(W / 1.5) + 1:
			lp.box(Vector3(clampf(i * 1.5, 0.05, W - 0.05), 2.66, vz), Vector3(0.05, 0.1, 2.6), trim_col.darkened(0.1), tilt)
		lp.box(Vector3(W / 2, 2.47, D + 2.4 if s else -2.4), Vector3(W, 0.14, 0.1), trim_col)
		var n := int(W / 3.0)
		for i in n + 1:
			BuildKit.add_box_shape(_roof_body, Transform3D(), Vector3(clampf(i * 3.0, 0.1, W - 0.1), 1.25, D + 2.4 if s else -2.4), Vector3(0.13, 2.5, 0.13))

func _fittings(lp: LP, mid: Vector3, rb: Basis, length: float, half: float, rise: float, opts: Dictionary) -> void:
	var at := func(x: float, z: float) -> Vector3: return mid + rb * Vector3(x, rise * (1.0 - absf(z) / half), z)
	if opts.get("home", false):
		# brick chimney
		var c: Vector3 = at.call(length * 0.28, half * 0.35)
		lp.mat = LP.CONCRETE
		for i in 7:
			lp.box(c + Vector3(0, 0.02 + i * 0.19, 0), Vector3(0.62, 0.175, 0.62), Color("8a4a36").lerp(Color("6f3d30"), lp.rng.randf()))
		lp.box(c + Vector3(0, 1.33, 0), Vector3(0.74, 0.1, 0.74), Color("93887a"))
		lp.cyl(c + Vector3(0, 1.36, 0), c + Vector3(0, 1.68, 0), 0.13, 0.11, 8, Color("7a4536"))
		# TV aerial
		lp.mat = LP.METAL
		var a: Vector3 = at.call(-length * 0.3, -half * 0.2)
		lp.cyl(a, a + Vector3(0, 1.9, 0), 0.02, 0.016, 5, Color("9aa0a0"))
		lp.cyl(a + Vector3(-0.7, 1.75, 0), a + Vector3(0.7, 1.75, 0), 0.012, 0.012, 4, Color("9aa0a0"))
		for i in 7:
			var l := 0.42 - i * 0.04
			lp.cyl(a + Vector3(-0.66 + i * 0.22, 1.75, -l), a + Vector3(-0.66 + i * 0.22, 1.75, l), 0.007, 0.007, 3, Color("9aa0a0"))
	else:
		# box air conditioner
		lp.mat = LP.METAL
		var b: Vector3 = at.call(length * 0.25, -half * 0.5) + Vector3(0, 0.3, 0)
		lp.box(b, Vector3(1.0, 0.75, 1.0), Color("b9bbb4"))
		for i in 5:
			lp.box(b + Vector3(0, -0.25 + i * 0.12, 0), Vector3(1.03, 0.03, 0.8), Color("7c7f7b"))
			lp.box(b + Vector3(0, -0.25 + i * 0.12, 0), Vector3(0.8, 0.03, 1.03), Color("7c7f7b"))
	# spinning-top roof vent
	lp.mat = LP.METAL
	var v: Vector3 = at.call(0.0, half * 0.25)
	lp.cyl(v, v + Vector3(0, 0.25, 0), 0.15, 0.15, 9, Color("a7adad"))
	lp.loft(Transform3D(Basis(), v + Vector3(0, 0.25, 0)), [[0.0, 0.15, 0.15], [0.09, 0.24, 0.24], [0.2, 0.22, 0.22], [0.28, 0.08, 0.08]], 11, Color("b7bdbd"))

## Chunks of roof for the debris thrower: [transform, size, colour, material]
func roof_chunks(count: int) -> Array:
	var out := []
	var r := RandomNumberGenerator.new()
	r.seed = int(W * 100 + D)
	for i in count:
		var tin := i % 3 != 0
		var p := Vector3(r.randf_range(0.4, W - 0.4), r.randf_range(3.1, 4.2), r.randf_range(0.4, D - 0.4))
		var size := Vector3(r.randf_range(0.7, 1.7), 0.03, r.randf_range(0.6, 1.2)) if tin else Vector3(r.randf_range(1.0, 2.4), 0.09, 0.09)
		out.append([global_transform * Transform3D(Basis.from_euler(Vector3(r.randf() - 0.5, r.randf() * TAU, r.randf() - 0.5)), p), size, roof_col if tin else Color("8a6b48"), LP.TIN if tin else LP.WOOD])
	return out

func drop_roof() -> void:
	fallen = true
	_roof_body.queue_free()
	_roof.queue_free()
	_indoors.queue_free()
	_indoors = null
	for b in boards:
		b.queue_free()
	var lp := LP.new(77)
	# what is left lying about: low enough to step over
	for i in 26:
		var tin := i % 3 != 0
		lp.mat = LP.TIN if tin else LP.WOOD
		var p := Vector3(lp.rng.randf_range(0.6, W - 0.6), lp.rng.randf_range(0.09, 0.2), lp.rng.randf_range(0.6, D - 0.6))
		lp.box(p, Vector3(lp.rng.randf_range(0.5, 1.4), 0.03, lp.rng.randf_range(0.4, 0.9)) if tin else Vector3(lp.rng.randf_range(0.8, 2.0), 0.08, 0.08),
			roof_col if tin else Color("8a6b48"), Basis.from_euler(Vector3(lp.rng.randf_range(-0.1, 0.1), lp.rng.randf() * TAU, lp.rng.randf_range(-0.1, 0.1))))
	add_child(lp.node())
