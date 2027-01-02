class_name Dig
extends Node3D
## The ground you can dig. It is made of voxels: a grid of samples 0.75 m apart
## that say how solid each spot is, smoothed into earth walls and slopes.
## Only the 12 m tiles somebody has dug in exist; the rest of the map is flat.
## The host decides what gets dug and sends the same small edit to everyone.

const VOX := 0.75
const N := 16                       # samples along each side of a tile, and up
const TILE := VOX * N               # 12 m
const Y0 := -9.0                    # bottom of the grid
const FLOOR := -7.5                 # bedrock: nobody gets through this
const TOP := 2.25                   # the highest a bank can be piled
const R := int(Data.MAP_HALF / TILE)
const SIDE := R * 2 * N             # columns across the whole map
const MOST_TILES := 420
enum {BALL, BOX, RAMP}

const SOIL := {"dirt": Color("7a4428"), "clay": Color("a8603a"), "stone": Color("8c8377"), "coal": Color("24211f"), "iron_ore": Color("8f4220"), "gold": Color("b28a3a")}

var town: TownMap
var outback: Outback
var tiles := {}                     # Vector2i -> PackedByteArray, solid above 100
var _nodes := {}                    # Vector2i -> StaticBody3D
var _rows := []                     # the flat ground: for each row of tiles, [x0, x1, shape] runs not dug yet
var _flat: StaticBody3D
var _hard := PackedByteArray()      # 1 where the top must stay: roads, houses, the dam
static var _blank := PackedByteArray()
static var _lumps: FastNoiseLite
static var _seams: FastNoiseLite
static var mask: Image              # which columns no longer carry grass
static var mask_tex: ImageTexture
var _mask_late := false
var hard_out := []                  # the same for the towns out in the bush

func setup(p_town: TownMap, flat: StaticBody3D) -> void:
	town = p_town
	_flat = flat
	_flat.set_meta("dirt", true)
	if _blank.is_empty():
		for c in N * N:
			for j in N:
				_blank.append(_byte(-(Y0 + (j + 0.5) * VOX) / VOX))
		_lumps = FastNoiseLite.new()
		_lumps.seed = 90
		_lumps.frequency = 0.05
		_seams = FastNoiseLite.new()
		_seams.seed = 17
		_seams.frequency = 0.085
	mask = Image.create(SIDE, SIDE, false, Image.FORMAT_R8)
	mask_tex = ImageTexture.create_from_image(mask)
	for z in range(-R, R):
		var s := _flat_run(-R, R, z)
		_rows.append([[-R, R, s]])
	_flat_ok.clear()

static func _byte(f: float) -> int:
	return roundi(clampf(f, -1.0, 1.0) * 100.0) + 100

func _flat_run(x0: int, x1: int, z: int) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3((x1 - x0) * TILE, 4, TILE)
	cs.shape = bs
	cs.position = Vector3((x0 + x1) * TILE / 2, -2, (z + 0.5) * TILE)
	_flat.add_child(cs)
	return cs

static func tile_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / TILE), floori(z / TILE))

## Tiles in Pinebrook itself.
static func home(t: Vector2i) -> bool:
	return t.x >= -R and t.y >= -R and t.x < R and t.y < R

static var _flat_ok := {}
## Can this tile be dug at all? Out in the bush only the flat ones can, away from water.
static func inside(t: Vector2i) -> bool:
	if home(t):
		return true
	if not _flat_ok.has(t):
		var ok := Land.inside(Vector3(t.x * TILE, 0, t.y * TILE), 30.0)
		for x in 4:
			for z in 4:
				ok = ok and Land.height(t.x * TILE + x * 4.0, t.y * TILE + z * 4.0) == 0.0
		_flat_ok[t] = ok and not Land.pond_at(Vector3((t.x + 0.5) * TILE, 0, (t.y + 0.5) * TILE), 9.0)
	return _flat_ok[t]

