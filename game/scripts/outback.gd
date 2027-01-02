class_name Outback
extends Node3D
## Turns the sums in Land into country you can walk on. Squares of ground are
## worked out on spare processor cores as you travel and dropped again behind
## you. Beyond them a coarse copy of everything is always there to look at.

const NEAR := 3                    # squares loaded each way round you
const NEAR_FRIEND := 2             # and round the others, on the host
const LAWN := 1                    # squares with grass
const N := int(Land.CHUNK / Land.CELL)
const FAR_CELL := 12.0
const FAR_N := 34
const FAR := FAR_CELL * FAR_N      # 408 m: the far country is drawn in squares this big
const FAR_R := int(Land.HALF / FAR)
const WILD := 1_000_000            # numbers for things that grow out here start at this
const SIDE := Land.R * 2
const SHADES := [Color("7d7a45"), Color("c2b06c")]

class Chunk:
	var at: Vector2i
	var data := {}
	var task := -1
	var lawn_task := -1
	var lawn_data := []
	var lawn := []                 # MultiMeshInstance3Ds
	var body: StaticBody3D
	var shape: ConcavePolygonShape3D
	var mesh: MeshInstance3D
	var nodes := []
	var crops := []                # ids
	var up := false

var world: World
var town: TownMap
var chunks := {}                   # Vector2i -> Chunk
var crops := {}                    # id -> {node, mesh, spec, hits}
var hole := Rect2()                # where the near ground has taken over
var _t := 0.0
var _far_trees := []
var _far_tasks := []
var _far_data := {}
var _lock := Mutex.new()
var _bodies: StaticBody3D
var _ponds := {}
static var _far_mat: ShaderMaterial
static var _lawn_kinds := []

# === getting started ======================================================

## Starts the slow sums early, while the town is being built.
func begin(p_world: World, at: Vector3) -> void:
	world = p_world
	_far_data = {}
	for z in range(-FAR_R, FAR_R):
		for x in range(-FAR_R, FAR_R):
			var k := Vector2i(x, z)
			_far_tasks.append(WorkerThreadPool.add_task(_cook_far.bind(k), true))
	_prepare_lawn()
	_want([at])

func finish(at: Vector3) -> void:
	town = world.town
	_bodies = StaticBody3D.new()
	_bodies.collision_layer = 1
	_bodies.collision_mask = 0
	add_child(_bodies)
	for i in 4:                       # the end of the world
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(Land.HALF * 2, 300, 4)
		cs.shape = bs
		cs.rotation.y = i * PI / 2
		cs.position = Vector3(0, 60, -Land.HALF + 14.0).rotated(Vector3.UP, i * PI / 2)
		_bodies.add_child(cs)
	_roads()
	for t in _far_tasks:
		WorkerThreadPool.wait_for_task_completion(t)
	_far_tasks.clear()
	for k in _far_data:
		_add_far(k, _far_data[k])
	_far_data = {}
	for w in Land.ponds:
		_pond(w)
	_want([at])
	for c in chunks.values():
		_finish(c)
	_settle_hole(at)
	Gfx.changed.connect(_apply)
	_apply()

func _exit_tree() -> void:
	# nothing may still be working on us when we go
	for t in _far_tasks:
		WorkerThreadPool.wait_for_task_completion(t)
	_far_tasks.clear()
	for c in chunks.values():
		for t in [c.task, c.lawn_task]:
			if t >= 0:
				WorkerThreadPool.wait_for_task_completion(t)
		c.task = -1
		c.lawn_task = -1
	for q in sites.values():
		if q.task >= 0:
			WorkerThreadPool.wait_for_task_completion(q.task)
			q.task = -1
			q.s.free()

static func chunk_id(c: Vector2i) -> int:
	return WILD + ((c.y + Land.R) * SIDE + c.x + Land.R) * 100

static func in_range(c: Vector2i) -> bool:
	return c.x >= -Land.R and c.y >= -Land.R and c.x < Land.R and c.y < Land.R

## Squares that lie wholly inside Pinebrook have nothing for us to do.
static func all_core(c: Vector2i) -> bool:
	var a := Vector2(c) * Land.CHUNK
	return a.x >= -Land.CORE and a.y >= -Land.CORE and a.x + Land.CHUNK <= Land.CORE and a.y + Land.CHUNK <= Land.CORE

