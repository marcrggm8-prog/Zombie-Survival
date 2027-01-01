class_name TownWall
extends StaticBody3D
## One 3 m stretch of a town building. Takes damage, loses boards, then comes
## down. The host decides how hurt it is; every PC draws the result.

const HP := 260.0
var wid := 0
var house: House
var type := "wall"            # wall, window or door
var inner := false
var hp := HP
var glass := false
var solids: Array[Rect2] = []
var wall_col: Color
var trim_col: Color
var skin := LP.WOOD
var _mesh: MeshInstance3D
var _pane: MeshInstance3D
var _pane_body: StaticBody3D

func setup(p_house: House, id: int, t: Transform3D, p_type: String, is_inner: bool) -> void:
	house = p_house
	wid = id
	type = p_type
	inner = is_inner
	wall_col = house.wall_col
	trim_col = house.trim_col
	skin = house.skin
	transform = t
	collision_layer = 1 | 32
	collision_mask = 0
	set_meta("wid", id)
	_mesh = MeshInstance3D.new()
	add_child(_mesh)
	for b in BuildKit.wall_boxes(type):
		BuildKit.add_box_shape(self, Transform3D(), b[0], b[1])
	for q in ([[0.0, 0.7], [2.3, 3.0]] if type == "door" else [[0.0, 3.0]]):
		var a := t * Vector3(q[0], 0, 0)
		var b := t * Vector3(q[1], 0, 0)
		solids.append(Rect2(minf(a.x, b.x), minf(a.z, b.z), absf(a.x - b.x), absf(a.z - b.z)).grow(0.05))
	if type == "window":
		_add_glass()
	draw()

func _add_glass() -> void:
	glass = true
	_pane = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.36, 1.06, 0.012)
	_pane.mesh = bm
	_pane.position = Vector3(1.5, 1.56, 0)
	_pane.material_override = glass_material()
	_pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pane)
	# on a layer of its own: only bullets notice it
	_pane_body = StaticBody3D.new()
	_pane_body.collision_layer = 64
	_pane_body.collision_mask = 0
	_pane_body.set_meta("wid", wid)
	BuildKit.add_box_shape(_pane_body, Transform3D(), _pane.position, Vector3(1.4, 1.1, 0.03))
	add_child(_pane_body)

static var _glass_mat: StandardMaterial3D
static func glass_material() -> StandardMaterial3D:
	if _glass_mat == null:
		_glass_mat = StandardMaterial3D.new()
		_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass_mat.albedo_color = Color(0.42, 0.52, 0.52, 0.30)
		_glass_mat.roughness = 0.06
		_glass_mat.metallic_specular = 0.9
		_glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _glass_mat

func centre() -> Vector3:
	return global_transform * Vector3(1.5, 1.4, 0)

func broken() -> bool:
	return hp <= 0.0

func break_glass() -> void:
	if glass:
		glass = false
		_pane.visible = false
		_pane_body.collision_layer = 0
		draw()

## Boards that make up the wall: [centre, size, colour, turn]
func boards(damage: float) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = wid * 131 + 7
	var out := []
	for b in BuildKit.wall_boxes(type):
		var c: Vector3 = b[0]
		var s: Vector3 = b[1]
		var n := maxi(1, roundi(s.y / 0.25))
		var h := s.y / n
		for i in n:
			var k := r.randf_range(0.975, 1.02)
			var lost := r.randf() < damage * 0.55
			var hang := r.randf_range(-0.10, 0.10) * damage
			if lost:
				continue
			# each board leans out a touch, so it overlaps the one below
			var turn := Basis(Vector3.BACK, hang) * Basis(Vector3.RIGHT, 0.07)
			out.append([Vector3(c.x, c.y - s.y / 2 + h * (i + 0.5), c.z), Vector3(s.x, h * 1.02, s.z - 0.035), Color(wall_col.r * k, wall_col.g * k, wall_col.b * k), turn])
	return out

