class_name Piece
extends StaticBody3D
## One thing a player has built. pid = its slot on the grid, so two pieces can
## never share a spot and every PC agrees on the name.

var pid := ""
var kind := ""
var level := 0
var gx := 0
var gz := 0
var rot := 0        # wall: 0 along x, 1 along z. object: quarter turns
var metal := 0         # 0 wood, 1 metal, 2 concrete
var flat := false      # floors, trapdoors and roofs: nobody bumps into them
var powered := false
var hp := 100.0
var max_hp := 100.0
var is_open := false
var num := 0.0             # bottles in a tank, growth of a garden, rounds in a turret
var store := {}            # what a chest holds
var owner_id := 0          # who loaded the turret, so they get the credit
var wait := 0.0
var wait_noise := 0
var leaf: Node3D
var _visual: MeshInstance3D
var _part: Node3D          # turret head, water level or plants
var _leaf_shape: CollisionShape3D
var _hiss: AudioStreamPlayer3D

static func slot_id(p_kind: String, x: int, lvl: int, z: int, r: int) -> String:
	var s: String = Data.PIECES[p_kind].slot
	return "%s:%d:%d:%d:%d" % [s, x, lvl, z, r if s == "w" else 0]

static func place_xform(p_kind: String, x: int, lvl: int, z: int, r: int) -> Transform3D:
	var o := Vector3(x * Data.CELL, lvl * Data.CELL, z * Data.CELL)
	match Data.PIECES[p_kind].slot:
		"w": return BuildKit.edge_xform(o, r)
		"f": return Transform3D(Basis(Vector3.UP, r * PI / 2), o + Vector3(1.5, 0, 1.5))
	return Transform3D(Basis(Vector3.UP, r * PI / 2), o + Vector3(1.5, 0.1 if lvl > 0 else 0.0, 1.5))

