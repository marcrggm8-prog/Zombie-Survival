class_name PieceArt
## How the newer pieces look, and where they are solid. Walls start at their left end, everything else at its middle.

## Boxes [centre, size] that stop everything.
const SOLID := {
	"bars": [[Vector3(0.4, 1.5, 0), Vector3(0.8, 3, 0.2)], [Vector3(2.6, 1.5, 0), Vector3(0.8, 3, 0.2)], [Vector3(1.5, 0.45, 0), Vector3(1.4, 0.9, 0.2)], [Vector3(1.5, 2.6, 0), Vector3(1.4, 0.8, 0.2)]],
	"gate": [[Vector3(0.09, 1.35, 0), Vector3(0.18, 2.7, 0.24)], [Vector3(2.91, 1.35, 0), Vector3(0.18, 2.7, 0.24)]],
	"hatch": [[Vector3(0, 0.05, 0.65), Vector3(3, 0.1, 1.7)], [Vector3(-1.1, 0.05, -0.85), Vector3(0.8, 0.1, 1.3)], [Vector3(1.1, 0.05, -0.85), Vector3(0.8, 0.1, 1.3)]],
	"pillar": [[Vector3(0, 1.5, 0), Vector3(0.32, 3.0, 0.32)]],
	"furnace": [[Vector3(0, 0.62, 0), Vector3(1.3, 1.24, 1.1)], [Vector3(0, 1.9, -0.15), Vector3(0.5, 1.4, 0.5)]],
	"locker": [[Vector3(0, 0.95, -0.1), Vector3(1.5, 1.9, 0.62)]],
	"bell": [[Vector3(0, 1.0, 0), Vector3(0.2, 2.0, 0.2)]],
	"shotgun_trap": [[Vector3(0, 0.5, 0), Vector3(0.6, 1.0, 0.9)]],
	"decoy": [[Vector3(0, 0.9, 0), Vector3(0.35, 1.8, 0.35)]],
	"generator": [[Vector3(0, 0.42, 0), Vector3(1.15, 0.84, 0.74)]],
	"lamp": [[Vector3(0, 1.05, 0), Vector3(0.14, 2.1, 0.14)]],
	"pump": [[Vector3(0, 0.6, 0), Vector3(0.9, 1.2, 0.9)]],
	"flame_trap": [[Vector3(0, 0.06, 0), Vector3(1.0, 0.12, 1.0)]],
}
## Boxes that stop people but let bullets and daylight through.
const BARRED := {
	"bars": [[Vector3(1.5, 1.55, 0), Vector3(1.4, 1.3, 0.08)]],
	"rail": [[Vector3(1.5, 0.52, 0), Vector3(3.0, 1.04, 0.08)]],
}
## Boxes only there so you can look at it and take it apart.
const TOUCH := {
	"wire": [[Vector3(0, 0.45, 0), Vector3(2.7, 0.9, 1.2)]],
	"efence": [[Vector3(0, 0.65, 0), Vector3(2.9, 1.3, 0.3)]],
	"punji": [[Vector3(0, 0.3, 0), Vector3(2.6, 0.6, 2.6)]],
	"ladder": [[Vector3(0, 1.5, -1.34), Vector3(0.7, 3.0, 0.16)]],
}

