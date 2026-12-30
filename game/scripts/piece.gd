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
var metal := false
var hp := 100.0
var max_hp := 100.0
var is_open := false
var leaf: Node3D
var _visual: MeshInstance3D
var _leaf_shape: CollisionShape3D

static func slot_id(p_kind: String, x: int, lvl: int, z: int, r: int) -> String:
	var s: String = Data.PIECES[p_kind].slot
	return "%s:%d:%d:%d:%d" % [s, x, lvl, z, r if s == "w" else 0]

static func place_xform(p_kind: String, x: int, lvl: int, z: int, r: int) -> Transform3D:
	var o := Vector3(x * Data.CELL, lvl * Data.CELL, z * Data.CELL)
	match Data.PIECES[p_kind].slot:
		"w": return BuildKit.edge_xform(o, r)
		"f": return Transform3D(Basis(), o + Vector3(1.5, 0, 1.5))
	return Transform3D(Basis(Vector3.UP, r * PI / 2), o + Vector3(1.5, 0.1 if lvl > 0 else 0.0, 1.5))

static func make_mesh(p_kind: String, is_metal: bool) -> ArrayMesh:
	var lp := LP.new(p_kind.hash() % 5000)
	var wood := Color("a07a4c") if not is_metal else Color("7f8a8e")
	var trim := Color("6f5233") if not is_metal else Color("565f63")
	var I := Transform3D()
	lp.mat = LP.METAL if is_metal else LP.WOOD
	match p_kind:
		"wall", "window", "door":
			BuildKit.draw_wall(lp, I, p_kind, wood, trim, 0.3 if not is_metal else 0.6)
			for x in [0.07, 2.93]:
				lp.box(Vector3(x, 1.5, 0), Vector3(0.14, 3.0, 0.26), trim)
			if p_kind == "wall":
				lp.box(Vector3(1.5, 1.5, 0), Vector3(3.35, 0.13, 0.25), trim, Basis(Vector3.BACK, 0.72))
			if is_metal:
				for x in [0.35, 2.65]:
					for y in [0.3, 1.5, 2.7]:
						lp.box(Vector3(x, y, 0), Vector3(0.07, 0.07, 0.25), Color("c2c8c8"))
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
	return lp.mesh()

static func leaf_mesh(is_metal: bool) -> ArrayMesh:
	var lp := LP.new(42)
	lp.mat = LP.METAL if is_metal else LP.WOOD
	var col := Color("7d5a38") if not is_metal else Color("6d777b")
	for i in 4:
		lp.box(Vector3(0.175 + i * 0.345, 1.08, 0), Vector3(0.335, 2.14, 0.08), col)
	for y in [0.4, 1.75]:
		lp.box(Vector3(0.7, y, 0), Vector3(1.36, 0.14, 0.13), col.darkened(0.25))
	lp.box(Vector3(1.22, 1.05, 0), Vector3(0.06, 0.16, 0.2), Color("b8a766"))
	return lp.mesh()

func setup(p_kind: String, x: int, lvl: int, z: int, r: int, is_metal: bool) -> void:
	kind = p_kind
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
		"wall", "window", "door":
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
		"lantern":
			BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 0.75, 0), Vector3(0.15, 1.5, 0.15))
	if kind == "door":
		leaf = MeshInstance3D.new()
		leaf.position = Vector3(0.8, 0.02, 0)
		add_child(leaf)
		_leaf_shape = BuildKit.add_box_shape(self, Transform3D(), Vector3(1.5, 1.1, 0), Vector3(1.4, 2.2, 0.12))
	if kind == "campfire" or kind == "lantern":
		var l := OmniLight3D.new()
		l.light_color = Color("ffb061")
		l.light_energy = 2.6 if kind == "campfire" else 1.9
		l.omni_range = 11.0 if kind == "campfire" else 9.0
		l.shadow_enabled = kind == "campfire"
		l.position = Vector3(0, 0.9, 0) if kind == "campfire" else Vector3(0.28, 1.6, 0)
		l.name = "Light"
		add_child(l)
		var g := MeshInstance3D.new()
		if kind == "campfire":
			var fl := LP.new(5)
			for i in 3:
				fl.cyl(Vector3(cos(i * 2.1) * 0.12, 0.12, sin(i * 2.1) * 0.12), Vector3(cos(i * 2.1) * 0.05, 0.5 + i * 0.07, sin(i * 2.1) * 0.05), 0.11, 0.01, 5, Color.WHITE)
			g.mesh = fl.mesh()
			g.name = "Flame"
			g.material_override = LP.glow(Color("ff9a35"), 3.0)
		else:
			var bm := BoxMesh.new()
			bm.size = Vector3(0.12, 0.2, 0.12)
			g.mesh = bm
			g.position = Vector3(0.28, 1.28, 0)
			g.material_override = LP.glow(Color("ffc27a"), 3.0)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g)
	set_metal(is_metal)

func set_metal(on: bool) -> void:
	metal = on
	max_hp = Data.PIECES[kind].hp * (Data.METAL_HP if on else 1.0)
	hp = max_hp
	_visual.mesh = make_mesh(kind, on)
	if leaf:
		(leaf as MeshInstance3D).mesh = leaf_mesh(on)

func set_open(on: bool, instant := false) -> void:
	is_open = on
	if not leaf:
		return
	_leaf_shape.set_deferred("disabled", on)
	var target := -1.75 if on else 0.0
	if instant:
		leaf.rotation.y = target
	else:
		create_tween().tween_property(leaf, "rotation:y", target, 0.25)

func shake() -> void:
	var t := create_tween()
	t.tween_property(_visual, "position", Vector3(randf_range(-0.05, 0.05), 0, randf_range(-0.05, 0.05)), 0.05)
	t.tween_property(_visual, "position", Vector3.ZERO, 0.1)

func can_metal() -> bool:
	return not metal and kind in ["wall", "door", "window", "floor", "stairs"]

func _process(_d: float) -> void:
	if kind == "campfire":
		var k := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.011) + 0.1 * sin(Time.get_ticks_msec() * 0.027)
		($Light as OmniLight3D).light_energy = 2.6 * k
		($Flame as Node3D).scale = Vector3(1, k * 1.1, 1)
	else:
		set_process(false)

## What could hold this piece up: [[slot id, extra reach used], ...]
func supports() -> Array:
	if level == 0:
		return []
	var s := Data.PIECES[kind].slot as String
	var l := level
	if s == "f":
		var out := []
		for e in [[gx, gz, 0], [gx, gz + 1, 0], [gx, gz, 1], [gx + 1, gz, 1]]:
			out.append(["w:%d:%d:%d:%d" % [e[0], l - 1, e[1], e[2]], 0])
		for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			out.append(["f:%d:%d:%d:0" % [gx + d[0], l, gz + d[1]], 1])
			out.append(["o:%d:%d:%d:0" % [gx + d[0], l - 1, gz + d[1]], 1])
		return out
	if s == "w":
		return [["w:%d:%d:%d:%d" % [gx, l - 1, gz, rot], 0], ["f:%d:%d:%d:0" % [gx, l, gz], 0],
			["f:%d:%d:%d:0" % ([gx, l, gz - 1] if rot == 0 else [gx - 1, l, gz]), 0]]
	return [["f:%d:%d:%d:0" % [gx, l, gz], 0]]
