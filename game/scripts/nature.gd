class_name Nature
extends Node3D
## Ground, farm dam, grass, shrubs, rocks and reeds.

## Where the flat ground ends and the hills begin.
const EDGE := Data.MAP_HALF + 6.0
const GROW := 231                  # plants stop here
const GRID := 474
const DAM := Vector3(82, 0, 74)
const DAM_R := 13.0
const DAM_DEEP := 1.25
const WATER_Y := -0.32
const DENSITY := [0.22, 0.6, 1.0]

var town: TownMap
var basin: StaticBody3D
var water: DamWater
var _fields: Array[MultiMeshInstance3D] = []
var _open := PackedByteArray()

static func dam_floor(x: float, z: float) -> float:
	var r := Vector2(x - DAM.x, z - DAM.z).length()
	return -DAM_DEEP * smoothstep(DAM_R, DAM_R * 0.4, r)

static func in_dam(p: Vector3) -> bool:
	return Vector2(p.x - DAM.x, p.z - DAM.z).length() < DAM_R

static func plant_material(sway: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/plants.gdshader")
	m.set_shader_parameter("noise_tex", preload("res://art/noise.png"))
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("dug_tex", Dig.mask_tex)
	return m

func build(p_town: TownMap) -> void:
	town = p_town
	_ground()
	_hills()
	_dam()
	Gfx.changed.connect(_apply)

const BLOCK := 48.0                # the near ground is drawn in squares this big
const STEP := 2.0
var _blocks := {}                  # Vector2i -> MeshInstance3D
var _cut := {}                     # tiles of ground that Dig draws instead

func _ground() -> void:
	for z in range(-5, 5):
		for x in range(-5, 5):
			_block(Vector2i(x, z))

## One square of flat ground, leaving out the tiles that have been dug in.
func _block(b: Vector2i) -> void:
	const N := int(BLOCK / STEP)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for iz in N + 1:
		for ix in N + 1:
			var x := b.x * BLOCK + ix * STEP
			var z := b.y * BLOCK + iz * STEP
			var d := maxf(absf(x), absf(z)) - EDGE
			v.append(Vector3(x, _height(x, z), z))
			# r: 1 where the ground may be lumpy, 0 next to roads, floors and holes
			var m := 1.0 if town.is_clear(Vector2(x, z), 1.2) or in_dam(Vector3(x, 0, z)) else 0.0
			if m > 0.0 and _cut and [[-1, -1], [1, -1], [-1, 1], [1, 1]].any(func(q): return _cut.has(Dig.tile_of(x + q[0], z + q[1]))):
				m = 0.0
			c.append(Color(m, clampf(d / 10.0, 0, 1), clampf(1.0 - (Vector2(x - DAM.x, z - DAM.z).length() - DAM_R + 1.0) / 4.0, 0, 1)))
			n.append(Vector3.UP if d <= 0.0 else Vector3(_height(x - STEP, z) - _height(x + STEP, z), STEP * 2.0, _height(x, z - STEP) - _height(x, z + STEP)).normalized())
	for iz in N:
		for ix in N:
			if _cut and _cut.has(Dig.tile_of(b.x * BLOCK + (ix + 0.5) * STEP, b.y * BLOCK + (iz + 0.5) * STEP)):
				continue
			var a := iz * (N + 1) + ix
			idx.append_array([a, a + 1, a + N + 2, a, a + N + 2, a + N + 1])
	if _blocks.has(b):
		_blocks[b].queue_free()
		_blocks.erase(b)
	if idx:
		_blocks[b] = _ground_mesh(v, n, c, idx, false)

## Dig has taken these tiles over.
func cut_tiles(list: Array) -> void:
	var again := {}
	for t in list:
		_cut[t] = true
		for q in [[-0.1, -0.1], [1.1, -0.1], [-0.1, 1.1], [1.1, 1.1]]:
			again[Vector2i(floori((t.x + q[0]) * Dig.TILE / BLOCK), floori((t.y + q[1]) * Dig.TILE / BLOCK))] = true
	for b in again:
		if absi(b.x * 2 + 1) < 10 and absi(b.y * 2 + 1) < 10:
			_block(b)

var _stones := []                  # the multimeshes that hold loose rocks
## Rocks don't hang about over a hole.
func clear_rocks(dig: Dig, list: Array) -> void:
	for mi in _stones:
		var mm: MultiMesh = mi.multimesh
		var at: Array = mi.get_meta("at")
		for i in at.size():
			if at[i] is Vector2 and Dig.tile_of(at[i].x, at[i].y) in list and dig.touched(at[i].x, at[i].y):
				mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -20, 0)))
				at[i] = null