static func draw(lp: LP, kind: String, grade: int, wood: Color, trim: Color) -> bool:
	match kind:
		"arch":
			BuildKit.draw_wall(lp, Transform3D(), "arch", wood, trim, [0.3, 0.6, 1.5][grade])
			for x in [0.07, 2.93]:
				lp.box(Vector3(x, 1.5, 0), Vector3(0.14, 3.0, 0.26), trim)
			for s in [-1.0, 1.0]:
				lp.box(Vector3(1.5 + 0.55 * s, 1.98, 0), Vector3(0.42, 0.10, 0.22), trim, Basis(Vector3.BACK, -0.8 * s))
		"bars":
			for b in SOLID.bars:
				var n := maxi(1, roundi(b[1].y / [0.3, 0.6, 1.5][grade]))
				for i in n:
					var k := lp.rng.randf_range(0.93, 1.05)
					var h: float = b[1].y / n
					lp.box(Vector3(b[0].x, b[0].y - b[1].y / 2 + h * (i + 0.5), 0), Vector3(b[1].x, h, 0.2 - 0.02 * (i % 2)), Color(wood.r * k, wood.g * k, wood.b * k))
			for x in [0.07, 2.93]:
				lp.box(Vector3(x, 1.5, 0), Vector3(0.14, 3.0, 0.26), trim)
			lp.mat = LP.METAL
			for y in [0.92, 2.2]:
				lp.box(Vector3(1.5, y, 0), Vector3(1.5, 0.07, 0.16), Color("3b3f42"))
			for i in 7:
				lp.rod(Vector3(0.90 + i * 0.2, 0.92, 0), Vector3(0.90 + i * 0.2, 2.2, 0), 0.017, 0.017, Color("5b6165"), 10)
			lp.rod(Vector3(0.8, 1.55, 0), Vector3(2.2, 1.55, 0), 0.014, 0.014, Color("5b6165"), 10)
		"fence":
			if grade < 2:
				lp.mat = LP.BARK if grade == 0 else LP.TIN
			for i in 14:
				var x := 0.107 + i * 0.2143
				var tall := 2.34 + lp.rng.randf_range(-0.12, 0.14)
				var r := lp.rng.randf_range(0.098, 0.114)
				var col := (Color("7d5f40") if grade == 0 else wood).darkened(lp.rng.randf() * 0.2)
				lp.rod(Vector3(x, -0.25, lp.rng.randf_range(-0.02, 0.02)), Vector3(x + lp.rng.randf_range(-0.015, 0.015), tall, 0), r, r * 0.9, col, 10)
				lp.cyl(Vector3(x, tall, 0), Vector3(x, tall + 0.26, 0), r * 0.9, 0.012, 10, Color("c9a877") if grade == 0 else col.lightened(0.15))
			lp.mat = [LP.WOOD, LP.METAL, LP.METAL][grade]
			for y in [0.55, 1.75]:
				lp.box(Vector3(1.5, y, 0.13), Vector3(3.0, 0.12, 0.07), trim)
			lp.mat = LP.CLOTH
			for i in 7:
				for y in [0.55, 1.75]:
					lp.box(Vector3(0.107 + i * 0.4286, y, 0.06), Vector3(0.05, 0.17, 0.24), Color("b59a68"), Basis(Vector3.BACK, 0.35))
		"gate":
			for x in [0.09, 2.91]:
				lp.box(Vector3(x, 1.35, 0), Vector3(0.20, 2.9, 0.26), trim)
				lp.box(Vector3(x, 2.84, 0), Vector3(0.27, 0.09, 0.33), trim.darkened(0.15))
			lp.mat = LP.METAL
			for y in [0.45, 1.95]:
				lp.rod(Vector3(0.20, y - 0.09, 0.08), Vector3(0.20, y + 0.09, 0.08), 0.03, 0.03, Color("2f3335"), 10)
		"rail":
			for x in [0.06, 1.0, 2.0, 2.94]:
				lp.box(Vector3(x, 0.52, 0), Vector3(0.09, 1.04, 0.09), trim)
			lp.box(Vector3(1.5, 1.05, 0), Vector3(3.04, 0.06, 0.13), Color("a07a4c"))
			for y in [0.35, 0.70]:
				lp.box(Vector3(1.5, y, 0), Vector3(2.94, 0.09, 0.035), Color("96734a"))
		"roof":
			var b := Basis(Vector3.RIGHT, atan(0.5))
			var up := Vector3(0, 0.78, 0)
			for x in [-1.3, 0.0, 1.3]:
				lp.box(up + b * Vector3(x, -0.08, 0), Vector3(0.1, 0.14, 3.3), trim, b)
			if grade == 0:
				lp.mat = LP.WOOD
				for i in 9:
					var k := lp.rng.randf_range(0.82, 1.0)
					lp.box(up + b * Vector3(0, 0.02 + 0.012 * (i % 2), -1.5 + i * 0.375), Vector3(3.02, 0.035, 0.42), Color(0.46 * k, 0.33 * k, 0.24 * k), b * Basis(Vector3.RIGHT, -0.03))
			else:
				lp.mat = LP.TIN if grade == 1 else LP.CONCRETE
				lp.box(up + b * Vector3(0, 0.02, 0), Vector3(3.02, 0.06, 3.36), Color("8b9896") if grade == 1 else wood, b)
				if grade == 1:
					for i in 16:
						lp.box(up + b * Vector3(-1.45 + i * 0.193, 0.06, 0), Vector3(0.07, 0.035, 3.36), Color("9aa7a5"), b)
		"hatch":
			for b in SOLID.hatch:
				var n := maxi(1, roundi(b[1].z / 0.34))
				for i in n:
					var k := lp.rng.randf_range(0.92, 1.06)
					lp.box(Vector3(b[0].x, 0.05, b[0].z - b[1].z / 2 + b[1].z / n * (i + 0.5)), Vector3(b[1].x, 0.1, b[1].z / n - 0.012), Color(wood.r * k, wood.g * k, wood.b * k))
			for s in [-1.0, 1.0]:
				lp.box(Vector3(0.73 * s, 0.06, -0.85), Vector3(0.07, 0.13, 1.34), trim)
			lp.box(Vector3(0, 0.06, -0.19), Vector3(1.5, 0.13, 0.07), trim)
		"ladder":
			for s in [-1.0, 1.0]:
				lp.box(Vector3(0.31 * s, 1.56, -1.36), Vector3(0.07, 3.16, 0.09), Color("8a683f"))
			for i in 10:
				lp.rod(Vector3(-0.31, 0.22 + i * 0.3, -1.35), Vector3(0.31, 0.22 + i * 0.3, -1.35), 0.021, 0.021, Color("a8824f").darkened(0.05 * (i % 2)), 8)
		"pillar":
			lp.slab(Vector3(0, 1.5, 0), Vector3(0.28, 3.0, 0.28), wood if grade else Color("8f6c44"), 0.02)
			lp.box(Vector3(0, 0.08, 0), Vector3(0.42, 0.16, 0.42), trim)
			for i in 4:
				var d := Vector3(cos(i * PI / 2), 0, sin(i * PI / 2))
				lp.box(d * 0.36 + Vector3(0, 2.62, 0), Vector3(0.11, 0.86, 0.11), trim, Basis(Vector3(d.z, 0, -d.x), 0.78))
			lp.box(Vector3(0, 2.94, 0), Vector3(1.3, 0.1, 0.16), trim)
			lp.box(Vector3(0, 2.94, 0), Vector3(0.16, 0.1, 1.3), trim)
		"furnace":
			_bricks(lp, Vector3(0, 0.0, 0), Vector3(1.3, 1.24, 1.1), true)
			_bricks(lp, Vector3(0, 1.24, -0.15), Vector3(0.5, 1.36, 0.5), false)
			lp.mat = LP.CONCRETE
			lp.slab(Vector3(0, 1.27, 0), Vector3(1.4, 0.08, 1.2), Color("7b7770"), 0.02)
			lp.slab(Vector3(0, 2.62, -0.15), Vector3(0.62, 0.08, 0.62), Color("7b7770"), 0.02)
			lp.mat = LP.METAL
			lp.box(Vector3(0, 0.89, 0.57), Vector3(0.82, 0.09, 0.08), Color("33373a"))
			lp.box(Vector3(0, 0.24, 0.60), Vector3(0.9, 0.05, 0.24), Color("33373a"))
			lp.rod(Vector3(0.52, 0.0, 0.66), Vector3(0.50, 1.05, 0.58), 0.014, 0.010, Color("3b3f42"), 8)
		"locker":
			lp.mat = LP.PAINT
			var green := Color("55654f")
			lp.slab(Vector3(0, 0.97, -0.1), Vector3(1.5, 1.86, 0.60), green, 0.012)
			for s in [-1.0, 1.0]:
				lp.slab(Vector3(0.37 * s, 0.99, 0.21), Vector3(0.70, 1.74, 0.03), green.lightened(0.06), 0.006)
				for i in 5:
					lp.box(Vector3(0.37 * s, 1.60 + i * 0.045, 0.228), Vector3(0.34, 0.014, 0.008), green.darkened(0.5))
				lp.mat = LP.METAL
				lp.box(Vector3(0.08 * s, 1.0, 0.24), Vector3(0.03, 0.18, 0.035), Color("b8bcbc"))
				lp.mat = LP.PAINT
				lp.box(Vector3(0.37 * s, 1.36, 0.228), Vector3(0.22, 0.09, 0.004), Color("d9d2bd"))
			for x in [-0.66, 0.66]:
				for z in [-0.34, 0.14]:
					lp.box(Vector3(x, 0.03, z), Vector3(0.1, 0.07, 0.1), Color("2c2f2e"))
		"bell":
			lp.box(Vector3(0, 1.05, 0), Vector3(0.14, 2.1, 0.14), trim)
			lp.box(Vector3(0.28, 2.05, 0), Vector3(0.74, 0.10, 0.10), trim)
			lp.box(Vector3(0.18, 1.85, 0), Vector3(0.07, 0.5, 0.07), trim, Basis(Vector3.BACK, -0.8))
			lp.mat = LP.METAL
			lp.tube(Transform3D(Basis(), Vector3(0.48, 1.62, 0)), [[0.0, 0.175, 0.175], [0.03, 0.155, 0.155], [0.12, 0.115, 0.115], [0.22, 0.095, 0.095], [0.28, 0.05, 0.05], [0.30, 0.001, 0.001]], 20, 12, Color("b08d3e"))
			lp.rod(Vector3(0.48, 1.9, 0), Vector3(0.48, 2.02, 0), 0.014, 0.014, Color("5b6165"), 8)
			lp.ball(Vector3(0.48, 1.61, 0), Vector3.ONE * 0.035, Color("3b3f42"), 10, 6)
			lp.mat = LP.CLOTH
			lp.rod(Vector3(0.48, 1.60, 0), Vector3(0.48, 0.95, 0), 0.010, 0.010, Color("c9b68a"), 7)
		"punji":
			lp.mat = LP.DIRT
			lp.box(Vector3(0, 0.03, 0), Vector3(2.6, 0.06, 2.6), Color("4a3123"))
			for i in 6:
				for k in 6:
					var a := Vector3(-1.1 + i * 0.44 + lp.rng.randf_range(-0.08, 0.08), 0.0, -1.1 + k * 0.44 + lp.rng.randf_range(-0.08, 0.08))
					var b := a + Vector3(lp.rng.randf_range(-0.16, 0.16), lp.rng.randf_range(0.62, 0.95), lp.rng.randf_range(-0.16, 0.16))
					lp.mat = LP.WOOD
					lp.cyl(a, a.lerp(b, 0.7), 0.042, 0.034, 7, Color("8f6c44"))
					lp.cyl(a.lerp(b, 0.7), b, 0.034, 0.003, 7, Color("d0b184"))
		"shotgun_trap":
			for s in [-1.0, 1.0]:
				lp.box(Vector3(0.20 * s, 0.38, 0.22), Vector3(0.07, 0.86, 0.07), trim, Basis(Vector3.BACK, 0.22 * s))
				lp.box(Vector3(0.20 * s, 0.38, -0.20), Vector3(0.07, 0.86, 0.07), trim, Basis(Vector3.BACK, 0.22 * s))
			lp.box(Vector3(0, 0.74, 0), Vector3(0.30, 0.06, 0.8), Color("a07a4c"))
			lp.mat = LP.METAL
			for s in [-1.0, 1.0]:
				lp.rod(Vector3(0.022 * s, 0.85, -0.05), Vector3(0.022 * s, 0.85, -0.74), 0.018, 0.016, Color("33373a"), 12)
			lp.slab(Vector3(0, 0.85, 0.05), Vector3(0.07, 0.09, 0.22), Color("4b5054"), 0.01)
			for z in [-0.28, 0.08]:
				lp.box(Vector3(0, 0.83, z), Vector3(0.14, 0.13, 0.03), Color("5b6165"))
			lp.mat = LP.WOOD
			lp.slab(Vector3(0, 0.81, 0.30), Vector3(0.05, 0.13, 0.34), Color("6b4428"), 0.015, Basis(Vector3.RIGHT, 0.2))
			lp.mat = LP.CLOTH
			lp.rod(Vector3(0.04, 0.80, 0.06), Vector3(0.9, 0.16, -0.95), 0.005, 0.005, Color("c9b68a"), 5)
			lp.rod(Vector3(0.9, 0.16, -0.95), Vector3(-0.9, 0.16, -0.95), 0.005, 0.005, Color("c9b68a"), 5)
			lp.mat = LP.WOOD
			for s in [-1.0, 1.0]:
				lp.rod(Vector3(0.9 * s, 0, -0.95), Vector3(0.9 * s, 0.24, -0.95), 0.018, 0.016, trim, 7)
		"decoy":
			lp.box(Vector3(0, 0.95, 0), Vector3(0.09, 1.9, 0.09), trim)
			lp.box(Vector3(0, 1.38, 0), Vector3(1.55, 0.07, 0.07), trim)
			lp.mat = LP.CLOTH
			var shirt := Color("8c3b2c")
			lp.tube(Transform3D(Basis(), Vector3(0, 0.85, 0)), [[0.0, 0.20, 0.14], [0.06, 0.24, 0.17], [0.35, 0.25, 0.17], [0.56, 0.24, 0.13], [0.66, 0.08, 0.07]], 14, 12, shirt)
			for s in [-1.0, 1.0]:
				lp.rod(Vector3(0.16 * s, 1.40, 0), Vector3(0.64 * s, 1.37, 0), 0.085, 0.072, shirt.lightened(0.05), 12)
				lp.rod(Vector3(0.10 * s, 0.90, 0), Vector3(0.13 * s, 0.32, 0.02), 0.095, 0.085, Color("3f5470"), 12)
				lp.mat = LP.CLOTH
				for i in 7:
					var a := i * 0.9
					lp.rod(Vector3(0.64 * s, 1.37, 0), Vector3((0.78 + 0.03 * (i % 3)) * s, 1.34 + cos(a) * 0.07, sin(a) * 0.07), 0.008, 0.003, Color("c9ab5a"), 4)
					lp.rod(Vector3(0.13 * s, 0.34, 0.02), Vector3(0.13 * s + cos(a) * 0.08, 0.18, 0.02 + sin(a) * 0.08), 0.008, 0.003, Color("c9ab5a"), 4)
				lp.mat = LP.CLOTH
			lp.ball(Vector3(0, 1.66, 0), Vector3(0.15, 0.17, 0.15), Color("bba878"), 14, 10)
			lp.rod(Vector3(0, 1.50, 0), Vector3(0, 1.535, 0), 0.095, 0.095, Color("6f5233"), 12)
			for s in [-1.0, 1.0]:
				for q in [-0.7, 0.7]:
					lp.box(Vector3(0.055 * s, 1.69, -0.137), Vector3(0.05, 0.011, 0.012), Color("2a211b"), Basis(Vector3.BACK, q))
			for i in 5:
				lp.box(Vector3(-0.05 + i * 0.025, 1.595 + 0.012 * absf(i - 2), -0.138), Vector3(0.008, 0.028, 0.012), Color("2a211b"))
			lp.mat = LP.LEATHER
			lp.tube(Transform3D(Basis(Vector3.BACK, 0.08), Vector3(0, 1.76, 0)), [[0.0, 0.27, 0.27], [0.012, 0.25, 0.25], [0.02, 0.14, 0.14], [0.13, 0.12, 0.12], [0.15, 0.001, 0.001]], 18, 8, Color("6d5233"))
		"generator":
			lp.mat = LP.METAL
			for z in [-0.34, 0.34]:
				lp.rod(Vector3(-0.56, 0.06, z), Vector3(0.56, 0.06, z), 0.026, 0.026, Color("2c2f31"), 10)
				lp.rod(Vector3(-0.56, 0.80, z), Vector3(0.56, 0.80, z), 0.022, 0.022, Color("2c2f31"), 10)
				for x in [-0.56, 0.56]:
					lp.rod(Vector3(x, 0.06, z), Vector3(x, 0.80, z), 0.022, 0.022, Color("2c2f31"), 10)
			lp.slab(Vector3(-0.22, 0.33, 0), Vector3(0.52, 0.42, 0.46), Color("5b6165"), 0.03)
			for i in 6:
				lp.box(Vector3(-0.42 + i * 0.08, 0.33, 0), Vector3(0.018, 0.46, 0.50), Color("6f767a"))
			lp.rod(Vector3(0.06, 0.32, 0), Vector3(0.46, 0.32, 0), 0.19, 0.19, Color("4b5054"), 18)
			lp.rod(Vector3(-0.44, 0.52, 0.27), Vector3(-0.08, 0.52, 0.27), 0.05, 0.05, Color("7a5a48"), 12)
			lp.mat = LP.PAINT
			lp.slab(Vector3(-0.02, 0.70, 0), Vector3(0.86, 0.20, 0.52), Color("c4402c"), 0.05)
			lp.mat = LP.METAL
			lp.rod(Vector3(0.18, 0.80, 0), Vector3(0.18, 0.83, 0), 0.05, 0.05, Color("2c2f31"), 14)
			lp.mat = LP.PLASTIC
			lp.slab(Vector3(0.40, 0.44, 0.26), Vector3(0.26, 0.26, 0.05), Color("26292b"), 0.01)
			for i in 2:
				lp.box(Vector3(0.35 + i * 0.10, 0.44, 0.29), Vector3(0.06, 0.06, 0.01), Color("d9d2bd"))
		"lamp":
			lp.mat = LP.METAL
			lp.rod(Vector3(0, 0.0, 0), Vector3(0, 0.05, 0), 0.20, 0.18, Color("33373a"), 16)
			lp.rod(Vector3(0, 0.05, 0), Vector3(0, 2.05, 0), 0.026, 0.022, Color("4b5054"), 10)
			lp.tube(Transform3D(Basis(), Vector3(0, 2.02, 0)), [[0.0, 0.24, 0.24], [0.05, 0.20, 0.20], [0.14, 0.08, 0.08], [0.17, 0.03, 0.03], [0.18, 0.001, 0.001]], 18, 8, Color("3f5a50"))
		"efence":
			for x in [-1.4, 0.0, 1.4]:
				lp.box(Vector3(x, 0.66, 0), Vector3(0.09, 1.4, 0.09), trim)
			lp.mat = LP.PLASTIC
			for x in [-1.4, 0.0, 1.4]:
				for i in 5:
					lp.rod(Vector3(x, 0.24 + i * 0.25, 0.045), Vector3(x, 0.24 + i * 0.25, 0.085), 0.022, 0.018, Color("e4dfcf"), 8)
			lp.mat = LP.METAL
			for i in 5:
				lp.rod(Vector3(-1.5, 0.24 + i * 0.25, 0.07), Vector3(1.5, 0.24 + i * 0.25, 0.07), 0.006, 0.006, Color("b8bcbc"), 6)
			lp.mat = LP.PAINT
			lp.box(Vector3(0.7, 0.88, 0.085), Vector3(0.30, 0.22, 0.008), Color("e0b92e"))
			lp.tri(Vector3(0.72, 0.96, 0.092), Vector3(0.64, 0.86, 0.092), Vector3(0.70, 0.86, 0.092), Color("1d1d1d"))
			lp.tri(Vector3(0.76, 0.90, 0.092), Vector3(0.70, 0.90, 0.092), Vector3(0.68, 0.80, 0.092), Color("1d1d1d"))
		"pump":
			lp.mat = LP.CONCRETE
			lp.slab(Vector3(0, 0.08, 0), Vector3(1.0, 0.16, 1.0), Color("8f8a80"), 0.02)
			lp.mat = LP.PAINT
			lp.rod(Vector3(0, 0.16, 0), Vector3(0, 0.95, 0), 0.10, 0.09, Color("2f5f74"), 16)
			lp.rod(Vector3(0, 0.95, 0), Vector3(0, 1.06, 0), 0.13, 0.11, Color("2f5f74").lightened(0.08), 16)
			lp.rod(Vector3(0, 0.72, 0.06), Vector3(0, 0.66, 0.42), 0.045, 0.045, Color("2f5f74"), 12)
			lp.rod(Vector3(0, 0.67, 0.41), Vector3(0, 0.55, 0.43), 0.045, 0.040, Color("2f5f74"), 12)
			lp.mat = LP.METAL
			lp.slab(Vector3(0.30, 0.36, -0.18), Vector3(0.30, 0.38, 0.34), Color("5b6165"), 0.02)
		"flame_trap":
			lp.mat = LP.METAL
			lp.slab(Vector3(0, 0.05, 0), Vector3(1.0, 0.10, 1.0), Color("4b5054"), 0.015)
			for i in 3:
				for k in 3:
					lp.rod(Vector3(-0.3 + i * 0.3, 0.09, -0.3 + k * 0.3), Vector3(-0.3 + i * 0.3, 0.15, -0.3 + k * 0.3), 0.035, 0.022, Color("1f2123"), 10)
			lp.mat = LP.PAINT
			for x in [-0.46, 0.46]:
				for i in 4:
					lp.box(Vector3(x, 0.102, -0.37 + i * 0.25), Vector3(0.05, 0.006, 0.12), Color("e0b92e"))
			lp.rod(Vector3(0.62, 0.0, 0.1), Vector3(0.62, 0.42, 0.1), 0.10, 0.10, Color("b8452c"), 14)
		_:
			return false
	return true