# === keeping up with the players ==========================================

func anchors() -> Array:
	var out := []
	if world.me:
		out.append(world.me.global_position)
	if world.is_host():
		for p in world.players.values():
			if p != world.me:
				out.append(p.global_position)
	return out

func _physics_process(_d: float) -> void:
	# never let anyone stand on ground that isn't there yet
	for p in anchors():
		var c := Land.chunk_of(p)
		if in_range(c) and not all_core(c) and not (chunks.has(c) and chunks[c].up):
			_want([p])
			_finish(chunks[c])

## Everything round here at once, for when somebody is put down far from where they were.
func hurry() -> void:
	_want(anchors())
	for c in chunks.values():
		_finish(c)
	_want(anchors())
	for c in chunks.values():
		if c.lawn_task >= 0:
			_finish_lawn(c)
	_tend_towns(anchors())
	for i in sites.keys():
		if not sites[i].leaving or _far_from(Land.towns[i], anchors()) < TOWN_IN:
			raise_now(i)
	_settle_hole(anchors()[0])

func _process(delta: float) -> void:
	var done := 0
	for c in chunks.values():
		if c.task >= 0 and done < 1 and WorkerThreadPool.is_task_completed(c.task):
			_finish(c)
			done += 1
		elif c.lawn_task >= 0 and done < 1 and WorkerThreadPool.is_task_completed(c.lawn_task):
			_finish_lawn(c)
			done += 1
	_carry_on()
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.2
	var at := anchors()
	if at.is_empty():
		return
	_want(at)
	_settle_hole(at[0])
	_forget(at)
	_tend_towns(at)

static func _gap(c: Vector2i, p: Vector3) -> int:
	var q := Land.chunk_of(p)
	return maxi(absi(c.x - q.x), absi(c.y - q.y))

func _want(at: Array) -> void:
	var list := []
	for i in at.size():
		var mid := Land.chunk_of(at[i])
		var r := NEAR if i == 0 else NEAR_FRIEND
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				var c := mid + Vector2i(x, z)
				if in_range(c) and not all_core(c) and not chunks.has(c):
					list.append([maxi(absi(x), absi(z)), c])
	list.sort_custom(func(a, b): return a[0] < b[0])
	for q in list:
		if chunks.has(q[1]):
			continue
		var c := Chunk.new()
		c.at = q[1]
		chunks[c.at] = c
		c.task = WorkerThreadPool.add_task(func(): c.data = _cook(c.at))
	for c in chunks.values():
		if c.up and c.lawn.is_empty() and c.lawn_task < 0 and Gfx.screen and _gap(c.at, at[0]) <= LAWN:
			_start_lawn(c)

func _start_lawn(c: Chunk) -> void:
	var skip := _dug_in(c.at)
	c.lawn_task = WorkerThreadPool.add_task(func(): c.lawn_data = _cook_lawn(c.at, c.data.h, skip))

func _forget(at: Array) -> void:
	for k in chunks.keys():
		var c: Chunk = chunks[k]
		var near := _gap(k, at[0]) <= NEAR + 1
		for i in range(1, at.size()):
			near = near or _gap(k, at[i]) <= NEAR_FRIEND + 1
		if c.lawn and _gap(k, at[0]) > LAWN + 1:
			for m in c.lawn:
				_drop(m)
			c.lawn = []
		if near or c.task >= 0 or c.lawn_task >= 0 or hole.has_point((Vector2(k) + Vector2(0.5, 0.5)) * Land.CHUNK):
			continue
		for n in c.nodes:
			_drop(n)
		for m in c.lawn:
			_drop(m)
		for id in c.crops:
			crops.erase(id)
		chunks.erase(k)

## The coarse ground ducks under the near ground, once all of that is there.
func _settle_hole(p: Vector3) -> void:
	var mid := Land.chunk_of(p)
	for x in range(-NEAR, NEAR + 1):
		for z in range(-NEAR, NEAR + 1):
			var c := mid + Vector2i(x, z)
			if in_range(c) and not all_core(c) and not (chunks.has(c) and chunks[c].up):
				return
	hole = Rect2(Vector2(mid - Vector2i.ONE * NEAR) * Land.CHUNK, Vector2.ONE * Land.CHUNK * (NEAR * 2 + 1))
	RenderingServer.global_shader_parameter_set("gfx_hole", Vector4(hole.position.x, hole.position.y, hole.end.x, hole.end.y))