func draw() -> void:
	var lp := LP.new(wid + 40)
	lp.mat = skin
	if broken():
		# splintered stumps along the floor
		for i in 9:
			var h := lp.rng.randf_range(0.06, 0.42)
			lp.box(Vector3(0.18 + i * 0.33, h / 2, 0), Vector3(0.27, h, 0.12), wall_col.darkened(lp.rng.randf() * 0.2), Basis(Vector3.BACK, lp.rng.randf_range(-0.12, 0.12)))
		_mesh.mesh = lp.mesh()
		return
	var hurt := clampf(1.0 - hp / HP, 0.0, 1.0)
	hurt = 0.0 if hurt < 0.3 else hurt
	if skin == LP.BRICK and hurt == 0.0:
		for b in BuildKit.wall_boxes(type):
			lp.box(b[0], b[1], wall_col)
	else:
		for b in boards(hurt):
			lp.box(b[0], b[1], b[2], b[3])
			# the shadow line where each board laps the next
			if skin != LP.TIN:
				lp.mat = LP.WOOD
				lp.box(b[0] + b[3] * Vector3(0, -b[1].y / 2 + 0.006, 0), Vector3(b[1].x, 0.024, b[1].z + 0.030), b[2].darkened(0.26), b[3])
				lp.mat = skin
	_lining(lp, hurt)
	if hurt > 0.0:
		lp.mat = LP.WOOD
		for x in [0.25, 1.0, 2.0, 2.75]:
			lp.box(Vector3(x, 1.5, 0), Vector3(0.09, 3.0, 0.09), Color("8a6b48"))      # the frame shows through
	lp.mat = LP.PAINT
	# skirting board
	if type != "door":
		for z in [-0.115, 0.115]:
			lp.box(Vector3(1.5, 0.12, z), Vector3(3.0, 0.16, 0.02), trim_col)
	if type != "wall":
		_frame(lp)
	if not inner and hurt == 0.0:
		_outside(lp)
	_mesh.mesh = lp.mesh()