static func make_mesh(p_kind: String, grade: int) -> ArrayMesh:
	var is_metal := grade > 0
	var lp := LP.new(p_kind.hash() % 5000)
	var wood := Color("a07a4c") if not is_metal else Color("7f8a8e")
	var trim := Color("6f5233") if not is_metal else Color("565f63")
	var I := Transform3D()
	lp.mat = LP.METAL if is_metal else LP.WOOD
	if grade > 1:
		wood = Color("9b968b")
		trim = Color("6f6c66")
		lp.mat = LP.CONCRETE
	if PieceArt.draw(lp, p_kind, grade, wood, trim):
		return lp.mesh()
	match p_kind:
		"wall", "window", "door":
			BuildKit.draw_wall(lp, I, p_kind, wood, trim, [0.3, 0.6, 1.5][grade])
			for x in [0.07, 2.93]:
				lp.box(Vector3(x, 1.5, 0), Vector3(0.14, 3.0, 0.26), trim)
			if p_kind == "wall" and grade < 2:
				lp.box(Vector3(1.5, 1.5, 0), Vector3(3.35, 0.13, 0.25), trim, Basis(Vector3.BACK, 0.72))
			if is_metal:
				for x in [0.35, 2.65]:
					for y in [0.3, 1.5, 2.7]:
						lp.box(Vector3(x, y, 0), Vector3(0.07, 0.07, 0.25), Color("c2c8c8"))
		"lowwall":
			for i in 3:
				var k := lp.rng.randf_range(0.92, 1.06)
				lp.box(Vector3(1.5, 0.14 + i * 0.28, 0.03 * (i % 2)), Vector3(2.96, 0.26, 0.10), Color(wood.r * k, wood.g * k, wood.b * k))
			for x in [0.12, 1.5, 2.88]:
				lp.box(Vector3(x, 0.45, 0.09), Vector3(0.11, 0.9, 0.09), trim)
			lp.mat = LP.CLOTH
			for i in 5:
				lp.ball(Vector3(0.32 + i * 0.59, 0.95, 0.0), Vector3(0.33, 0.12, 0.19), Color("a3946b").darkened(lp.rng.randf() * 0.16), 12, 7)
			for i in 4:
				lp.ball(Vector3(0.62 + i * 0.59, 0.13, -0.14), Vector3(0.33, 0.12, 0.16), Color("978860").darkened(lp.rng.randf() * 0.16), 12, 7)
		"stove":
			lp.mat = LP.METAL
			var iron := Color("2f3335")
			for x in [-0.32, 0.32]:
				for z in [-0.24, 0.24]:
					lp.cyl(Vector3(x, 0, z), Vector3(x * 0.9, 0.22, z * 0.9), 0.025, 0.035, 8, iron)
			lp.slab(Vector3(0, 0.50, 0), Vector3(0.84, 0.58, 0.66), iron, 0.03)
			lp.slab(Vector3(0, 0.81, 0), Vector3(0.94, 0.05, 0.76), iron.lightened(0.05), 0.015)
			for x in [-0.22, 0.22]:
				lp.rod(Vector3(x, 0.83, -0.02), Vector3(x, 0.842, -0.02), 0.13, 0.13, iron.lightened(0.10), 20)
			# the door is a frame, so the fire shows through
			for y in [0.34, 0.66]:
				lp.slab(Vector3(0, y, 0.345), Vector3(0.52, 0.06, 0.04), iron.lightened(0.07), 0.008)
			for x in [-0.23, 0.23]:
				lp.slab(Vector3(x, 0.50, 0.345), Vector3(0.06, 0.38, 0.04), iron.lightened(0.07), 0.008)
			for i in 4:
				lp.rod(Vector3(-0.13 + i * 0.087, 0.36, 0.345), Vector3(-0.13 + i * 0.087, 0.64, 0.345), 0.008, 0.008, iron, 8)
			lp.rod(Vector3(0.29, 0.44, 0.38), Vector3(0.29, 0.56, 0.38), 0.011, 0.011, Color("b8a766"), 8)
			lp.rod(Vector3(0, 0.83, -0.20), Vector3(0, 2.72, -0.20), 0.075, 0.075, Color("454a4c"), 16)
			for y in [1.3, 1.95, 2.6]:
				lp.rod(Vector3(0, y, -0.20), Vector3(0, y + 0.04, -0.20), 0.083, 0.083, Color("5b6165"), 16)
			lp.rod(Vector3(0, 2.72, -0.20), Vector3(0, 2.84, -0.20), 0.13, 0.03, Color("454a4c"), 16)
			lp.mat = LP.ENAMEL
			lp.tube(Transform3D(Basis(), Vector3(0.22, 0.845, -0.02)), [[0.0, 0.001, 0.001], [0.001, 0.10, 0.10], [0.05, 0.115, 0.115], [0.11, 0.09, 0.09], [0.14, 0.03, 0.03], [0.16, 0.012, 0.012]], 18, 8, Color("36566b"))
			lp.rod(Vector3(0.31, 0.90, -0.02), Vector3(0.40, 0.96, -0.02), 0.018, 0.010, Color("36566b"), 10)
		"bed":
			for z in [-0.98, 0.98]:
				for x in [-0.62, 0.62]:
					lp.box(Vector3(x, 0.38 if z > 0 else 0.50, z), Vector3(0.10, 0.76 if z > 0 else 1.0, 0.10), Color("6f5233"))
				lp.box(Vector3(0, 0.50 if z > 0 else 0.68, z), Vector3(1.24, 0.34, 0.05), Color("8a683f"))
			for x in [-0.62, 0.62]:
				lp.box(Vector3(x, 0.32, 0), Vector3(0.05, 0.18, 1.96), Color("8a683f"))
			lp.mat = LP.CLOTH
			lp.slab(Vector3(0, 0.45, 0), Vector3(1.18, 0.22, 1.90), Color("cfc7b2"), 0.05)
			lp.slab(Vector3(0, 0.52, 0.28), Vector3(1.28, 0.16, 1.38), Color("7d4a3c"), 0.05)
			for i in 3:
				for k in 3:
					lp.slab(Vector3(-0.40 + i * 0.40, 0.603, -0.14 + k * 0.42), Vector3(0.36, 0.012, 0.38), [Color("a8683f"), Color("56707a"), Color("b9a05a"), Color("6d7f58")][(i + k * 2) % 4], 0.01)
			lp.slab(Vector3(0, 0.60, -0.70), Vector3(0.72, 0.15, 0.36), Color("e2dccb"), 0.06)
		"mine":
			lp.mat = LP.DIRT
			lp.ball(Vector3(0, 0.0, 0), Vector3(0.52, 0.07, 0.52), Color("4a3527"), 14, 6)
			lp.mat = LP.METAL
			lp.rod(Vector3(0, 0.03, 0), Vector3(0, 0.12, 0), 0.24, 0.22, Color("7c3322"), 20)
			lp.rod(Vector3(0, 0.12, 0), Vector3(0, 0.145, 0), 0.10, 0.10, Color("c9b13a"), 16)
			for i in 6:
				var a := TAU * i / 6.0
				lp.rod(Vector3(cos(a) * 0.165, 0.115, sin(a) * 0.165), Vector3(cos(a) * 0.165, 0.15, sin(a) * 0.165), 0.014, 0.010, Color("9aa0a2"), 8)
		"floor":
			for i in 6:
				var k := lp.rng.randf_range(0.92, 1.06)
				lp.box(Vector3(0, 0.05, -1.25 + i * 0.5), Vector3(3, 0.1, 0.485), Color(wood.r * k, wood.g * k, wood.b * k))
			for x in [-1.2, 1.2]:
				lp.box(Vector3(x, -0.02, 0), Vector3(0.12, 0.08, 3), trim)
		"stairs":
			for i in 10:
				lp.box(Vector3(0, 0.15 + i * 0.3, 1.35 - i * 0.3), Vector3(2.2, 0.08, 0.34), wood)
			for x in [-1.12, 1.12]:
				lp.box(Vector3(x, 1.42, 0), Vector3(0.1, 0.3, 4.1), trim, Basis(Vector3.RIGHT, PI / 4))
		"spikes":
			for i in 3:
				var z := -0.9 + i * 0.9
				lp.box(Vector3(0, 0.12, z), Vector3(2.6, 0.14, 0.14), trim)
				for j in 5:
					var a := Vector3(-1.1 + j * 0.55, 0.05, z)
					lp.cyl(a, a + Vector3(0, 0.75, -0.35 if (i + j) % 2 else 0.35), 0.07, 0.008, 5, wood.lightened(0.12))
		"campfire":
			for i in 8:
				var a := TAU * i / 8
				lp.mat = LP.CONCRETE
				lp.blob(Vector3(cos(a) * 0.5, 0.08, sin(a) * 0.5), Vector3(0.15, 0.13, 0.15), Color("7b7770"), 5)
			lp.mat = LP.BARK
			for i in 4:
				var d := Vector3(cos(i * 1.57), 0, sin(i * 1.57))
				lp.cyl(d * 0.42 + Vector3(0, 0.06, 0), -d * 0.05 + Vector3(0, 0.4, 0), 0.06, 0.05, 5, Color("4d3624"))
			lp.cyl(Vector3(-0.75, 0, 0), Vector3(-0.7, 1.0, 0), 0.035, 0.03, 4, trim)
			lp.cyl(Vector3(0.75, 0, 0), Vector3(0.7, 1.0, 0), 0.035, 0.03, 4, trim)
			lp.cyl(Vector3(-0.75, 0.98, 0), Vector3(0.75, 0.98, 0), 0.025, 0.025, 4, trim)
			lp.cyl(Vector3(0, 0.6, 0), Vector3(0, 0.82, 0), 0.13, 0.16, 7, Color("2e3032"))
		"workbench":
			lp.box(Vector3(0, 0.92, 0), Vector3(2.2, 0.1, 0.95), Color("a07a4c"))
			for x in [-0.98, 0.98]:
				for z in [-0.38, 0.38]:
					lp.box(Vector3(x, 0.45, z), Vector3(0.12, 0.88, 0.12), Color("6f5233"))
			lp.box(Vector3(0, 0.3, 0), Vector3(2.0, 0.06, 0.8), Color("8a683f"))
			lp.box(Vector3(0, 1.45, -0.44), Vector3(2.2, 0.95, 0.06), Color("8a683f"))
			lp.box(Vector3(-0.6, 1.5, -0.38), Vector3(0.05, 0.45, 0.05), Color("6f5233"), Basis(Vector3.BACK, 0.2))
			lp.box(Vector3(-0.64, 1.7, -0.37), Vector3(0.24, 0.1, 0.08), Color("8b9094"), Basis(Vector3.BACK, 0.2))
			lp.box(Vector3(0.1, 1.5, -0.39), Vector3(0.5, 0.08, 0.03), Color("a0a6a8"), Basis(Vector3.BACK, 0.9))
			lp.box(Vector3(0.75, 1.07, 0.1), Vector3(0.3, 0.2, 0.22), Color("46606a"))
			lp.box(Vector3(-0.3, 1.02, 0.12), Vector3(0.4, 0.1, 0.25), Color("a33a28"))
		"bedroll":
			lp.mat = LP.CLOTH
			lp.box(Vector3(0, 0.07, 0), Vector3(0.95, 0.12, 2.0), Color("5a6b4a"))
			lp.box(Vector3(0, 0.12, 0.25), Vector3(0.98, 0.1, 1.4), Color("6d7f58"))
			lp.box(Vector3(0, 0.17, -0.8), Vector3(0.6, 0.12, 0.32), Color("c9c1ab"))
		"lantern":
			lp.cyl(Vector3.ZERO, Vector3(0, 1.5, 0), 0.05, 0.04, 5, trim)
			lp.box(Vector3(0.14, 1.5, 0), Vector3(0.36, 0.05, 0.05), trim)
			lp.box(Vector3(0.28, 1.44, 0), Vector3(0.2, 0.04, 0.2), Color("2c2c2c"))
			lp.box(Vector3(0.28, 1.14, 0), Vector3(0.2, 0.04, 0.2), Color("2c2c2c"))
			for x in [-0.08, 0.08]:
				lp.box(Vector3(0.28 + x, 1.3, x), Vector3(0.02, 0.3, 0.02), Color("2c2c2c"))
		"chest":
			lp.bevel = 0.012
			lp.box(Vector3(0, 0.36, 0), Vector3(1.5, 0.62, 0.8), Color("8a683f"))
			for i in 5:
				lp.box(Vector3(-0.6 + i * 0.3, 0.36, 0.405), Vector3(0.28, 0.6, 0.02), Color("96734a").darkened(0.06 * (i % 2)))
			lp.box(Vector3(0, 0.74, 0), Vector3(1.56, 0.14, 0.86), Color("7a5a36"))
			lp.mat = LP.METAL
			for x in [-0.62, 0.62]:
				lp.box(Vector3(x, 0.42, 0), Vector3(0.08, 0.82, 0.90), Color("5b6165"))
			lp.box(Vector3(0, 0.64, 0.43), Vector3(0.16, 0.2, 0.04), Color("b8a766"))
			for x in [-0.77, 0.77]:
				lp.box(Vector3(x, 0.45, 0), Vector3(0.04, 0.05, 0.26), Color("2c2c2c"))
		"wire":
			for x in [-1.25, 0.0, 1.25]:
				for s in [-1.0, 1.0]:
					lp.box(Vector3(x, 0.42, 0.0), Vector3(0.07, 1.15, 0.07), trim, Basis(Vector3.RIGHT, 0.75 * s))
			lp.mat = LP.METAL
			for z in [-0.42, 0.42]:
				var last := Vector3.ZERO
				for i in 97:
					var a := i * TAU / 12.0
					var q := Vector3(-1.35 + i * 0.0281, 0.40 + sin(a) * 0.36, z + cos(a) * 0.36)
					if i > 0:
						lp.cyl(last, q, 0.009, 0.009, 4, Color("8d8a80"))
					if i % 3 == 0:
						lp.box(q, Vector3(0.012, 0.08, 0.012), Color("a8a59a"), Basis(Vector3(1, 0, 1).normalized(), a))
						lp.box(q, Vector3(0.08, 0.012, 0.012), Color("a8a59a"), Basis(Vector3(0, 1, 1).normalized(), a))
					last = q
		"turret":
			lp.mat = LP.METAL
			for i in 3:
				var a := TAU * i / 3 + PI / 2
				lp.cyl(Vector3(cos(a) * 0.55, 0, sin(a) * 0.55), Vector3(cos(a) * 0.06, 0.86, sin(a) * 0.06), 0.03, 0.035, 6, Color("5b6165"))
				lp.box(Vector3(cos(a) * 0.55, 0.02, sin(a) * 0.55), Vector3(0.16, 0.04, 0.16), Color("3b3f42"))
			lp.cyl(Vector3(0, 0.78, 0), Vector3(0, 0.95, 0), 0.12, 0.12, 12, Color("4b5054"))
			lp.mat = LP.PLASTIC
			lp.box(Vector3(0, 0.42, 0.0), Vector3(0.34, 0.24, 0.24), Color("1d2b2d"))      # its battery
			lp.mat = LP.PAINT
			lp.box(Vector3(0, 0.42, 0.122), Vector3(0.24, 0.12, 0.004), Color("c9b13a"))
		"tank":
			lp.mat = LP.TIN
			for i in 9:
				lp.cyl(Vector3(0, 0.16 + i * 0.17, 0), Vector3(0, 0.33 + i * 0.17, 0), 0.72 if i % 2 else 0.70, 0.70 if i % 2 else 0.72, 22, Color("93a0a0"))
			lp.cyl(Vector3(0, 0.15, 0), Vector3(0, 0.17, 0), 0.74, 0.74, 22, Color("7f8b8b"))
			lp.mat = LP.WOOD
			for x in [-0.45, 0.0, 0.45]:
				lp.box(Vector3(x, 0.08, 0), Vector3(0.18, 0.16, 1.5), trim)
			# a funnel of roof tin to catch the rain
			lp.mat = LP.TIN
			for i in 8:
				var a0 := TAU * i / 8
				var a1 := TAU * (i + 1) / 8
				var q := [Vector3(cos(a0) * 1.05, 2.05, sin(a0) * 1.05), Vector3(cos(a1) * 1.05, 2.05, sin(a1) * 1.05), Vector3(cos(a1) * 0.25, 1.72, sin(a1) * 0.25), Vector3(cos(a0) * 0.25, 1.72, sin(a0) * 0.25)]
				lp.quad(q[0], q[1], q[2], q[3], Color("a5b0ae").darkened(0.08 * (i % 2)))
				lp.quad(q[3], q[2], q[1], q[0], Color("8d9896").darkened(0.08 * (i % 2)))
			lp.mat = LP.METAL
			lp.cyl(Vector3(0, 0.38, 0.70), Vector3(0, 0.38, 0.86), 0.03, 0.03, 8, Color("b8a766"))
			lp.cyl(Vector3(0, 0.38, 0.85), Vector3(0, 0.29, 0.87), 0.025, 0.025, 8, Color("b8a766"))
			lp.box(Vector3(0, 0.44, 0.80), Vector3(0.12, 0.02, 0.03), Color("a33a28"))
		"garden":
			for s in [-1.0, 1.0]:
				lp.box(Vector3(0, 0.16, 0.88 * s), Vector3(2.5, 0.32, 0.09), wood)
				lp.box(Vector3(1.21 * s, 0.16, 0), Vector3(0.09, 0.32, 1.7), wood.darkened(0.08))
			lp.mat = LP.DIRT
			lp.box(Vector3(0, 0.12, 0), Vector3(2.34, 0.24, 1.7), Color("33211a"))
			for i in 3:
				for k in 9:
					lp.ball(Vector3(-1.05 + k * 0.26, 0.23, -0.55 + i * 0.55), Vector3(0.18, 0.08, 0.16), Color("3f2a1f"), 7, 5)
		"flood":
			lp.mat = LP.METAL
			for i in 3:
				var a := TAU * i / 3 + PI / 2
				lp.cyl(Vector3(cos(a) * 0.6, 0, sin(a) * 0.6), Vector3(0, 0.9, 0), 0.022, 0.022, 6, Color("c08a2e"))
			lp.cyl(Vector3(0, 0.5, 0), Vector3(0, 2.25, 0), 0.03, 0.025, 8, Color("c08a2e"))
			lp.box(Vector3(0, 2.2, 0), Vector3(1.05, 0.05, 0.05), Color("3b3f42"))
			for s in [-1.0, 1.0]:
				lp.box(Vector3(0.32 * s, 2.36, -0.03), Vector3(0.44, 0.28, 0.14), Color("33373a"), Basis(Vector3.UP, 0.28 * -s) * Basis(Vector3.RIGHT, 0.2))
			lp.mat = LP.PLASTIC
			lp.box(Vector3(0.35, 0.18, 0.2), Vector3(0.42, 0.34, 0.3), Color("a33a28"))
	return lp.mesh()

