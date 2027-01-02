class_name Land
## The lie of the land beyond Pinebrook: a generated stretch of outback about
## three kilometres across, with towns, roads, ranges and billabongs.
## It all comes out of one number, so every PC in a game makes the same country
## and a save only has to remember that number. Only sums in here, no nodes:
## Outback turns it into ground you can see and stand on.

const CHUNK := 96.0                     # loaded and dropped in squares this big
const CELL := 4.0                       # the near ground is drawn on this grid
const HALF := 1632.0                    # a multiple of CHUNK and of 12
const CORE := Data.MAP_HALF             # Pinebrook's own square, built by hand
const R := int(HALF / CHUNK)
const COARSE := 12.0                    # grid for "how far to a road"
const NEAR_ROAD := 110.0

const NAMES := ["Coolabah", "Dusty Creek", "Red Gully", "Wattle Flat", "Galah Ridge", "Emu Crossing", "Broken Plough", "Mulga Downs", "Ironbark", "Jumbuck", "Saltbush", "Two Tanks", "Brolga", "Corella", "Dry Lake", "Ghost Gum"]
const STATIONS := ["Kurrajong", "Willy Willy", "Lonely Tree", "Black Cockatoo", "Nine Mile", "Rusty Gate", "Bluebush", "Dingo Fence", "Magpie Hill", "Old Yard"]

static var seed_ := -1
static var towns := []                  # {name, at, half: Vector2, kind, i}: towns first, then lone places
static var roads := []                  # {pts: PackedVector2Array, sealed}
static var ponds := []                  # [Vector2, radius]
static var _near := {}                  # chunk -> [[a, b, sealed], ...]
static var _dist := PackedFloat32Array()
static var _dn := 0
static var _roll: FastNoiseLite
static var _mesa: FastNoiseLite
static var _rough: FastNoiseLite
static var wood: FastNoiseLite

static func make(number: int) -> void:
	if number == seed_:
		return
	seed_ = number
	towns = []
	roads = []
	ponds = []
	_near = {}
	var noise := func(s: int, f: float) -> FastNoiseLite:
		var n := FastNoiseLite.new()
		n.seed = number * 7 + s
		n.frequency = f
		return n
	_roll = noise.call(1, 0.0021)
	_mesa = noise.call(2, 0.0034)
	_rough = noise.call(3, 0.021)
	wood = noise.call(4, 0.0060)
	var r := RandomNumberGenerator.new()
	r.seed = number * 1000003 + 17
	_towns(r)
	_roads(r)
	_ponds(r)
	for t in towns:
		Settlement.plan(t, number)

static func _towns(r: RandomNumberGenerator) -> void:
	var names := NAMES.duplicate()
	var turn := r.randf() * TAU
	for i in 6:
		for tries in 40:
			var a := turn + TAU * (i + r.randf_range(-0.22, 0.22)) / 6.0
			var far := r.randf_range(620.0, 980.0) if i % 2 else r.randf_range(980.0, 1330.0)
			var at := Vector2(cos(a), sin(a)) * far
			at = (at.clamp(Vector2.ONE * -1290.0, Vector2.ONE * 1290.0) / 12.0).round() * 12.0
			# clear of the roads that leave Pinebrook dead straight
			if absf(at.y) < 110.0 or absf(at.x) < 130.0 and absf(at.y) < 420.0:
				continue
			if towns.any(func(t): return t.at.distance_to(at) < 430.0):
				continue
			var n: String = names[r.randi() % names.size()]
			names.erase(n)
			towns.append({"name": n, "at": at, "half": Vector2([66, 84, 102][r.randi() % 3], 54), "kind": "town", "i": towns.size()})
			break
	var lone := STATIONS.duplicate()
	for i in 90:
		if towns.size() >= 15:
			break
		var at := (Vector2(r.randf_range(-1380, 1380), r.randf_range(-1380, 1380)) / 12.0).round() * 12.0
		if maxf(absf(at.x), absf(at.y)) < 420.0 or towns.any(func(t): return t.at.distance_to(at) < 330.0):
			continue
		var kind: String = ["station", "roadhouse", "station", "camp"][towns.size() % 4]
		var n: String = lone[r.randi() % lone.size()]
		lone.erase(n)
		towns.append({"name": n + {"station": " Station", "roadhouse": " Roadhouse", "camp": " Camp"}[kind], "at": at, "half": Vector2(36, 36), "kind": kind, "i": towns.size()})

