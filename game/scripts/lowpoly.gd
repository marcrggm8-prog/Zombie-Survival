class_name LP
extends RefCounted
## Tiny mesh builder: flat-shaded, vertex-coloured shapes made in code.
## Set `mat` before drawing to say what a shape is made of. The number travels
## in the colour's alpha, and shaders/surface.gdshader knows how each one shines.

enum {PAINT, WOOD, METAL, CAR, ASPHALT, CLOTH, DIRT, BARK, GLASS, SKIN, RUBBER, LEAF, CONCRETE, TIN, RUST, LAMP,
	BRICK, TILES, PAPER, CARPET, HAIR, GORE, EYE, LEATHER, CHECKS, STRIPES, DENIM, ROADPAINT, ENAMEL, PLASTIC}
var bevel := 0.0            # above 0, every box gets its edges shaved
static var _mat: ShaderMaterial
static var _hand_mat: ShaderMaterial
static var _glow := {}
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var mat := PAINT
var jitter := 0.05
var cuts := PackedInt32Array()      # where each shape ends, so a thing can come apart
var rng := RandomNumberGenerator.new()

func _init(seed_value := 1) -> void:
	rng.seed = seed_value

static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/surface.gdshader")
		_mat.set_shader_parameter("surfaces", preload("res://art/surfaces.png"))
		_mat.set_shader_parameter("noise_tex", preload("res://art/noise.png"))
	return _mat

## For what you hold: the same look, but it never pokes through a wall.
static func hand_material() -> ShaderMaterial:
	if _hand_mat == null:
		_hand_mat = material().duplicate()
		_hand_mat.shader = preload("res://shaders/surface_in_hand.gdshader")
	return _hand_mat

static func glow(col: Color, energy := 3.0) -> StandardMaterial3D:
	var key := "%s%.1f" % [col.to_html(), energy]
	if not _glow.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = energy
		_glow[key] = m
	return _glow[key]

func tri(a: Vector3, b: Vector3, d: Vector3, col: Color, along := Vector3.ZERO) -> void:
	var nn := (d - a).cross(b - a).normalized()
	var k := 1.0 + rng.randf_range(-jitter, jitter)
	var cc := Color(col.r * k, col.g * k, col.b * k, mat / 31.0)
	# texture runs along `along` (the grain of a board), or level if not given
	var s := along
	if s == Vector3.ZERO:
		s = Vector3.UP.cross(nn) if absf(nn.y) < 0.9 else Vector3.RIGHT
	s = (s - nn * s.dot(nn)).normalized()
	var t := nn.cross(s)
	for p in [a, b, d]:
		v.append(p)
		n.append(nn)
		c.append(cc)
		uv.append(Vector2(p.dot(s), p.dot(t)))

func _cut() -> void:
	if cuts.is_empty() or cuts[-1] != v.size():
		cuts.append(v.size())

func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color, along := Vector3.ZERO) -> void:
	var s := rng.state
	tri(a, b, d, col, along)
	rng.state = s
	tri(a, d, e, col, along)

func quad_out(a: Vector3, b: Vector3, d: Vector3, e: Vector3, centre: Vector3, col: Color, along := Vector3.ZERO) -> void:
	if (d - a).cross(b - a).dot((a + d) * 0.5 - centre) < 0.0:
		quad(a, e, d, b, col, along)
	else:
		quad(a, b, d, e, col, along)

const FACES := [[0, 1, 3, 2, 2], [4, 5, 7, 6, 2], [0, 2, 6, 4, 0], [1, 3, 7, 5, 0], [0, 1, 5, 4, 1], [2, 3, 7, 6, 1]]
func box(centre: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY) -> void:
	if bevel > 0.0:
		slab(centre, size, col, bevel, basis)
		return
	var h := size * 0.5
	var p := []
	for i in 8:
		p.append(centre + basis * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	for f in FACES:
		# grain follows the longest side of each face
		var g := -1
		for ax in 3:
			if ax != f[4] and (g < 0 or size[ax] > size[g]):
				g = ax
		quad_out(p[f[0]], p[f[1]], p[f[2]], p[f[3]], centre, col, basis[g])
	_cut()

## A box with its edges shaved off, so they catch the light.
func slab(centre: Vector3, size: Vector3, col: Color, edge := 0.01, basis := Basis.IDENTITY) -> void:
	var ax := size.max_axis_index()
	var ux := (ax + 1) % 3
	var vx := (ax + 2) % 3
	var h := size * 0.5
	var e := minf(edge, minf(h[ux], h[vx]) * 0.8)
	var rings := []
	for r in [[-h[ax], e], [-h[ax] + e, 0.0], [h[ax] - e, 0.0], [h[ax], e]]:
		var a: float = h[ux] - r[1]
		var b: float = h[vx] - r[1]
		var ring := []
		for q in [[a, -b + e], [a, b - e], [a - e, b], [-a + e, b], [-a, b - e], [-a, -b + e], [-a + e, -b], [a - e, -b]]:
			var p := Vector3.ZERO
			p[ax] = r[0]
			p[ux] = q[0]
			p[vx] = q[1]
			ring.append(centre + basis * p)
		rings.append(ring)
	var worn := col.lightened(0.10)
	for j in 3:
		for i in 8:
			var k := (i + 1) % 8
			quad_out(rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i], centre, col if j == 1 and i % 2 == 0 else worn, basis[ax])
	for ring in [rings[0], rings[3]]:
		var mid: Vector3 = (ring[0] + ring[4]) * 0.5
		for i in 8:
			var a: Vector3 = ring[i]
			var b: Vector3 = ring[(i + 1) % 8]
			if (b - mid).cross(a - mid).dot(mid - centre) > 0.0:
				tri(mid, a, b, col, basis[ux])
			else:
				tri(mid, b, a, col, basis[ux])
	_cut()