static func leaf_mesh(grade: int) -> ArrayMesh:
	var is_metal := grade > 0
	var lp := LP.new(42)
	lp.mat = LP.METAL if is_metal else LP.WOOD
	var col := Color("7d5a38") if not is_metal else Color("6d777b")
	for i in 4:
		lp.box(Vector3(0.175 + i * 0.345, 1.08, 0), Vector3(0.335, 2.14, 0.08), col)
	for y in [0.4, 1.75]:
		lp.box(Vector3(0.7, y, 0), Vector3(1.36, 0.14, 0.13), col.darkened(0.25))
	lp.box(Vector3(1.22, 1.05, 0), Vector3(0.06, 0.16, 0.2), Color("b8a766"))
	return lp.mesh()

func setup(p_kind: String, x: int, lvl: int, z: int, r: int, grade: int) -> void:
	kind = p_kind
	flat = Data.PIECES[kind].slot == "f"
	gx = x
	level = lvl
	gz = z
	rot = r
	pid = slot_id(kind, x, lvl, z, r)
	name = pid.replace(":", "_")
	transform = place_xform(kind, x, lvl, z, r)
	collision_layer = 8
	collision_mask = 0
	set_meta("pid", pid)
	_visual = MeshInstance3D.new()
	add_child(_visual)
	match kind:
		"wall", "window", "door", "lowwall", "arch", "fence":
			for b in BuildKit.wall_boxes(kind):
				BuildKit.add_box_shape(self, Transform3D(), b[0], b[1])
		"floor":
			BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 0.05, 0), Vector3(3, 0.1, 3))
		"stairs":
			BuildKit.add_box_shape(self, Transform3D(Basis(Vector3.RIGHT, PI / 4), Vector3(0, 1.55, 0)), Vector3.ZERO, Vector3(2.2, 0.12, 4.25))
		"spikes":
			BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 0.1, 0), Vector3(2.6, 0.2, 2.2))
		"campfire":
			BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 0.25, 0), Vector3(1.1, 0.5, 1.1))
		"workbench":
			BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 0.5, 0), Vector3(2.2, 1.0, 0.95))
			BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 1.45, -0.44), Vector3(2.2, 0.95, 0.08))
		"bedroll":
			BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 0.07, 0), Vector3(0.95, 0.14, 2.0))
		"stove":
			BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 0.42, 0), Vector3(0.9, 0.84, 0.72))
			BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 1.8, -0.2), Vector3(0.16, 1.9, 0.16))
		"bed":
			BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 0.30, 0), Vector3(1.3, 0.6, 2.0))
		"mine":
			BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 0.06, 0), Vector3(0.5, 0.12, 0.5))
		"lantern":
			BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 0.75, 0), Vector3(0.15, 1.5, 0.15))
		"chest":
			BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 0.42, 0), Vector3(1.5, 0.84, 0.85))
		"turret":
			BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 0.6, 0), Vector3(0.7, 1.2, 0.7))
			_part = _turret_head()
			add_child(_part)
		"tank":
			BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 0.9, 0), Vector3(1.4, 1.8, 1.4))
		"garden":
			BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 0.15, 0), Vector3(2.5, 0.3, 1.8))
			_part = _plants()
			add_child(_part)
		"flood":
			BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 1.1, 0), Vector3(0.4, 2.2, 0.4))
			_part = Node3D.new()
			add_child(_part)
			for s in [-1.0, 1.0]:
				var g := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.38, 0.22, 0.01)
				g.mesh = bm
				g.material_override = LP.glow(Color("f2f4ff"), 5.0)
				g.transform = Transform3D(Basis(Vector3.UP, 0.28 * -s) * Basis(Vector3.RIGHT, 0.2), Vector3(0.32 * s - 0.02 * s, 2.345, -0.108))
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_part.add_child(g)
			var l := SpotLight3D.new()
			l.light_color = Color("eef2ff")
			l.spot_range = 30.0
			l.spot_angle = 48.0
			l.light_energy = 12.0
			l.shadow_enabled = true
			l.distance_fade_enabled = true
			l.distance_fade_begin = 70.0
			l.distance_fade_shadow = 40.0
			l.position = Vector3(0, 2.36, -0.16)
			l.rotation.x = -0.24
			l.name = "Light"
			_part.add_child(l)
	if kind == "door":
		leaf = MeshInstance3D.new()
		leaf.position = Vector3(0.8, 0.02, 0)
		add_child(leaf)
		_leaf_shape = BuildKit.add_box_shape(self, Transform3D(), Vector3(1.5, 1.1, 0), Vector3(1.4, 2.2, 0.12))
	for b in PieceArt.SOLID.get(kind, []):
		BuildKit.add_box_shape(self, Transform3D(), b[0], b[1])
	for b in PieceArt.BARRED.get(kind, []):
		_also(World.BARS, b)
	for b in PieceArt.TOUCH.get(kind, []):
		_also(16, b)
	match kind:
		"roof":
			BuildKit.add_box_shape(self, Transform3D(Basis(Vector3.RIGHT, atan(0.5)), Vector3(0, 0.78, 0)), Vector3.ZERO, Vector3(3.0, 0.1, 3.36))
		"gate":
			leaf = MeshInstance3D.new()
			leaf.position = Vector3(0.14, 0.0, 0)
			add_child(leaf)
			_leaf_shape = BuildKit.add_box_shape(self, Transform3D(), Vector3(1.5, 1.2, 0), Vector3(2.7, 2.4, 0.14))
		"hatch":
			leaf = MeshInstance3D.new()
			leaf.position = Vector3(0, 0.08, -1.46)
			add_child(leaf)
			_leaf_shape = BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 0.05, -0.84), Vector3(1.4, 0.1, 1.28))
		"lamp", "pump", "generator", "flame_trap", "efence":
			_part = PieceArt.extra(kind)
			add_child(_part)
			if kind == "generator" and Gfx.screen:
				_hiss = _loop_sound("engine", -9.0, 30.0)
	if kind in ["campfire", "stove", "lantern", "furnace"]:
		var l := OmniLight3D.new()
		l.light_color = Color("ffb061") if kind == "lantern" else Color("ff9a48")
		l.light_energy = 1.9
		l.omni_range = {"campfire": 12.0, "stove": 8.0, "lantern": 9.0, "furnace": 9.0}[kind]
		l.shadow_enabled = kind == "campfire"
		l.distance_fade_enabled = true
		l.distance_fade_begin = 80.0
		l.light_volumetric_fog_energy = 0.45
		l.position = {"campfire": Vector3(0.05, 0.5, 0.2), "stove": Vector3(0, 0.55, 0.62), "lantern": Vector3(0.28, 1.6, 0), "furnace": Vector3(0, 0.6, 0.85)}[kind]
		l.name = "Light"
		add_child(l)
		if kind == "lantern":
			var g := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.12, 0.2, 0.12)
			g.mesh = bm
			g.position = Vector3(0.28, 1.28, 0)
			g.material_override = LP.glow(Color("ffc27a"), 3.0)
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(g)
		else:
			_part = Node3D.new()
			add_child(_part)
			if kind == "campfire":
				for i in 4:
					var f := Marks.flame(0.62 - i * 0.05, 0.95 - 0.13 * (i % 3), i * 0.27)
					f.position = Vector3(cos(i * 1.7) * 0.13, 0.10, sin(i * 1.7) * 0.13) * (1.0 if i else 0.0) + Vector3(0, 0.08, 0)
					_part.add_child(f)
			else:
				for i in 2:
					var f := Marks.flame(0.34, 0.34, i * 0.4)
					f.position = Vector3(-0.09 + i * 0.18, 0.35, 0.30 if kind == "stove" else 0.50)
					_part.add_child(f)
			# embers underneath
			var em := LP.new(8)
			for i in 9:
				em.ball(Vector3(cos(i * 2.4) * 0.06 * sqrt(i), 0.07, sin(i * 2.4) * 0.06 * sqrt(i)) * (1.0 if kind == "campfire" else 0.8) + (Vector3.ZERO if kind == "campfire" else Vector3(0, 0.27, 0.16 if kind == "stove" else 0.42)), Vector3(0.05, 0.03, 0.05), Color.WHITE, 7, 5)
			var eg := MeshInstance3D.new()
			eg.mesh = em.mesh()
			eg.material_override = LP.glow(Color("ff5a1e"), 2.2)
			eg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_part.add_child(eg)
			if Gfx.screen:
				_hiss = AudioStreamPlayer3D.new()
				var st := (Game.stream("fire") as AudioStreamWAV).duplicate() as AudioStreamWAV
				st.loop_mode = AudioStreamWAV.LOOP_FORWARD
				st.loop_end = int(st.get_length() * st.mix_rate)
				_hiss.stream = st
				_hiss.volume_db = -14.0 if kind == "campfire" else -19.0
				_hiss.max_distance = 18.0
				_hiss.autoplay = true
				add_child(_hiss)
	set_metal(grade)
	set_num(0.0)
	set_power(false)