# === what is where ======================================================

## Columns whose surface can't be touched. Called once the town stands.
func mark_hard() -> void:
	hard_out.clear()
	for t in Land.towns:
		for q in Settlement.bare(t):
			hard_out.append(q.grow(1.0))
	_hard.resize(SIDE * SIDE)
	_hard.fill(0)
	var m := Data.MAP_HALF
	_hard_rect(Rect2(-m, -6.2, m * 2, 12.4))
	_hard_rect(Rect2(-4.2, -m, 8.4, m * 2))
	for h in town.houses:
		_hard_rect(Rect2(h.position.x, h.position.z, h.W, h.D).grow(1.1))
	for r in town.paved:
		_hard_rect(r)
	for q in [Rect2(-m, -m, m * 2, 3), Rect2(-m, m - 3, m * 2, 3), Rect2(-m, -m, 3, m * 2), Rect2(m - 3, -m, 3, m * 2)]:
		_hard_rect(q)

func _hard_rect(r: Rect2) -> void:
	for x in range(maxi(0, floori(r.position.x / VOX) + SIDE / 2), mini(SIDE, ceili(r.end.x / VOX) + SIDE / 2)):
		for z in range(maxi(0, floori(r.position.y / VOX) + SIDE / 2), mini(SIDE, ceili(r.end.y / VOX) + SIDE / 2)):
			_hard[z * SIDE + x] = 1

static func in_wet(t: Vector2i) -> bool:
	var near := Vector2(clampf(Nature.DAM.x, t.x * TILE, (t.x + 1) * TILE), clampf(Nature.DAM.z, t.y * TILE, (t.y + 1) * TILE))
	return near.distance_to(Vector2(Nature.DAM.x, Nature.DAM.z)) < Nature.DAM_R + 1.0

## What the ground is made of there.
static func soil(p: Vector3) -> String:
	var d := -p.y + _lumps.get_noise_2d(p.x, p.z) * 1.1
	if d > 1.9:
		var near_mine := clampf(1.0 - Vector2(p.x - Frontier.MINE.x, p.z - Frontier.MINE.z).length() / 60.0, 0.0, 1.0)
		if d > 3.4 and _seams.get_noise_3d(p.x + 900.0, p.y * 1.5, p.z) > 0.50 - near_mine * 0.16:
			return "gold"
		if _seams.get_noise_3d(p.x - 300.0, p.y * 1.7, p.z) > 0.33 - near_mine * 0.06:
			return "iron_ore"
		if _seams.get_noise_3d(p.x, p.y * 2.0, p.z + 500.0) > 0.33:
			return "coal"
	if d < 1.5:
		return "dirt"
	return "clay" if d < 3.5 else "stone"

func solid(p: Vector3) -> bool:
	if p.y >= 3.0 or p.y < Y0:
		return p.y < Y0
	var t := tile_of(p.x, p.z)
	if not tiles.has(t):
		return p.y < (0.0 if home(t) else Land.height(p.x, p.z))
	return tiles[t][_at(p.x, p.y, p.z, t)] > 100

static func _at(x: float, y: float, z: float, t: Vector2i) -> int:
	return (clampi(floori(z / VOX) - t.y * N, 0, N - 1) * N + clampi(floori(x / VOX) - t.x * N, 0, N - 1)) * N + clampi(floori((y - Y0) / VOX), 0, N - 1)

## How high the surface is here. Tunnels under it make no difference.
func top(x: float, z: float) -> float:
	var t := tile_of(x, z)
	if not tiles.has(t):
		return 0.0 if home(t) else Land.height(x, z)
	var d: PackedByteArray = tiles[t]
	var c := _at(x, Y0, z, t)
	for j in range(N - 2, -1, -1):
		if d[c + j] > 100:
			var a := d[c + j] - 100.0
			var b := 100.0 - d[c + j + 1]
			return Y0 + (j + 0.5 + a / maxf(1.0, a + b)) * VOX
	return FLOOR

