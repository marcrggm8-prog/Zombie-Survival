class_name WeaponArt
## Weapons and the hands that hold them. The barrel points along -Z, the grip is at the origin.

static func make(id: String, mods := []) -> Node3D:
	var lp := LP.new(id.hash() % 999)
	lp.jitter = 0.02
	var root := Node3D.new()
	var muzzle := Vector3(0, 0.05, -0.3)
	match id:
		"hatchet":
			_hatchet(lp)
			if "hatchet_edge" in mods:
				lp.mat = LP.METAL
				for s in [-1.0, 1.0]:
					lp.quad_out(Vector3(0.0030 * s, 0.428, -0.128), Vector3(0.0006 * s, 0.434, -0.1405), Vector3(0.0006 * s, 0.276, -0.1405), Vector3(0.0030 * s, 0.284, -0.128), Vector3(0, 0.36, -0.13), Color("f2f6f7"), Vector3.UP)
		"pistol":
			_pistol(lp)
			muzzle = Vector3(0, 0.068, -0.2)
			lp.mat = LP.METAL
			if "pistol_quiet" in mods:
				lp.rod(Vector3(0, 0.068, -0.185), Vector3(0, 0.068, -0.335), 0.0165, 0.0165, Color("26292b"), 18)
				for z in [-0.195, -0.26, -0.325]:
					lp.rod(Vector3(0, 0.068, z), Vector3(0, 0.068, z - 0.006), 0.0172, 0.0172, Color("33373a"), 18)
				muzzle.z = -0.35
			if "pistol_mag" in mods:
				lp.slab(Vector3(0, -0.098, 0.036), Vector3(0.022, 0.055, 0.036), Color("2b2e30"), 0.003)
		"shotgun":
			_shotgun(lp)
			lp.mat = LP.METAL
			if "shotgun_tube" in mods:
				lp.rod(Vector3(0, 0.040, -0.50), Vector3(0, 0.040, -0.70), 0.0115, 0.0115, Color("3a3e41"), 14)
			if "shotgun_choke" in mods:
				lp.rod(Vector3(0, 0.07, -0.70), Vector3(0, 0.07, -0.765), 0.0165, 0.0140, Color("8d9396"), 16)
			muzzle = Vector3(0, 0.07, -0.74)
		"zapper":
			_zapper(lp, root)
			muzzle = Vector3(0, 0.05, -0.52)
		"bat":
			_bat(lp)
			if "bat_wire" in mods:
				lp.mat = LP.METAL
				var last := Vector3.INF
				for i in 85:
					var a := i * TAU / 12.0
					var q := Vector3(cos(a) * 0.060, 0.40 + i * 0.0033, sin(a) * 0.041)
					if last.is_finite():
						lp.rod(last, q, 0.0017, 0.0017, Color("a8a59a"), 5)
					if i % 5 == 0:
						var out := Vector3(cos(a), 0.3, sin(a)) * 0.014
						lp.rod(q - out * 0.3, q + out, 0.0015, 0.0004, Color("c2c8c8"), 4)
					last = q
			muzzle = Vector3(0, 0.6, 0)
		"rifle":
			_rifle(lp)
			muzzle = Vector3(0, 0.072, -0.86)
		"crossbow":
			_crossbow(lp, "crossbow_crank" in mods)
			muzzle = Vector3(0, 0.082, -0.46)
		"sledge":
			_sledge(lp)
			muzzle = Vector3(0, 0.6, 0)
		"shovel", "pickaxe", "spear", "machete", "axe":
			_tool(lp, id, mods)
			muzzle = Vector3(0, 0.7, 0)
		"nailgun":
			_nailgun(lp, "nailgun_drum" in mods)
			muzzle = Vector3(0, 0.055, -0.235)
		"bomb":
			_bomb(lp, root)
		"molotov":
			_bottle(lp, root)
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