## A second body on its own layer: bars that stop people but not bullets, or something only there to be looked at.
func _also(layer: int, b: Array) -> void:
	var s: StaticBody3D = get_node_or_null("L%d" % layer)
	if s == null:
		s = StaticBody3D.new()
		s.name = "L%d" % layer
		s.collision_layer = layer
		s.collision_mask = 0
		s.set_meta("pid", pid)
		add_child(s)
	BuildKit.add_box_shape(s, Transform3D(), b[0], b[1])

func _loop_sound(what: String, db: float, far: float) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	var st := (Game.stream(what) as AudioStreamWAV).duplicate() as AudioStreamWAV
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_end = int(st.get_length() * st.mix_rate)
	a.stream = st
	a.volume_db = db
	a.max_distance = far
	a.autoplay = true
	add_child(a)
	return a

func set_power(on: bool) -> void:
	if not kind in Data.POWERED or _part == null or on == powered and has_meta("lit"):
		return
	powered = on
	set_meta("lit", true)
	var l := _part.get_node_or_null("On") as Node3D
	if l:
		l.visible = on

## The barrels, and the box of rounds that feeds them.
static func _turret_head() -> Node3D:
	var root := Node3D.new()
	root.position.y = 1.0
	var lp := LP.new(77)
	lp.jitter = 0.02
	lp.mat = LP.METAL
	lp.slab(Vector3(0, 0.12, 0.02), Vector3(0.22, 0.24, 0.42), Color("4b5054"), 0.02)
	for x in [-0.05, 0.05]:
		lp.rod(Vector3(x, 0.14, -0.18), Vector3(x, 0.14, -0.66), 0.022, 0.020, Color("33373a"), 12)
		lp.rod(Vector3(x, 0.14, -0.60), Vector3(x, 0.14, -0.70), 0.030, 0.030, Color("26292b"), 12)
	lp.slab(Vector3(0.20, 0.08, 0.05), Vector3(0.18, 0.26, 0.26), Color("5c6243"), 0.015)
	lp.slab(Vector3(-0.15, 0.20, -0.02), Vector3(0.10, 0.12, 0.16), Color("33373a"), 0.01)
	lp.mat = LP.RUBBER
	lp.rod(Vector3(-0.1, 0.02, 0.2), Vector3(0, -0.3, 0.12), 0.012, 0.012, Color("1a1b1c"), 6)
	root.add_child(lp.node())
	var eye := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.03
	sm.height = 0.06
	eye.mesh = sm
	eye.position = Vector3(-0.15, 0.20, -0.10)
	eye.name = "Eye"
	eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(eye)
	return root

