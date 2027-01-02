class_name Humanoid
extends Node3D
## A jointed low-poly person. Used for zombies and for other players.

const LOOKS := {"walker": 12, "runner": 3, "brute": 2, "screamer": 1, "crawler": 3, "spitter": 2, "bloater": 2, "riot": 1, "human": 4}
static var cache := {}

var hips: Node3D
var torso: Node3D
var head: Node3D
var arms: Array[Node3D] = []
var fore: Array[Node3D] = []
var legs: Array[Node3D] = []
var shins: Array[Node3D] = []
var zombie := true
var kind := "walker"
var phase := 0.0
var attack_t := 0.0
var variant := 0
var held: Node3D
var hat: MeshInstance3D        # a riot helmet, which can be shot off
var sitting := false
var driving := false            # both hands on the wheel or the bars
var stretch := Vector3.ONE     # how tall and how wide this one is
var drowse := 0.0              # nodding off on its feet
var _gait := {"step": 1.0, "drag": -1, "lean": 0.0, "roll": 0.0, "reach": 0.0, "arm": -1, "twitch": 0.0, "pace": 1.0}
var _mix := 0
var _half := Vector3.ONE

static func create(is_zombie: bool, p_kind: String, p_variant: int, mix := 0) -> Humanoid:
	var h := Humanoid.new()
	h.zombie = is_zombie
	h.kind = p_kind
	h.variant = p_variant
	h._mix = mix
	h._build()
	return h

func _parts() -> Dictionary:
	var looks := LOOKS.get(kind, 4) as int
	var key := "%s%s%d" % [zombie, kind, variant % looks]
	if not cache.has(key):
		_keep(key, BodyArt.parts(zombie, kind, variant % looks))
	return cache[key]

## Sculpt everyone now, so nobody has to be made in the middle of a fight.
static func prepare() -> void:
	var jobs := []
	for k in LOOKS:
		for i in LOOKS[k]:
			if not cache.has("%s%s%d" % [k != "human", k, i]):
				jobs.append([k != "human", k, i, null])
	if jobs.is_empty():
		return
	LP.material()                       # made once here, before the helpers all want it
	var work := WorkerThreadPool.add_group_task(func(i: int) -> void: jobs[i][3] = BodyArt.parts(jobs[i][0], jobs[i][1], jobs[i][2]), jobs.size())
	WorkerThreadPool.wait_for_group_task_completion(work)
	for j in jobs:
		_keep("%s%s%d" % [j[0], j[1], j[2]], j[3])

static func _keep(key: String, d: Dictionary) -> void:
	for k in d:
		if d[k] is ImporterMesh:
			d[k] = d[k].get_mesh()
	cache[key] = d

func _mi(m: Mesh, parent: Node3D, pos: Vector3) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	parent.add_child(mi)
	return mi

## Head of one, legs of another, one arm of a third: with the outfits we have that makes thousands.
func _shuffle(d: Dictionary) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = _mix * 7 + 3
	var looks := LOOKS.get(kind, 4) as int
	var out := d.duplicate()
	if looks > 2 and kind != "crawler":
		var pick := func() -> Dictionary:
			variant = r.randi() % looks
			return _parts()
		var was := variant
		var a: Dictionary = pick.call()
		out.head = a.head
		if r.randf() < 0.75:
			var b: Dictionary = pick.call()
			for k in ["leg0", "leg1", "shin0", "shin1"]:
				out[k] = b[k]
		if r.randf() < 0.2:                # a borrowed boot, or none
			out["shin%d" % (r.randi() % 2)] = pick.call()["shin0"]
		variant = was
	var tall := r.randf_range(0.93, 1.07)
	var wide := r.randf_range(0.90, 1.12)
	if kind in ["brute", "bloater"]:
		wide = r.randf_range(0.97, 1.08)
	stretch = Vector3(tall * wide, tall, tall * wide)
	_half = Vector3.ONE * r.randf_range(0.94, 1.09)
	_gait = {"step": r.randf_range(0.8, 1.2), "drag": [-1, -1, 0, 1][r.randi() % 4], "lean": r.randf_range(-0.16, 0.14), "roll": r.randf_range(-0.14, 0.14),
		"reach": r.randf_range(-0.35, 0.3), "arm": [-1, -1, -1, 0, 1][r.randi() % 5], "twitch": maxf(0.0, r.randf_range(-0.5, 0.6)), "pace": r.randf_range(0.85, 1.18)}
	return out

