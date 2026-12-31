class_name Hazard
extends Node3D
## A patch of burning fuel or stinging goo. The host works out who it hurts.

var world: Node
var kind := "fire"
var radius := 2.4
var life := 7.0
var by := 0                  # who threw it
var _tick := 0.0
var _parts: Array[GPUParticles3D] = []
var _light: OmniLight3D
var _pool: MeshInstance3D
var _flames: Array[MeshInstance3D] = []

func setup(p_world: Node, p_kind: String, pos: Vector3, r: float, secs: float, p_by: int) -> void:
	world = p_world
	kind = p_kind
	radius = r
	life = secs
	by = p_by
	position = pos
	var fire := kind == "fire"
	var lp := LP.new(int(pos.x * 7.0 + pos.z * 3.0) & 1023)
	lp.mat = LP.DIRT if fire else LP.EYE
	for i in 11:
		var a := lp.rng.randf() * TAU
		var q := sqrt(lp.rng.randf()) * r * 0.8
		var s := lp.rng.randf_range(0.25, 0.5) * r * (1.0 - q / r * 0.5)
		lp.ball(Vector3(cos(a) * q, -0.01, sin(a) * q), Vector3(s, 0.035, s * 0.85), Color("17120f") if fire else Color("6f8f2c").lerp(Color("a3b545"), lp.rng.randf()), 12, 6)
	_pool = lp.node()
	add_child(_pool)
	if not Gfx.screen:
		return
	_light = OmniLight3D.new()
	_light.light_color = Color("ff9440") if fire else Color("b6e04a")
	_light.omni_range = r * (3.4 if fire else 2.0)
	_light.position.y = 0.7
	_light.light_energy = 2.6 if fire else 0.6
	_light.shadow_enabled = false
	add_child(_light)
	if fire:
		var f := Dressing._puffs(40, 0.7, 0.5, true)
		var pm: ParticleProcessMaterial = f.process_material
		_spread(pm, r * 0.8)
		pm.initial_velocity_min = 1.0
		pm.initial_velocity_max = 2.2
		pm.color_ramp = Dressing._fade([[0.0, Color(1.0, 0.75, 0.30, 0.0)], [0.15, Color(1.0, 0.62, 0.20, 0.75)], [0.5, Color(1.0, 0.30, 0.06, 0.5)], [1.0, Color(0.5, 0.05, 0.0, 0.0)]])
		pm.scale_curve = Dressing._grow(1.0, 0.25)
		_add(f)
		# tongues of flame that lick up and down
		for i in 14:
			var a := i * 2.4
			var at := Vector3(cos(a), 0, sin(a)) * sqrt(i / 14.0) * r * 0.82
			var tall := lp.rng.randf_range(0.45, 0.95) * (1.15 - at.length() / r * 0.6)
			var fl := LP.new(i)
			var lean := Vector3(lp.rng.randf_range(-0.12, 0.12), 0, lp.rng.randf_range(-0.12, 0.12))
			fl.cyl(Vector3.ZERO, Vector3(0, tall * 0.35, 0) + lean * 0.3, 0.10, 0.15, 6, Color.WHITE)
			fl.cyl(Vector3(0, tall * 0.35, 0) + lean * 0.3, Vector3(0, tall, 0) + lean, 0.15, 0.005, 6, Color.WHITE)
			var m := MeshInstance3D.new()
			m.mesh = fl.mesh()
			m.material_override = LP.glow([Color("ff7a1e"), Color("ff9a35"), Color("ffc255")][i % 3], 2.6)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.position = at
			add_child(m)
			_flames.append(m)
	var s := Dressing._puffs(16, 2.4, 1.3 if fire else 0.9, false)
	var sm: ParticleProcessMaterial = s.process_material
	_spread(sm, r * 0.7)
	sm.initial_velocity_min = 0.7 if fire else 0.12
	sm.initial_velocity_max = 1.4 if fire else 0.35
	sm.color_ramp = Dressing._fade([[0.0, Color(0.08, 0.07, 0.06, 0.0)], [0.25, Color(0.10, 0.09, 0.08, 0.4)], [1.0, Color(0.2, 0.2, 0.2, 0.0)]] if fire else [[0.0, Color(0.45, 0.6, 0.15, 0.0)], [0.25, Color(0.5, 0.62, 0.18, 0.28)], [1.0, Color(0.5, 0.6, 0.25, 0.0)]])
	sm.scale_curve = Dressing._grow(0.5, 1.7)
	_add(s)

func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	var k := clampf(life * 0.8, 0.0, 1.0)
	for i in _flames.size():
		_flames[i].scale = Vector3(1.0, 0.75 + 0.35 * sin(t * (9.0 + i % 4) + i * 1.7) + 0.15 * sin(t * 23.0 + i), 1.0) * maxf(0.001, k)
		_flames[i].rotation = Vector3(0.12 * sin(t * 7.0 + i), i, 0.12 * cos(t * 6.0 + i * 2.0))

func _spread(pm: ParticleProcessMaterial, r: float) -> void:
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(r * 0.75, 0.05, r * 0.75)
	pm.spread = 14.0

func _add(g: GPUParticles3D) -> void:
	g.preprocess = 0.0
	g.position.y = 0.15
	add_child(g)
	_parts.append(g)

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		if life > -1.2:
			for p in _parts:
				p.emitting = false
			if _light:
				_light.light_energy *= 0.85
			_pool.scale = Vector3(1, maxf(0.02, _pool.scale.y - delta), 1)
		else:
			queue_free()
		return
	if _light and kind == "fire":
		_light.light_energy = 2.4 + randf() * 0.8
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		if world.is_host():
			world.hazard_tick(self)

func covers(p: Vector3) -> bool:
	return absf(p.y - global_position.y) < 1.6 and Vector2(p.x - global_position.x, p.z - global_position.z).length() < radius
