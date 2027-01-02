class_name Marks
extends Node3D
## What a fight leaves behind: bullet holes, splats, spent shells, scorched
## ground, and the flash and smoke of it. Only for show.

const MOST := [0, 90, 260]
const HOLE := 0.0
const SPLAT := 1.0
const SCORCH := 2.0
var _mm: MultiMesh
var _next := 0
var _spent: Array[RigidBody3D] = []
var _shell := {}
var _noise: Texture2D = preload("res://art/noise.png")

func _ready() -> void:
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/marks.gdshader")
	m.set_shader_parameter("noise_tex", _noise)
	q.material = m
	_mm.mesh = q
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -250, Vector3.ONE * 500)
	add_child(mi)
	Gfx.changed.connect(_apply)
	_apply()

func _apply() -> void:
	var n: int = MOST[Gfx.v.marks]
	if _mm.instance_count != n:
		_mm.instance_count = n
		for i in n:
			_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))
		_next = 0

func put(kind: float, at: Vector3, normal: Vector3, size: float) -> void:
	if not Gfx.screen or _mm.instance_count == 0 or normal.length() < 0.5:
		return
	var up := Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT
	var b := Basis.looking_at(-normal, up) * Basis(Vector3.BACK, randf() * TAU)
	_mm.set_instance_transform(_next, Transform3D(b.scaled_local(Vector3.ONE * size), at + normal * randf_range(0.006, 0.010)))
	var now: float = Time.get_ticks_msec() * 0.0
	var rig := (get_parent() as World).weather
	if rig:
		now = rig._time
	_mm.set_instance_custom_data(_next, Color(kind, randf(), now, 0))
	_next = (_next + 1) % _mm.instance_count

## Burnt ground that stays. list: [[where, how wide], ...]
static func burns(list: Array, what := SCORCH) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.orientation = PlaneMesh.FACE_Y
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/marks.gdshader")
	m.set_shader_parameter("noise_tex", preload("res://art/noise.png"))
	q.material = m
	mm.mesh = q
	mm.instance_count = list.size()
	for i in list.size():
		var turn: float = list[i][0].x * 7.3 + i
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(list[i][1], 1, list[i][1])), list[i][0]))
		mm.set_instance_custom_data(i, Color(what, fposmod(turn * 0.37, 1.0), 1.0e6, 0))      # made in the far future, so it never fades
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 120.0
	return mi

## Something broke: whatever was stuck to it goes too.
func wipe(at: Vector3, r: float) -> void:
	for i in _mm.instance_count:
		if _mm.get_instance_transform(i).origin.distance_to(at) < r:
			_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))

func splat(at: Vector3, size: float) -> void:
	if not Game.show_blood or not Gfx.screen:
		return
	var h: Dictionary = (get_parent() as World)._ray(at, at + Vector3.DOWN * 3.0, 1 | 8)
	if h and h.normal.y > 0.7:
		put(SPLAT, h.position, h.normal, size)

# === guns ================================================================

## A star of burning gas, a lick of smoke, and the light of it.
func muzzle(from: Vector3, dir: Vector3, wpn: String) -> void:
	if not Gfx.screen or dir.length() < 0.5:
		return
	var big: float = {"pistol": 0.16, "shotgun": 0.34, "rifle": 0.30, "nailgun": 0.05}.get(wpn, 0.16)
	var lp := LP.new(randi())
	var b := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
	lp.cyl(Vector3.ZERO, b * Vector3(0, 0, -big * 1.5), big * 0.16, 0.002, 6, Color.WHITE)
	for i in 5:
		var a := TAU * i / 5.0 + randf() * 0.7
		lp.cyl(Vector3.ZERO, b * Vector3(cos(a) * big * 0.55, sin(a) * big * 0.55, -big * 0.45), big * 0.07, 0.001, 4, Color.WHITE)
	var f := MeshInstance3D.new()
	f.mesh = lp.mesh()
	f.material_override = LP.glow(Color("ffcf7a"), 7.0)
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(f)
	f.global_position = from
	get_tree().create_timer(0.045).timeout.connect(f.queue_free)
	if Gfx.v.air > 0 and wpn != "nailgun":
		_smoke(from + dir * big, big * 0.9, dir * 1.3, 0.55, 5, 0.16)