static func _bend(a: Vector2, da: Vector2, b: Vector2, db: Vector2) -> PackedVector2Array:
	var k := a.distance_to(b) * 0.38
	var n := maxi(4, int(a.distance_to(b) / 11.0))
	var out := PackedVector2Array()
	for i in n + 1:
		out.append(a.bezier_interpolate(a + da * k, b + db * k, b, float(i) / n))
	return out

static func _roads(r: RandomNumberGenerator) -> void:
	var ends := [[Vector2(CORE, 0), Vector2.RIGHT], [Vector2(0, CORE), Vector2.DOWN], [Vector2(-CORE, 0), Vector2.LEFT], [Vector2(0, -CORE), Vector2.UP]]
	var big := towns.filter(func(t): return t.kind == "town")
	big.sort_custom(func(a, b): return a.at.angle() < b.at.angle())
	var gate := func(t: Dictionary, to: Vector2) -> Array:        # the end of the street that faces where we're going
		var s := 1.0 if to.x > t.at.x else -1.0
		return [t.at + Vector2(t.half.x * s, 0), Vector2(s, 0)]
	for t in big:          # the street itself
		roads.append({"pts": PackedVector2Array([t.at - Vector2(t.half.x, 0), t.at - Vector2(t.half.x / 2, 0), t.at, t.at + Vector2(t.half.x / 2, 0), t.at + Vector2(t.half.x, 0)]), "sealed": true, "street": true})
	# the highway: from each way out of Pinebrook to the nearest town that hasn't got one
	var taken := []
	for e in ends:
		var best = null
		for t in big:
			if not t in taken and (best == null or t.at.distance_to(e[0]) * (2.0 - e[1].dot((t.at - e[0]).normalized())) < best.at.distance_to(e[0]) * (2.0 - e[1].dot((best.at - e[0]).normalized()))):
				best = t
		if best:
			taken.append(best)
			var g: Array = gate.call(best, e[0])
			roads.append({"pts": _bend(e[0], e[1], g[0], g[1]), "sealed": true})
	# a dirt road all the way round
	for i in big.size():
		var a: Dictionary = big[i]
		var b: Dictionary = big[(i + 1) % big.size()]
		var ga: Array = gate.call(a, b.at)
		var gb: Array = gate.call(b, a.at)
		roads.append({"pts": _bend(ga[0], ga[1], gb[0], gb[1]), "sealed": i % 3 == 0})
	_index()
	# and a track from every lone place to the nearest road
	var tracks := []
	for t in towns:
		if t.kind == "town":
			continue
		var best := Vector2.INF
		for road in roads:
			for p in road.pts:
				if p.distance_to(t.at) < best.distance_to(t.at):
					best = p
		var out := Vector2(0, 1.0 if best.y > t.at.y else -1.0)
		var side: Vector2 = (t.at - best).normalized()
		tracks.append({"pts": _bend(t.at + out * 6.0, out, best, side), "sealed": false, "track": true})
	roads.append_array(tracks)
	_index()

static func _index() -> void:
	_near = {}
	_dn = int(HALF * 2 / COARSE) + 1
	_dist.resize(_dn * _dn)
	_dist.fill(999.0)
	var reach := int(NEAR_ROAD / COARSE) + 1
	for road in roads:
		var pts: PackedVector2Array = road.pts
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			for p in [a, b, (a + b) / 2]:
				var c := Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))
				for dx in [-1, 0, 1]:
					for dz in [-1, 0, 1]:
						var k := c + Vector2i(dx, dz)
						var box := Rect2(Vector2(k) * CHUNK, Vector2.ONE * CHUNK).grow(12.0)
						if box.has_point(p):
							if not _near.has(k):
								_near[k] = []
							var s := [a, b, road.sealed, road.has("street")]
							if not s in _near[k]:
								_near[k].append(s)
			for q in maxi(1, int(a.distance_to(b) / 14.0)):
				var p := a.lerp(b, (q + 0.5) / maxi(1, int(a.distance_to(b) / 14.0)))
				var gx := roundi((p.x + HALF) / COARSE)
				var gz := roundi((p.y + HALF) / COARSE)
				for z in range(maxi(0, gz - reach), mini(_dn, gz + reach + 1)):
					for x in range(maxi(0, gx - reach), mini(_dn, gx + reach + 1)):
						var d := Vector2(x * COARSE - HALF, z * COARSE - HALF).distance_to(p)
						if d < _dist[z * _dn + x]:
							_dist[z * _dn + x] = d