## Rows of leafy tops, scaled up as they grow.
static func _plants() -> Node3D:
	var root := Node3D.new()
	var lp := LP.new(31)
	var r := lp.rng
	for i in 3:
		for k in 8:
			var p := Vector3(-1.0 + k * 0.29 + r.randf_range(-0.04, 0.04), 0.28, -0.55 + i * 0.55 + r.randf_range(-0.05, 0.05))
			lp.mat = LP.LEAF
			for q in 7:
				var a := q * 2.4 + k
				var o := Vector3(cos(a), 0, sin(a))
				var tip := p + o * 0.17 + Vector3(0, r.randf_range(0.16, 0.34), 0)
				var side := Vector3(-o.z, 0, o.x) * 0.05
				var m := p + o * 0.10 + Vector3(0, 0.15, 0)
				var col := Color("5f8a3c").lerp(Color("8aa84a"), r.randf())
				for f in [1.0, -1.0]:
					lp.quad(p - side * 0.2 * f, p + side * 0.2 * f, m + side * f, m - side * f, col)
					lp.tri(m - side * f, m + side * f, tip, col.lightened(0.08))
			if i == 1:                # tomatoes on stakes
				lp.mat = LP.WOOD
				lp.cyl(p, p + Vector3(0, 0.7, 0), 0.012, 0.01, 4, Color("8d7550"))
				lp.mat = LP.PLASTIC
				for q in 4:
					lp.ball(p + Vector3(cos(q * 1.9) * 0.08, 0.26 + q * 0.1, sin(q * 1.9) * 0.08), Vector3.ONE * 0.042, Color("c23a24"), 8, 6)
			elif i == 0:
				lp.mat = LP.PLASTIC
				lp.ball(p + Vector3(0, 0.0, 0), Vector3(0.05, 0.06, 0.05), Color("d8782c"), 8, 6)
	root.add_child(lp.node())
	return root