## rings: arrays of [y, radius_x, radius_z, offset_x, offset_z]
func loft(t: Transform3D, rings: Array, sides: int, col: Color, twist := 0.0) -> void:
	var pts := []
	for r in rings:
		var ring := PackedVector3Array()
		var ox: float = r[3] if r.size() > 3 else 0.0
		var oz: float = r[4] if r.size() > 4 else 0.0
		for i in sides:
			var a := TAU * (i + twist) / sides
			ring.append(t * Vector3(cos(a) * r[1] + ox, r[0], sin(a) * r[2] + oz))
		pts.append(ring)
	for j in rings.size() - 1:
		var lo: PackedVector3Array = pts[j]
		var hi: PackedVector3Array = pts[j + 1]
		for i in sides:
			var k := (i + 1) % sides
			quad(lo[k], hi[k], hi[i], lo[i], col, t.basis.y)
	for cap in 2:
		var ring2: PackedVector3Array = pts[0] if cap == 0 else pts[-1]
		var mid := Vector3.ZERO
		for q in ring2:
			mid += q
		mid /= sides
		for i in sides:
			var k := (i + 1) % sides
			if cap == 0:
				tri(mid, ring2[k], ring2[i], col)
			else:
				tri(mid, ring2[i], ring2[k], col)
	_cut()

func cyl(from: Vector3, to: Vector3, r1: float, r2: float, sides: int, col: Color) -> void:
	var up := (to - from).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	var b := Basis(side, up, side.cross(up))
	loft(Transform3D(b, from), [[0.0, r1, r1], [from.distance_to(to), r2, r2]], sides, col)

func blob(centre: Vector3, r: Vector3, col: Color, sides := 7) -> void:
	var a := rng.randf()
	var k := func() -> float: return rng.randf_range(0.85, 1.15)
	loft(Transform3D(Basis(), centre), [
		[-r.y, r.x * 0.35, r.z * 0.35], [-r.y * 0.45, r.x * 0.9 * k.call(), r.z * 0.9 * k.call()],
		[r.y * 0.15, r.x * k.call(), r.z * k.call()], [r.y * 0.7, r.x * 0.65 * k.call(), r.z * 0.65 * k.call()],
		[r.y, r.x * 0.2, r.z * 0.2]], sides, col, a)

## A smooth-shaded skin over a grid of points. rows: rings of points, all the same length.
## cols: matching colours. skip(row, column) -> true marks a point as part of a hole. The way out is worked out for you.
func sheet(rows: Array, cols: Array, closed := true, skip := Callable(), uv_scale := 1.0) -> void:
	var h := rows.size()
	var w: int = rows[0].size()
	var norms := []
	var uvs := []
	var turn := 0.0
	var mid := Vector3.ZERO
	for r in rows:
		mid += r[0] + r[w / 2]
	mid /= h * 2.0
	var up := 0.0
	for j in h:
		var here: PackedVector3Array = rows[j]
		var lo: PackedVector3Array = rows[maxi(j - 1, 0)]
		var hi: PackedVector3Array = rows[mini(j + 1, h - 1)]
		var nr := PackedVector3Array()
		var ur := PackedVector2Array()
		var ring := Vector3.ZERO
		for q in here:
			ring += q
		ring /= w
		if j > 0:
			up += lo[0].distance_to(here[0])
		var along := 0.0
		for i in w:
			var a := here[(i + w - 1) % w] if closed or i > 0 else here[0]
			var b := here[(i + 1) % w] if closed or i < w - 1 else here[w - 1]
			var nn := (hi[i] - lo[i]).cross(b - a)
			if nn.length_squared() < 1e-14:
				nn = here[i] - mid
			nn = nn.normalized()
			nr.append(nn)
			turn += nn.dot(here[i] - (ring if closed else mid))
			ur.append(Vector2(along, up) * uv_scale)
			along += here[i].distance_to(here[(i + 1) % w])
		ur.append(Vector2(along, up) * uv_scale)
		norms.append(nr)
		uvs.append(ur)
	var side := signf(turn) if turn != 0.0 else 1.0
	var alpha := mat / 31.0
	for j in h - 1:
		for i in (w if closed else w - 1):
			var k := (i + 1) % w
			var gone := [false, false, false, false]
			if skip.is_valid():
				gone = [skip.call(j, i), skip.call(j, k), skip.call(j + 1, i), skip.call(j + 1, k)]
			for tr in ([[0, 1, 3], [0, 3, 2]] if side > 0.0 else [[0, 3, 1], [0, 2, 3]]):
				if int(gone[tr[0]]) + int(gone[tr[1]]) + int(gone[tr[2]]) > 1:
					continue          # mostly hole: dropping single triangles leaves ragged edges
				for q in tr:
					var jj: int = j + q / 2
					var ii: int = k if q % 2 else i
					v.append(rows[jj][ii])
					n.append(norms[jj][ii] * side)
					var cc: Color = cols[jj][ii]
					cc.a = alpha
					c.append(cc)
					var t2: Vector2 = uvs[jj][i + q % 2]
					uv.append(Vector2(t2.y, t2.x) if mat == WOOD or mat == BARK else t2)      # grain runs along the tube