## Bits and pieces screwed to the outside. They go when the wall is hurt.
func _outside(lp: LP) -> void:
	var inside := signf((transform.affine_inverse() * (house.position + Vector3(house.W / 2, 0, house.D / 2))).z)
	var t := Transform3D(Basis(Vector3.UP, 0.0 if inside < 0.0 else PI), Vector3(1.5, 0, -inside * BuildKit.T / 2))      # x along the wall, +z outwards
	var put := func(c: Vector3, s: Vector3, col: Color, m: int, e := 0.008, b := Basis.IDENTITY) -> void:
		lp.mat = m
		lp.slab(t * c, s, col, e, t.basis * b)
	var bar := func(a: Vector3, b: Vector3, r: float, col: Color, m := LP.METAL) -> void:
		lp.mat = m
		lp.rod(t * a, t * b, r, r, col, 8)
	# a row of brick vents near the floor, and the board under the eaves
	put.call(Vector3(0, 2.93, 0.05), Vector3(3.0, 0.10, 0.06), trim_col, LP.PAINT)
	for x in ([-0.9, 0.9] if type != "door" else []):
		put.call(Vector3(x, 0.34, 0.012), Vector3(0.24, 0.13, 0.02), Color("4a4038"), LP.METAL, 0.004)
		for i in 5:
			put.call(Vector3(x - 0.09 + i * 0.045, 0.34, 0.026), Vector3(0.012, 0.11, 0.012), Color("8d8674"), LP.METAL, 0.002)
	if type == "door":
		# lamp, bell and number
		put.call(Vector3(0.98, 1.92, 0.03), Vector3(0.10, 0.16, 0.05), Color("33373a"), LP.METAL)
		bar.call(Vector3(0.98, 1.97, 0.05), Vector3(0.98, 2.01, 0.15), 0.010, Color("33373a"))
		put.call(Vector3(0.98, 1.92, 0.15), Vector3(0.11, 0.15, 0.11), Color("d9cfa8"), LP.GLASS, 0.02)
		put.call(Vector3(0.98, 2.01, 0.15), Vector3(0.15, 0.03, 0.15), Color("33373a"), LP.METAL, 0.01)
		put.call(Vector3(0.96, 1.22, 0.03), Vector3(0.05, 0.09, 0.02), Color("d6cfbd"), LP.PLASTIC)
		return
	if type == "window":
		if house.home and wid % 3 != 1:
			# striped tin awning on two brackets
			for i in 13:
				var x := -0.90 + i * 0.15
				put.call(Vector3(x, 2.24, 0.30), Vector3(0.149, 0.02, 0.66), Color("b9b4a4") if i % 2 else house.roof_col.lightened(0.08), LP.TIN, 0.003, Basis(Vector3.RIGHT, 0.55))
				put.call(Vector3(x, 2.02, 0.585), Vector3(0.149, 0.10, 0.014), Color("b9b4a4") if i % 2 else house.roof_col.lightened(0.08), LP.TIN, 0.003)
			for x in [-0.93, 0.93]:
				bar.call(Vector3(x, 1.75, 0.02), Vector3(x, 2.06, 0.55), 0.012, Color("8d8d85"))
		elif house.home:
			# window box with what is left of the geraniums
			put.call(Vector3(0, 0.86, 0.17), Vector3(1.30, 0.17, 0.20), Color("7a5230"), LP.WOOD, 0.01)
			lp.mat = LP.LEAF
			for i in 16:
				var q := Vector3(-0.58 + i * 0.077, 0.96, 0.17 + 0.05 * sin(i * 2.1))
				lp.ball(t * (q + Vector3(0, 0.04 + 0.03 * (i % 3), 0)), Vector3(0.055, 0.07, 0.05), Color("6f7a42").darkened(0.12 * (i % 3)), 6, 4)
			lp.mat = LP.PAINT
			for i in 7:
				lp.ball(t * Vector3(-0.5 + i * 0.16, 1.07 + 0.03 * (i % 2), 0.19), Vector3.ONE * 0.026, Color("b8433a"), 6, 4)
		return
	match wid % 5:
		0:                                   # meter box and the pipe up to it
			put.call(Vector3(0.7, 1.55, 0.08), Vector3(0.42, 0.60, 0.16), Color("9aa09a"), LP.PAINT, 0.012)
			put.call(Vector3(0.7, 1.64, 0.165), Vector3(0.20, 0.20, 0.01), Color("2a3334"), LP.GLASS, 0.004)
			put.call(Vector3(0.84, 1.40, 0.168), Vector3(0.03, 0.06, 0.015), Color("33373a"), LP.METAL)
			bar.call(Vector3(0.62, 0.05, 0.04), Vector3(0.62, 1.26, 0.04), 0.018, Color("b5b1a4"), LP.PLASTIC)
			bar.call(Vector3(0.78, 1.84, 0.04), Vector3(0.78, 2.9, 0.04), 0.014, Color("33373a"), LP.RUBBER)
		1:                                   # tap, and a hose wound on its hook
			bar.call(Vector3(-0.7, 0.05, 0.05), Vector3(-0.7, 0.62, 0.05), 0.012, Color("b56a35"))
			bar.call(Vector3(-0.7, 0.62, 0.05), Vector3(-0.7, 0.60, 0.14), 0.014, Color("b8a766"))
			put.call(Vector3(-0.7, 0.68, 0.09), Vector3(0.07, 0.015, 0.02), Color("b8a766"), LP.METAL, 0.004)
			put.call(Vector3(-0.15, 1.10, 0.05), Vector3(0.16, 0.10, 0.10), Color("33373a"), LP.METAL)
			lp.mat = LP.RUBBER
			for k in 4:
				var last := Vector3.INF
				for i in 21:
					var a := TAU * i / 20.0
					var q := Vector3(-0.15 + cos(a) * (0.21 + k * 0.008), 0.93 + sin(a) * (0.25 + k * 0.006), 0.045 + k * 0.024)
					if last.is_finite():
						lp.rod(t * last, t * q, 0.0125, 0.0125, Color("3f6a3d"), 6)
					last = q
		2:                                   # split air conditioner on brackets
			for x in [-0.28, 0.28]:
				put.call(Vector3(x, 1.96, 0.20), Vector3(0.03, 0.03, 0.40), Color("8d8d85"), LP.METAL, 0.004)
			put.call(Vector3(0, 2.25, 0.21), Vector3(0.82, 0.54, 0.30), Color("c9c6ba"), LP.PAINT, 0.02)
			lp.mat = LP.METAL
			lp.rod(t * Vector3(-0.12, 2.25, 0.355), t * Vector3(-0.12, 2.25, 0.372), 0.22, 0.22, Color("2a2d2e"), 24)
			for i in 9:
				put.call(Vector3(-0.12, 2.06 + i * 0.048, 0.378), Vector3(0.40, 0.008, 0.008), Color("b0ada2"), LP.METAL, 0.002)
			bar.call(Vector3(0.45, 2.05, 0.06), Vector3(0.52, 0.06, 0.04), 0.016, Color("d6cfbd"), LP.PLASTIC)
		3:                                   # a louvred vent up high and a cable run
			put.call(Vector3(-0.5, 2.45, 0.02), Vector3(0.42, 0.34, 0.03), trim_col, LP.PAINT)
			for i in 6:
				put.call(Vector3(-0.5, 2.32 + i * 0.05, 0.04), Vector3(0.34, 0.045, 0.012), trim_col.darkened(0.15), LP.PAINT, 0.003, Basis(Vector3.RIGHT, -0.6))
			bar.call(Vector3(-1.4, 2.62, 0.03), Vector3(1.4, 2.60, 0.03), 0.008, Color("2a2d2e"), LP.RUBBER)
		_:                                   # a patch somebody nailed over a hole
			put.call(Vector3(0.35, 1.05, 0.03), Vector3(0.95, 0.62, 0.025), Color("8f8a78"), LP.WOOD, 0.004, Basis(Vector3.BACK, 0.06))
			for q in [[-0.08, 0.80], [0.78, 0.80], [-0.08, 1.30], [0.78, 1.34]]:
				put.call(Vector3(q[0], q[1], 0.045), Vector3(0.022, 0.022, 0.01), Color("4b4540"), LP.METAL, 0.003)