static func _ponds(r: RandomNumberGenerator) -> void:
	for i in 400:
		if ponds.size() >= 11:
			break
		var p := Vector2(r.randf_range(-1400, 1400), r.randf_range(-1400, 1400))
		var rad := r.randf_range(13.0, 23.0)
		if maxf(absf(p.x), absf(p.y)) < CORE + 50.0 or _road_far(p) < rad + 16.0 or town_near(p, rad + 22.0) or ponds.any(func(q): return q[0].distance_to(p) < 260.0):
			continue
		ponds.append([p, rad])

## Roughly how far to the nearest road, up to a hundred metres or so.
static func _road_far(p: Vector2) -> float:
	var x := clampf((p.x + HALF) / COARSE, 0.0, _dn - 1.001)
	var z := clampf((p.y + HALF) / COARSE, 0.0, _dn - 1.001)
	var ix := int(x)
	var iz := int(z)
	var i := iz * _dn + ix
	return lerpf(lerpf(_dist[i], _dist[i + 1], x - ix), lerpf(_dist[i + _dn], _dist[i + _dn + 1], x - ix), z - iz)

## Exactly how far to the middle of a road, when one is close. 99 when none is.
static func road_dist(p: Vector2) -> float:
	var best := 99.0
	for s in _near.get(Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK)), []):
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1])))
	return best

static func segments(c: Vector2i) -> Array:
	return _near.get(c, [])

static func town_near(p: Vector2, margin: float) -> bool:
	for t in towns:
		var d: Vector2 = (p - t.at).abs() - t.half
		if d.x < margin and d.y < margin:
			return true
	return false

static func in_core(x: float, z: float) -> bool:
	return absf(x) <= CORE and absf(z) <= CORE

static func inside(p: Vector3, margin := 0.0) -> bool:
	return absf(p.x) < HALF - margin and absf(p.z) < HALF - margin

## How high the ground is. 0 on the plains, along the roads and in the towns,
## so that is where you can build and dig; below 0 in a billabong.
static func height(x: float, z: float) -> float:
	if seed_ < 0 or absf(x) < CORE + 20.0 and absf(z) < CORE + 20.0:
		return 0.0
	var p := Vector2(x, z)
	var flat := smoothstep(CORE + 20.0, CORE + 120.0, maxf(absf(x), absf(z)))
	for w in ponds:
		var d: float = p.distance_to(w[0])
		if d < w[1]:
			return -1.7 * smoothstep(w[1], w[1] * 0.35, d)
		flat = minf(flat, smoothstep(w[1] + 8.0, w[1] + 60.0, d))
	flat = minf(flat, smoothstep(20.0, 84.0, _road_far(p)))
	if flat <= 0.0:
		return 0.0
	for t in towns:
		var d: Vector2 = (p - t.at).abs() - t.half
		flat = minf(flat, smoothstep(10.0, 76.0, maxf(d.x, d.y)))
	if flat <= 0.0:
		return 0.0
	var h := 0.0
	var a := _roll.get_noise_2d(x, z)
	h += smoothstep(0.10, 0.55, a) * 34.0
	# flat-topped red mesas with steep sides
	var m := _mesa.get_noise_2d(x, z)
	h += smoothstep(0.34, 0.41, m) * (15.0 + 9.0 * _rough.get_noise_2d(x * 0.1, z * 0.1))
	h += smoothstep(0.47, 0.52, m) * 11.0
	# the edge of the world is a wall of ranges
	var rim := maxf(absf(x), absf(z)) - (HALF - 190.0)
	if rim > 0.0:
		h += smoothstep(0.0, 170.0, rim) * (62.0 + 30.0 * a) 
	h += _rough.get_noise_2d(x, z) * minf(h * 0.28, 5.0)
	h *= flat
	return h - 0.5 if h > 0.5 else 0.0

static func normal(x: float, z: float) -> Vector3:
	return Vector3(height(x - 2, z) - height(x + 2, z), 4.0, height(x, z - 2) - height(x, z + 2)).normalized()

## The billabong somebody is standing in, as [middle, radius], or [].
static func pond_at(p: Vector3, margin := 0.0) -> Array:
	for w in ponds:
		if Vector2(p.x, p.z).distance_to(w[0]) < w[1] + margin:
			return w
	return []

static func town_at(p: Vector3, margin := 0.0) -> Dictionary:
	for t in towns:
		var d: Vector2 = (Vector2(p.x, p.z) - t.at).abs() - t.half
		if d.x < margin and d.y < margin:
			return t
	return {}

static func chunk_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))

static func chunk_seed(c: Vector2i) -> int:
	return seed_ * 92821 + (c.x + 500) * 7919 + (c.y + 500) * 104729