## Willow blade, taped handle, and a few nails through the end.
static func _bat(lp: LP) -> void:
	var willow := Color("c9a76c")
	lp.mat = LP.CLOTH
	var grip := [[-0.17, 0.004, 0.004], [-0.168, 0.019, 0.019]]
	for i in 14:
		grip.append([-0.155 + i * 0.022, 0.0175, 0.0175])
		grip.append([-0.146 + i * 0.022, 0.0190, 0.0190])
	grip.append([0.17, 0.016, 0.016])
	lp.tube(Transform3D(), grip, 14, 44, Color("2f4a72"))
	lp.mat = LP.WOOD
	lp.tube(Transform3D(), [[0.16, 0.014, 0.014], [0.20, 0.022, 0.018], [0.25, 0.048, 0.022], [0.30, 0.053, 0.026], [0.50, 0.054, 0.033], [0.64, 0.054, 0.030], [0.70, 0.050, 0.024], [0.715, 0.030, 0.012], [0.717, 0.001, 0.001]], 18, 26, willow,
		func(p: Vector3, _u: float, _a: float) -> Color: return willow.darkened(0.18 * absf(sin(p.x * 160.0 + p.y * 3.0)) + 0.2 * smoothstep(0.55, 0.72, p.y)))
	lp.mat = LP.CLOTH
	for y in [0.42, 0.585]:
		lp.tube(Transform3D(), [[y - 0.02, 0.0555, 0.0345], [y + 0.02, 0.0555, 0.0345]], 18, 1, Color("b9b4a4"))
	lp.mat = LP.METAL
	for i in 7:
		var y := 0.50 + (i % 4) * 0.045
		var s := 1.0 if i % 2 else -1.0
		var at := Vector3(-0.03 + (i % 3) * 0.03, y, 0.028 * s)
		lp.rod(at, at + Vector3(0.006 * s, 0.005, 0.052 * s), 0.0028, 0.0006, Color("9aa0a2"), 6)
	lp.mat = LP.GORE
	lp.ball(Vector3(0.0, 0.62, -0.024), Vector3(0.036, 0.055, 0.007), Color("43120f"), 10, 6)