func _build() -> void:
	var d := _parts()
	if _mix and zombie:
		d = _shuffle(d)
	var bulk: float = 1.4 if kind in ["brute", "bloater"] else lerpf(1.0, d.outfit.bulk, 0.7)
	hips = Node3D.new()
	hips.position.y = 0.91
	add_child(hips)
	torso = _mi(d.torso, hips, Vector3.ZERO)
	head = _mi(d.head, torso, Vector3(0, 0.605, -0.012))
	head.scale = _half
	for s in 2:
		var sx := -1.0 if s == 0 else 1.0
		arms.append(_mi(d["arm%d" % s], torso, Vector3(0.202 * sx * bulk, 0.492, 0)))
		fore.append(_mi(d["fore%d" % s], arms[s], Vector3(0, -0.28, 0)))
		legs.append(_mi(d["leg%d" % s], hips, Vector3(0.09 * sx * bulk, -0.02, 0)))
		shins.append(_mi(d["shin%d" % s], legs[s], Vector3(0, -0.42, 0)))
	if d.has("helmet"):
		hat = _mi(d.helmet, head, Vector3.ZERO)
	if zombie:
		var glow_col := Color("ffcf6b") if kind != "screamer" else Color("bfe6ff")
		if kind == "spitter":
			glow_col = Color("c6f25a")
		if kind == "brute":
			glow_col = Color("ff7a4a")
		for s in [-1.0, 1.0]:
			var e := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.0052
			sm.height = 0.0104
			sm.radial_segments = 8
			sm.rings = 4
			e.mesh = sm
			e.material_override = LP.glow(glow_col, 1.6)
			e.position = Vector3(0.0305 * s, 0.136, -0.0815)
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			head.add_child(e)

## A sickly light from inside, or flames that don't seem to bother it.
func shine(col: Color, flames: bool) -> void:
	if not Gfx.screen:
		return
	var l := OmniLight3D.new()
	l.light_color = col
	l.omni_range = 4.0
	l.light_energy = 0.45
	l.distance_fade_enabled = true
	l.distance_fade_begin = 40.0
	l.position = Vector3(0, 0.35, -0.25)
	torso.add_child(l)
	if flames:
		for i in 3:
			var f := Marks.flame(0.30, 0.55 + 0.12 * i, i * 0.37)
			f.position = [Vector3(0.14, 0.42, 0.02), Vector3(-0.16, 0.30, 0.04), Vector3(0.0, 0.55, 0.08)][i]
			torso.add_child(f)
	else:
		for s in 5:
			var e := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.016 + 0.006 * (s % 3)
			sm.height = sm.radius * 1.3
			e.mesh = sm
			e.material_override = LP.glow(col, 1.8)
			e.position = Vector3([-0.10, 0.07, 0.02, -0.04, 0.12][s], 0.16 + s * 0.075, -0.125 + 0.012 * absf(s - 2))
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			torso.add_child(e)

func swing() -> void:
	attack_t = 1.0

