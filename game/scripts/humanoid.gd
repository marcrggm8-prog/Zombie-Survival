class_name Humanoid
extends Node3D
## A jointed low-poly person. Used for zombies and for other players.

const SKIN_Z := [Color("8f9a86"), Color("7f8f86"), Color("9a9c8c"), Color("85917a")]
const SKIN_H := [Color("d9a583"), Color("b97f58"), Color("e6bd9c"), Color("8a5a3c")]
const SHIRTS := [Color("5b6e80"), Color("7d3f36"), Color("5f6b45"), Color("8d8265"), Color("4f4a5e"), Color("a08a4a"), Color("3f5a5a"), Color("7a7a78")]
const PANTS := [Color("39424f"), Color("4a4036"), Color("2f3230"), Color("5a5244")]
const HAIR := [Color("2a211b"), Color("4a3524"), Color("6b6257"), Color("8a6b3f"), Color("1c1c1e")]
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

static func create(is_zombie: bool, p_kind: String, p_variant: int) -> Humanoid:
	var h := Humanoid.new()
	h.zombie = is_zombie
	h.kind = p_kind
	h.variant = p_variant
	h._build()
	return h

func _parts() -> Dictionary:
	var key := "%s%s%d" % [zombie, kind, variant]
	if cache.has(key):
		return cache[key]
	var r := RandomNumberGenerator.new()
	r.seed = 77 + variant * 31 + kind.hash() % 1000
	var skin: Color = SKIN_Z[r.randi() % 4] if zombie else SKIN_H[variant % 4]
	var shirt: Color = SHIRTS[r.randi() % 8] if zombie else [Color("c8662e"), Color("2f78b3"), Color("4f9a4a"), Color("b8a03a")][variant % 4]
	var pants: Color = PANTS[r.randi() % 4]
	var hair: Color = HAIR[r.randi() % 5]
	var wound := Color("5a2623")
	var bulk := 1.0
	if kind == "brute":
		bulk = 1.45
		shirt = Color("c77a2a")   # hi-vis worker
	elif kind == "runner":
		bulk = 0.88
		shirt = Color("93a0a5")
	elif kind == "screamer":
		bulk = 0.8
		shirt = Color("c9c6b8")
		skin = Color("b4b8ac")
		hair = Color("23211f")
	var I := Transform3D.IDENTITY
	var d := {}
	var b := LP.new(variant + 1)
	b.mat = LP.CLOTH
	b.loft(I, [[-0.10, 0.12 * bulk, 0.095 * bulk], [0.0, 0.165 * bulk, 0.115 * bulk], [0.10, 0.155 * bulk, 0.11 * bulk]], 8, pants)
	b.box(Vector3(0, 0.09, 0), Vector3(0.32 * bulk, 0.035, 0.235 * bulk), Color("2a221c"))
	b.loft(I, [[0.10, 0.165 * bulk, 0.115 * bulk], [0.24, 0.155 * bulk, 0.112 * bulk], [0.40, 0.195 * bulk, 0.135 * bulk, 0.0, -0.01],
		[0.50, 0.215 * bulk, 0.12 * bulk], [0.565, 0.13 * bulk, 0.08 * bulk], [0.585, 0.07, 0.065]], 8, shirt, 0.5)
	b.mat = LP.SKIN
	b.loft(I, [[0.56, 0.06, 0.06], [0.68, 0.052, 0.056, 0.0, -0.01]], 6, skin)
	if kind == "brute":
		for y in [0.22, 0.38]:
			b.mat = LP.CLOTH
			b.box(Vector3(0, y, 0), Vector3(0.42 * bulk * 0.98, 0.035, 0.27 * bulk * 1.02), Color("d8d8b0"))
	if zombie:
		# torn cloth and a couple of old stains, kept mild
		b.mat = LP.SKIN
		b.box(Vector3(0.06 * bulk, 0.33, -0.127 * bulk), Vector3(0.09, 0.12, 0.02), skin.darkened(0.25), Basis(Vector3.BACK, 0.4))
		b.mat = LP.CLOTH
		b.box(Vector3(-0.07 * bulk, 0.22, -0.112 * bulk), Vector3(0.08, 0.06, 0.02), wound, Basis(Vector3.BACK, -0.3))
	else:
		b.mat = LP.CLOTH
		b.box(Vector3(0, 0.34, 0.17), Vector3(0.27, 0.36, 0.14), Color("4a4f3a"))
		b.box(Vector3(0, 0.27, 0.255), Vector3(0.18, 0.16, 0.05), Color("3d4230"))
		for x in [-0.12, 0.12]:
			b.mat = LP.CLOTH
			b.box(Vector3(x, 0.40, -0.13), Vector3(0.035, 0.26, 0.02), Color("3d4230"))
	d.torso = b.mesh()

	b = LP.new(variant + 9)
	b.mat = LP.CLOTH
	b.loft(I, [[0.0, 0.045, 0.05, 0.0, -0.02], [0.03, 0.062, 0.078, 0.0, -0.03], [0.09, 0.076, 0.098, 0.0, -0.012], [0.16, 0.086, 0.106],
		[0.225, 0.08, 0.098], [0.27, 0.05, 0.062]], 8, skin, 0.5)
	b.loft(Transform3D(Basis(), Vector3(0, 0, 0.014)), [[0.15, 0.09, 0.103], [0.2, 0.093, 0.108], [0.255, 0.075, 0.088], [0.292, 0.038, 0.05]], 8, hair, 0.5)
	if kind == "screamer":
		b.mat = LP.CLOTH
		b.loft(Transform3D(Basis(), Vector3(0, 0, 0.055)), [[-0.18, 0.05, 0.02], [0.0, 0.1, 0.05], [0.2, 0.095, 0.06]], 6, hair)
	b.mat = LP.SKIN
	b.box(Vector3(0, 0.105, -0.117), Vector3(0.024, 0.045, 0.03), skin.darkened(0.08))
	for s in [-1.0, 1.0]:
		b.mat = LP.CLOTH
		b.box(Vector3(0.036 * s, 0.138, -0.098), Vector3(0.042, 0.03, 0.02), Color("23201f") if zombie else Color("f0ece4"))
		if not zombie:
			b.mat = LP.CLOTH
			b.box(Vector3(0.036 * s, 0.138, -0.107), Vector3(0.016, 0.02, 0.01), Color("2b2320"))
		b.box(Vector3(0.036 * s, 0.163, -0.102), Vector3(0.05, 0.012, 0.022), hair, Basis(Vector3.BACK, -0.25 * s if zombie else 0.0))
		b.mat = LP.SKIN
		b.box(Vector3(0.087 * s, 0.125, 0.0), Vector3(0.016, 0.05, 0.034), skin.darkened(0.1))
	if zombie:
		var open := 0.055 if kind == "screamer" else 0.026
		b.mat = LP.CLOTH
		b.box(Vector3(0.0, 0.052, -0.104), Vector3(0.056, open, 0.018), Color("2a1414"))
		b.box(Vector3(0.0, 0.052 + open * 0.4, -0.112), Vector3(0.042, 0.008, 0.008), Color("c9c2a4"))
		b.box(Vector3(0.062, 0.1, -0.075), Vector3(0.02, 0.05, 0.04), wound, Basis(Vector3.UP, -0.6))
	else:
		b.mat = LP.SKIN
		b.box(Vector3(0.0, 0.058, -0.106), Vector3(0.045, 0.01, 0.012), skin.darkened(0.35))
		b.mat = LP.CLOTH
		b.loft(Transform3D(Basis(), Vector3(0, 0.0, 0.005)), [[0.195, 0.1, 0.118], [0.25, 0.09, 0.104], [0.3, 0.05, 0.06]], 8, shirt.darkened(0.3), 0.5)
		b.box(Vector3(0, 0.2, -0.14), Vector3(0.13, 0.014, 0.09), shirt.darkened(0.4))
	d.head = b.mesh()

	for s in 2:
		var bare := zombie and s == variant % 2
		b = LP.new(variant + 20 + s)
		b.mat = LP.CLOTH
		b.loft(I, [[-0.29, 0.042 * bulk, 0.045 * bulk], [-0.12, 0.052 * bulk, 0.056 * bulk], [0.0, 0.066 * bulk, 0.07 * bulk], [0.05, 0.035, 0.04]], 6, shirt)
		d["arm%d" % s] = b.mesh()
		b = LP.new(variant + 30 + s)
		b.mat = LP.CLOTH
		b.loft(I, [[-0.25, 0.028 * bulk, 0.032 * bulk], [-0.08, 0.042 * bulk, 0.044 * bulk], [0.02, 0.04 * bulk, 0.042 * bulk]], 6, skin if bare or kind == "runner" else shirt.darkened(0.06))
		b.mat = LP.SKIN
		b.box(Vector3(0, -0.285, 0), Vector3(0.04, 0.085, 0.08) * minf(bulk, 1.25), skin)
		for f in 4:
			b.mat = LP.SKIN
			b.box(Vector3(0.0, -0.355, -0.03 + f * 0.02), Vector3(0.018, 0.075 - absf(f - 1.5) * 0.01, 0.015), skin.darkened(0.06), Basis(Vector3.BACK, 0.25 if zombie else 0.5))
		b.box(Vector3(0.005, -0.30, -0.05), Vector3(0.018, 0.05, 0.018), skin.darkened(0.06), Basis(Vector3.RIGHT, 0.6))
		d["fore%d" % s] = b.mesh()
		b = LP.new(variant + 40 + s)
		b.mat = LP.CLOTH
		b.loft(I, [[-0.43, 0.052 * bulk, 0.058 * bulk], [-0.2, 0.07 * bulk, 0.078 * bulk], [0.04, 0.082 * bulk, 0.09 * bulk]], 7, pants)
		d["leg%d" % s] = b.mesh()
		b = LP.new(variant + 50 + s)
		var torn := zombie and s != variant % 2
		b.mat = LP.SKIN
		b.loft(I, [[-0.40, 0.036 * bulk, 0.042 * bulk], [-0.14, 0.052 * bulk, 0.062 * bulk, 0.0, 0.01], [0.02, 0.05 * bulk, 0.056 * bulk]], 6, skin.darkened(0.1) if torn else pants)
		if torn:
			b.mat = LP.CLOTH
			b.loft(I, [[-0.14, 0.066 * bulk, 0.074 * bulk], [0.02, 0.054 * bulk, 0.06 * bulk]], 6, pants)
		b.box(Vector3(0, -0.445, -0.045), Vector3(0.085, 0.07, 0.24), Color("2b2521"))
		b.box(Vector3(0, -0.475, -0.045), Vector3(0.09, 0.02, 0.25), Color("171412"))
		d["shin%d" % s] = b.mesh()
	cache[key] = d
	return d