## Earth overhead: in a tunnel or a cellar that was left covered.
func covered(p: Vector3) -> bool:
	return p.y < -1.0 and top(p.x, p.z) > p.y + 1.2

func touched(x: float, z: float) -> bool:
	return tiles.has(tile_of(x, z)) and absf(top(x, z)) > 0.12

func is_hard(x: float, z: float) -> bool:
	var ix := floori(x / VOX) + SIDE / 2
	var iz := floori(z / VOX) + SIDE / 2
	if ix < 0 or iz < 0 or ix >= SIDE or iz >= SIDE:
		var p := Vector2(x, z)
		return Land.road_dist(p) < 5.5 or hard_out.any(func(q): return q.has_point(p))
	return _hard[iz * SIDE + ix] == 1

# === shapes =============================================================

## ball: x y z r.   box: x0 y0 z0 x1 y1 z1.   ramp: x y z (its low end, middle) and quarter turns.
static func bounds(shape: int, q: PackedFloat32Array) -> AABB:
	match shape:
		BALL:
			return AABB(Vector3(q[0] - q[3], q[1] - q[3], q[2] - q[3]), Vector3.ONE * q[3] * 2.0)
		BOX:
			return AABB(Vector3(q[0], q[1], q[2]), Vector3(q[3] - q[0], q[4] - q[1], q[5] - q[2]))
	var b := Basis(Vector3.UP, q[3] * PI / 2)
	var box := AABB(Vector3(q[0], q[1], q[2]), Vector3.ZERO)
	for c in [Vector3(-1.5, 0, 0), Vector3(1.5, 0, 0), Vector3(-1.5, 5.4, -6), Vector3(1.5, 5.4, -6)]:
		box = box.expand(Vector3(q[0], q[1], q[2]) + b * c)
	return box

static func valid(shape: int, q: PackedFloat32Array) -> bool:
	if shape < 0 or shape > 2 or q.size() != [4, 6, 4][shape]:
		return false
	for v in q:
		if not is_finite(v) or absf(v) > Land.HALF:
			return false
	var b := bounds(shape, q)
	return b.size.x >= 0 and b.size.y >= 0 and b.size.z >= 0 and b.size.length() < 12.0

## Why this can't be dug or filled, or "".
func why_not(fill: bool, shape: int, q: PackedFloat32Array) -> String:
	var b := bounds(shape, q)
	var deep := b.end.y <= -1.45          # a tunnel: what stands on top doesn't notice
	for x in range(floori(b.position.x / TILE - 0.07), floori(b.end.x / TILE + 0.07) + 1):
		for z in range(floori(b.position.z / TILE - 0.07), floori(b.end.z / TILE + 0.07) + 1):
			var t := Vector2i(x, z)
			if not inside(t):
				return "Too rocky to dig here" if Land.inside(b.get_center(), 30.0) else "That's as far as the map goes"
			if in_wet(t):
				return "Too wet to dig this close to the dam"
	if tiles.size() > MOST_TILES:
		return "There's enough dug up already"
	if fill and b.position.y > TOP - 0.3:
		return "It won't pile up any higher"
	if not fill and b.end.y < FLOOR + 0.1:
		return "Solid rock. This is as deep as it goes"
	if deep:
		return ""
	var m := 0.2
	for x in range(floori((b.position.x + m) / VOX), floori((b.end.x - m) / VOX) + 1):
		for z in range(floori((b.position.z + m) / VOX), floori((b.end.z - m) / VOX) + 1):
			if is_hard((x + 0.5) * VOX, (z + 0.5) * VOX):
				return "Too hard here. Dig away from roads and houses, or go deeper first"
	return ""