## Everything else on a stick.
static func _tool(lp: LP, id: String, mods: Array) -> void:
	var steel := Color("6b7276")
	var edge := Color("cdd3d5")
	var good := id + "_edge" in mods or id + "_tip" in mods
	if good:
		steel = Color("8d979c")
	lp.mat = LP.WOOD
	var ash := Color("a8814f") if id != "axe" else Color("8a5f38")
	match id:
		"shovel":
			lp.tube(Transform3D(), [[-0.34, 0.014, 0.014], [0.0, 0.0155, 0.0155], [0.50, 0.0165, 0.0165]], 14, 10, ash)
			lp.rod(Vector3(-0.055, -0.36, 0), Vector3(0.055, -0.36, 0), 0.016, 0.016, ash.darkened(0.1), 12)
			lp.mat = LP.METAL
			for s in [-1.0, 1.0]:
				lp.rod(Vector3(0.055 * s, -0.36, 0), Vector3(0.010 * s, -0.27, 0), 0.008, 0.010, steel, 8)
			lp.rod(Vector3(0, 0.40, 0), Vector3(0, 0.56, 0), 0.020, 0.019, steel, 12)
			# a dished blade that narrows to a point
			var wide := [[0.55, 0.085], [0.60, 0.092], [0.68, 0.092], [0.75, 0.078], [0.80, 0.050], [0.83, 0.006]]
			for i in wide.size() - 1:
				var a: Array = wide[i]
				var b: Array = wide[i + 1]
				var col := steel if i < 3 else edge
				for k in 6:
					var x0 := -1.0 + k / 3.0
					var x1 := x0 + 1.0 / 3.0
					var at := func(x: float, r: Array) -> Vector3: return Vector3(x * r[1], r[0], -0.022 * (1.0 - x * x) + 0.012)
					var q := [at.call(x0, a), at.call(x1, a), at.call(x1, b), at.call(x0, b)]
					lp.quad(q[0], q[1], q[2], q[3], col)
					lp.quad(q[3], q[2], q[1], q[0], col.darkened(0.15))
			lp.mat = LP.DIRT
			lp.ball(Vector3(0.01, 0.73, 0.004), Vector3(0.05, 0.05, 0.006), Color("6b3d25"), 10, 6)
		"pickaxe":
			lp.tube(Transform3D(), [[-0.22, 0.014, 0.020], [0.0, 0.0145, 0.020], [0.48, 0.016, 0.024], [0.60, 0.018, 0.028]], 14, 10, ash)
			lp.mat = LP.METAL
			lp.slab(Vector3(0, 0.56, 0), Vector3(0.046, 0.060, 0.075), steel, 0.008)
			for s in [-1.0, 1.0]:
				var last := Vector3(0, 0.56, 0.03 * s)
				for i in 6:
					var t := (i + 1) / 6.0
					var q := Vector3(0, 0.56 - 0.085 * t * t, (0.03 + 0.25 * t) * s)
					var r0 := lerpf(0.019, 0.003, i / 6.0)
					lp.rod(last, q, r0, lerpf(0.019, 0.003, t), steel if i < 4 else edge, 8)
					last = q
		"spear":
			lp.tube(Transform3D(), [[-0.55, 0.011, 0.011], [0.0, 0.0145, 0.0145], [0.95, 0.0125, 0.0125]], 12, 14, Color("94724a"))
			lp.mat = LP.CLOTH
			for i in 9:
				lp.rod(Vector3(0, 0.84 + i * 0.011, 0), Vector3(0, 0.848 + i * 0.011, 0), 0.0165, 0.0165, Color("b59a68").darkened(0.1 * (i % 2)), 10)
			lp.mat = LP.METAL
			var mid := Vector3(0, 1.02, 0)
			for s in [-1.0, 1.0]:
				lp.quad_out(Vector3(0, 0.93, 0.006 * s), Vector3(0.028, 0.99, 0), Vector3(0, 1.19, 0), Vector3(-0.028, 0.99, 0), mid - Vector3(0, 0, 0.02 * s), steel.lightened(0.1))
				if good:
					for y in [1.0, 1.06]:
						lp.rod(Vector3(0.018 * s, y, 0), Vector3(0.045 * s, y - 0.045, 0), 0.005, 0.0008, edge, 6)
		"machete":
			lp.mat = LP.PLASTIC
			lp.slab(Vector3(0, -0.02, 0), Vector3(0.026, 0.17, 0.040), Color("2a2622"), 0.008)
			lp.mat = LP.METAL
			for y in [-0.07, -0.01, 0.045]:
				lp.rod(Vector3(-0.0145, y, 0), Vector3(0.0145, y, 0), 0.005, 0.005, Color("b8a766"), 8)
			lp.slab(Vector3(0, 0.075, 0), Vector3(0.034, 0.014, 0.062), steel, 0.004)
			var out := [[0.08, 0.020, -0.022], [0.25, 0.021, -0.030], [0.42, 0.022, -0.045], [0.52, 0.020, -0.050], [0.585, 0.004, -0.030]]
			for i in out.size() - 1:
				var a: Array = out[i]
				var b: Array = out[i + 1]
				for s in [-1.0, 1.0]:
					var m0 := lerpf(a[1], a[2], 0.72)
					var m1 := lerpf(b[1], b[2], 0.72)
					var c := Vector3(0, (a[0] + b[0]) / 2, 0)
					lp.quad_out(Vector3(0.0022 * s, a[0], a[1]), Vector3(0.0022 * s, b[0], b[1]), Vector3(0.0022 * s, b[0], m1), Vector3(0.0022 * s, a[0], m0), c, steel)
					lp.quad_out(Vector3(0.0022 * s, a[0], m0), Vector3(0.0022 * s, b[0], m1), Vector3(0.0, b[0], b[2]), Vector3(0.0, a[0], a[2]), c, edge)
		"axe":
			lp.tube(Transform3D(), [[-0.30, 0.013, 0.022, 0, 0.012], [-0.26, 0.015, 0.024], [0.0, 0.0145, 0.020], [0.45, 0.0145, 0.022], [0.60, 0.014, 0.023]], 14, 18, ash)
			lp.mat = LP.METAL
			lp.slab(Vector3(0, 0.55, 0.030), Vector3(0.044, 0.085, 0.070), steel, 0.008)
			for s in [-1.0, 1.0]:
				lp.quad_out(Vector3(0.021 * s, 0.592, -0.002), Vector3(0.006 * s, 0.625, -0.13), Vector3(0.006 * s, 0.470, -0.13), Vector3(0.021 * s, 0.508, -0.002), Vector3(0, 0.55, -0.06), steel)
				lp.quad_out(Vector3(0.006 * s, 0.625, -0.13), Vector3(0.0004 * s, 0.642, -0.165), Vector3(0.0004 * s, 0.452, -0.165), Vector3(0.006 * s, 0.470, -0.13), Vector3(0, 0.55, -0.15), edge)
			lp.quad_out(Vector3(-0.021, 0.592, -0.002), Vector3(0.021, 0.592, -0.002), Vector3(0.0, 0.642, -0.165), Vector3(-0.006, 0.625, -0.13), Vector3(0, 0.5, -0.06), steel.darkened(0.1))
			lp.quad_out(Vector3(-0.021, 0.508, -0.002), Vector3(0.021, 0.508, -0.002), Vector3(0.0, 0.452, -0.165), Vector3(-0.006, 0.470, -0.13), Vector3(0, 0.6, -0.06), steel.darkened(0.1))
			lp.mat = LP.PAINT
			for s in [-1.0, 1.0]:
				lp.box(Vector3(0.0225 * s, 0.55, 0.034), Vector3(0.002, 0.05, 0.05), Color("a33a28"))