## A smooth tube. rings as for loft, but curved between them. tint(point, up 0-1, angle) -> Color is optional,
## and so is push(point, up, angle) -> Vector3, for bumps and creases.
func tube(t: Transform3D, rings: Array, sides: int, steps: int, col: Color, tint := Callable(), push := Callable(), skip := Callable()) -> void:
	var rows := []
	var cols := []
	var last := rings.size() - 1
	for j in steps + 1:
		var f := float(j) / steps * last
		var k := mini(int(f), last - 1)
		var r := []
		for q in 5:
			var at := func(i: int) -> float:
				var g: Array = rings[clampi(i, 0, last)]
				return g[q] if g.size() > q else 0.0
			r.append(cubic_interpolate(at.call(k), at.call(k + 1), at.call(k - 1), at.call(k + 2), f - k))
		var row := PackedVector3Array()
		var cr := PackedColorArray()
		for i in sides:
			var a := TAU * i / sides
			var p := Vector3(cos(a) * r[1] + r[3], r[0], sin(a) * r[2] + r[4])
			if push.is_valid():
				p = push.call(p, float(j) / steps, a)
			cr.append(tint.call(p, float(j) / steps, a) if tint.is_valid() else col)
			row.append(t * p)
		rows.append(row)
		cols.append(cr)
	sheet(rows, cols, true, skip)
	_cut()

## A smooth ball or egg.
func ball(centre: Vector3, r: Vector3, col: Color, sides := 12, steps := 8, basis := Basis.IDENTITY) -> void:
	var rows := []
	var cols := []
	for j in steps + 1:
		var b := PI * j / steps - PI / 2
		var row := PackedVector3Array()
		var cr := PackedColorArray()
		for i in sides:
			var a := TAU * i / sides
			row.append(centre + basis * (Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b)) * r))
			cr.append(col)
		rows.append(row)
		cols.append(cr)
	sheet(rows, cols)
	_cut()

## A smooth round bar between two points.
func rod(from: Vector3, to: Vector3, r1: float, r2: float, col: Color, sides := 10) -> void:
	var up := (to - from).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	var other := side.cross(up)
	var rows := []
	var cols := []
	var e := [[from, 0.0], [from, r1], [from, r1], [to, r2], [to, r2], [to, 0.0]]
	for q in e:
		var row := PackedVector3Array()
		var cr := PackedColorArray()
		for i in sides:
			var a := TAU * i / sides
			row.append(q[0] + (side * cos(a) + other * sin(a)) * q[1])
			cr.append(col)
		rows.append(row)
		cols.append(cr)
	sheet([rows[2], rows[3]], [cols[2], cols[3]])
	for k in [[rows[1], from, -up], [rows[4], to, up]]:
		for i in sides:
			var a: Vector3 = k[0][i]
			var b: Vector3 = k[0][(i + 1) % sides]
			if (b - k[1]).cross(a - k[1]).dot(k[2]) > 0.0:
				tri(k[1], a, b, col)
			else:
				tri(k[1], b, a, col)
	_cut()

func mesh() -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	if v.size() > 0:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, material())
	return m

## The same, plus simpler versions that Godot swaps in by itself further away.
## Safe on a helper thread; call get_mesh() on the result from the main one.
func mesh_with_lods() -> ImporterMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.index()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, material())
	im.generate_lods(60.0, 25.0, [])
	return im

func node() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh()
	return mi