var _noise: FastNoiseLite
func _height(x: float, z: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 5
		_noise.frequency = 0.018
	var d := maxf(absf(x), absf(z)) - EDGE
	if d <= 0.0:
		return dam_floor(x, z)
	var big := maxf(0.0, _noise.get_noise_2d(x * 0.55, z * 0.55) + 0.3) * minf(d, 110.0) * 0.42
	# smaller ridges and gullies on top of the big shapes
	var ridge := 1.0 - absf(_noise.get_noise_2d(x * 1.7 + 300.0, z * 1.7)) * 2.0
	return d * 0.10 + big + (ridge * 7.0 + _noise.get_noise_2d(x * 5.0, z * 5.0) * 4.0) * smoothstep(8.0, 70.0, d)

func _hills() -> void:
	const N := 140
	const WIDE := 7.0
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for iz in N + 1:
		for ix in N + 1:
			var x := (ix - N / 2) * WIDE
			var z := (iz - N / 2) * WIDE
			var m := maxf(absf(x), absf(z))
			# the first ring tucks under the near ground so no gap shows
			v.append(Vector3(x, _height(x, z) - (0.5 if m < EDGE + 5.0 else 0.0), z))
			n.append(Vector3(_height(x - WIDE, z) - _height(x + WIDE, z), WIDE * 2.0, _height(x, z - WIDE) - _height(x, z + WIDE)).normalized())
			c.append(Color(1, clampf((m - EDGE) / 10.0, 0, 1), 0))
	for iz in N:
		for ix in N:
			var x := maxf(absf((ix - N / 2) * WIDE + WIDE / 2), absf((iz - N / 2) * WIDE + WIDE / 2))
			if x < EDGE - 4.0:
				continue
			var a := iz * (N + 1) + ix
			idx.append_array([a, a + 1, a + N + 2, a, a + N + 2, a + N + 1])
	_ground_mesh(v, n, c, idx, true)
	_scrub()

static var _ground_mat: ShaderMaterial
static func ground_material() -> ShaderMaterial:
	if _ground_mat == null:
		_ground_mat = ShaderMaterial.new()
		_ground_mat.shader = preload("res://shaders/ground.gdshader")
		_ground_mat.set_shader_parameter("surfaces", preload("res://art/surfaces.png"))
		_ground_mat.set_shader_parameter("noise_tex", preload("res://art/noise.png"))
	return _ground_mat

func _ground_mesh(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, idx: PackedInt32Array, shadow: bool) -> MeshInstance3D:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, ground_material())
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

