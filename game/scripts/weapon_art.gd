class_name WeaponArt
## Weapons and the hands that hold them. The barrel points along -Z, the grip is at the origin.

static func make(id: String) -> Node3D:
	var lp := LP.new(id.hash() % 999)
	lp.jitter = 0.02
	var root := Node3D.new()
	var muzzle := Vector3(0, 0.05, -0.3)
	match id:
		"hatchet":
			_hatchet(lp)
		"pistol":
			_pistol(lp)
			muzzle = Vector3(0, 0.068, -0.2)
		"shotgun":
			_shotgun(lp)
			muzzle = Vector3(0, 0.07, -0.74)
		"zapper":
			_zapper(lp, root)
			muzzle = Vector3(0, 0.05, -0.52)
	root.add_child(lp.node())
	var m := Marker3D.new()
	m.name = "Muzzle"
	m.position = muzzle
	root.add_child(m)
	return root

static func _hatchet(lp: LP) -> void:
	# handle: a gentle S, swelling at the grip
	lp.mat = LP.WOOD
	var wood := Color("8a5f38")
	lp.tube(Transform3D(), [[-0.17, 0.012, 0.018, 0, 0.018], [-0.155, 0.017, 0.027, 0, 0.016], [-0.10, 0.014, 0.020, 0, 0.004], [0.05, 0.0135, 0.019, 0, 0.002], [0.22, 0.013, 0.018, 0, 0.006], [0.36, 0.013, 0.021, 0, 0.0], [0.415, 0.012, 0.020, 0, 0.0]], 12, 20, wood,
		func(p: Vector3, _u: float, _a: float) -> Color: return wood.darkened(0.35 * smoothstep(0.08, -0.02, p.y)))
	# leather wrap
	lp.mat = LP.LEATHER
	for i in 11:
		var y := -0.115 + i * 0.0165
		lp.tube(Transform3D(Basis(Vector3.RIGHT, 0.22), Vector3(0, y, 0.004)), [[-0.008, 0.0150, 0.0215], [0.0, 0.0172, 0.0238], [0.008, 0.0150, 0.0215]], 12, 3, Color("3a2a1e").lightened(0.05 * (i % 2)))
	# head: poll, cheeks and a flared bit
	lp.mat = LP.METAL
	var steel := Color("5b6165")
	var edge := Color("cdd3d5")
	var sect := [[0.052, 0.034, 0.017], [0.030, 0.037, 0.0185], [0.0, 0.036, 0.021], [-0.030, 0.034, 0.0175], [-0.075, 0.042, 0.0105], [-0.115, 0.058, 0.0055], [-0.138, 0.070, 0.0004]]
	for i in sect.size() - 1:
		var a: Array = sect[i]
		var b: Array = sect[i + 1]
		var drop0 := 0.012 * smoothstep(-0.03, -0.138, a[0])
		var drop1 := 0.012 * smoothstep(-0.03, -0.138, b[0])
		var col := steel if i < 4 else (Color("868d90") if i == 4 else edge)
		var mid := Vector3(0, 0.362, (a[0] + b[0]) / 2)
		for s in [-1.0, 1.0]:
			lp.quad_out(Vector3(a[2] * s, 0.362 + a[1], a[0]), Vector3(b[2] * s, 0.362 + b[1], b[0]), Vector3(b[2] * s, 0.362 - b[1] - drop1, b[0]), Vector3(a[2] * s, 0.362 - a[1] - drop0, a[0]), mid, col, Vector3.UP)
			var y0: float = a[1] if s > 0.0 else -a[1] - drop0
			var y1: float = b[1] if s > 0.0 else -b[1] - drop1
			lp.quad_out(Vector3(-a[2], 0.362 + y0, a[0]), Vector3(a[2], 0.362 + y0, a[0]), Vector3(b[2], 0.362 + y1, b[0]), Vector3(-b[2], 0.362 + y1, b[0]), mid, col.darkened(0.12), Vector3.BACK)
	lp.box(Vector3(0, 0.362, 0.0515), Vector3(0.034, 0.068, 0.002), steel.lightened(0.08))
	lp.mat = LP.GORE
	for s in [-1.0, 1.0]:
		lp.tri(Vector3(0.0075 * s, 0.40, -0.10), Vector3(0.0022 * s, 0.35, -0.130), Vector3(0.0100 * s, 0.335, -0.085), Color("43120f"))
		lp.tri(Vector3(0.0022 * s, 0.35, -0.130), Vector3(0.0075 * s, 0.40, -0.10), Vector3(0.0100 * s, 0.335, -0.085), Color("43120f"))
	lp.mat = LP.RUST
	lp.box(Vector3(0, 0.413, 0.0), Vector3(0.008, 0.008, 0.026), Color("7d7f7f"))