# === the near ground ======================================================

static func _colour(x: float, z: float, h: float, lumps := true) -> Color:
	var p := Vector2(x, z)
	var damp := 0.0
	var w := Land.pond_at(Vector3(x, 0, z), 4.0)
	if w:
		damp = clampf(1.0 - (p.distance_to(w[0]) - w[1] + 1.0) / 4.0, 0.0, 1.0)
	var r := 1.0
	if not lumps or maxf(absf(x), absf(z)) < Land.CORE + 2.0 or Land.road_dist(p) < 9.0 or Land.town_near(p, 2.0):
		r = 0.0
	return Color(r, smoothstep(0.3, 4.0, h), damp, 0.0)

## Everything about one square that can be worked out away from the main thread.
static func _cook(c: Vector2i) -> Dictionary:
	const W := N + 3                    # one row extra all round, for the slopes
	var h := PackedFloat32Array()
	h.resize(W * W)
	var o := Vector2(c) * Land.CHUNK
	for z in W:
		for x in W:
			h[z * W + x] = Land.height(o.x + (x - 1) * Land.CELL, o.y + (z - 1) * Land.CELL)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var col := PackedColorArray()
	for z in N + 1:
		for x in N + 1:
			var i := (z + 1) * W + x + 1
			var px := o.x + x * Land.CELL
			var pz := o.y + z * Land.CELL
			v.append(Vector3(px, h[i], pz))
			n.append(Vector3(h[i - 1] - h[i + 1], Land.CELL * 2.0, h[i - W] - h[i + W]).normalized())
			col.append(_colour(px, pz, h[i]))
	return {"h": h, "v": v, "n": n, "c": col, "grow": Land.growth(c)}

## Height of the drawn ground, from the numbers of a cooked square.
static func _on(c: Vector2i, h: PackedFloat32Array, x: float, z: float) -> float:
	const W := N + 3
	var fx := clampf((x - c.x * Land.CHUNK) / Land.CELL, 0.0, N - 0.001)
	var fz := clampf((z - c.y * Land.CHUNK) / Land.CELL, 0.0, N - 0.001)
	var i := (int(fz) + 1) * W + int(fx) + 1
	fx = fposmod(fx, 1.0)
	fz = fposmod(fz, 1.0)
	# the same two triangles as the mesh
	if fx > fz:
		return h[i] + (h[i + 1] - h[i]) * fx + (h[i + W + 1] - h[i + 1]) * fz
	return h[i] + (h[i + W] - h[i]) * fz + (h[i + W + 1] - h[i + W]) * fx

func _index(c: Chunk) -> PackedInt32Array:
	var idx := PackedInt32Array()
	var o := Vector2(c.at) * Land.CHUNK
	for z in N:
		for x in N:
			var m := o + Vector2(x + 0.5, z + 0.5) * Land.CELL
			if Land.in_core(m.x, m.y) or town and town.dig and town.dig.tiles.has(Dig.tile_of(m.x, m.y)):
				continue
			var a := z * (N + 1) + x
			idx.append_array([a, a + 1, a + N + 2, a, a + N + 2, a + N + 1])
	return idx

func _draw_ground(c: Chunk) -> void:
	var idx := _index(c)
	c.mesh.mesh = null
	if idx.is_empty():
		c.shape.set_faces(PackedVector3Array())
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = c.data.v
	arr[Mesh.ARRAY_NORMAL] = c.data.n
	arr[Mesh.ARRAY_COLOR] = c.data.c
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, Nature.ground_material())
	c.mesh.mesh = m
	var v: PackedVector3Array = c.data.v
	var faces := PackedVector3Array()
	faces.resize(idx.size())
	for i in idx.size():
		faces[i] = v[idx[i]]
	c.shape.set_faces(faces)