## What you see from indoors: wallpaper over panelling at home, plain plaster
## elsewhere. Comes away in sheets as the wall is hurt.
func _lining(lp: LP, hurt: float) -> void:
	if house.lining == Color.BLACK:
		return
	var inside := signf((transform.affine_inverse() * (house.position + Vector3(house.W / 2, 0, house.D / 2))).z)
	for side in ([-1.0, 1.0] if inner else [inside]):
		var z: float = side * (BuildKit.T / 2 + 0.014)
		for b in BuildKit.wall_boxes(type):
			var c: Vector3 = b[0]
			var s: Vector3 = b[1]
			var lo := c.y - s.y / 2
			var hi := c.y + s.y / 2
			var n := maxi(1, roundi(s.x / 0.5))
			for i in n:
				if lp.rng.randf() < hurt * 0.9:
					continue
				var x := c.x - s.x / 2 + s.x * (i + 0.5) / n
				var split := 0.95 if house.home else 0.0
				if hi > split:
					var y0 := maxf(lo, split)
					lp.mat = LP.PAPER if house.home else LP.PAINT
					lp.box(Vector3(x, (y0 + hi) / 2, z), Vector3(s.x / n, hi - y0, 0.012), house.lining)
				if lo < split:
					var y1 := minf(hi, split)
					lp.mat = LP.PAINT
					for q in 4:
						var bw := s.x / n / 4
						lp.box(Vector3(x + (q - 1.5) * bw, (lo + y1) / 2, z), Vector3(bw * 0.94, y1 - lo, 0.018), trim_col.darkened(0.12 + lp.rng.randf() * 0.05))
			if house.home and lo < 0.95 and hi >= 0.95 and hurt == 0.0:
				lp.box(Vector3(c.x, 0.965, side * (BuildKit.T / 2 + 0.03)), Vector3(s.x, 0.05, 0.04), trim_col)
		if type == "window" and house.home:
			# curtains, one side hanging off its rail
			lp.mat = LP.METAL
			lp.rod(Vector3(0.66, 2.27, side * 0.19), Vector3(2.34, 2.27 - (0.10 if wid % 3 == 0 else 0.0), side * 0.19), 0.012, 0.012, Color("6d6453"), 6)
			lp.mat = LP.CLOTH
			var cloth: Color = [Color("a9604a"), Color("6f7f8c"), Color("b09a5e"), Color("7c8a62")][int(absf(house.position.x)) % 4]
			for e in [0.0, 1.0]:
				var folds := 6
				var wide := 0.30 + 0.12 * lp.rng.randf()
				for q in folds:
					var x: float = lerpf(0.70, 2.30 - wide, e) + wide * (q + 0.5) / folds
					var drop := 1.36 - (0.1 if wid % 3 == 0 and e > 0.5 else 0.0) - lp.rng.randf() * 0.03
					lp.slab(Vector3(x, 2.25 - drop / 2, side * (0.19 + 0.018 * (q % 2))), Vector3(wide / folds * 1.25, drop, 0.03), cloth.darkened(0.10 * (q % 2)), 0.012, Basis(Vector3.BACK, lp.rng.randf_range(-0.02, 0.02)))
	lp.mat = LP.PAINT