## speed in m/s; pitch only matters for players
func animate(delta: float, speed: float, chasing := false, pitch := 0.0, crouch := false) -> void:
	phase += delta * _gait.pace * (2.2 + speed * (2.1 if speed < 3.0 else 1.7)) if speed > 0.15 else delta * 1.2
	attack_t = maxf(0.0, attack_t - delta * 2.4)
	if kind == "crawler":
		_crawl(speed, chasing)
		return
	var moving := clampf(speed / 1.5, 0.0, 1.0)
	var run := clampf((speed - 2.6) / 2.0, 0.0, 1.0)
	var s := sin(phase)
	for i in 2:
		var ph := phase + (0.0 if i == 0 else PI)
		var swing_amt := lerpf(0.42, 0.85, run) * moving
		swing_amt *= _gait.step
		if zombie and (i == _gait.drag or _mix == 0 and kind == "walker" and i == variant % 2):
			swing_amt *= 0.45     # drags one leg
		legs[i].rotation.x = sin(ph) * swing_amt + (0.75 if crouch else 0.0)
		shins[i].rotation.x = -maxf(0.0, cos(ph)) * lerpf(0.5, 1.3, run) * moving - 0.06 - (1.3 if crouch else 0.0)
	hips.position.y = (0.91 if not crouch else 0.68) + absf(cos(phase)) * 0.025 * moving
	var strike := sin(attack_t * PI) * 1.1
	if zombie:
		var reach := 1.25 if chasing else 0.35
		if kind == "runner":
			reach = 0.9 if chasing else 0.2
		elif kind in ["brute", "bloater"]:
			reach = 0.6 if chasing else 0.2
		elif kind == "spitter":
			reach = 0.35
		torso.rotation = Vector3(-0.16 - 0.22 * run + (0.12 if kind == "brute" else 0.0) - strike * 0.2, s * 0.09 * moving, s * 0.06)
		head.rotation = Vector3(0.12, sin(phase * 0.37 + variant) * 0.25, 0.22 * sin(variant * 2.1) + s * 0.05)
		torso.rotation += Vector3(-_gait.lean, 0, _gait.roll)
		head.rotation.z -= _gait.roll * 0.6
		if _gait.twitch > 0.0:
			var j := sin(phase * 3.1) * sin(phase * 7.7 + variant)
			if j > 0.72:
				head.rotation += Vector3(0.2, 0.5, 0.35) * _gait.twitch
		if drowse > 0.0:
			torso.rotation.x = -0.5 + sin(phase * 0.5) * 0.04
			head.rotation = Vector3(-0.55, 0, 0.2)
		for i in 2:
			var ph2 := phase + (PI if i == 0 else 0.0)
			var off := 0.18 * sin(variant * 1.7 + i * 2.3)
			if i == _gait.arm:                 # hangs there, no use any more
				arms[i].rotation = Vector3(0.12 + sin(ph2) * 0.35 * moving, 0, 0.08 if i == 1 else -0.08)
				fore[i].rotation.x = 0.10
				continue
			arms[i].rotation = Vector3(reach + _gait.reach * (0.6 if chasing else 1.0) + off + sin(ph2) * lerpf(0.1, 0.7, run) * moving + strike, 0, (0.12 if i == 1 else -0.12))
			fore[i].rotation.x = 0.35 + 0.25 * run + off - strike * 0.3
	else:
		torso.rotation = Vector3(-0.1 * run - (0.35 if crouch else 0.0) + pitch * 0.3, 0, 0)
		head.rotation.x = pitch * 0.6
		if sitting:
			for i in 2:
				legs[i].rotation.x = 1.45
				shins[i].rotation.x = -1.35
		arms[1].rotation = Vector3(1.25 + pitch * 0.7 + strike * 0.8, 0.0, -0.1)
		fore[1].rotation.x = 0.3
		arms[0].rotation = Vector3(1.1 + pitch * 0.7, 0.0, 0.45)
		fore[0].rotation.x = 0.45
		if driving:
			for i in 2:
				arms[i].rotation = Vector3(0.92, 0, 0.10 if i == 1 else -0.10)
				fore[i].rotation.x = 0.35
			if held:
				held.visible = false
		elif held:
			held.visible = true

## Flat on its belly, dragging itself along by the arms.
func _crawl(speed: float, chasing: bool) -> void:
	var moving := clampf(speed / 1.2, 0.0, 1.0)
	var strike := sin(attack_t * PI)
	hips.position.y = 0.19
	hips.rotation = Vector3(-1.42, sin(phase) * 0.10 * moving, 0)
	torso.rotation = Vector3(0.24 + strike * 0.2, 0, sin(phase) * 0.10 * moving)
	head.rotation = Vector3(0.95 + strike * 0.2, sin(phase * 0.4 + variant) * 0.3, 0.15 * sin(variant * 2.1))
	for i in 2:
		var ph := phase * 1.15 + (0.0 if i == 0 else PI)
		var pull := sin(ph) * moving
		arms[i].rotation = Vector3(2.45 + pull * 0.55 + strike * 0.4, 0, (0.35 if i == 1 else -0.35))
		fore[i].rotation.x = 0.35 + maxf(0.0, -pull) * 0.7 + (0.2 if chasing else 0.0)
		legs[i].rotation = Vector3(0.05 + sin(ph) * 0.06, 0, (0.12 if i == 1 else -0.12))
		shins[i].rotation.x = -0.05 - 0.12 * absf(sin(phase * 0.5 + i))

func hold(mesh_node: Node3D) -> void:
	if held:
		held.queue_free()
	held = mesh_node
	if held:
		fore[1].add_child(held)
		held.position = Vector3(0, -0.32, -0.02)
		held.rotation = Vector3(-PI / 2, 0, 0)

func set_downed(on: bool) -> void:
	rotation.x = PI / 2 if on else 0.0
	position.y = 0.2 if on else 0.0

func fall(forward: bool) -> void:
	var t := create_tween()
	if kind == "crawler":
		t.tween_property(torso, "rotation:x", -0.08, 0.3)
		t.parallel().tween_property(head, "rotation:x", 0.1, 0.4)
		return
	var a := -PI / 2 if forward else PI / 2
	t.tween_property(self, "rotation:x", a, 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_property(self, "position:y", 0.16, 0.55)
	for i in 2:
		t.parallel().tween_property(arms[i], "rotation:x", 2.4 if forward else 0.5, 0.5)