func set_num(v: float) -> void:
	num = v
	if kind == "generator" and _hiss:
		_hiss.stream_paused = v <= 0.0
	if kind in Data.FIRES and _part:
		_part.visible = v > 0.0
		($Light as OmniLight3D).visible = v > 0.0
		if _hiss:
			_hiss.stream_paused = v <= 0.0
	if kind == "garden" and _part:
		var k := lerpf(0.12, 1.0, clampf(v, 0, 1))
		_part.scale = Vector3(lerpf(0.75, 1.0, k), k, lerpf(0.75, 1.0, k))
		_part.position.y = 0.28 * (1.0 - k)
	elif kind == "turret" and _part:
		(_part.get_node("Eye") as MeshInstance3D).material_override = LP.glow(Color("63ff8a") if v >= 1.0 else Color("ff4a2a"), 3.0)

## Point the barrels there, and say where the shot leaves from.
func turn_to(at: Vector3) -> Vector3:
	var from := global_position + Vector3.UP * 1.14
	if _part and at.distance_to(from) > 0.3:
		_part.look_at(at, Vector3.UP)
	return _part.global_transform * Vector3(0.05 if randf() < 0.5 else -0.05, 0.14, -0.72) if _part else from

func middle() -> Vector3:
	return global_transform * Vector3(1.5 if pid.begins_with("w") else 0.0, 0.0, 0)