static func _nailgun(lp: LP, drum: bool) -> void:
	var body := Color("d08a2a")
	var dark := Color("26292b")
	lp.mat = LP.PLASTIC
	lp.slab(Vector3(0, 0.055, -0.055), Vector3(0.062, 0.085, 0.22), body, 0.014)
	lp.slab(Vector3(0, 0.100, -0.02), Vector3(0.040, 0.014, 0.13), dark, 0.005)
	lp.slab(Vector3(0, -0.035, 0.030), Vector3(0.036, 0.125, 0.046), dark, 0.010, Basis(Vector3.RIGHT, -0.22))
	lp.slab(Vector3(0, -0.108, 0.030), Vector3(0.060, 0.045, 0.10), body.darkened(0.25), 0.010)
	lp.mat = LP.METAL
	lp.rod(Vector3(0, 0.055, -0.16), Vector3(0, 0.055, -0.20), 0.020, 0.015, Color("8b9094"), 16)
	lp.rod(Vector3(0, 0.055, -0.20), Vector3(0, 0.055, -0.235), 0.009, 0.007, Color("5b6165"), 12)
	lp.box(Vector3(0, 0.000, -0.045), Vector3(0.007, 0.022, 0.010), Color("8b9094"))
	if drum:
		lp.rod(Vector3(-0.034, -0.020, -0.115), Vector3(0.034, -0.020, -0.115), 0.062, 0.062, Color("4b5054"), 24)
		lp.rod(Vector3(-0.037, -0.020, -0.115), Vector3(0.037, -0.020, -0.115), 0.020, 0.020, Color("b8a766"), 14)
	else:
		lp.slab(Vector3(0, -0.055, -0.095), Vector3(0.022, 0.17, 0.040), Color("5b6165"), 0.004, Basis(Vector3.RIGHT, 0.28))