## What grows and stands in a chunk: [{kind, pos, yaw, look, size}]. The order never changes.
static func growth(c: Vector2i) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = chunk_seed(c)
	var out := []
	var o := Vector2(c) * CHUNK
	var taken := PackedVector2Array()
	var mid := o + Vector2.ONE * CHUNK / 2
	var thick := clampf(0.5 + wood.get_noise_2d(mid.x, mid.y) * 1.3, 0.05, 1.0)
	var spot := func(gap: float, steep: float) -> Vector3:
		for k in 5:
			var p := o + Vector2(r.randf() * CHUNK, r.randf() * CHUNK)
			if in_core(p.x, p.y) or maxf(absf(p.x), absf(p.y)) > HALF - 30.0 or road_dist(p) < 4.5 + gap or town_near(p, 1.0) or pond_at(Vector3(p.x, 0, p.y), 1.5):
				continue
			var ok := true
			for q in taken:
				if q.distance_to(p) < gap * 1.5:
					ok = false
					break
			if not ok or normal(p.x, p.y).y < steep:
				continue
			taken.append(p)
			return Vector3(p.x, height(p.x, p.y), p.y)
		return Vector3.INF
	for i in int(3 + thick * 17.0):
		var p: Vector3 = spot.call(2.6, 0.86)
		var yaw := r.randf() * TAU
		var look := r.randi() % 3
		if p.is_finite():
			out.append({"kind": "tree", "pos": p, "yaw": yaw, "look": look})
	for i in 2:                 # along a road, now and then, somebody who didn't make it
		var s := segments(c)
		var roll := r.randf()
		var side := -1.0 if r.randf() < 0.5 else 1.0
		var yaw := r.randf() * TAU
		if s and roll < 0.13:
			var q: Array = s[r.randi() % s.size()]
			var m: Vector2 = (q[0] + q[1]) / 2 + (q[1] - q[0]).normalized().orthogonal() * side * 3.4
			if Rect2(o, Vector2.ONE * CHUNK).has_point(m) and not in_core(m.x, m.y) and not town_near(m, 6.0):
				out.append({"kind": "wreck", "pos": Vector3(m.x, 0, m.y), "yaw": yaw, "look": r.randi() % 4})
	for i in 1 + r.randi() % 3:
		var p: Vector3 = spot.call(2.0, 0.9)
		if p.is_finite() and r.randf() < 0.4:
			out.append({"kind": "berries", "pos": p, "yaw": r.randf() * TAU, "look": 0})
	for i in r.randi() % 6:
		var p: Vector3 = spot.call(2.0, 0.8)
		var size := r.randf_range(0.8, 1.7)
		if p.is_finite():
			out.append({"kind": "mound", "pos": p, "yaw": r.randf() * TAU, "look": r.randi() % 3, "size": size})
	for i in 2 + r.randi() % 7:
		var p: Vector3 = spot.call(2.5, 0.5)
		var size := r.randf_range(0.7, 2.6)
		if p.is_finite():
			out.append({"kind": "boulder", "pos": p, "yaw": r.randf() * TAU, "look": r.randi() % 3, "size": size})
	return out

## What stands about waiting for a driver: [kind, pos, yaw, goes already, fuel].
## The ute by the servo is always first.
static func rides() -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_ * 31 + 5
	var out := [["ute", Ute.PARKED, Ute.PARKED_YAW, false, 30.0], ["pushbike", Vector3(-4.6, 0.05, 6.1), 1.9, true, 0.0]]
	var add := func(kind: String, p: Vector2, yaw: float) -> void:
		var goes := r.randf() < 0.4
		var fuel := r.randf_range(8.0, 45.0)
		out.append([kind, Vector3(p.x, 0.05, p.y), yaw + r.randf_range(-0.06, 0.06), goes or kind == "pushbike", 0.0 if kind == "pushbike" else fuel])
	for t in towns:
		var c: Vector2 = t.at
		match t.kind:
			"town":
				var two: Array = [["wagon", "dirtbike"], ["fourby", "pushbike"], ["wagon", "quad"]][int(t.i) % 3]
				for k in 2:
					var s := 1.0 if k else -1.0
					add.call(two[k], c + Vector2(t.half.x * r.randf_range(0.25, 0.8) * s, 2.75 * s), PI / 2 * s)
			"station":
				add.call("tractor", c + Vector2(2.4, 9.5), 0.5)
				add.call("quad", c + Vector2(-2.6, -9.0), -0.4)
			"roadhouse":
				add.call("fourby" if int(t.i) % 2 else "dirtbike", c + Vector2(-2.6, 9.0), 0.3)
			"camp":
				add.call("dirtbike", c + Vector2(-3.0, 1.0), 2.4)
	return out