func set_metal(on: int) -> void:
	metal = clampi(on, 0, 2)
	max_hp = Data.PIECES[kind].hp * Data.GRADES[metal].hp
	hp = max_hp
	_visual.mesh = make_mesh(kind, on)
	if leaf:
		(leaf as MeshInstance3D).mesh = leaf_mesh(on) if kind == "door" else PieceArt.leaf(kind, on)

func set_open(on: bool, instant := false) -> void:
	is_open = on
	if not leaf:
		return
	_leaf_shape.set_deferred("disabled", on)
	var target := (-1.75 if kind != "hatch" else -1.75) if on else 0.0
	var axis := "rotation:y" if kind != "hatch" else "rotation:x"
	if instant:
		leaf.set_indexed(axis, target)
	else:
		create_tween().tween_property(leaf, axis, target, 0.25 if kind == "door" else 0.5)

func shake() -> void:
	var t := create_tween()
	t.tween_property(_visual, "position", Vector3(randf_range(-0.05, 0.05), 0, randf_range(-0.05, 0.05)), 0.05)
	t.tween_property(_visual, "position", Vector3.ZERO, 0.1)

func can_metal() -> bool:
	return metal < 2 and kind in Data.GRADED

func _process(_d: float) -> void:
	if kind in Data.FIRES:
		var t := Time.get_ticks_msec() * 0.001
		var k := 0.85 + 0.12 * sin(t * 11.0) + 0.08 * sin(t * 27.0)
		($Light as OmniLight3D).light_energy = (2.8 if kind == "campfire" else 2.0) * k * clampf(0.45 + num * 0.2, 0.0, 1.0)
		_part.scale = Vector3.ONE * clampf(0.55 + num * 0.09, 0.6, 1.0)
	elif kind == "pump" and _part:
		if powered and is_visible_in_tree():
			_part.get_node("Beam").rotation.x = sin(Time.get_ticks_msec() * 0.003) * 0.28
	elif kind == "flood":
		var w := get_parent() as World
		_part.visible = w == null or Data.is_night(w.clock) or w.clock > 18.5
	else:
		set_process(false)

## What could hold this piece up: [[slot id, extra reach used], ...]
func supports() -> Array:
	var s := Data.PIECES[kind].slot as String
	var l := level
	if s == "f":
		var out := []
		for e in [[gx, gz, 0], [gx, gz + 1, 0], [gx, gz, 1], [gx + 1, gz, 1]]:
			out.append(["w:%d:%d:%d:%d" % [e[0], l - 1, e[1], e[2]], 0])
		out.append(["o:%d:%d:%d:0" % [gx, l - 1, gz], 0])
		for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			out.append(["f:%d:%d:%d:0" % [gx + d[0], l, gz + d[1]], 1])
			out.append(["o:%d:%d:%d:0" % [gx + d[0], l - 1, gz + d[1]], 1])
		return out
	if s == "w":
		return [["w:%d:%d:%d:%d" % [gx, l - 1, gz, rot], 0], ["f:%d:%d:%d:0" % [gx, l, gz], 0],
			["f:%d:%d:%d:0" % ([gx, l, gz - 1] if rot == 0 else [gx - 1, l, gz]), 0]]
	return [["f:%d:%d:%d:0" % [gx, l, gz], 0]]