func _mi(m: Mesh, parent: Node3D, pos: Vector3) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	parent.add_child(mi)
	return mi

func _build() -> void:
	var d := _parts()
	var bulk := 1.4 if kind == "brute" else 1.0
	hips = Node3D.new()
	hips.position.y = 0.91
	add_child(hips)
	torso = _mi(d.torso, hips, Vector3.ZERO)
	head = _mi(d.head, torso, Vector3(0, 0.655, -0.01))
	for s in 2:
		var sx := -1.0 if s == 0 else 1.0
		arms.append(_mi(d["arm%d" % s], torso, Vector3(0.235 * sx * bulk, 0.49, 0)))
		fore.append(_mi(d["fore%d" % s], arms[s], Vector3(0, -0.28, 0)))
		legs.append(_mi(d["leg%d" % s], hips, Vector3(0.09 * sx * bulk, -0.02, 0)))
		shins.append(_mi(d["shin%d" % s], legs[s], Vector3(0, -0.42, 0)))
	if zombie:
		var glow_col := Color("ffcf6b") if kind != "screamer" else Color("bfe6ff")
		if kind == "brute":
			glow_col = Color("ff7a4a")
		for s in [-1.0, 1.0]:
			var e := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.018, 0.013, 0.008)
			e.mesh = bm
			e.material_override = LP.glow(glow_col, 1.6)
			e.position = Vector3(0.036 * s, 0.137, -0.109)
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			head.add_child(e)