static func _pistol(lp: LP) -> void:
	var dark := Color("2c2f32")
	var steel := Color("45494d")
	var poly := Color("222426")
	lp.mat = LP.METAL
	# slide
	lp.slab(Vector3(0, 0.069, -0.086), Vector3(0.029, 0.034, 0.212), steel, 0.005)
	for i in 6:
		for s in [-1.0, 1.0]:
			lp.box(Vector3(0.0148 * s, 0.069, 0.010 - i * 0.0062), Vector3(0.0014, 0.028, 0.0026), dark, Basis(Vector3.RIGHT, 0.18))
	lp.box(Vector3(0.0085, 0.081, -0.085), Vector3(0.0145, 0.0125, 0.044), Color("14161a"))
	lp.rod(Vector3(0.004, 0.079, -0.070), Vector3(0.004, 0.079, -0.104), 0.0058, 0.0058, Color("a58c4e"), 8)
	lp.rod(Vector3(0, 0.068, -0.187), Vector3(0, 0.068, -0.199), 0.0088, 0.0088, Color("6c7277"), 14)
	lp.rod(Vector3(0, 0.068, -0.1985), Vector3(0, 0.068, -0.1995), 0.0056, 0.0056, Color("050506"), 12)
	# frame, rail, trigger guard
	lp.mat = LP.PLASTIC
	lp.slab(Vector3(0, 0.042, -0.080), Vector3(0.026, 0.024, 0.186), poly, 0.005)
	for i in 3:
		lp.box(Vector3(0, 0.0295, -0.120 - i * 0.014), Vector3(0.022, 0.005, 0.007), poly.lightened(0.06))
	var path := [Vector3(0, 0.030, -0.030), Vector3(0, 0.004, -0.036), Vector3(0, -0.002, -0.050), Vector3(0, 0.0, -0.078), Vector3(0, 0.014, -0.090), Vector3(0, 0.032, -0.092)]
	for i in path.size() - 1:
		lp.rod(path[i], path[i + 1], 0.0042, 0.0042, poly, 7)
		lp.ball(path[i + 1], Vector3.ONE * 0.0042, poly, 7, 4)
	lp.rod(Vector3(0, 0.030, -0.058), Vector3(0, 0.014, -0.064), 0.0035, 0.0028, Color("101113"), 6)
	# grip
	var g := Transform3D(Basis(Vector3.RIGHT, 0.24), Vector3(0, -0.022, 0.012))
	lp.tube(g, [[-0.066, 0.0150, 0.0265], [-0.060, 0.0165, 0.0290], [-0.02, 0.0155, 0.0265], [0.02, 0.0160, 0.0250], [0.052, 0.0150, 0.0300]], 14, 10, poly)
	lp.mat = LP.RUBBER
	for s in [-1.0, 1.0]:
		for i in 7:
			lp.box(g * Vector3(0.0155 * s, -0.045 + i * 0.0115, 0.0), Vector3(0.003, 0.0055, 0.032), Color("17181a"), g.basis)
	lp.mat = LP.METAL
	lp.slab(g * Vector3(0, -0.071, 0.0), Vector3(0.030, 0.008, 0.056), dark, 0.003, g.basis)
	# sights with dots, hammer, slide catch
	lp.box(Vector3(0, 0.0895, -0.180), Vector3(0.0045, 0.0085, 0.009), dark)
	for x in [-0.0085, 0.0085]:
		lp.box(Vector3(x, 0.0895, 0.010), Vector3(0.0065, 0.0095, 0.009), dark)
	lp.mat = LP.ENAMEL
	lp.box(Vector3(0, 0.0905, -0.1752), Vector3(0.0026, 0.0026, 0.0008), Color("ffb84a"))
	for x in [-0.0085, 0.0085]:
		lp.box(Vector3(x, 0.0905, 0.0148), Vector3(0.0024, 0.0024, 0.0008), Color("d8d8cc"))
	lp.mat = LP.METAL
	lp.rod(Vector3(0, 0.060, 0.020), Vector3(0, 0.074, 0.029), 0.0042, 0.0050, dark, 7)
	lp.box(Vector3(-0.0145, 0.049, -0.030), Vector3(0.004, 0.005, 0.030), dark)
	lp.rod(Vector3(-0.0135, 0.042, -0.058), Vector3(0.0135, 0.042, -0.058), 0.003, 0.003, Color("70767a"), 8)