## Courses of uneven brick and stone, with a mouth at the front.
static func _bricks(lp: LP, foot: Vector3, size: Vector3, mouth: bool) -> void:
	lp.mat = LP.CONCRETE
	lp.box(foot + Vector3(0, size.y / 2, -0.05 if mouth else 0.0), size - Vector3(0.08, 0.0, 0.18 if mouth else 0.08), Color("2b211c"))
	var rows := roundi(size.y / 0.155)
	var h := size.y / rows
	for side in 4:
		var wide := size.x if side % 2 == 0 else size.z
		var deep := size.z if side % 2 == 0 else size.x
		var b := Basis(Vector3.UP, side * PI / 2)
		var n := roundi(wide / 0.26)
		for i in rows:
			for k in n:
				var x := -wide / 2 + wide / n * (k + 0.5 + (0.25 if i % 2 else -0.25) * (1.0 if k > 0 and k < n - 1 else 0.0))
				var y := h * (i + 0.5)
				if mouth and side == 0 and absf(x) < 0.38 and y > 0.24 and y < 0.86:
					continue
				var c := Color("744434").lerp(Color("6d665f"), lp.rng.randf() * 0.8).darkened(lp.rng.randf() * 0.15)
				lp.box(foot + b * Vector3(x, y, deep / 2 - 0.05), Vector3(wide / n * 0.94, h * 0.90, 0.10 + lp.rng.randf() * 0.02), c, b)

