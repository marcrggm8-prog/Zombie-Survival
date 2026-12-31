class_name SupplyDrop
extends StaticBody3D
## A crate on a parachute, with orange smoke so you can find it.

const FALL := 14.0
var did := 0
var land := Vector3.ZERO
var _t := 0.0
var _chute: Node3D
var _smoke: GPUParticles3D

func setup(id: int, pos: Vector3, age: float) -> void:
	did = id
	land = pos
	_t = age
	collision_layer = 16
	collision_mask = 0
	set_meta("drop", id)
	BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 0.6, 0), Vector3(1.6, 1.2, 1.6))
	var lp := LP.new(12)
	var olive := Color("5c6243")
	lp.mat = LP.WOOD
	lp.slab(Vector3(0, 0.62, 0), Vector3(1.4, 1.05, 1.4), olive, 0.02)
	for s in [-1.0, 1.0]:
		lp.slab(Vector3(0.68 * s, 0.62, 0), Vector3(0.10, 1.12, 1.46), olive.darkened(0.25), 0.02)
		lp.slab(Vector3(0, 0.06, 0.5 * s), Vector3(1.5, 0.12, 0.16), Color("8d7550"), 0.01)
	lp.mat = LP.CLOTH
	for s in [-0.35, 0.35]:
		lp.box(Vector3(s, 0.63, 0), Vector3(0.07, 1.09, 1.44), Color("c9b98a"))
	lp.mat = LP.PAINT
	lp.box(Vector3(0, 0.75, 0.705), Vector3(0.12, 0.4, 0.01), Color("d9d3b8")); lp.box(Vector3(0, 0.75, 0.706), Vector3(0.4, 0.12, 0.01), Color("d9d3b8"))
	add_child(lp.node())
	_chute = Node3D.new()
	add_child(_chute)
	var c := LP.new(3)
	c.mat = LP.CLOTH
	const N := 16
	for i in N:
		var a0 := TAU * i / N
		var a1 := TAU * (i + 1) / N
		var col := Color("d8743a") if i % 2 else Color("e6dfca")
		for j in 5:
			var r0 := 3.2 * cos(j / 5.0 * PI / 2)
			var r1 := 3.2 * cos((j + 1) / 5.0 * PI / 2)
			var y0 := 6.0 + 1.9 * sin(j / 5.0 * PI / 2)
			var y1 := 6.0 + 1.9 * sin((j + 1) / 5.0 * PI / 2)
			var q := [Vector3(cos(a0) * r0, y0, sin(a0) * r0), Vector3(cos(a1) * r0, y0, sin(a1) * r0), Vector3(cos(a1) * r1, y1, sin(a1) * r1), Vector3(cos(a0) * r1, y1, sin(a0) * r1)]
			c.quad(q[0], q[1], q[2], q[3], col)
			c.quad(q[3], q[2], q[1], q[0], col.darkened(0.2))
		if i % 2 == 0:
			c.mat = LP.RUBBER
			c.cyl(Vector3(cos(a0) * 3.2, 6.0, sin(a0) * 3.2), Vector3(cos(a0) * 0.6, 1.2, sin(a0) * 0.6), 0.012, 0.012, 3, Color("cfc8b2"))
			c.mat = LP.CLOTH
	_chute.add_child(c.node())
	if Gfx.screen:
		_smoke = Dressing._puffs(40, 9.0, 3.2, false)
		var pm: ParticleProcessMaterial = _smoke.process_material
		pm.spread = 7.0
		pm.initial_velocity_min = 2.4
		pm.initial_velocity_max = 3.4
		pm.gravity = Vector3(0.22, 0.02, 0.1)
		pm.color_ramp = Dressing._fade([[0.0, Color(0.85, 0.32, 0.05, 0.0)], [0.08, Color(0.85, 0.34, 0.06, 0.7)], [0.6, Color(0.75, 0.40, 0.16, 0.35)], [1.0, Color(0.6, 0.45, 0.3, 0.0)]])
		pm.scale_curve = Dressing._grow(0.2, 1.8)
		_smoke.preprocess = 0.0
		_smoke.position = Vector3(0.9, 0.2, 0.9)
		_smoke.visibility_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 50, 40))
		_smoke.emitting = false
		add_child(_smoke)
	_place()

func landed() -> bool:
	return _t >= FALL

func _place() -> void:
	var k := clampf(_t / FALL, 0.0, 1.0)
	position = land + Vector3(sin(_t * 0.8) * 1.5 * (1.0 - k), 62.0 * (1.0 - k), 0)
	rotation.z = sin(_t * 1.3) * 0.12 * (1.0 - k)
	rotation.y = land.x

func _process(delta: float) -> void:
	_t += delta
	if _t < FALL + 0.1:
		_place()
		return
	if _smoke and not _smoke.emitting:
		_smoke.emitting = true
		Game.play_at(get_parent(), "thud", land + Vector3.UP, 4.0, 60.0, 0.6)
		get_parent().dust(land + Vector3(0, 0.3, 0), 2.6)
	# the parachute settles on the ground beside it
	var s := clampf((_t - FALL) / 2.5, 0.0, 1.0)
	_chute.rotation.x = s * 1.45
	_chute.scale = Vector3(1, 1.0 - s * 0.15, 1.0 - s * 0.75)
	if s >= 1.0:
		set_process(false)