static var _smoke_mat: StandardMaterial3D
func _smoke(at: Vector3, size: float, push: Vector3, life: float, n: int, thick: float, dark := 0.62) -> void:
	if _smoke_mat == null:
		_smoke_mat = StandardMaterial3D.new()
		_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_smoke_mat.vertex_color_use_as_albedo = true
		_smoke_mat.proximity_fade_enabled = true
		_smoke_mat.proximity_fade_distance = 0.4
		_smoke_mat.albedo_texture = Dressing.puff_texture()
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	q.material = _smoke_mat
	p.mesh = q
	p.amount = n
	p.one_shot = true
	p.explosiveness = 0.9
	p.lifetime = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size * 0.25
	p.direction = push.normalized() if push.length() > 0.01 else Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = push.length() * 0.4
	p.initial_velocity_max = push.length()
	p.gravity = Vector3(0.1, 0.5, 0.05)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.angle_max = 360.0
	var c := Curve.new()
	c.add_point(Vector2(0, 0.5))
	c.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = c
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.2
	var ramp := Gradient.new()
	ramp.set_color(0, Color(dark, dark, dark * 0.97, thick))
	ramp.set_color(1, Color(dark, dark, dark * 0.97, 0.0))
	p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)

## An empty case spins out to the right and tinkles on the floor.
func shell(wpn: String, at: Transform3D) -> void:
	if not Gfx.screen or Gfx.v.marks == 0 or not wpn in ["pistol", "shotgun", "rifle"]:
		return
	if not _shell.has(wpn):
		var lp := LP.new(3)
		lp.jitter = 0.0
		var r: float = {"pistol": 0.0055, "shotgun": 0.0105, "rifle": 0.0062}[wpn]
		var long: float = {"pistol": 0.021, "shotgun": 0.062, "rifle": 0.055}[wpn]
		lp.mat = LP.METAL
		var brass := Color("c9a14a")
		lp.rod(Vector3(0, 0, -long / 2), Vector3(0, 0, -long / 2 + 0.003), r * 1.14, r * 1.14, brass, 10)
		if wpn == "shotgun":
			lp.rod(Vector3(0, 0, -long / 2 + 0.003), Vector3(0, 0, -long * 0.18), r * 1.03, r * 1.03, brass, 10)
			lp.mat = LP.PLASTIC
			lp.rod(Vector3(0, 0, -long * 0.18), Vector3(0, 0, long / 2), r, r, Color("a3271e"), 10)
		else:
			lp.rod(Vector3(0, 0, -long / 2 + 0.003), Vector3(0, 0, long / 2), r, r * 0.96, brass, 10)
			lp.rod(Vector3(0, 0, long / 2), Vector3(0, 0, long / 2 + 0.0005), r * 0.8, r * 0.8, Color("1a1712"), 8)
		_shell[wpn] = lp.mesh()
	while _spent.size() >= MOST[Gfx.v.marks] / 4:
		_spent.pop_front().queue_free()
	var b := RigidBody3D.new()
	b.collision_layer = 0
	b.collision_mask = 1 | 8
	b.mass = 0.05
	b.continuous_cd = true
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.014, 0.014, 0.04)
	cs.shape = bs
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = _shell[wpn]
	mi.visibility_range_end = 14.0
	b.add_child(mi)
	add_child(b)
	b.global_transform = at.orthonormalized()
	b.linear_velocity = at.basis.orthonormalized() * Vector3(randf_range(1.4, 2.2), randf_range(1.3, 2.1), randf_range(-0.2, 0.5))
	b.angular_velocity = Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))
	_spent.append(b)
	get_tree().create_timer(40.0).timeout.connect(func():
		if is_instance_valid(b) and b in _spent:
			_spent.erase(b)
			b.queue_free())