static func leaf(kind: String, grade: int) -> ArrayMesh:
	var lp := LP.new(43)
	lp.mat = [LP.WOOD, LP.METAL, LP.METAL][grade]
	var col: Color = [Color("7d5a38"), Color("6d777b"), Color("565f66")][grade]
	if kind == "gate":
		for i in 9:
			lp.box(Vector3(0.16 + i * 0.301, 1.22, 0), Vector3(0.285, 2.3, 0.07), col.darkened(0.07 * (i % 2)))
		for y in [0.45, 1.95]:
			lp.box(Vector3(1.36, y, 0.05), Vector3(2.68, 0.16, 0.06), col.darkened(0.3))
		lp.box(Vector3(1.36, 1.2, 0.05), Vector3(2.95, 0.14, 0.05), col.darkened(0.3), Basis(Vector3.BACK, 0.51))
		lp.mat = LP.METAL
		lp.box(Vector3(2.5, 1.2, 0.10), Vector3(0.36, 0.08, 0.06), Color("b8a766"))
	else:
		for i in 4:
			lp.box(Vector3(-0.52 + i * 0.347, 0.0, 0.62), Vector3(0.335, 0.06, 1.24), col.darkened(0.06 * (i % 2)))
		for z in [0.2, 1.05]:
			lp.box(Vector3(0, 0.04, z), Vector3(1.34, 0.03, 0.12), col.darkened(0.3))
		lp.mat = LP.METAL
		lp.rod(Vector3(-0.1, 0.07, 1.08), Vector3(0.1, 0.07, 1.08), 0.014, 0.014, Color("b8a766"), 8)
	return lp.mesh()