## One bolt, its tip at -Z.
static func draw_bolt(lp: LP, at: Vector3) -> void:
	lp.mat = LP.WOOD
	lp.rod(at + Vector3(0, 0, 0.02), at + Vector3(0, 0, -0.33), 0.0045, 0.0045, Color("b08a58"), 8)
	lp.mat = LP.METAL
	lp.rod(at + Vector3(0, 0, -0.33), at + Vector3(0, 0, -0.372), 0.0075, 0.0005, Color("9aa0a2"), 8)
	lp.mat = LP.PLASTIC
	for i in 3:
		var a := TAU * i / 3.0 + PI / 2
		var o := Vector3(cos(a), sin(a), 0)
		for s in [1.0, -1.0]:
			lp.quad_out(at + o * 0.004 + Vector3(0, 0, 0.015), at + o * 0.019 + Vector3(0, 0, 0.018), at + o * 0.015 + Vector3(0, 0, -0.045), at + o * 0.004 + Vector3(0, 0, -0.058), at - o.cross(Vector3.BACK) * s * 0.05, Color("c4513f"), Vector3.BACK)

## Home-made: a timber stock, limbs cut from a leaf spring, and a wire string.
static func _crossbow(lp: LP, crank: bool) -> void:
	var wood := Color("7a5230")
	var steel := Color("4b5054")
	lp.mat = LP.WOOD
	lp.slab(Vector3(0, 0.045, -0.20), Vector3(0.042, 0.050, 0.50), wood, 0.008)
	lp.slab(Vector3(0, 0.022, 0.16), Vector3(0.038, 0.085, 0.24), wood.darkened(0.06), 0.012)
	lp.slab(Vector3(0, 0.010, 0.285), Vector3(0.042, 0.135, 0.024), Color("2a2522"), 0.006)
	lp.tube(Transform3D(Basis(Vector3.RIGHT, 0.28), Vector3(0, -0.045, 0.025)), [[-0.055, 0.017, 0.022], [0.0, 0.016, 0.021], [0.06, 0.018, 0.025]], 12, 6, wood.darkened(0.2))
	lp.mat = LP.METAL
	for s in [-1.0, 1.0]:                   # the rail the bolt slides along
		lp.box(Vector3(0.010 * s, 0.073, -0.20), Vector3(0.006, 0.008, 0.48), steel)
	lp.slab(Vector3(0, 0.075, 0.015), Vector3(0.040, 0.026, 0.07), steel.lightened(0.05), 0.005)
	lp.slab(Vector3(0, 0.046, -0.435), Vector3(0.066, 0.060, 0.036), steel, 0.005)
	lp.rod(Vector3(0, 0.02, -0.005), Vector3(0, -0.015, 0.008), 0.004, 0.003, steel, 8)
	# limbs sweep back; the string is drawn to the catch
	for s in [-1.0, 1.0]:
		var last := Vector3(0.03 * s, 0.062, -0.435)
		for i in range(1, 9):
			var t := i / 8.0
			var q := Vector3((0.03 + 0.25 * t) * s, 0.062, -0.435 + 0.15 * t * t)
			var mid := (last + q) / 2
			lp.slab(mid, Vector3(last.distance_to(q) + 0.004, lerpf(0.030, 0.016, t), 0.007), steel.lightened(0.04), 0.002, Basis(Vector3.UP, -atan2(q.z - last.z, q.x - last.x)))
			last = q
		lp.ball(last, Vector3(0.009, 0.013, 0.009), Color("2c2c2c"), 8, 6)
		lp.rod(last, Vector3(0.006 * s, 0.082, -0.015), 0.0018, 0.0018, Color("d6cfbd"), 6)
	# a foot stirrup at the front, and a ring sight
	var prev := Vector3(-0.035, 0.046, -0.45)
	for i in range(1, 11):
		var a := PI * i / 10.0
		var q := Vector3(-cos(a) * 0.035, 0.046, -0.45 - sin(a) * 0.05)
		lp.rod(prev, q, 0.0045, 0.0045, Color("33373a"), 8)
		prev = q
	lp.rod(Vector3(0, 0.085, 0.03), Vector3(0, 0.118, 0.03), 0.0030, 0.0030, steel, 8)
	lp.rod(Vector3(0, 0.072, -0.425), Vector3(0, 0.124, -0.425), 0.0024, 0.0020, steel, 8)
	lp.ball(Vector3(0, 0.125, -0.425), Vector3.ONE * 0.0042, Color("ff8a3a"), 8, 6)
	if crank:
		lp.rod(Vector3(-0.045, 0.052, 0.10), Vector3(0.045, 0.052, 0.10), 0.016, 0.016, Color("8d9396"), 14)
		lp.rod(Vector3(0.045, 0.052, 0.10), Vector3(0.052, 0.100, 0.13), 0.005, 0.005, Color("8d9396"), 8)
		lp.rod(Vector3(0.052, 0.100, 0.13), Vector3(0.082, 0.100, 0.13), 0.008, 0.008, Color("2a2522"), 10)
	draw_bolt(lp, Vector3(0, 0.084, -0.06))