static var _card: QuadMesh
## A flame `wide` and `tall` metres, standing on its own origin.
static func flame(wide: float, tall: float, luck := randf(), power := 1.0) -> MeshInstance3D:
	if _card == null:
		_card = QuadMesh.new()
		_card.center_offset = Vector3(0, 0.5, 0)
		_card.subdivide_depth = 4
		_card.custom_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 1.2, 2))
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/flame.gdshader")
	m.set_shader_parameter("noise_tex", preload("res://art/noise.png"))
	m.set_shader_parameter("luck", luck)
	m.set_shader_parameter("power", power)
	var mi := MeshInstance3D.new()
	mi.mesh = _card
	mi.material_override = m
	mi.scale = Vector3(wide, tall, wide)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

# === bigger things =======================================================

func splash(at: Vector3) -> void:
	(get_parent() as World).burst(at, Color("b9c9c4"), 12, 2.4)

func fireball(at: Vector3, r: float) -> void:
	var h: Dictionary = (get_parent() as World)._ray(at + Vector3.UP * 0.3, at + Vector3.DOWN * 3.0, 1 | 8)
	if h:
		put(SCORCH, h.position, h.normal, r * 1.25)
	if not Gfx.screen:
		return
	var l := OmniLight3D.new()
	l.light_color = Color("ffb060")
	l.light_energy = 16.0
	l.omni_range = r * 5.0
	l.shadow_enabled = true
	add_child(l)
	l.global_position = at + Vector3.UP * 1.0
	var t := l.create_tween()
	t.tween_property(l, "light_energy", 0.0, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_callback(l.queue_free)
	var sphere := SphereMesh.new()
	sphere.radial_segments = 40
	sphere.rings = 22
	for i in 5:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/fireball.gdshader")
		m.set_shader_parameter("noise_tex", _noise)
		m.set_shader_parameter("luck", randf() * 5.0)
		var mi := MeshInstance3D.new()
		mi.mesh = sphere
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var off := Vector3(randf_range(-0.3, 0.3), randf_range(0.0, 0.4), randf_range(-0.3, 0.3)) * r if i else Vector3.UP * 0.2 * r
		mi.global_position = at + off * 0.4
		mi.scale = Vector3.ONE * r * 0.25
		var life := randf_range(0.8, 1.25)
		var big := r * (0.85 if i == 0 else randf_range(0.45, 0.7))
		var q := mi.create_tween().set_parallel()
		q.tween_property(mi, "scale", Vector3.ONE * big, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUINT)
		q.tween_property(mi, "global_position", at + off + Vector3.UP * r * 0.45, life).set_ease(Tween.EASE_OUT)
		q.tween_method(func(v: float): m.set_shader_parameter("age", v), 0.0, 1.0, life)
		q.chain().tween_callback(mi.queue_free)
	# sparks flung out, then a column of soot
	(get_parent() as World).burst(at + Vector3.UP * 0.4, Color("ffb45a"), 40, r * 2.6, true)
	if Gfx.v.air > 0:
		_smoke(at + Vector3.UP * r * 0.3, r * 0.75, Vector3.UP * 2.6, 4.5, 16, 0.55, 0.09)

## The bolt that is stuck where you shot it. Walk up and it's yours again.
func bolt(at: Vector3, dir: Vector3) -> void:
	var lp := LP.new(6)
	WeaponArt.draw_bolt(lp, Vector3.ZERO)
	var n := StuckBolt.new()
	n.add_child(lp.node())
	add_child(n)
	n.global_position = at - dir * 0.30
	if absf(dir.y) < 0.98:
		n.look_at(at, Vector3.UP)

class StuckBolt extends Node3D:
	var _left := 120.0
	func _process(delta: float) -> void:
		_left -= delta
		var w := get_parent().get_parent() as World
		if w and w.me and w.me.alive() and (w.me.global_position + Vector3.UP * 0.9).distance_to(global_position) < 1.9 and _left < 119.0:
			w.me.add("bolts", 1)
			w.hud.toast("+1 bolt")
			Game.play("pickup", -10.0)
			queue_free()
		elif _left < 0.0:
			queue_free()