## Puts a cooked square into the world, waiting for it if it isn't done.
func _finish(c: Chunk) -> void:
	if c.up:
		return
	if c.task >= 0:
		WorkerThreadPool.wait_for_task_completion(c.task)
		c.task = -1
	c.up = true
	c.mesh = MeshInstance3D.new()
	add_child(c.mesh)
	c.body = StaticBody3D.new()
	c.body.collision_layer = 1
	c.body.collision_mask = 0
	c.body.set_meta("dirt", true)
	var cs := CollisionShape3D.new()
	c.shape = ConcavePolygonShape3D.new()
	c.shape.backface_collision = true
	cs.shape = c.shape
	c.body.add_child(cs)
	add_child(c.body)
	c.nodes = [c.mesh, c.body]
	_draw_ground(c)
	var id := chunk_id(c.at)
	for i in c.data.grow.size():
		var s: Dictionary = c.data.grow[i]
		if town.dig.tiles.has(Dig.tile_of(s.pos.x, s.pos.z)) and town.dig.touched(s.pos.x, s.pos.z):
			continue
		var h := world.make_crop(s, id + i, self)
		crops[id + i] = h
		c.crops.append(id + i)
		c.nodes.append(h.node)
		if world.away.hits.has(id + i):
			world.set_harvest(id + i, world.away.hits[id + i], Vector3.ZERO)
	c.data.erase("grow")

## Dig has taken these tiles over, or changed them.
func cut_tiles(list: Array) -> void:
	var again := {}
	for t in list:
		again[Land.chunk_of(Vector3((t.x + 0.5) * Dig.TILE, 0, (t.y + 0.5) * Dig.TILE))] = true
	for k in again:
		if chunks.has(k) and chunks[k].up:
			_draw_ground(chunks[k])

## Grass doesn't hang over a hole.
func trample(list: Array) -> void:
	for t in list:
		var k := Land.chunk_of(Vector3((t.x + 0.5) * Dig.TILE, 0, (t.y + 0.5) * Dig.TILE))
		if chunks.has(k) and chunks[k].lawn and chunks[k].lawn_task < 0:
			_start_lawn(chunks[k])

# === grass and litter =====================================================

static func _prepare_lawn() -> void:
	if _lawn_kinds:
		return
	# [mesh, how many per square metre, sway, reach, share of the patchy noise it needs]
	_lawn_kinds = [
		[Nature._tuft(1, 9, 0.42, 0.030, SHADES[0], SHADES[1]), 0.40, 1.0, 70.0],
		[Nature._spear(), 0.065, 1.25, 70.0],
		[Nature._bush(), 0.012, 0.35, 110.0],
		[Nature._tuft(8, 12, 0.17, 0.022, Color("8a7c48"), Color("cdb97a")), 0.22, 0.5, 42.0],
		[Nature._ground_litter(), 0.14, 0.0, 34.0],
		[Nature._tuft(5, 7, 1.35, 0.028, Color("4d5f34"), Color("a89c5a")), 0.0, 0.6, 120.0],
	]
	for k in _lawn_kinds:
		var m := Nature.plant_material(k[2])
		m.set_shader_parameter("reach", k[3])
		k.append(m)

## Tiles that are dug in this square, as a picture of which spots are bare.
func _dug_in(c: Vector2i) -> Dictionary:
	var out := {}
	for x in 8:
		for z in 8:
			var t := c * 8 + Vector2i(x, z)
			if town.dig.tiles.has(t):
				out[t] = town.dig.tiles[t]
	return out