static func _sledge(lp: LP) -> void:
	lp.mat = LP.WOOD
	var ash := Color("a8814f")
	lp.tube(Transform3D(), [[-0.20, 0.015, 0.020], [-0.18, 0.018, 0.024], [0.0, 0.0155, 0.020], [0.35, 0.0155, 0.020], [0.60, 0.017, 0.024], [0.70, 0.016, 0.023]], 14, 16, ash,
		func(p: Vector3, _u: float, _a: float) -> Color: return ash.darkened(0.30 * smoothstep(0.30, 0.10, p.y) + 0.1 * absf(sin(p.x * 300.0))))
	lp.mat = LP.CLOTH
	for i in 9:
		lp.tube(Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, -0.13 + i * 0.019, 0)), [[-0.009, 0.0165, 0.0215], [0.0, 0.0185, 0.0235], [0.009, 0.0165, 0.0215]], 12, 3, Color("5b5f60"))
	lp.mat = LP.METAL
	var iron := Color("4a4e51")
	lp.slab(Vector3(0, 0.66, 0), Vector3(0.068, 0.076, 0.12), iron, 0.012)
	for s in [-1.0, 1.0]:
		lp.rod(Vector3(0, 0.66, 0.055 * s), Vector3(0, 0.66, 0.100 * s), 0.040, 0.037, iron.lightened(0.05), 8)
		lp.rod(Vector3(0, 0.66, 0.100 * s), Vector3(0, 0.66, 0.108 * s), 0.037, 0.030, Color("9aa0a2"), 8)
	lp.mat = LP.PAINT
	lp.slab(Vector3(0, 0.66, 0), Vector3(0.0695, 0.030, 0.06), Color("a33a28"), 0.002)

## A fuel tin with an old alarm clock strapped to it.
static func _bomb(lp: LP, root: Node3D) -> void:
	lp.mat = LP.PAINT
	lp.slab(Vector3(0, 0.02, 0), Vector3(0.13, 0.16, 0.10), Color("a8402a"), 0.012)
	lp.mat = LP.METAL
	lp.rod(Vector3(0.035, 0.10, 0), Vector3(0.035, 0.122, 0), 0.014, 0.014, Color("c2c8c8"), 12)
	lp.mat = LP.CLOTH
	for x in [-0.045, 0.045]:
		lp.slab(Vector3(x, 0.02, 0), Vector3(0.018, 0.165, 0.106), Color("8b8f8d"), 0.003)
	lp.mat = LP.METAL
	lp.rod(Vector3(0, 0.03, 0.05), Vector3(0, 0.03, 0.085), 0.045, 0.045, Color("b8a766"), 24)
	for s in [-1.0, 1.0]:
		lp.ball(Vector3(0.025 * s, 0.082, 0.068), Vector3(0.018, 0.014, 0.018), Color("b8a766"), 10, 7)
	lp.mat = LP.ENAMEL
	lp.rod(Vector3(0, 0.03, 0.085), Vector3(0, 0.03, 0.0865), 0.039, 0.039, Color("efe8d4"), 24)
	lp.mat = LP.PLASTIC
	lp.rod(Vector3(0, 0.03, 0.088), Vector3(0, 0.060, 0.088), 0.0018, 0.0014, Color("1a1b1c"), 6)
	lp.rod(Vector3(0, 0.03, 0.088), Vector3(0.018, 0.022, 0.088), 0.0022, 0.0016, Color("1a1b1c"), 6)
	var lamp := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.010
	sm.height = 0.020
	lamp.mesh = sm
	lamp.position = Vector3(-0.035, 0.108, 0)
	lamp.material_override = LP.glow(Color("ff3a22"), 4.0)
	root.add_child(lamp)