## Changes the ground the same way on every PC. Returns {"dirt": samples, ...} of what came out or went in.
func edit(fill: bool, shape: int, q: PackedFloat32Array) -> Dictionary:
	var b := bounds(shape, q).grow(VOX)
	var lo := Vector3i(floori(b.position.x / VOX), maxi(0, floori((b.position.y - Y0) / VOX)), floori(b.position.z / VOX))
	var hi := Vector3i(floori(b.end.x / VOX), mini(N - 1, floori((b.end.y - Y0) / VOX)), floori(b.end.z / VOX))
	lo.y = maxi(lo.y, 2)
	hi.y = mini(hi.y, N - 2)
	var out := {}
	var dirty := {}
	var c := Vector3(q[0], q[1], q[2])
	var mid := Vector3.ZERO
	var half := Vector3.ZERO
	var inv := Basis.IDENTITY
	if shape == BOX:
		half = Vector3(q[3] - q[0], q[4] - q[1], q[5] - q[2]) / 2
		mid = c + half
	elif shape == RAMP:
		inv = Basis(Vector3.UP, -q[3] * PI / 2)
	for iz in range(lo.z, hi.z + 1):
		for ix in range(lo.x, hi.x + 1):
			var t := Vector2i(floori(float(ix) / N), floori(float(iz) / N))
			if not inside(t):
				continue
			var d: PackedByteArray = tiles.get(t, _blank)
			var col := ((iz - t.y * N) * N + ix - t.x * N) * N
			var hit := false
			for j in range(lo.y, hi.y + 1):
				var p := Vector3((ix + 0.5) * VOX, Y0 + (j + 0.5) * VOX, (iz + 0.5) * VOX)
				var s := 0.0
				if shape == BALL:
					s = p.distance_to(c) - q[3]
				elif shape == BOX:
					var e := (p - mid).abs() - half
					s = maxf(e.x, maxf(e.y, e.z))
				else:
					var e := inv * (p - c)
					# up to 2.4 m above the slope, which rises 3 m over 6 m
					s = maxf(maxf(absf(e.x) - 1.5, absf(e.z + 3.0) - 3.0), maxf((-e.z * 0.5 - e.y) * 0.894, (e.z * 0.5 + e.y - 2.4) * 0.894))
				var was := d[col + j]
				var now := maxi(was, _byte(-s / VOX)) if fill else mini(was, _byte(s / VOX))
				if now == was:
					continue
				if not hit:
					hit = true
					if not tiles.has(t):
						tiles[t] = _blank.duplicate()
					d = tiles[t]
					tiles.erase(t)          # let go, so writing doesn't copy it each time
				d[col + j] = now
				if (was > 100) != (now > 100):
					var k := soil(p)
					out[k] = out.get(k, 0) + 1
			if hit:
				tiles[t] = d
				for x in [ix - 1, ix + 1]:
					for z in [iz - 1, iz + 1]:
						dirty[Vector2i(floori(float(x) / N), floori(float(z) / N))] = true
	_wake(dirty.keys())
	return out

## Everything dug so far, squeezed small, for saving and for friends who join.
func pack() -> Dictionary:
	var d := {}
	for t in tiles:
		d[t] = (tiles[t] as PackedByteArray).compress(FileAccess.COMPRESSION_ZSTD)
	return d

func unpack(d: Dictionary) -> void:
	for t in d:
		if not t is Vector2i or not d[t] is PackedByteArray or not inside(t):
			continue
		var b: PackedByteArray = d[t].decompress(N * N * N, FileAccess.COMPRESSION_ZSTD)
		if b.size() == N * N * N:
			tiles[t] = b
	_wake(tiles.keys())

func _wake(list: Array) -> void:
	var cut := []
	for t in list:
		if not inside(t):
			continue
		if not tiles.has(t):
			tiles[t] = _blank.duplicate()
	for t in list:
		if not inside(t):
			continue
		if not _nodes.has(t):
			_split_flat(t)
			cut.append(t)
		_remesh(t)
		_mark_grass(t)
	if cut and town.nature:
		town.nature.cut_tiles(cut.filter(func(t): return home(t)))
	if list and town.nature:
		town.nature.clear_rocks(self, list)
	if outback:
		if cut:
			outback.cut_tiles(cut.filter(func(t): return not home(t)))
		outback.trample(list.filter(func(t): return not home(t)))