## One buffer of placings for each kind and each quarter of the square.
static func _cook_lawn(c: Vector2i, h: PackedFloat32Array, dug: Dictionary) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = Land.chunk_seed(c) + 5
	var o := Vector2(c) * Land.CHUNK
	var patch := FastNoiseLite.new()
	patch.seed = 12
	patch.frequency = 0.045
	var solids := []
	for t in Land.towns:
		if Rect2(o, Vector2.ONE * Land.CHUNK).intersects(Rect2(t.at - t.half, t.half * 2).grow(40.0)):
			solids.append_array(Settlement.bare(t))
	var wet := Land.pond_at(Vector3(o.x + 48, 0, o.y + 48), 75.0)
	var busy := not Land.segments(c).is_empty()
	var out := []
	for k in _lawn_kinds.size():
		var bufs := [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
		var count := int(_lawn_kinds[k][1] * Land.CHUNK * Land.CHUNK)
		if k == 5:
			count = 420 if wet else 0
		for i in count:
			var p := o + Vector2(r.randf(), r.randf()) * Land.CHUNK
			if k == 5:
				var a := r.randf() * TAU
				if sin(a * 3.0 + 1.0) < -0.35:
					continue
				p = wet[0] + Vector2(cos(a), sin(a)) * wet[1] * r.randf_range(0.74, 1.0)
				if not Rect2(o, Vector2.ONE * Land.CHUNK).has_point(p):
					continue
			var n := patch.get_noise_2d(p.x, p.y)
			if k == 0 and r.randf() > 0.55 + n * 1.3 or k == 1 and n < -0.1 or k == 3 and n < -0.2:
				continue
			if Land.in_core(p.x, p.y) or busy and Land.road_dist(p) < (4.4 if k != 4 else 3.9):
				continue
			if k < 5 and wet and wet[0].distance_to(p) < wet[1]:
				continue
			if solids.any(func(q): return q.has_point(p)):
				continue
			var t := Dig.tile_of(p.x, p.y)
			if dug.has(t):
				var at := Dig._at(p.x, -0.3, p.y, t)
				if dug[t][at] <= 100 or dug[t][at + 1] > 100:
					continue
			var y := _on(c, h, p.x, p.y)
			if y > 1.0 and Land.normal(p.x, p.y).y < 0.84:
				continue
			var s := r.randf_range(0.7, 1.3) * (1.0 + maxf(n, 0.0) * 0.7 if k == 0 else 1.0)
			var b := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * r.randf_range(0.8, 1.25), s))
			var q := int(p.x - o.x >= 48.0) + int(p.y - o.y >= 48.0) * 2
			var mid := o + Vector2(24.0 + 48.0 * (q % 2), 24.0 + 48.0 * (q / 2))
			bufs[q].append_array([b.x.x, b.y.x, b.z.x, p.x - mid.x, b.x.y, b.y.y, b.z.y, y + (0.012 if k == 4 else 0.0), b.x.z, b.y.z, b.z.z, p.y - mid.y])
		out.append(bufs)
	return out

func _finish_lawn(c: Chunk) -> void:
	WorkerThreadPool.wait_for_task_completion(c.lawn_task)
	c.lawn_task = -1
	for m in c.lawn:
		_drop(m)
	c.lawn = []
	for k in c.lawn_data.size():
		for q in 4:
			var buf: PackedFloat32Array = c.lawn_data[k][q]
			if buf.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _lawn_kinds[k][0]
			mm.instance_count = buf.size() / 12
			mm.buffer = buf
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = _lawn_kinds[k][4]
			mi.position = Vector3(c.at.x * Land.CHUNK + 24.0 + 48.0 * (q % 2), 0, c.at.y * Land.CHUNK + 24.0 + 48.0 * (q / 2))
			mi.visibility_range_end = _lawn_kinds[k][3] + 40.0
			var shade: bool = k in [2, 5]
			mi.layers = 1 if shade else 8
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.set_meta("all", mm.instance_count)
			mm.visible_instance_count = int(mm.instance_count * Nature.DENSITY[Gfx.v.plants])
			add_child(mi)
			c.lawn.append(mi)
	c.lawn_data = []

func _apply() -> void:
	for c in chunks.values():
		for m in c.lawn:
			m.multimesh.visible_instance_count = int(m.get_meta("all") * Nature.DENSITY[Gfx.v.plants])
	for f in _far_trees:
		f.multimesh.visible_instance_count = int(f.get_meta("all") * [0.4, 0.75, 1.0][Gfx.v.plants])

# === the far country ======================================================