func _frame(lp: LP) -> void:
	var lo := 0.0 if type == "door" else 1.0
	var hi := 2.2 if type == "door" else 2.1
	var T := BuildKit.T
	for x in [0.76, 2.24]:
		lp.box(Vector3(x, (lo + hi) / 2, 0), Vector3(0.13, hi - lo + 0.12, T + 0.06), trim_col)
	lp.box(Vector3(1.5, hi + 0.05, 0), Vector3(1.72, 0.13, T + 0.09), trim_col)
	if type == "door":
		lp.mat = LP.WOOD
		lp.box(Vector3(1.5, 0.075, 0), Vector3(1.4, 0.03, T + 0.1), Color("6d5236"))
		return
	lp.box(Vector3(1.5, lo - 0.02, 0), Vector3(1.8, 0.06, T + 0.24), trim_col)
	lp.box(Vector3(1.5, lo - 0.09, 0), Vector3(1.6, 0.09, T + 0.07), trim_col)
	# sash bars
	lp.box(Vector3(1.5, 1.56, 0), Vector3(0.04, 1.06, 0.05), trim_col)
	lp.box(Vector3(1.5, 1.56, 0), Vector3(1.36, 0.05, 0.06), trim_col)
	for x in [0.85, 2.15]:
		lp.box(Vector3(x, 1.56, 0), Vector3(0.05, 1.06, 0.05), trim_col)
	if not glass:
		# teeth of glass left in the frame
		lp.mat = LP.GLASS
		for i in 9:
			var x := 0.9 + i * 0.15
			var h := lp.rng.randf_range(0.03, 0.17)
			var y := 1.04 if i % 2 == 0 else 2.08
			var tip := Vector3(x + lp.rng.randf_range(-0.04, 0.04), y + (h if y < 1.5 else -h), 0)
			for s in [1, -1]:
				lp.tri(Vector3(x - 0.06 * s, y, 0), tip, Vector3(x + 0.06 * s, y, 0), Color("9fb8b6"))

func fall_down() -> void:
	break_glass()
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", true)
	set_deferred("collision_layer", 0)
	draw()

func shake() -> void:
	var t := create_tween()
	t.tween_property(_mesh, "position", Vector3(0, 0, randf_range(-0.05, 0.05)), 0.05)
	t.tween_property(_mesh, "position", Vector3.ZERO, 0.1)