## Mulga and mallee dotted over the hills, thickest in the gullies.
func _scrub() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 417
	var thick := FastNoiseLite.new()
	thick.seed = 31
	thick.frequency = 0.014
	var spots := []
	for i in 11700:
		var x := rng.randf_range(-480.0, 480.0)
		var z := rng.randf_range(-480.0, 480.0)
		var d := maxf(absf(x), absf(z)) - EDGE
		if d < 9.0 or rng.randf() > 0.42 + thick.get_noise_2d(x, z) * 1.5:
			continue
		# not on the cliffs
		var cx := floorf(x / 7.0) * 7.0          # the hills are drawn on a 7 m grid: stand on its lowest corner
		var cz := floorf(z / 7.0) * 7.0
		var h := [_height(cx, cz), _height(cx + 7.0, cz), _height(cx, cz + 7.0), _height(cx + 7.0, cz + 7.0)]
		var y: float = h.min()
		if h.max() - y > 5.0:
			continue
		var s := rng.randf_range(0.7, 1.7)
		spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.25), s)), Vector3(x, y - 0.25, z)))
	for look in 2:
		var mine := []
		for i in range(look, spots.size(), 2):
			mine.append(spots[i])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _mulga(look)
		mm.instance_count = mine.size()
		for i in mine.size():
			mm.set_instance_transform(i, mine[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var m := plant_material(0.12)
		m.set_shader_parameter("reach", 900.0)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("all", mine.size())
		add_child(mi)
		_far_scrub.append(mi)

var _far_scrub := []

## A small round-topped tree that only has to look right from far off.
static func _mulga(look: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 77 + look
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	for i in 3:                       # a few thin stems
		var a := TAU * i / 3.0 + look
		var top := Vector3(cos(a) * 0.7, 1.7, sin(a) * 0.7)
		for s in [Vector3(0.07, 0, 0), Vector3(0, 0, 0.07)]:
			for q in [-s, s, top]:
				v.append(q)
				n.append(Vector3(0, 0.5, 0.8))
				c.append(Color("4a3a2c"))
				uv.append(Vector2(0, 1.0))
	var wide := 1.5 if look == 0 else 1.15
	var tall := 0.85 if look == 0 else 1.25
	for i in 62:
		var d := Vector3(r.randf_range(-1, 1), r.randf_range(-0.55, 1), r.randf_range(-1, 1)).normalized()
		var p := d * Vector3(wide, tall, wide) * r.randf_range(0.55, 1.0) + Vector3(0, 1.9, 0)
		var side := d.cross(Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1))).normalized() * r.randf_range(0.22, 0.42)
		var up := (d.cross(side).normalized() + d * 0.4).normalized() * r.randf_range(0.35, 0.6)
		var col := Color("3f4a2c").lerp(Color("7d8453"), clampf(0.5 + d.y * 0.5 + r.randf_range(-0.2, 0.2), 0, 1))
		for q in [p - side, p + side, p + up]:
			v.append(q)
			n.append((d + Vector3.UP * 0.3).normalized())
			c.append(col)
			uv.append(Vector2(0, 1.0))
	return _plain_mesh(v, n, c, uv)

func _dam() -> void:
	# a real bowl to wade in; World lets anyone inside it sink below ground level
	basin = StaticBody3D.new()
	basin.collision_layer = 1
	basin.collision_mask = 0
	var tris := PackedVector3Array()
	const RINGS := 7
	const SIDES := 24
	for r in RINGS:
		for s in SIDES:
			var q := []
			for k in [[r, s], [r + 1, s], [r + 1, s + 1], [r, s + 1]]:
				var rad: float = (DAM_R + 0.6) * k[0] / RINGS
				var a: float = TAU * k[1] / SIDES
				var x := DAM.x + cos(a) * rad
				var z := DAM.z + sin(a) * rad
				q.append(Vector3(x, dam_floor(x, z), z))
			tris.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(tris)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	basin.add_child(cs)
	add_child(basin)
	# nothing can be built in the water
	var block := StaticBody3D.new()
	block.collision_layer = 32
	block.collision_mask = 0
	var cyl := CylinderShape3D.new()
	cyl.radius = DAM_R
	cyl.height = 2.0
	var bs := CollisionShape3D.new()
	bs.shape = cyl
	bs.position = DAM
	block.add_child(bs)
	add_child(block)
	water = DamWater.new()
	water.position = DAM + Vector3(0, WATER_Y, 0)
	add_child(water)

## True for each square metre where plants may grow.
func _map_open() -> void:
	_open.resize(GRID * GRID)
	_open.fill(1)
	for r in town.keep_clear:
		for x in range(maxi(0, floori(r.position.x) + GRID / 2), mini(GRID, ceili(r.end.x) + GRID / 2)):
			for z in range(maxi(0, floori(r.position.y) + GRID / 2), mini(GRID, ceili(r.end.y) + GRID / 2)):
				_open[z * GRID + x] = 0

func _free(x: float, z: float) -> bool:
	return _open[(floori(z) + GRID / 2) * GRID + floori(x) + GRID / 2] == 1

func plants() -> void:
	_map_open()
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	# grass grows in patches
	var patch := FastNoiseLite.new()
	patch.seed = 12
	patch.frequency = 0.045
	var spots := []
	while spots.size() < 90000:
		var x := rng.randf_range(-GROW, GROW)
		var z := rng.randf_range(-GROW, GROW)
		var n := patch.get_noise_2d(x, z)
		if rng.randf() > 0.35 + n * 1.3 or not _free(x, z) or in_dam(Vector3(x, 0, z)):
			continue
		var s := rng.randf_range(0.65, 1.25) * (1.0 + maxf(n, 0.0) * 0.8)
		spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.25), s)), Vector3(x, 0, z)))
	_scatter(_tuft(1, 9, 0.42, 0.030, Color("7d7a45"), Color("c2b06c")), spots, 21.0, 70.0, plant_material(1.0))
	# tall spear grass gone to seed, in loose drifts
	spots = []
	while spots.size() < 14500:
		var x := rng.randf_range(-GROW, GROW)
		var z := rng.randf_range(-GROW, GROW)
		if patch.get_noise_2d(x * 1.3 - 300.0, z * 1.3) < 0.16 or not _free(x, z) or in_dam(Vector3(x, 0, z)):
			continue
		spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.75, 1.3)), Vector3(x, 0, z)))
	_scatter(_spear(), spots, 21.0, 70.0, plant_material(1.25))
	# saltbush and spinifex
	spots = []
	while spots.size() < 2100:
		var x := rng.randf_range(-GROW, GROW)
		var z := rng.randf_range(-GROW, GROW)
		if _free(x, z) and Vector2(x - DAM.x, z - DAM.z).length() > DAM_R + 1.0:
			spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.5)), Vector3(x, 0, z)))
	_scatter(_bush(), spots, 42.0, 110.0, plant_material(0.35), true)
	# little yellow daisies
	spots = []
	while spots.size() < 5400:
		var x := rng.randf_range(-GROW, GROW)
		var z := rng.randf_range(-GROW, GROW)
		if patch.get_noise_2d(x + 500.0, z) > 0.22 and _free(x, z) and not in_dam(Vector3(x, 0, z)):
			spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), Vector3(x, 0, z)))
	_scatter(_daisy(), spots, 42.0, 45.0, plant_material(0.8))
	# short dry stubble that ties the tall tufts together
	spots = []
	while spots.size() < 54000:
		var x := rng.randf_range(-GROW, GROW)
		var z := rng.randf_range(-GROW, GROW)
		if patch.get_noise_2d(x, z) > -0.12 and _free(x, z) and not in_dam(Vector3(x, 0, z)):
			spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.4)), Vector3(x, 0, z)))
	_scatter(_tuft(8, 12, 0.17, 0.022, Color("8a7c48"), Color("cdb97a")), spots, 21.0, 42.0, plant_material(0.5))
	# fallen gum leaves, twigs and pebbles, everywhere but the roads
	spots = []
	while spots.size() < 36000:
		var x := rng.randf_range(-GROW, GROW)
		var z := rng.randf_range(-GROW, GROW)
		if absf(z) < 5.9 or absf(x) < 3.6 or in_dam(Vector3(x, 0, z)) or not _outdoors(x, z):
			continue
		spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.5)), Vector3(x, 0.012, z)))
	_scatter(_ground_litter(), spots, 21.0, 34.0, plant_material(0.0))
	# reeds round the dam
	spots = []
	for i in 420:
		var a := rng.randf() * TAU
		if sin(a * 3.0 + 1.0) < -0.35:
			continue            # leave some open bank
		var r := DAM_R * rng.randf_range(0.80, 1.02)
		var p := DAM + Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = dam_floor(p.x, p.z)
		spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.35)), p))
	_scatter(_tuft(5, 7, 1.35, 0.028, Color("4d5f34"), Color("a89c5a")), spots, 60.0, 120.0, plant_material(0.6), true)
	_scatter(Outskirts.corn_mesh(), town.outskirts.corn, 16.0, 120.0, plant_material(0.55), true)
	_rocks(rng)
	_apply()