## The bits that move or light up when there is power.
static func extra(kind: String) -> Node3D:
	var root := Node3D.new()
	match kind:
		"lamp":
			var on := Node3D.new()
			on.name = "On"
			root.add_child(on)
			var b := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.055
			sm.height = 0.11
			b.mesh = sm
			b.position.y = 2.01
			b.material_override = LP.glow(Color("ffe2ae"), 5.0)
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			on.add_child(b)
			var l := OmniLight3D.new()
			l.light_color = Color("ffdfae")
			l.omni_range = 13.0
			l.light_energy = 2.6
			l.distance_fade_enabled = true
			l.distance_fade_begin = 70.0
			l.position.y = 1.92
			on.add_child(l)
		"pump":
			var lp := LP.new(6)
			lp.mat = LP.METAL
			lp.rod(Vector3(0, 0, -0.42), Vector3(0, 0, 0.30), 0.022, 0.028, Color("5b6165"), 10)
			lp.rod(Vector3(0, 0, 0.0), Vector3(0, -0.16, 0.0), 0.02, 0.02, Color("8b9094"), 8)
			lp.ball(Vector3(0, 0, -0.44), Vector3.ONE * 0.06, Color("a33a28"), 10, 7)
			var n := lp.node()
			n.name = "Beam"
			n.position.y = 1.17
			root.add_child(n)
		"efence", "flame_trap", "generator":
			if kind != "generator":
				var e := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.035
				sm.height = 0.07
				e.mesh = sm
				e.material_override = LP.glow(Color("63ff8a"), 3.0)
				e.position = Vector3(1.4, 1.40, 0) if kind == "efence" else Vector3(0.62, 0.46, 0.1)
				e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				e.name = "On"
				root.add_child(e)
	return root