func swing() -> void:
	attack_t = 1.0

## speed in m/s; pitch only matters for players
func animate(delta: float, speed: float, chasing := false, pitch := 0.0, crouch := false) -> void:
	phase += delta * (2.2 + speed * (2.1 if speed < 3.0 else 1.7)) if speed > 0.15 else delta * 1.2
	attack_t = maxf(0.0, attack_t - delta * 2.4)
	var moving := clampf(speed / 1.5, 0.0, 1.0)
	var run := clampf((speed - 2.6) / 2.0, 0.0, 1.0)
	var s := sin(phase)
	for i in 2:
		var ph := phase + (0.0 if i == 0 else PI)
		var swing_amt := lerpf(0.42, 0.85, run) * moving
		if zombie and kind == "walker" and i == variant % 2:
			swing_amt *= 0.45     # drags one leg
		legs[i].rotation.x = sin(ph) * swing_amt + (0.75 if crouch else 0.0)
		shins[i].rotation.x = -maxf(0.0, cos(ph)) * lerpf(0.5, 1.3, run) * moving - 0.06 - (1.3 if crouch else 0.0)
	hips.position.y = (0.91 if not crouch else 0.68) + absf(cos(phase)) * 0.025 * moving
	var strike := sin(attack_t * PI) * 1.1
	if zombie:
		var reach := 1.25 if chasing else 0.35
		if kind == "runner":
			reach = 0.9 if chasing else 0.2
		elif kind == "brute":
			reach = 0.6 if chasing else 0.2
		torso.rotation = Vector3(-0.16 - 0.22 * run + (0.12 if kind == "brute" else 0.0) - strike * 0.2, s * 0.09 * moving, s * 0.06)
		head.rotation = Vector3(0.12, sin(phase * 0.37 + variant) * 0.25, 0.22 * sin(variant * 2.1) + s * 0.05)
		for i in 2:
			var ph2 := phase + (PI if i == 0 else 0.0)
			var off := 0.18 * sin(variant * 1.7 + i * 2.3)
			arms[i].rotation = Vector3(reach + off + sin(ph2) * lerpf(0.1, 0.7, run) * moving + strike, 0, (0.12 if i == 1 else -0.12))
			fore[i].rotation.x = 0.35 + 0.25 * run + off - strike * 0.3
	else:
		torso.rotation = Vector3(-0.1 * run - (0.35 if crouch else 0.0) + pitch * 0.3, 0, 0)
		head.rotation.x = pitch * 0.6
		arms[1].rotation = Vector3(1.25 + pitch * 0.7 + strike * 0.8, 0.0, -0.1)
		fore[1].rotation.x = 0.3
		arms[0].rotation = Vector3(1.1 + pitch * 0.7, 0.0, 0.45)
		fore[0].rotation.x = 0.45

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
	var a := -PI / 2 if forward else PI / 2
	t.tween_property(self, "rotation:x", a, 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_property(self, "position:y", 0.16, 0.55)
	for i in 2:
		t.parallel().tween_property(arms[i], "rotation:x", 2.4 if forward else 0.5, 0.5)
