class_name LP
extends RefCounted
## Tiny mesh builder: flat-shaded, vertex-coloured shapes made in code.
## Set `mat` before drawing to say what a shape is made of. The number travels
## in the colour's alpha, and shaders/surface.gdshader knows how each one shines.

enum {PAINT, WOOD, METAL, CAR, ASPHALT, CLOTH, DIRT, BARK, GLASS, SKIN, RUBBER, LEAF, CONCRETE, TIN, RUST, LAMP}
static var _mat: ShaderMaterial
static var _hand_mat: ShaderMaterial
static var _glow := {}
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var mat := PAINT
var jitter := 0.05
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
	var cc := Color(col.r * k, col.g * k, col.b * k, mat / 15.0)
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

func node() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh()
	return mi
