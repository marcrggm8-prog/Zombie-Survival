class_name WeaponArt
## Low-poly weapons. The barrel points along -Z, the grip is at the origin.

static func make(id: String) -> Node3D:
	var lp := LP.new(id.hash() % 999)
	lp.jitter = 0.03
	lp.mat = LP.METAL
	var metal := Color("3b3f42")
	var wood := Color("7a5230")
	var root := Node3D.new()
	var muzzle := Vector3(0, 0.05, -0.3)
	match id:
		"hatchet":
			lp.mat = LP.WOOD
			lp.cyl(Vector3(0, -0.14, 0), Vector3(0, 0.42, 0), 0.018, 0.021, 8, wood)
			lp.mat = LP.METAL
			lp.box(Vector3(0, 0.36, -0.01), Vector3(0.034, 0.085, 0.09), Color("565c60"))
			lp.box(Vector3(0, 0.36, -0.09), Vector3(0.022, 0.12, 0.09), Color("8e979b"))
			lp.box(Vector3(0, 0.36, -0.145), Vector3(0.008, 0.15, 0.035), Color("c9d0d2"))
			lp.box(Vector3(0, -0.1, 0), Vector3(0.044, 0.1, 0.048), Color("33291f"))
		"pistol":
			lp.box(Vector3(0, 0.065, -0.085), Vector3(0.034, 0.042, 0.215), metal)
			lp.box(Vector3(0, 0.035, -0.075), Vector3(0.03, 0.025, 0.18), metal.lightened(0.1))
			lp.box(Vector3(0, -0.02, 0.01), Vector3(0.032, 0.12, 0.05), Color("25282a"), Basis(Vector3.RIGHT, 0.22))
			lp.box(Vector3(0, 0.008, -0.05), Vector3(0.01, 0.008, 0.055), metal)
			lp.box(Vector3(0, 0.09, -0.18), Vector3(0.006, 0.012, 0.01), Color("e6ddc2"))
			for x in [-0.01, 0.01]:
				lp.box(Vector3(x, 0.09, 0.015), Vector3(0.007, 0.012, 0.01), Color("191a1b"))
			muzzle = Vector3(0, 0.065, -0.2)
		"shotgun":
			lp.cyl(Vector3(0, 0.07, -0.12), Vector3(0, 0.07, -0.72), 0.017, 0.017, 8, metal)
			lp.cyl(Vector3(0, 0.035, -0.12), Vector3(0, 0.035, -0.62), 0.015, 0.015, 8, metal.lightened(0.08))
			lp.box(Vector3(0, 0.05, -0.04), Vector3(0.045, 0.075, 0.2), metal.darkened(0.15))
			lp.mat = LP.WOOD
			lp.cyl(Vector3(0, 0.035, -0.3), Vector3(0, 0.035, -0.48), 0.031, 0.031, 8, wood)
			lp.mat = LP.METAL
			lp.mat = LP.WOOD
			lp.box(Vector3(0, -0.01, 0.1), Vector3(0.036, 0.055, 0.13), wood, Basis(Vector3.RIGHT, 0.45))
			lp.mat = LP.METAL
			lp.mat = LP.WOOD
			lp.box(Vector3(0, -0.05, 0.27), Vector3(0.04, 0.12, 0.27), wood, Basis(Vector3.RIGHT, 0.12))
			lp.mat = LP.METAL
			lp.box(Vector3(0, 0.094, -0.71), Vector3(0.007, 0.012, 0.012), Color("e6ddc2"))
			muzzle = Vector3(0, 0.07, -0.74)
		"zapper":
			# built from a drill, a car battery and hope
			lp.box(Vector3(0, 0.05, -0.05), Vector3(0.07, 0.09, 0.26), Color("c98b2c"))
			lp.box(Vector3(0, -0.04, 0.02), Vector3(0.04, 0.13, 0.055), Color("2a2c2d"), Basis(Vector3.RIGHT, 0.2))
			lp.box(Vector3(0.0, 0.125, -0.02), Vector3(0.05, 0.06, 0.15), Color("2f4a4c"))
			lp.cyl(Vector3(0, 0.05, -0.18), Vector3(0, 0.05, -0.48), 0.014, 0.012, 6, Color("b87340"))
			for i in 4:
				lp.cyl(Vector3(0, 0.05, -0.22 - i * 0.06), Vector3(0, 0.05, -0.235 - i * 0.06), 0.045 - i * 0.005, 0.045 - i * 0.005, 9, Color("b87340"))
			lp.cyl(Vector3(0.05, 0.08, 0.05), Vector3(0.045, 0.06, -0.2), 0.007, 0.007, 4, Color("9a2b20"))
			muzzle = Vector3(0, 0.05, -0.52)
			for i in 3:
				var g := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.052, 0.012, 0.02)
				g.mesh = bm
				g.position = Vector3(0, 0.135, -0.065 + i * 0.04)
				g.material_override = LP.glow(Color("63e6ff"), 3.0)
				root.add_child(g)
			var tip := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.02
			sm.height = 0.04
			sm.radial_segments = 8
			sm.rings = 4
			tip.mesh = sm
			tip.position = Vector3(0, 0.05, -0.49)
			tip.material_override = LP.glow(Color("63e6ff"), 4.0)
			root.add_child(tip)
	root.add_child(lp.node())
	var m := Marker3D.new()
	m.name = "Muzzle"
	m.position = muzzle
	root.add_child(m)
	return root

static func hand(skin: Color, sleeve: Color, arm := 0.42) -> MeshInstance3D:
	var lp := LP.new(4)
	lp.mat = LP.CLOTH
	lp.cyl(Vector3(0, -0.02, 0.04), Vector3(0.03, -0.12 * arm / 0.42, arm), 0.042, 0.06, 9, sleeve)
	lp.mat = LP.SKIN
	lp.cyl(Vector3(0, -0.005, 0.0), Vector3(0.004, -0.03, 0.075), 0.032, 0.036, 6, skin)
	lp.box(Vector3(0, 0.0, -0.015), Vector3(0.062, 0.075, 0.075), skin)
	for i in 4:
		lp.box(Vector3(-0.022, 0.027 - i * 0.019, -0.05), Vector3(0.05, 0.017, 0.032), skin.darkened(0.05))
	return lp.node()