func _cook_far(k: Vector2i) -> void:
	const W := FAR_N + 3
	var o := Vector2(k) * FAR
	var h := PackedFloat32Array()
	h.resize(W * W)
	for z in W:
		for x in W:
			h[z * W + x] = Land.height(o.x + (x - 1) * FAR_CELL, o.y + (z - 1) * FAR_CELL)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for z in FAR_N + 1:
		for x in FAR_N + 1:
			var i := (z + 1) * W + x + 1
			var px := o.x + x * FAR_CELL
			var pz := o.y + z * FAR_CELL
			v.append(Vector3(px, h[i] - 0.35, pz))
			n.append(Vector3(h[i - 1] - h[i + 1], FAR_CELL * 2.0, h[i - W] - h[i + W]).normalized())
			col.append(_colour(px, pz, h[i], false))
			if x < FAR_N and z < FAR_N and not Land.in_core(px + 6.0, pz + 6.0):
				var a := z * (FAR_N + 1) + x
				idx.append_array([a, a + 1, a + FAR_N + 2, a, a + FAR_N + 2, a + FAR_N + 1])
	# the trees are the very ones that stand there when you arrive
	var trees := [PackedFloat32Array(), PackedFloat32Array()]
	var c0 := Land.chunk_of(Vector3(o.x + 1, 0, o.y + 1))
	var c1 := Land.chunk_of(Vector3(o.x + FAR - 1, 0, o.y + FAR - 1))
	var mine := Rect2(o, Vector2.ONE * FAR)
	for cz in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var c := Vector2i(cx, cz)
			if all_core(c):
				continue
			for s in Land.growth(c):
				if s.kind == "tree" and mine.has_point(Vector2(s.pos.x, s.pos.z)):
					_tree_into(trees[0], s.pos - Vector3(o.x + FAR / 2, 0, o.y + FAR / 2), s.yaw, 1.9)
	# mulga on the hills: too thin to be worth chopping
	var r := RandomNumberGenerator.new()
	r.seed = Land.seed_ * 31 + k.x * 97 + k.y * 1009
	for i in 700:
		var p := o + Vector2(r.randf(), r.randf()) * FAR
		var y := Land.height(p.x, p.y)
		var s := r.randf_range(0.7, 1.6)
		var yaw := r.randf() * TAU
		if y < 1.5 or Land.normal(p.x, p.y).y < 0.80 or Land.wood.get_noise_2d(p.x, p.y) < -0.25:
			continue
		_tree_into(trees[1], Vector3(p.x - o.x - FAR / 2, y - 0.3, p.y - o.y - FAR / 2), yaw, s)
	_lock.lock()
	_far_data[k] = {"v": v, "n": n, "c": col, "i": idx, "trees": trees}
	_lock.unlock()

static func _tree_into(buf: PackedFloat32Array, p: Vector3, yaw: float, s: float) -> void:
	var c := cos(yaw) * s
	var q := sin(yaw) * s
	buf.append_array([c, 0.0, q, p.x, 0.0, s, 0.0, p.y, -q, 0.0, c, p.z])

static var _mulga := []
func _add_far(k: Vector2i, d: Dictionary) -> void:
	if _far_mat == null:
		_far_mat = Nature.ground_material().duplicate()
		_far_mat.set_shader_parameter("far", true)
	if _mulga.is_empty():
		for look in 2:
			var m := Nature.plant_material(0.12)
			m.set_shader_parameter("reach", 1500.0)
			m.set_shader_parameter("far_only", look == 0)
			_mulga.append([Nature._mulga(look), m])
	if d.i:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = d.v
		arr[Mesh.ARRAY_NORMAL] = d.n
		arr[Mesh.ARRAY_COLOR] = d.c
		arr[Mesh.ARRAY_INDEX] = d.i
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, _far_mat)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	for look in 2:
		var buf: PackedFloat32Array = d.trees[look]
		if buf.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _mulga[look][0]
		mm.instance_count = buf.size() / 12
		mm.buffer = buf
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _mulga[look][1]
		mi.position = Vector3((k.x + 0.5) * FAR, 0, (k.y + 0.5) * FAR)
		mi.visibility_range_end = 1400.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("all", mm.instance_count)
		add_child(mi)
		_far_trees.append(mi)

# === roads and water ======================================================