## Bolt-action with a timber stock and open sights.
static func _rifle(lp: LP) -> void:
	var steel := Color("34383b")
	var wood := Color("6e4427")
	lp.mat = LP.METAL
	lp.rod(Vector3(0, 0.072, -0.12), Vector3(0, 0.072, -0.86), 0.0125, 0.0088, steel, 16)
	lp.rod(Vector3(0, 0.072, -0.8595), Vector3(0, 0.072, -0.8615), 0.0045, 0.0045, Color("060607"), 10)
	lp.rod(Vector3(0, 0.070, 0.055), Vector3(0, 0.070, -0.14), 0.0175, 0.0165, steel.lightened(0.05), 16)
	# bolt with its bent handle
	lp.rod(Vector3(0, 0.074, 0.105), Vector3(0, 0.074, 0.05), 0.0115, 0.0115, Color("8d9396"), 12)
	lp.rod(Vector3(0.008, 0.074, 0.050), Vector3(0.052, 0.050, 0.060), 0.0055, 0.0050, Color("8d9396"), 8)
	lp.ball(Vector3(0.056, 0.047, 0.061), Vector3.ONE * 0.0105, Color("8d9396"), 10, 7)
	# sights
	for s in [-1.0, 1.0]:
		lp.box(Vector3(0.0065 * s, 0.099, -0.165), Vector3(0.006, 0.016, 0.006), steel)
	lp.box(Vector3(0, 0.091, -0.165), Vector3(0.022, 0.006, 0.02), steel)
	lp.box(Vector3(0, 0.090, -0.835), Vector3(0.004, 0.022, 0.012), steel)
	lp.ball(Vector3(0, 0.101, -0.835), Vector3.ONE * 0.0034, Color("d8b04a"), 8, 5)
	# scope on two rings
	lp.tube(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.118, 0)), [[-0.155, 0.0215, 0.0215], [-0.115, 0.0215, 0.0215], [-0.085, 0.0135, 0.0135], [0.045, 0.0135, 0.0135], [0.070, 0.0185, 0.0185], [0.105, 0.0185, 0.0185]], 18, 14, Color("1d2022"))
	lp.rod(Vector3(0, 0.125, -0.02), Vector3(0, 0.146, -0.02), 0.009, 0.009, Color("26292b"), 10)
	lp.rod(Vector3(0.008, 0.118, -0.02), Vector3(0.030, 0.118, -0.02), 0.009, 0.009, Color("26292b"), 10)
	for z in [-0.065, 0.025]:
		lp.slab(Vector3(0, 0.098, z), Vector3(0.020, 0.030, 0.016), steel, 0.002)
	lp.mat = LP.EYE
	lp.rod(Vector3(0, 0.118, -0.150), Vector3(0, 0.118, -0.1555), 0.0195, 0.0195, Color("33506a"), 16)
	lp.rod(Vector3(0, 0.118, 0.100), Vector3(0, 0.118, 0.1055), 0.0165, 0.0165, Color("22303a"), 16)
	lp.mat = LP.METAL
	# magazine, trigger, guard
	lp.slab(Vector3(0, 0.012, -0.055), Vector3(0.026, 0.060, 0.075), steel.darkened(0.15), 0.004)
	var path := [Vector3(0, 0.022, 0.050), Vector3(0, -0.006, 0.044), Vector3(0, -0.012, 0.018), Vector3(0, -0.004, -0.010), Vector3(0, 0.022, -0.016)]
	for i in path.size() - 1:
		lp.rod(path[i], path[i + 1], 0.0042, 0.0042, steel, 7)
	lp.rod(Vector3(0, 0.022, 0.022), Vector3(0, 0.0, 0.014), 0.0033, 0.0026, Color("9aa0a2"), 6)
	lp.mat = LP.WOOD
	lp.tube(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.046, 0)), [[-0.05, 0.020, 0.026], [0.10, 0.0225, 0.026], [0.30, 0.0215, 0.0235], [0.50, 0.0175, 0.0195], [0.585, 0.015, 0.016], [0.60, 0.004, 0.004]], 16, 18, wood)
	lp.tube(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO), [[0.045, 0.018, 0.030, 0, -0.042], [0.085, 0.017, 0.026, 0, -0.022], [0.13, 0.0165, 0.024, 0, -0.004], [0.18, 0.019, 0.032, 0, 0.012], [0.27, 0.021, 0.046, 0, 0.030], [0.43, 0.022, 0.060, 0, 0.044]], 16, 18, wood)
	lp.mat = LP.METAL
	lp.slab(Vector3(0, -0.044, 0.433), Vector3(0.040, 0.118, 0.008), steel, 0.003)
	lp.tube(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.056, 0)), [[0.44, 0.024, 0.030], [0.46, 0.024, 0.030]], 16, 1, steel)
	# sling
	lp.mat = LP.LEATHER
	var last := Vector3(0, 0.026, -0.44)
	for i in range(1, 15):
		var t := i / 14.0
		var p := Vector3(0, 0.026, -0.44).lerp(Vector3(0, -0.085, 0.30), t) - Vector3(0, sin(t * PI) * 0.085, 0)
		lp.box((last + p) / 2, Vector3(0.022, 0.004, last.distance_to(p) + 0.004), Color("4a3524"), Basis.looking_at(p - last, Vector3.UP))
		last = p

