class_name Hose
extends MeshInstance3D
## A thick rubber hose that hangs, swings in the wind, and gets shoved about
## when somebody walks into it. Fixed at both ends, or hanging loose from one.

const JOINTS := 14
const SIDES := 8
var a := Vector3.ZERO
var b := Vector3.ZERO
var slack := 1.35
var fat := 0.026
var colour := Color("141414")
var tip: Node3D               # what hangs on the loose end, when there is one
var heavy := 0.0              # how far the tip reaches below it
var _look := Vector3.DOWN
var _p := PackedVector3Array()
var _old := PackedVector3Array()
var _mesh := ImmediateMesh.new()
var _owed := 0.0
var _world: World

static func create(from: Vector3, to: Vector3) -> Hose:
	var h := Hose.new()
	h.a = from
	h.b = to
	return h

## Hangs straight down from one end with something on the other.
static func hang(from: Vector3, long: float, p_fat: float, p_colour: Color, p_tip: Node3D, reach: float) -> Hose:
	var h := Hose.create(from, from + Vector3.DOWN * long)
	h.slack = 1.0
	h.fat = p_fat
	h.colour = p_colour
	h.tip = p_tip
	h.heavy = reach
	return h

func _ready() -> void:
	if tip:
		add_child(tip)
	mesh = _mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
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
	if _world == null:
		var up: Node = get_parent()
		while up and not up is World:
			up = up.get_parent()
		_world = up
	var world := _world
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
	for i in range(1, JOINTS + (1 if tip else 0)):
		var now := _p[i]
		_p[i] += (now - _old[i]) * 0.985 + (Vector3(0, -9.8, 0) + wind) * dt * dt
		_old[i] = now
		for q in people:
			var off := Vector3(_p[i].x - q.x, 0, _p[i].z - q.z)
			if off.length() < 0.36 and _p[i].y < q.y + 1.8:
				_p[i] += off.normalized() * (0.36 - off.length())
		_p[i].y = maxf(_p[i].y, fat + (heavy if i == JOINTS else 0.0))
	var rest := a.distance_to(b) * slack / JOINTS
	for k in 10:
		_p[0] = a
		if tip == null:
			_p[JOINTS] = b
		for i in JOINTS:
			var d := _p[i + 1] - _p[i]
			var fix := d * (1.0 - rest / maxf(d.length(), 0.0001))
			var share := 0.5 if not (tip and i == JOINTS - 1) else 0.85      # the weight on the end hardly gives
			_p[i] += fix * share
			_p[i + 1] -= fix * (1.0 - share)
		# rubber doesn't like sharp bends
		for i in range(1, JOINTS):
			_p[i] = _p[i].lerp((_p[i - 1] + _p[i + 1]) * 0.5, 0.06)
	_p[0] = a
	if tip == null:
		_p[JOINTS] = b
	else:                                       # the tip swings a little behind the hose
		_look = _look.lerp((_p[JOINTS] - _p[JOINTS - 2]).normalized(), minf(1.0, dt * 9.0)).normalized()
		var side := _look.cross(Vector3.BACK).normalized()
		tip.transform = Transform3D(Basis(side, -_look, side.cross(-_look)), _p[JOINTS])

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