func _roads() -> void:
	for road in Land.roads:
		var pts: PackedVector2Array = road.pts
		var wide := 3.5 if road.sealed else 2.7
		if road.has("track"):
			wide = 1.9
		if road.has("street"):
			wide = 4.0
		var side := PackedVector2Array()       # which way is left, at every bend
		for i in pts.size():
			var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			side.append(d.orthogonal())
		for start in range(0, pts.size() - 1, 14):
			var lp := LP.new(start + 7)
			lp.jitter = 0.02
			for i in range(start, mini(start + 14, pts.size() - 1)):
				var strip := func(a: float, b: float, y: float, col: Color) -> void:
					lp.quad_out(_v(pts[i] + side[i] * a, y), _v(pts[i + 1] + side[i + 1] * a, y), _v(pts[i + 1] + side[i + 1] * b, y), _v(pts[i] + side[i] * b, y), _v(pts[i], -5.0), col, _v(pts[i + 1] - pts[i], 0.0))
				if road.sealed:
					lp.mat = LP.DIRT
					strip.call(-wide - 1.1, wide + 1.1, 0.030, Color("8a5a3a"))
					lp.mat = LP.ASPHALT
					strip.call(-wide, wide, 0.042, Color("4a4a4c"))
					lp.mat = LP.ROADPAINT
					var mid := (pts[i] + pts[i + 1]) / 2
					var dir := (pts[i + 1] - pts[i]).normalized()
					for e: float in [-0.27, 0.27]:
						var m := mid + dir * pts[i].distance_to(pts[i + 1]) * e
						lp.quad_out(_v(m - dir * 1.3 - dir.orthogonal() * 0.08, 0.052), _v(m + dir * 1.3 - dir.orthogonal() * 0.08, 0.052), _v(m + dir * 1.3 + dir.orthogonal() * 0.08, 0.052), _v(m - dir * 1.3 + dir.orthogonal() * 0.08, 0.052), _v(m, -5.0), Color("c9c3a8"))
				else:
					lp.mat = LP.DIRT
					strip.call(-wide, wide, 0.030, Color("8f5535"))
					for s in [-1.0, 1.0]:          # wheel ruts
						strip.call(s * 0.95 - 0.30, s * 0.95 + 0.30, 0.040, Color("a56a45"))
			var mi := lp.node()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 1100.0
			add_child(mi)

static func _v(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)

func _pond(w: Array) -> void:
	var water := DamWater.new()
	water.radius = w[1]
	water.position = Vector3(w[0].x, Nature.WATER_Y, w[0].y)
	water.visibility_range_end = 330.0
	add_child(water)
	# nothing can be built in the water
	var block := StaticBody3D.new()
	block.collision_layer = 32
	block.collision_mask = 0
	var cyl := CylinderShape3D.new()
	cyl.radius = w[1]
	cyl.height = 2.0
	var cs := CollisionShape3D.new()
	cs.shape = cyl
	block.add_child(cs)
	block.position = _v(w[0], 0.0)
	add_child(block)

# === towns ================================================================

const TOWN_IN := 420.0             # a town is put up when somebody is this close
const TOWN_OUT := 560.0            # and taken down again past this

var sites := {}                    # number of the town -> {s, task, queue, up, leaving}
var boxes := {}                    # id -> {node, mesh, spec, open}

func site_of(id: int) -> Settlement:
	if id >= WILD:
		return null
	var q: Dictionary = sites.get(id / 10000 - 1, {})
	return q.s if q and q.up else null

## Is there solid ground to stand on there yet?
func ready_at(p: Vector3) -> bool:
	if Land.in_core(p.x, p.z):
		return true
	var k := Land.chunk_of(p)
	return chunks.has(k) and chunks[k].up

func grid_at(id: Vector2i) -> AStarGrid2D:
	for q in sites.values():
		if q.up and q.s.grid.is_in_boundsv(id):
			return q.s.grid
	return null

## Pinebrook and whichever town is close enough to matter.
func places_near(p: Vector3, margin: float) -> Array:
	var out := []
	if absf(p.x) < Land.CORE + margin and absf(p.z) < Land.CORE + margin:
		out.append(town)
	for q in sites.values():
		if q.up:
			var d: Vector2 = (Vector2(p.x, p.z) - q.s.info.at).abs() - q.s.info.half
			if d.x < margin and d.y < margin:
				out.append(q.s)
	return out

static func _far_from(t: Dictionary, at: Array) -> float:
	var best := 99999.0
	for p in at:
		var d: Vector2 = ((Vector2(p.x, p.z) - t.at).abs() - t.half).max(Vector2.ZERO)
		best = minf(best, d.length())
	return best

func _tend_towns(at: Array) -> void:
	for t in Land.towns:
		var far := _far_from(t, at)
		if far < TOWN_IN and not sites.has(t.i):
			_call_up(t.i)
		elif far > TOWN_OUT and sites.has(t.i) and sites[t.i].up and not sites[t.i].leaving:
			_take_down(t.i)
		if far < 40.0 and sites.has(t.i) and not sites[t.i].up:
			raise_now(t.i)            # somebody turned up out of nowhere