func _rocks(rng: RandomNumberGenerator) -> void:
	for look in 3:
		var spots := []
		while spots.size() < 250:
			var x := rng.randf_range(-GROW, GROW)
			var z := rng.randf_range(-GROW, GROW)
			var bank := Vector2(x - DAM.x, z - DAM.z).length()
			if not _free(x, z) or bank < DAM_R:
				continue
			spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.10, 0.34)), Vector3(x, 0, z)))
		for i in 9:
			var a := rng.randf() * TAU
			spots.append(Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * rng.randf_range(0.25, 0.6)), DAM + Vector3(cos(a), 0, sin(a)) * (DAM_R + rng.randf_range(-0.3, 0.8)) - Vector3(0, 0.05, 0)))
		var m := _rock(look)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = spots.size()
		for i in spots.size():
			mm.set_instance_transform(i, spots[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.set_meta("at", spots.map(func(t): return Vector2(t.origin.x, t.origin.z)))
		_stones.append(mi)
		add_child(mi)

## A ball pushed in and out by noise until it looks like a boulder.
static func _rock(look: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = 40 + look
	noise.frequency = 0.7
	var lp := LP.new(60 + look)
	lp.mat = LP.CONCRETE
	lp.jitter = 0.07
	var col := [Color("9a6a4a"), Color("8b7d6c"), Color("a5714c")][look] as Color
	var p := func(i: int, j: int) -> Vector3:
		var a := TAU * (i % 9) / 9.0
		var b := PI * j / 6.0
		var d := Vector3(sin(b) * cos(a), cos(b), sin(b) * sin(a))
		return d * (0.8 + noise.get_noise_3dv(d * 1.6) * 0.75) * Vector3(1.15, 0.75, 0.95) + Vector3(0, 0.35, 0)
	for j in 6:
		for i in 9:
			lp.quad_out(p.call(i, j), p.call(i + 1, j), p.call(i + 1, j + 1), p.call(i, j + 1), Vector3(0, 0.35, 0), col)
	return lp.mesh()

func _scatter(mesh: Mesh, spots: Array, tile: float, reach: float, mat: Material, shadow := false) -> void:
	var tiles := {}
	for t in spots:
		var key := Vector2i(floori(t.origin.x / tile), floori(t.origin.z / tile))
		if not tiles.has(key):
			tiles[key] = []
		tiles[key].append(t)
	mat.set_shader_parameter("reach", reach)
	for key in tiles:
		var mid := Vector3((key.x + 0.5) * tile, 0, (key.y + 0.5) * tile)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = tiles[key].size()
		for i in tiles[key].size():
			var t: Transform3D = tiles[key][i]
			mm.set_instance_transform(i, Transform3D(t.basis, t.origin - mid))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.position = mid
		mi.visibility_range_end = reach + tile
		mi.layers = 1 if shadow else 8        # layer 8 is left out of water reflections
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("all", mm.instance_count)
		add_child(mi)
		_fields.append(mi)

func _apply() -> void:
	for f in _fields:
		f.multimesh.visible_instance_count = int(f.get_meta("all") * DENSITY[Gfx.v.plants])
	for f in _far_scrub:
		f.multimesh.visible_instance_count = int(f.get_meta("all") * [0.3, 0.7, 1.0][Gfx.v.plants])

## Curved blades. UV.y is height up the blade, which the shader bends.
static func _tuft(seed_value: int, blades: int, tall: float, wide: float, low: Color, high: Color) -> ArrayMesh:
	var lp := LP.new(seed_value)
	var r := lp.rng
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	for i in blades:
		var a := TAU * i / blades + r.randf() * 0.6
		var o := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-o.z, 0, o.x)
		var h := tall * r.randf_range(0.6, 1.15)
		var out := r.randf_range(0.15, 0.55) * tall
		var root := o * r.randf_range(0.02, 0.13)
		var mid := root + o * out * 0.35 + Vector3(0, h * 0.62, 0)
		var tip := root + o * out + Vector3(0, h, 0)
		var k := r.randf_range(0.85, 1.15)
		var nn := (o * 0.5 + Vector3.UP).normalized()
		for p in [[root - side * wide * 0.5, 0.0], [root + side * wide * 0.5, 0.0], [mid + side * wide * 0.42, 0.62], [root - side * wide * 0.5, 0.0], [mid + side * wide * 0.42, 0.62], [mid - side * wide * 0.42, 0.62],
			[mid - side * wide * 0.42, 0.62], [mid + side * wide * 0.42, 0.62], [tip, 1.0]]:
			v.append(p[0])
			n.append(nn)
			var col := low.lerp(high, p[1])
			c.append(Color(col.r * k, col.g * k, col.b * k))
			uv.append(Vector2(0, p[1] * h))
	return _plain_mesh(v, n, c, uv)

## Thin stalks with a drooping, feathery head.
static func _spear() -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 14
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var tri := func(pts: Array, col: Color, out: Vector3) -> void:
		for p in pts:
			v.append(p)
			n.append((out * 0.5 + Vector3.UP).normalized())
			c.append(col)
			uv.append(Vector2(0, p.y))
	for i in 7:
		var a := TAU * i / 7.0 + r.randf()
		var o := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-o.z, 0, o.x)
		var h := r.randf_range(0.62, 0.98)
		var root := o * r.randf_range(0.01, 0.10)
		var neck := root + o * h * 0.20 + Vector3(0, h, 0)
		tri.call([root - s * 0.007, root + s * 0.007, neck], Color("a8965a"), o)
		# the head: small barbs either side, nodding over
		for k in 5:
			var p := neck + o * 0.035 * k + Vector3(0, 0.030 * k - 0.0065 * k * k, 0)
			for side in [-1.0, 1.0]:
				tri.call([p, p + s * 0.026 * side + Vector3(0, 0.022, 0), p + o * 0.022 + Vector3(0, 0.065, 0) + s * 0.006 * side], Color("dcc890") if k % 2 else Color("c8ae72"), o)
		# a couple of low leaves
		if i % 2 == 0:
			tri.call([root - s * 0.012, root + s * 0.012, root + o * 0.22 + Vector3(0, h * 0.42, 0)], Color("8f8a52"), o)
	return _plain_mesh(v, n, c, uv)

func _outdoors(x: float, z: float) -> bool:
	for h in town.houses:
		if Rect2(h.position.x - 0.3, h.position.z - 0.3, h.W + 0.6, h.D + 0.6).has_point(Vector2(x, z)):
			return false
		if h.veranda != "" and Rect2(h.position.x, h.position.z - 2.7, h.W, h.D + 5.4).has_point(Vector2(x, z)):
			return false
	return absf(x + 30) > 7.2 or absf(z + 9.6) > 3.2

static func _ground_litter() -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 21
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var add := func(pts: Array, col: Color, up: Vector3) -> void:
		for p in pts:
			v.append(p)
			n.append(up)
			c.append(col)
			uv.append(Vector2.ZERO)
	for i in 13:                         # leaves
		var p := Vector3(r.randf_range(-0.7, 0.7), r.randf() * 0.02, r.randf_range(-0.7, 0.7))
		var a := r.randf() * TAU
		var d := Vector3(cos(a), r.randf_range(-0.1, 0.15), sin(a)) * r.randf_range(0.05, 0.085)
		var s := Vector3(-d.z, 0, d.x) * 0.22
		var col := Color("7a5a34").lerp([Color("a98a55"), Color("6b3d28"), Color("8b8a5a")][i % 3], r.randf())
		add.call([p - d, p + s, p - s, p - s, p + s, p + d], col, Vector3.UP)
	for i in 2:                          # twigs
		var p := Vector3(r.randf_range(-0.6, 0.6), 0.012, r.randf_range(-0.6, 0.6))
		var a := r.randf() * TAU
		var d := Vector3(cos(a), 0.02, sin(a)) * r.randf_range(0.12, 0.24)
		var s := Vector3(-d.z, 0, d.x).normalized() * 0.007
		add.call([p - d - s, p + d, p - d + s], Color("5a4936"), Vector3.UP)
	for i in 5:                          # pebbles: little five-sided domes
		var p := Vector3(r.randf_range(-0.7, 0.7), -0.01, r.randf_range(-0.7, 0.7))
		var s := r.randf_range(0.018, 0.045)
		var top := p + Vector3(s * 0.2, s * 0.9, 0)
		for k in 5:
			var a0 := TAU * k / 5.0
			var a1 := TAU * (k + 1) / 5.0
			var q0 := p + Vector3(cos(a0), 0, sin(a0)) * s
			var q1 := p + Vector3(cos(a1), 0, sin(a1)) * s
			add.call([q0, top, q1], Color("94694b").lerp(Color("a89684"), float(i % 3) / 2.0), Vector3(cos(a0 + 0.6), 0.9, sin(a0 + 0.6)).normalized())
	return _plain_mesh(v, n, c, uv)

static func _bush() -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	for i in 150:
		var d := Vector3(r.randf_range(-1, 1), r.randf_range(-0.1, 1), r.randf_range(-1, 1)).normalized()
		var p := d * r.randf_range(0.2, 0.5) * Vector3(1.15, 1.0, 1.15) + Vector3(0, 0.08, 0)
		var s := Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)).cross(d).normalized() * r.randf_range(0.05, 0.10)
		var up := (d + Vector3.UP * 0.5).normalized() * r.randf_range(0.10, 0.2)
		var col := Color("5f6b45").lerp(Color("98a07a"), clampf(p.y * 1.3 + r.randf_range(-0.2, 0.2), 0, 1))
		for q in [p - s, p + s, p + up]:
			v.append(q)
			n.append(d)
			c.append(col)
			uv.append(Vector2(0, q.y))
	return _plain_mesh(v, n, c, uv)

static func _daisy() -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	for i in 5:
		var a := TAU * i / 5.0 + r.randf()
		var top := Vector3(cos(a) * 0.12, r.randf_range(0.14, 0.27), sin(a) * 0.12)
		var tri := [[Vector3(top.x * 0.3 - 0.006, 0, top.z * 0.3), Color("5f6b3a")], [Vector3(top.x * 0.3 + 0.006, 0, top.z * 0.3), Color("5f6b3a")], [top, Color("7f8b4a")]]
		for k in 5:
			var b := TAU * k / 5.0
			tri.append([top, Color("d08a1c")])
			tri.append([top + Vector3(cos(b), 0.25, sin(b)) * 0.032, Color("f0c93a")])
			tri.append([top + Vector3(cos(b + 0.9), 0.25, sin(b + 0.9)) * 0.032, Color("f0c93a")])
		for q in tri:
			v.append(q[0])
			n.append(Vector3.UP)
			c.append(q[1])
			uv.append(Vector2(0, q[0].y))
	return _plain_mesh(v, n, c, uv)

static func _plain_mesh(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, uv: PackedVector2Array) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