static func _shotgun(lp: LP) -> void:
	var steel := Color("3a3d40")
	var wood := Color("7d4f2c")
	lp.mat = LP.METAL
	lp.rod(Vector3(0, 0.072, -0.10), Vector3(0, 0.072, -0.725), 0.0145, 0.0125, steel, 16)
	lp.rod(Vector3(0, 0.072, -0.7245), Vector3(0, 0.072, -0.7265), 0.0088, 0.0088, Color("060607"), 12)
	lp.rod(Vector3(0, 0.040, -0.10), Vector3(0, 0.040, -0.640), 0.0135, 0.0135, steel.lightened(0.04), 14)
	lp.rod(Vector3(0, 0.040, -0.640), Vector3(0, 0.040, -0.665), 0.0155, 0.0135, steel.lightened(0.12), 14)
	for z in [-0.56, -0.70]:
		lp.slab(Vector3(0, 0.060, z), Vector3(0.030, 0.050, 0.012), steel.darkened(0.2), 0.004)
	# vent rib
	for i in 16:
		lp.box(Vector3(0, 0.0875, -0.13 - i * 0.037), Vector3(0.005, 0.006, 0.005), steel)
	lp.box(Vector3(0, 0.0915, -0.41), Vector3(0.0075, 0.003, 0.60), steel.lightened(0.05))
	lp.ball(Vector3(0, 0.097, -0.705), Vector3.ONE * 0.0042, Color("d8b04a"), 8, 5)
	# receiver
	lp.slab(Vector3(0, 0.054, -0.025), Vector3(0.040, 0.066, 0.205), steel.darkened(0.08), 0.008)
	lp.box(Vector3(0.0195, 0.064, -0.045), Vector3(0.003, 0.022, 0.066), Color("101113"))
	lp.mat = LP.PLASTIC
	lp.rod(Vector3(0.015, 0.064, -0.018), Vector3(0.015, 0.064, -0.074), 0.0088, 0.0088, Color("9c2d22"), 10)
	lp.mat = LP.METAL
	lp.rod(Vector3(0.015, 0.064, -0.018), Vector3(0.015, 0.064, -0.006), 0.0092, 0.0092, Color("c7a75a"), 10)
	for z in [0.045, -0.005, -0.09]:
		lp.rod(Vector3(-0.0205, 0.038, z), Vector3(0.0205, 0.038, z), 0.0036, 0.0036, Color("777d80"), 8)
	# trigger and guard
	var path := [Vector3(0, 0.022, 0.035), Vector3(0, -0.008, 0.030), Vector3(0, -0.014, 0.006), Vector3(0, -0.006, -0.020), Vector3(0, 0.022, -0.026)]
	for i in path.size() - 1:
		lp.rod(path[i], path[i + 1], 0.0045, 0.0045, steel, 7)
		lp.ball(path[i + 1], Vector3.ONE * 0.0045, steel, 7, 4)
	lp.rod(Vector3(0, 0.022, 0.008), Vector3(0, 0.0, 0.0), 0.0035, 0.0028, Color("9aa0a2"), 6)
	# pump, with grooves
	lp.mat = LP.WOOD
	var along := Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.040, 0))
	var pump := [[0.27, 0.018, 0.018]]
	for i in 9:
		pump.append([0.285 + i * 0.023, 0.0285, 0.0265])
		pump.append([0.296 + i * 0.023, 0.0255, 0.0240])
	pump.append([0.50, 0.018, 0.018])
	lp.tube(along, pump, 16, 40, wood)
	# stock
	lp.tube(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO), [[0.060, 0.016, 0.030, 0, -0.045], [0.085, 0.017, 0.028, 0, -0.030], [0.12, 0.0165, 0.024, 0, -0.008], [0.16, 0.0185, 0.030, 0, 0.012], [0.24, 0.021, 0.044, 0, 0.034], [0.40, 0.022, 0.062, 0, 0.052]], 16, 18, wood)
	lp.mat = LP.RUBBER
	lp.tube(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO), [[0.400, 0.0225, 0.0625, 0, 0.052], [0.412, 0.0225, 0.0625, 0, 0.052], [0.420, 0.017, 0.056, 0, 0.052], [0.421, 0.001, 0.001, 0, 0.052]], 16, 5, Color("1a1817"))
	# spare shells strapped to the stock
	for i in 4:
		var q := Vector3(0.024, -0.030 - i * 0.004, 0.235 + i * 0.026)
		lp.mat = LP.PLASTIC
		lp.rod(q + Vector3(0, 0.022, 0), q + Vector3(0, -0.018, 0), 0.0088, 0.0088, Color("9c2d22"), 9)
		lp.mat = LP.METAL
		lp.rod(q + Vector3(0, -0.018, 0), q + Vector3(0, -0.030, 0), 0.0093, 0.0093, Color("c7a75a"), 9)
	lp.mat = LP.LEATHER
	lp.slab(Vector3(0.0, -0.036, 0.275), Vector3(0.062, 0.020, 0.112), Color("33261c"), 0.005, Basis(Vector3.RIGHT, 0.14))

