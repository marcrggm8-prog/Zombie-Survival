class_name BuildKit
## Shapes shared by the town's houses and by the pieces players build.

const T := 0.2

## Boxes [centre, size] for a 3 m wall running along +X from the origin.
static func wall_boxes(type: String) -> Array:
	match type:
		"fence":
			return [[Vector3(1.5, 1.25, 0), Vector3(3, 2.5, 0.16)]]
		"door", "arch":
			return [[Vector3(0.4, 1.5, 0), Vector3(0.8, 3, T)], [Vector3(2.6, 1.5, 0), Vector3(0.8, 3, T)], [Vector3(1.5, 2.6, 0), Vector3(1.4, 0.8, T)]]
		"lowwall":
			return [[Vector3(1.5, 0.55, 0), Vector3(3, 1.1, 0.34)]]
		"window":
			return [[Vector3(0.4, 1.5, 0), Vector3(0.8, 3, T)], [Vector3(2.6, 1.5, 0), Vector3(0.8, 3, T)],
				[Vector3(1.5, 0.5, 0), Vector3(1.4, 1.0, T)], [Vector3(1.5, 2.55, 0), Vector3(1.4, 0.9, T)]]
	return [[Vector3(1.5, 1.5, 0), Vector3(3, 3, T)]]

static func edge_xform(origin: Vector3, axis: int) -> Transform3D:
	return Transform3D(Basis() if axis == 0 else Basis(Vector3.UP, -PI / 2), origin)

## Draws a wall as separate boards so it reads as built from planks.
static func draw_wall(lp: LP, t: Transform3D, type: String, col: Color, trim: Color, board := 0.3) -> void:
	for b in wall_boxes(type):
		var c: Vector3 = b[0]
		var s: Vector3 = b[1]
		var n := maxi(1, roundi(s.y / board))
		var h := s.y / n
		for i in n:
			var y := c.y - s.y / 2 + h * (i + 0.5)
			var k := lp.rng.randf_range(0.93, 1.05)
			var inset := 0.02 if i % 2 == 0 else 0.0
			lp.box(t * Vector3(c.x, y, c.z), Vector3(s.x, h, s.z - inset), Color(col.r * k, col.g * k, col.b * k), t.basis)
	if type in ["wall", "fence"]:
		return
	var lo := 0.0 if type in ["door", "arch"] else 1.0
	var hi := 2.2 if type in ["door", "arch"] else 2.1
	for x in [0.8, 2.2]:
		lp.box(t * Vector3(x, (lo + hi) / 2, 0), Vector3(0.09, hi - lo, T + 0.07), trim, t.basis)
	lp.box(t * Vector3(1.5, hi, 0), Vector3(1.55, 0.1, T + 0.08), trim, t.basis)
	if type == "window":
		lp.box(t * Vector3(1.5, lo, 0), Vector3(1.6, 0.08, T + 0.16), trim, t.basis)

static func add_box_shape(body: Node3D, t: Transform3D, centre: Vector3, size: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(t.basis, t * centre)
	body.add_child(cs)
	return cs
