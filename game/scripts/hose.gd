class_name Hose
extends MeshInstance3D
## A thick rubber hose that hangs, swings in the wind, and gets shoved about
## when somebody walks into it. Both ends are fixed.

const JOINTS := 14
const SIDES := 8
var a := Vector3.ZERO
var b := Vector3.ZERO
var slack := 1.35
var fat := 0.026
var _p := PackedVector3Array()
var _old := PackedVector3Array()
var _mesh := ImmediateMesh.new()
var _owed := 0.0

static func create(from: Vector3, to: Vector3) -> Hose:
	var h := Hose.new()
	h.a = from
	h.b = to
	return h

func _ready() -> void:
	mesh = _mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("141414")
	m.roughness = 0.55
	material_override = m
	for i in JOINTS + 1:
		_p.append(a.lerp(b, float(i) / JOINTS))
	_old = _p.duplicate()
	for i in 90:
		_step(1.0 / 45.0, Vector3.ZERO, [])
	_draw()

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(to_global(a)) > 28.0:
		return
	var world := get_parent().get_parent() as World
	var people := []
	var wind := Vector3.ZERO
	if world:
		for g in [world.players, world.zombies]:
			for k in g:
				var at := to_local(g[k].global_position)
				if at.distance_to(a) < 4.0:
					people.append(at)
		if world.weather:
			var t := Time.get_ticks_msec() * 0.001
			wind = Vector3(SkyRig.WIND.x, 0, SkyRig.WIND.y) * (0.5 + 0.5 * sin(t * 1.3)) * (0.6 + world.weather.rain * 1.8)
	_owed = minf(_owed + delta, 0.08)
	while _owed > 1.0 / 60.0:
		_owed -= 1.0 / 60.0
		_step(1.0 / 60.0, wind, people)
	_draw()

func _step(dt: float, wind: Vector3, people: Array) -> void:
	for i in range(1, JOINTS):
		var now := _p[i]
		_p[i] += (now - _old[i]) * 0.985 + (Vector3(0, -9.8, 0) + wind) * dt * dt
		_old[i] = now
		for q in people:
			var off := Vector3(_p[i].x - q.x, 0, _p[i].z - q.z)
			if off.length() < 0.36 and _p[i].y < q.y + 1.8:
				_p[i] += off.normalized() * (0.36 - off.length())
		_p[i].y = maxf(_p[i].y, fat)
	var rest := a.distance_to(b) * slack / JOINTS
	for k in 10:
		_p[0] = a
		_p[JOINTS] = b
		for i in JOINTS:
			var d := _p[i + 1] - _p[i]
			var fix := d * (0.5 * (1.0 - rest / maxf(d.length(), 0.0001)))
			_p[i] += fix
			_p[i + 1] -= fix
		# rubber doesn't like sharp bends
		for i in range(1, JOINTS):
			_p[i] = _p[i].lerp((_p[i - 1] + _p[i + 1]) * 0.5, 0.06)
	_p[0] = a
	_p[JOINTS] = b

func _draw() -> void:
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var last_n := Vector3.RIGHT
	var rings := []
	for i in JOINTS + 1:
		var d := (_p[mini(i + 1, JOINTS)] - _p[maxi(i - 1, 0)]).normalized()
		var n := (last_n - d * last_n.dot(d)).normalized()
		last_n = n
		var ring := []
		for s in SIDES + 1:
			var dir := n.rotated(d, -TAU * s / SIDES)
			ring.append([dir, _p[i] + dir * fat])
		rings.append(ring)
	for i in JOINTS:
		for s in SIDES + 1:
			for r in [rings[i][s], rings[i + 1][s]]:
				_mesh.surface_set_normal(r[0])
				_mesh.surface_add_vertex(r[1])
	_mesh.surface_end()