static func _zapper(lp: LP, root: Node3D) -> void:
	# built from a drill, a car battery and hope
	var yellow := Color("c08a2e")
	lp.mat = LP.PLASTIC
	lp.tube(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.052, 0)), [[-0.086, 0.001, 0.001], [-0.085, 0.020, 0.024], [-0.078, 0.034, 0.040], [-0.03, 0.037, 0.044], [0.06, 0.036, 0.042], [0.12, 0.031, 0.034], [0.165, 0.026, 0.028]], 18, 16, yellow)
	for i in 5:
		for s in [-1.0, 1.0]:
			lp.box(Vector3(0.0355 * s, 0.058, 0.055 - i * 0.012), Vector3(0.004, 0.030, 0.005), Color("1b1c1d"), Basis(Vector3.RIGHT, 0.3))
	var g := Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, -0.035, 0.020))
	lp.tube(g, [[-0.070, 0.018, 0.028], [-0.03, 0.0175, 0.025], [0.02, 0.0175, 0.024], [0.055, 0.020, 0.034]], 14, 9, Color("232527"))
	lp.slab(g * Vector3(0, -0.088, -0.010), Vector3(0.062, 0.042, 0.100), Color("2a2d2f"), 0.008, g.basis)
	lp.mat = LP.METAL
	lp.rod(Vector3(0, 0.010, -0.018), Vector3(0, -0.006, -0.024), 0.005, 0.005, Color("9c2d22"), 7)
	# battery on top, with terminals
	lp.mat = LP.PLASTIC
	lp.slab(Vector3(0, 0.124, -0.015), Vector3(0.058, 0.056, 0.142), Color("1d2b2d"), 0.006)
	lp.slab(Vector3(0, 0.150, -0.015), Vector3(0.062, 0.010, 0.146), Color("14191a"), 0.003)
	lp.mat = LP.PAINT
	lp.box(Vector3(0.0295, 0.120, -0.015), Vector3(0.001, 0.030, 0.090), Color("c9b13a"))
	lp.mat = LP.METAL
	for x in [-0.018, 0.018]:
		lp.rod(Vector3(x, 0.153, 0.038), Vector3(x, 0.168, 0.038), 0.0062, 0.0050, Color("a7a9a2"), 9)
	# barrel: copper coils between ceramic discs
	var copper := Color("b56a35")
	lp.rod(Vector3(0, 0.052, -0.16), Vector3(0, 0.052, -0.485), 0.0105, 0.0085, Color("55595c"), 12)
	for i in 4:
		var z := -0.185 - i * 0.072
		var r := 0.046 - i * 0.0055
		lp.mat = LP.ENAMEL
		lp.rod(Vector3(0, 0.052, z), Vector3(0, 0.052, z - 0.008), r, r, Color("d6cfbd"), 18)
		lp.mat = LP.METAL
		if i < 3:
			for k in 7:
				var zz := z - 0.013 - k * 0.0078
				lp.tube(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.052, zz)), [[-0.0035, r * 0.55, r * 0.55], [0.0, r * 0.64, r * 0.64], [0.0035, r * 0.55, r * 0.55]], 14, 3, copper)
	# wires looping from battery to coil, and tape holding it together
	lp.mat = LP.RUBBER
	for w in [[Vector3(-0.018, 0.166, 0.038), Vector3(-0.060, 0.135, -0.06), Vector3(-0.036, 0.070, -0.19), Color("8f2a20")], [Vector3(0.018, 0.166, 0.038), Vector3(0.066, 0.150, -0.10), Vector3(0.028, 0.072, -0.262), Color("1c1d1f")]]:
		var last: Vector3 = w[0]
		for i in range(1, 13):
			var t := i / 12.0
			var p: Vector3 = (w[0] as Vector3).lerp(w[1], t).lerp((w[1] as Vector3).lerp(w[2], t), t)
			lp.rod(last, p, 0.0042, 0.0042, w[3], 6)
			last = p
	lp.mat = LP.CLOTH
	for z in [-0.062, 0.030]:
		lp.slab(Vector3(0, 0.092, z), Vector3(0.078, 0.132, 0.024), Color("8b8f8d"), 0.02)
	lp.mat = LP.METAL
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		lp.rod(Vector3(cos(a) * 0.022, 0.052 + sin(a) * 0.022, -0.41), Vector3(cos(a) * 0.012, 0.052 + sin(a) * 0.012, -0.515), 0.0030, 0.0018, copper, 6)
	for i in 3:
		var gm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.040, 0.004, 0.012)
		gm.mesh = bm
		gm.position = Vector3(0, 0.157, -0.062 + i * 0.022)
		gm.material_override = LP.glow(Color("63e6ff"), 3.0)
		root.add_child(gm)
	var tip := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.0125
	sm.height = 0.025
	sm.radial_segments = 12
	sm.rings = 6
	tip.mesh = sm
	tip.position = Vector3(0, 0.052, -0.492)
	tip.material_override = LP.glow(Color("63e6ff"), 4.0)
	root.add_child(tip)