static func _bottle(lp: LP, root: Node3D) -> void:
	lp.mat = LP.EYE
	lp.tube(Transform3D(Basis(), Vector3(0, -0.10, 0)), [[0.0, 0.001, 0.001], [0.0, 0.034, 0.034], [0.01, 0.037, 0.037], [0.14, 0.037, 0.037], [0.18, 0.018, 0.018], [0.24, 0.0135, 0.0135], [0.25, 0.016, 0.016], [0.25, 0.001, 0.001]], 16, 20, Color("6b3d18"))
	lp.mat = LP.PAPER
	lp.tube(Transform3D(Basis(), Vector3(0, -0.10, 0)), [[0.035, 0.0378, 0.0378], [0.11, 0.0378, 0.0378]], 16, 1, Color("c9b88a"))
	lp.mat = LP.CLOTH
	lp.rod(Vector3(0, 0.14, 0), Vector3(0.012, 0.20, 0.008), 0.013, 0.017, Color("d6cfbb"), 8)
	lp.rod(Vector3(0.012, 0.20, 0.008), Vector3(0.035, 0.175, 0.02), 0.013, 0.008, Color("8a7a62"), 7)
	var f := MeshInstance3D.new()
	var fl := LP.new(4)
	fl.cyl(Vector3(0.012, 0.20, 0.008), Vector3(0.0, 0.30, 0.0), 0.022, 0.001, 7, Color.WHITE)
	f.mesh = fl.mesh()
	f.material_override = LP.glow(Color("ff9a35"), 4.0)
	root.add_child(f)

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