func _split_flat(t: Vector2i) -> void:
	if not home(t):
		return
	var row: Array = _rows[t.y + R]
	for i in row.size():
		var r: Array = row[i]
		if t.x < r[0] or t.x >= r[1]:
			continue
		row.remove_at(i)
		r[2].queue_free()
		r[2].disabled = true
		if t.x > r[0]:
			row.append([r[0], t.x, _flat_run(r[0], t.x, t.y)])
		if t.x + 1 < r[1]:
			row.append([t.x + 1, r[1], _flat_run(t.x + 1, r[1], t.y)])
		return

func _mark_grass(t: Vector2i) -> void:
	if not home(t):
		return
	for x in N:
		for z in N:
			var up := touched((t.x * N + x + 0.5) * VOX, (t.y * N + z + 0.5) * VOX)
			mask.set_pixel((t.x + R) * N + x, (t.y + R) * N + z, Color.WHITE if up else Color.BLACK)
	if not _mask_late:
		_mask_late = true
		(func():
			_mask_late = false
			mask_tex.update(mask)).call_deferred()

# === turning samples into earth walls ===================================

static var _mat: ShaderMaterial

func _remesh(t: Vector2i) -> void:
	# this tile with one column of its neighbours all round
	const W := N + 2
	var s := PackedByteArray()
	var bits := PackedInt32Array()
	var tops := PackedInt32Array()
	for z in range(-1, N + 1):
		for x in range(-1, N + 1):
			var n := Vector2i(t.x + (-1 if x < 0 else (1 if x >= N else 0)), t.y + (-1 if z < 0 else (1 if z >= N else 0)))
			var d: PackedByteArray = tiles.get(n, _blank)
			var at := (posmod(z, N) * N + posmod(x, N)) * N
			s.append_array(d.slice(at, at + N))
			var m := 0
			var high := 0
			for j in N:
				if d[at + j] > 100:
					m |= 1 << j
					high = j
			bits.append(m)
			tops.append(high)
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var idx := PackedInt32Array()
	var spot := {}                     # cell -> which vertex
	var o := Vector3(t.x * TILE, Y0, t.y * TILE)
	for k in N + 1:
		for i in N + 1:
			var c0 := k * W + i
			var b0 := bits[c0]
			var b1 := bits[c0 + 1]
			var b2 := bits[c0 + W]
			var b3 := bits[c0 + W + 1]
			var all_ := b0 & b1 & b2 & b3
			var any := b0 | b1 | b2 | b3
			var mixed := ((any | any >> 1) & ~(all_ & all_ >> 1)) & 0x7fff
			while mixed:
				var j := 0                # the lower sample of this cell
				while not mixed >> j & 1:
					j += 1
				mixed &= mixed - 1
				var f := [s[c0 * N + j] - 100.0, s[(c0 + 1) * N + j] - 100.0, s[c0 * N + j + 1] - 100.0, s[(c0 + 1) * N + j + 1] - 100.0,
					s[(c0 + W) * N + j] - 100.0, s[(c0 + W + 1) * N + j] - 100.0, s[(c0 + W) * N + j + 1] - 100.0, s[(c0 + W + 1) * N + j + 1] - 100.0]
				var sum := Vector3.ZERO
				var count := 0
				for e in EDGES:
					var a: float = f[e[0]]
					var b: float = f[e[1]]
					if (a > 0.0) == (b > 0.0):
						continue
					sum += (CORNERS[e[0]] as Vector3).lerp(CORNERS[e[1]], a / (a - b))
					count += 1
				spot[(k * 17 + i) * 16 + j] = v.size()
				var at := sum / maxf(1.0, count)
				var p := o + Vector3((i - 0.5 + at.x) * VOX, (j + 0.5 + at.y) * VOX, (k - 0.5 + at.z) * VOX)
				v.append(p)
				nn.append(Vector3(f[0] + f[2] + f[4] + f[6] - f[1] - f[3] - f[5] - f[7], f[0] + f[1] + f[4] + f[5] - f[2] - f[3] - f[6] - f[7], f[0] + f[1] + f[2] + f[3] - f[4] - f[5] - f[6] - f[7]).normalized())
				var open := 0.0
				for q in [c0, c0 + 1, c0 + W, c0 + W + 1]:
					open += 0.25 if tops[q] <= j + 1 else 0.0
				var col: Color = SOIL[soil(p)]
				col.a = lerpf(0.06, 1.0, open) * clampf(1.0 + p.y * 0.07, 0.4, 1.0)
				cc.append(col)
	for k in N:
		for i in N:
			var c := (k + 1) * W + i + 1
			var me := bits[c]
			# up and down
			var flip := (me ^ me >> 1) & 0x7fff
			while flip:
				var j := 0
				while not flip >> j & 1:
					j += 1
				flip &= flip - 1
				var a: int = spot[(k * 17 + i) * 16 + j]
				var b: int = spot[(k * 17 + i + 1) * 16 + j]
				var d: int = spot[((k + 1) * 17 + i + 1) * 16 + j]
				var e: int = spot[((k + 1) * 17 + i) * 16 + j]
				_quad(idx, v, a, b, d, e, me >> j & 1)
			# towards -x and -z
			flip = me ^ bits[c - 1]
			while flip:
				var j := 0
				while not flip >> j & 1:
					j += 1
				flip &= flip - 1
				var a: int = spot[(k * 17 + i) * 16 + j - 1]
				var b: int = spot[(k * 17 + i) * 16 + j]
				var d: int = spot[((k + 1) * 17 + i) * 16 + j]
				var e: int = spot[((k + 1) * 17 + i) * 16 + j - 1]
				_quad(idx, v, a, b, d, e, me >> j & 1)
			flip = me ^ bits[c - W]
			while flip:
				var j := 0
				while not flip >> j & 1:
					j += 1
				flip &= flip - 1
				var a: int = spot[(k * 17 + i) * 16 + j - 1]
				var b: int = spot[(k * 17 + i + 1) * 16 + j - 1]
				var d: int = spot[(k * 17 + i + 1) * 16 + j]
				var e: int = spot[(k * 17 + i) * 16 + j]
				_quad(idx, v, a, b, d, e, me >> j & 1)
	var body: StaticBody3D = _nodes.get(t)
	if body == null:
		body = StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.set_meta("dirt", true)
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		body.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		body.add_child(mi)
		add_child(body)
		_nodes[t] = body
	var faces := PackedVector3Array()
	faces.resize(idx.size())
	for i in idx.size():
		faces[i] = v[idx[i]]
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	(body.get_node("Shape") as CollisionShape3D).shape = shape
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = cc
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if _mat == null:
		_mat = Nature.ground_material().duplicate()
		_mat.set_shader_parameter("dug", true)
	mesh.surface_set_material(0, _mat)
	(body.get_node("Mesh") as MeshInstance3D).mesh = mesh

const CORNERS := [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(0, 1, 1), Vector3(1, 1, 1)]
const EDGES := [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]

## Split along the shorter way across, so slopes don't look like saw teeth.
static func _quad(idx: PackedInt32Array, v: PackedVector3Array, a: int, b: int, c: int, d: int, front: int) -> void:
	if v[a].distance_squared_to(v[c]) <= v[b].distance_squared_to(v[d]):
		idx.append_array([a, b, c, a, c, d] if front else [a, c, b, a, d, c])
	else:
		idx.append_array([b, c, d, b, d, a] if front else [b, d, c, b, a, d])