## A gloved hand closed round a grip at the origin, with the sleeve running back towards you.
static func hand(skin: Color, sleeve: Color, arm := 0.42) -> MeshInstance3D:
	var lp := LP.new(4)
	lp.jitter = 0.0
	var glove := Color("3b3128")
	var wrist := Vector3(0.004, -0.018, 0.052)
	var elbow := Vector3(0.03, -0.12 * arm / 0.42, arm)
	var up := (elbow - wrist).normalized()
	var side := up.cross(Vector3.RIGHT).normalized()
	var b := Basis(side.cross(up).normalized(), up, side)
	var n := FastNoiseLite.new()
	n.frequency = 9.0
	# sleeve with folds and a stitched cuff
	lp.mat = LP.CLOTH
	var long := wrist.distance_to(elbow)
	lp.tube(Transform3D(b, wrist), [[0.030, 0.034, 0.034], [0.034, 0.041, 0.041], [0.058, 0.0415, 0.0415], [0.064, 0.039, 0.039], [long * 0.55, 0.050, 0.050], [long, 0.062, 0.062]], 20, 26, sleeve,
		func(p: Vector3, _u: float, _a: float) -> Color: return sleeve.darkened(0.18) if p.y < 0.060 else sleeve.darkened(clampf(n.get_noise_3dv(p * 0.8) * 0.4, 0, 0.3)),
		func(p: Vector3, _u: float, a: float) -> Vector3: return p + Vector3(p.x, 0, p.z).normalized() * (n.get_noise_3d(cos(a) * 0.08, p.y * 1.6 + sin(a) * 0.05, 0) * 0.016 * smoothstep(0.06, 0.10, p.y)))
	lp.mat = LP.SKIN
	lp.tube(Transform3D(b, wrist), [[0.0, 0.026, 0.030], [0.02, 0.025, 0.029], [0.05, 0.029, 0.031]], 14, 4, skin)
	# back of the hand
	lp.mat = LP.LEATHER
	lp.tube(Transform3D(b, wrist), [[0.022, 0.028, 0.032], [0.010, 0.0285, 0.0325], [-0.012, 0.028, 0.037], [-0.040, 0.026, 0.042], [-0.058, 0.020, 0.038], [-0.066, 0.004, 0.010]], 16, 12, glove)
	lp.slab(wrist + up * 0.014 + Vector3(0, 0.030, 0), Vector3(0.040, 0.006, 0.018), glove.lightened(0.12), 0.002)
	for i in 4:
		var y := 0.024 - i * 0.0195
		var r := 0.0098 - absf(i - 1.3) * 0.0006
		var path := [Vector3(0.022, y + 0.002, 0.012), Vector3(0.027, y, -0.024), Vector3(0.010, y - 0.001, -0.047), Vector3(-0.015, y - 0.002, -0.042), Vector3(-0.022, y - 0.002, -0.026)]
		for k in 4:
			lp.mat = LP.LEATHER if k < 2 else LP.SKIN
			var col := glove if k < 2 else skin
			lp.ball(path[k], Vector3.ONE * r * (1.10 if k < 2 else 1.02), col.darkened(0.05), 9, 6)
			lp.rod(path[k], path[k + 1], r * (1.06 if k < 2 else 1.0), r * (1.04 if k < 2 else 0.90), col, 9)
		lp.ball(path[4], Vector3.ONE * r * 0.92, skin.lerp(Color("c47a68"), 0.3), 9, 6)
	var th := [Vector3(-0.014, 0.020, 0.040), Vector3(-0.024, 0.036, 0.012), Vector3(-0.023, 0.040, -0.020), Vector3(-0.020, 0.039, -0.042)]
	for k in 3:
		lp.mat = LP.LEATHER if k == 0 else LP.SKIN
		var r: float = [0.0135, 0.0115, 0.0098][k]
		lp.ball(th[k], Vector3.ONE * r * 1.02, glove if k == 0 else skin.darkened(0.05), 9, 6)
		lp.rod(th[k], th[k + 1], r, r * 0.92, glove if k == 0 else skin, 9)
	lp.ball(th[3], Vector3(0.0088, 0.0092, 0.0095), skin.lerp(Color("c47a68"), 0.3), 9, 6)
	return lp.node()