func _call_up(i: int) -> void:
	var s := Settlement.new()
	sites[i] = {"s": s, "task": WorkerThreadPool.add_task(s.prepare.bind(Land.towns[i])), "queue": [], "up": false, "leaving": false}

## Everything at once, however long it takes.
func raise_now(i: int) -> void:
	var q: Dictionary = sites[i]
	if q.leaving:                     # half packed away: finish that, and start again
		while q.queue:
			q.queue.pop_back().call()
		sites.erase(i)
		_call_up(i)
		q = sites[i]
	if q.task >= 0:
		WorkerThreadPool.wait_for_task_completion(q.task)
		_move_in(i)
	while q.queue:
		q.queue.pop_back().call()
	_open_up(i)

func _move_in(i: int) -> void:
	var q: Dictionary = sites[i]
	q.task = -1
	var s: Settlement = q.s
	# taken apart and put back a few pieces at a time, so the game never stutters
	var list := []
	for p in [s, s.dressing]:
		for c in p.get_children():
			if c != s.dressing:
				p.remove_child(c)
				list.append(p.add_child.bind(c))
	add_child(s)
	for k in s.containers.size():
		list.append(func(): boxes[s.base + k] = world.make_box(s.containers[k], s.base + k, s))
	for k in s.harvest.size():
		list.append(func(): crops[s.base + k] = world.make_crop(s.harvest[k], s.base + k, s))
	list.reverse()
	q.queue = list

func _open_up(i: int) -> void:
	var q: Dictionary = sites[i]
	if q.up:
		return
	q.up = true
	var s: Settlement = q.s
	Gfx.changed.connect(s.dressing._apply)
	s.dressing._apply()
	# the way it was left
	var mine := func(d: Dictionary) -> Array: return d.keys().filter(func(id): return id >= s.base and id < s.base + 10000)
	for id in mine.call(world.away.open):
		world.set_container(id, true)
	for id in mine.call(world.away.hits):
		world.set_harvest(id, world.away.hits[id], Vector3.ZERO)
	for id in mine.call(world.away.walls):
		world.wall_state(id, world.away.walls[id][0], world.away.walls[id][1], Vector3.INF)
	for id in mine.call(world.away.props):
		world.prop_state(id, world.away.props[id], Vector3.INF)
	world._refresh_nav()

func _take_down(i: int) -> void:
	var q: Dictionary = sites[i]
	var s: Settlement = q.s
	q.up = false
	q.leaving = true
	s.process_mode = PROCESS_MODE_DISABLED
	Gfx.changed.disconnect(s.dressing._apply)
	for k in s.containers.size():
		boxes.erase(s.base + k)
	for k in s.harvest.size():
		crops.erase(s.base + k)
	var list := [_drop.bind(s)]
	for p in [s, s.dressing]:
		for c in p.get_children():
			if c != s.dressing:
				list.append(_drop.bind(c))
	q.queue = list

## Without a screen Godot forgets to unhook a mesh that goes before the node showing it,
## so there the meshes are kept until the node is well gone.
static var _kept := []

static func _drop(n: Node) -> void:
	if not Gfx.screen:
		for m in n.find_children("*", "MeshInstance3D", true, false):
			_kept.append(m.mesh)
		for m in n.find_children("*", "MultiMeshInstance3D", true, false):
			_kept.append(m.multimesh)
		if n is MeshInstance3D:
			_kept.append(n.mesh)
		elif n is MultiMeshInstance3D:
			_kept.append(n.multimesh)
	n.queue_free()

## A few thousandths of a second's work each frame.
func _carry_on() -> void:
	if _kept.size() > 4000:
		_kept = _kept.slice(2000)
	var t0 := Time.get_ticks_usec()
	for i in sites.keys():
		var q: Dictionary = sites[i]
		if q.task >= 0:
			if WorkerThreadPool.is_task_completed(q.task):
				WorkerThreadPool.wait_for_task_completion(q.task)
				_move_in(i)
			continue
		while q.queue and Time.get_ticks_usec() - t0 < 2500:
			q.queue.pop_back().call()
		if q.queue.is_empty():
			if q.leaving:
				sites.erase(i)
			elif not q.up:
				_open_up(i)
