class_name Outskirts
extends Node3D
## The places beyond the middle of town: clinic, hardware yard, caravan park,
## footy oval, corn field, a crashed helicopter and an army camp.
## Built from the same parts as the town, by TownMap and Dressing.

const HELI := Vector3(116, 0, -116)
const CAMP := Vector3(-118, 0, -116)
const OVAL := Vector3(-114, 0, 110)
const CORN := Rect2(98, 100, 46, 42)

## Names for the paper map.
const PLACES := [["YOUR BLOCK", 16, 40], ["Servo", -30, -29], ["Store", 16, -29], ["Police", 42, -29], ["Clinic", 64.5, -32], ["Mechanic", -60, -35], ["School", -6, -80],
	["Farm", 38, 60], ["Dam", 82, 74], ["Silos", 82, -55], ["Hardware", 114, -32], ["Caravan park", -121, 44], ["Footy oval", -114, 110], ["Corn field", 121, 121], ["Crash site", 116, -126], ["Army camp", -118, -128]]

## Who hangs about where. They turn up when someone comes near, once a day.
const HAUNTS := [
	{"at": Vector3(-114, 0, 108), "who": ["runner", "runner", "walker", "walker", "runner"]},
	{"at": Vector3(120, 0, 120), "who": ["crawler", "crawler", "crawler", "crawler", "walker"]},
	{"at": Vector3(114, 0, -112), "who": ["spitter", "riot", "walker", "walker"]},
	{"at": Vector3(-116, 0, -112), "who": ["riot", "riot", "walker", "spitter", "riot"]},
	{"at": Vector3(-124, 0, 28), "who": ["bloater", "walker", "walker", "crawler"]},
	{"at": Vector3(114, 0, -10), "who": ["walker", "bloater", "walker"]},
	{"at": Vector3(64, 0, -12), "who": ["screamer", "walker", "walker"]},
]

const RED := Color("a8402a")      # a full fuel drum

var town: TownMap
var d: Dressing
var corn := []              # where each stalk stands

static func in_corn(p: Vector3) -> bool:
	return CORN.has_point(Vector2(p.x, p.z)) and not _lane(p.x, p.z)

## Mown lanes that wind through the corn.
static func _lane(x: float, z: float) -> bool:
	var u := x - CORN.position.x
	var v := z - CORN.position.y
	if Vector2(u - 23, v - 21).length() < 5.5:
		return true
	return absf(v - 21.0 - sin(u * 0.28) * 7.0) < 1.5 or absf(u - 23.0 - sin(v * 0.33) * 8.0) < 1.5 or absf(u - 8.0) < 1.2 and v > 10.0 or absf(v - 35.0) < 1.2 and u > 7.0 and u < 34.0

func buildings() -> void:
	var tin := Color("8f9a9b")
	# clinic, next to the police station
	town._house(57, -27, 5, 4, {"s": "NWDNN", "n": "WNWWN", "w": "WNNW", "e": "WWNW"}, Color("d9dcd6"), Color("4d6b6a"),
		{"tiles": true, "trim": Color("2f7f7a"), "lining": Color("a8bdb6"), "inner": [[3, 0, 1, "W"], [3, 1, 1, "D"], [3, 2, 1, "W"], [3, 3, 1, "W"]]})
	town._put("medical", "cupboard", 59.0, -26.4, 0); town._put("medical", "locker", 71.5, -23.5, -90); town._put("medical", "fridge", 67.2, -26.3, 0)
	town._board(Vector3(64.5, 2.68, -14.82), "PINEBROOK MEDICAL CLINIC", Color("2f7f7a"), 7.4)
	# hardware shop out east
	town._house(105, -27, 5, 4, {"s": "NWDDN", "n": "WNWDW", "w": "WWNW", "e": "WDWW"}, Color("b5b08a"), Color("3f6a45"),
		{"skin": LP.TIN, "trim": Color("3f6a45"), "lining": Color.BLACK, "floor": Color("807c72")})
	for x in [108.4, 112.6]:
		town._put("hardware", "shelf", x, -23.4, 90)
	town._put("hardware", "toolbox", 119.3, -17.6, -90); town._put("hardware", "crate", 125.0, -25.2, 15)
	town._board(Vector3(112.5, 2.7, -14.82), "PINEBROOK HARDWARE & TIMBER", Color("3f6a45"), 8.6)
	# caravan park, west
	town._house(-144, 15, 3, 2, {"n": "NDW", "s": "WNW", "w": "WN", "e": "WW"}, Color("c7b48c"), Color("7a4436"), {"tiles": true, "trim": Color("7a4436"), "lining": Color("b3b6a2")})
	town._put("camp", "cupboard", -136.2, 18.3, -90)
	town._sign_post(Vector3(-106.5, 0, 9.4), "GUM TREE\nCARAVAN PARK\nPool closed", 0.0)
	# clubrooms at the oval
	town._house(-105, 132, 4, 3, {"n": "NDNN", "s": "WWNW", "w": "WNW", "e": "WWW"}, Color("5d6f86"), Color("8a2f33"),
		{"veranda": "n", "trim": Color("e3ddc8"), "lining": Color("8c98a4"), "floor": Color("7d7a72")})
	town._put("club", "fridge", -104.2, 140.1, 180); town._put("club", "locker", -93.8, 136.0, -90); town._put("club", "cupboard", -100.5, 140.3, 180)
	# loot lying about
	town._put("army", "crate", HELI.x - 5.5, HELI.z + 4.5, 40); town._put("army", "crate", HELI.x + 7.5, HELI.z + 2.0, -25); town._put("medical", "crate", HELI.x - 9.0, HELI.z - 3.0, 100)
	town._put("army", "locker", CAMP.x - 8.6, CAMP.z - 6.3, 0); town._put("army", "crate", CAMP.x + 9.0, CAMP.z - 5.0, -60); town._put("medical", "crate", CAMP.x + 5.6, CAMP.z + 7.6, 200)
	town._put("army", "crate", CAMP.x, CAMP.z - 9.0, 10)
	town._put("camp", "crate", CORN.position.x + 25.5, CORN.position.y + 23.0, 210); town._put("fuel", "toolbox", CORN.position.x + 19.5, CORN.position.y + 19.0, 60)
	town._put("fuel", "toolbox", -52.4, -18.4, -90); town._put("fuel", "crate", 44.0, 64.0, 5)
	# dirt tracks out to them: bare ground, no trees
	var k := town.keep_clear
	k.append(Rect2(-112, -114, 224, 5)); k.append(Rect2(-90, 112.5, 188, 5))
	k.append(Rect2(-146, 8, 42, 42)); k.append(Rect2(OVAL.x - 29, OVAL.z - 22, 58, 44)); k.append(CORN.grow(1.0))
	k.append(Rect2(HELI.x - 13, HELI.z - 9, 26, 19)); k.append(Rect2(CAMP.x - 14, CAMP.z - 13, 28, 27)); k.append(Rect2(120, -30, 19, 20)); k.append(Rect2(56, -15, 18, 9))

func dress(p_dressing: Dressing) -> void:
	d = p_dressing
	_clinic()
	_hardware()
	_caravans()
	_oval()
	_corn_field()
	_helicopter()
	_army_camp()

# === clinic ===============================================================

func _hospital_bed(x: float, z: float, yaw: float, messy: bool) -> void:
	var p := Vector3(x, Dressing.F, z)
	d._open("hospital_bed", p)
	var k := d._kit(p, yaw)
	var steel := Color("a8afae")
	for a in [-0.42, 0.42]:
		for b in [-0.95, 0.95]:
			k.rod(LP.METAL, Vector3(a, 0.08, b), Vector3(a, 0.55, b), 0.018, steel)
			k.ball(LP.RUBBER, Vector3(a, 0.05, b), Vector3(0.03, 0.05, 0.05), Color("1d1e1f"), 8)
		k.rod(LP.METAL, Vector3(a, 0.88, -0.6), Vector3(a, 0.88, 0.3), 0.012, steel)
		for b in [-0.6, 0.3]:
			k.rod(LP.METAL, Vector3(a, 0.5, b), Vector3(a, 0.88, b), 0.01, steel)
	k.slab(LP.METAL, Vector3(0, 0.5, 0), Vector3(0.88, 0.06, 1.98), steel.darkened(0.2), 0.01)
	k.slab(LP.CLOTH, Vector3(0, 0.62, 0.25), Vector3(0.84, 0.16, 1.4), Color("cfd4cd"), 0.05)
	k.slab(LP.CLOTH, Vector3(0, 0.74, -0.68), Vector3(0.84, 0.15, 0.7), Color("cfd4cd"), 0.05, Basis(Vector3.RIGHT, 0.45))
	k.ball(LP.CLOTH, Vector3(0, 0.90, -0.78), Vector3(0.28, 0.08, 0.18), Color("e3e2d8"))
	k.slab(LP.CLOTH, Vector3(0.1 if messy else 0.0, 0.71, 0.45), Vector3(0.88, 0.04, 0.95), Color("7fa8a4"), 0.02, Basis(Vector3.UP, 0.3 if messy else 0.0))
	# drip stand
	k.rod(LP.METAL, Vector3(0.62, 0, -0.8), Vector3(0.62, 1.8, -0.8), 0.012, steel)
	k.rod(LP.METAL, Vector3(0.50, 1.8, -0.8), Vector3(0.74, 1.8, -0.8), 0.008, steel)
	k.slab(LP.PLASTIC, Vector3(0.52, 1.62, -0.8), Vector3(0.12, 0.22, 0.03), Color("c9d6d2"), 0.012)
	k.rod(LP.RUBBER, Vector3(0.52, 1.5, -0.8), Vector3(0.38, 0.80, -0.35), 0.004, Color("b9b2a4"))
	d._solid(p, Vector3(0.95, 0.9, 2.0), deg_to_rad(yaw))
	d._shut()

func _clinic() -> void:
	d._counter(63.0, -18.2, 0, 2.6)
	for i in 4:
		var c := Vector3(58.0, Dressing.F, -22.6 + i * 0.75)
		d._open("chair", c)
		var k := d._kit(c, 90)
		k.slab(LP.PLASTIC, Vector3(0, 0.44, 0), Vector3(0.52, 0.05, 0.5), Color("3f6f86"), 0.02)
		k.slab(LP.PLASTIC, Vector3(0, 0.78, -0.24), Vector3(0.52, 0.5, 0.04), Color("3f6f86"), 0.02, Basis(Vector3.RIGHT, -0.15))
		for x in [-0.2, 0.2]:
			k.rod(LP.METAL, Vector3(x, 0, 0.2), Vector3(x, 0.42, 0), 0.012, Color("9aa0a0"))
		d._solid(c, Vector3(0.55, 0.9, 0.7))
		d._shut()
	_hospital_bed(68.2, -17.0, 180, true); _hospital_bed(70.4, -17.0, 180, false); _hospital_bed(61.7, -25.2, 90, true)
	# a curtain half pulled
	var ck := d._kit(Vector3(69.3, 0, -17.0), 90)
	ck.rod(LP.METAL, Vector3(-1.2, 2.2, 0), Vector3(1.2, 2.2, 0), 0.012, Color("a8afae"))
	for i in 9:
		ck.slab(LP.CLOTH, Vector3(-1.1 + i * 0.13, 1.25, 0.04 * (i % 2)), Vector3(0.14, 1.85, 0.02), Color("8fb3ad").darkened(0.08 * (i % 2)), 0.008)
	d._picture(62.0, 1.65, -26.87, 0, 0.7, 0.9)
	d._litter_inside(61.5, -21, 8, 9, 18); d._litter_inside(69, -21, 5, 9, 12)
	d._poster(Vector3(60.0, 1.6, -14.84), 0, "WASH HANDS", "Bitten? Tell a\nnurse at once")
	d._paint_words(Vector3(69.0, 0.6, -14.84), 0, "NO DOCTORS LEFT", 58, Color("4a1410"), false, 0.03)
	# big red cross on a post
	var s := Vector3(73.6, 0, -13.0)
	var sk := d._kit(s)
	sk.rod(LP.METAL, Vector3.ZERO, Vector3(0, 3.6, 0), 0.05, Color("9aa0a0"))
	sk.slab(LP.PLASTIC, Vector3(0, 3.7, 0), Vector3(1.3, 1.3, 0.16), Color("e4e6e0"), 0.03)
	sk.box(LP.PAINT, Vector3(0, 3.7, 0.085), Vector3(0.9, 0.28, 0.01), Color("b3261e")); sk.box(LP.PAINT, Vector3(0, 3.7, 0.086), Vector3(0.28, 0.9, 0.01), Color("b3261e"))
	d._solid(s, Vector3(0.2, 3.6, 0.2))
	_ambulance(Vector3(60.0, 0, -10.6), 98)
	for q in [Vector3(66.5, 0, -12.6), Vector3(67.3, 0, -12.2)]:
		d._bag(q, 0.9)

func _ambulance(p: Vector3, yaw: float) -> void:
	var k := d._kit(p, yaw)
	var white := Color("dfe1da")
	k.slab(LP.CAR, Vector3(0, 1.42, 0.65), Vector3(2.05, 2.0, 3.6), white, 0.07)
	k.slab(LP.CAR, Vector3(0, 1.0, -1.75), Vector3(1.9, 1.05, 1.5), white, 0.10)
	k.slab(LP.EYE, Vector3(0, 1.72, -1.42), Vector3(1.75, 0.75, 0.05), Color("1b2224"), 0.02, Basis(Vector3.RIGHT, 0.5))
	k.slab(LP.CAR, Vector3(0, 1.85, -1.12), Vector3(1.85, 0.5, 0.35), white, 0.05)
	for s in [-1.0, 1.0]:
		k.box(LP.CAR, Vector3(1.03 * s, 1.15, 0.65), Vector3(0.012, 0.26, 3.5), Color("b3261e"))
		for i in 9:
			k.box(LP.PAINT, Vector3(1.036 * s, 0.86, -0.95 + i * 0.4), Vector3(0.012, 0.2, 0.2), Color("d9c63a") if i % 2 else Color("b3261e"))
		k.slab(LP.EYE, Vector3(0.955 * s, 1.35, -1.75), Vector3(0.02, 0.35, 0.8), Color("1b2224"), 0.01)
		k.slab(LP.LAMP, Vector3(0.62 * s, 0.95, -2.5), Vector3(0.36, 0.18, 0.04), Color("d9d6c4"), 0.02)
		k.lp.mat = LP.RUBBER
		for z in [-1.75, 1.55]:
			var w := Transform3D(Basis(Vector3.BACK, PI / 2 * s), Vector3(0.86 * s, 0.36, z))
			k.tube(LP.RUBBER, w, [[-0.12, 0.001, 0.001], [-0.12, 0.33, 0.33], [-0.09, 0.36, 0.36], [0.09, 0.36, 0.36], [0.12, 0.31, 0.31], [0.12, 0.22, 0.22], [0.09, 0.20, 0.20], [0.09, 0.001, 0.001]], Color("1a1b1c"), 20, 14)
	k.slab(LP.RUBBER, Vector3(0, 0.55, -2.52), Vector3(1.9, 0.22, 0.14), Color("33373a"), 0.03)
	k.slab(LP.PLASTIC, Vector3(0, 2.12, -1.1), Vector3(1.4, 0.14, 0.26), Color("2f4f9c"), 0.04)
	# back doors open, stretcher half out
	for s in [-1.0, 1.0]:
		k.slab(LP.CAR, Vector3(1.38 * s, 1.42, 2.78), Vector3(0.95, 1.8, 0.05), white, 0.02, Basis(Vector3.UP, -0.75 * s))
	k.slab(LP.EYE, Vector3(0, 1.42, 2.455), Vector3(1.85, 1.75, 0.01), Color("101314"), 0.002)
	k.slab(LP.CLOTH, Vector3(0, 0.95, 3.0), Vector3(0.6, 0.10, 1.9), Color("c9c7b4"), 0.03, Basis(Vector3.RIGHT, 0.18))
	var front := Basis(Vector3.UP, deg_to_rad(yaw))
	for s in [-1.0, 1.0]:
		d._paint_words(p + front * Vector3(1.045 * s, 1.75, 0.6), yaw + 90.0 * s, "AMBULANCE", 70, Color("b3261e"))
	d._solid(p, Vector3(2.1, 2.4, 5.1), deg_to_rad(yaw))

# === hardware and timber yard =============================================

func _hardware() -> void:
	d._counter(117.4, -23.6, -90, 2.4)
	d._rack(109.6, -25.9, 0); d._rack(113.6, -25.9, 0); d._rack(106.0, -19.0, 90)
	d._litter_inside(112.5, -20, 12, 9, 18)
	var r := d._at(Vector3(128, 0, -20)).rng
	# racks of timber
	for i in 3:
		var p := Vector3(126.0 + i * 4.6, 0, -18.5)
		var k := d._kit(p)
		for z in [-2.2, 0.0, 2.2]:
			for s in [-1.0, 1.0]:
				k.box(LP.METAL, Vector3(0.75 * s, 1.1, z), Vector3(0.08, 2.2, 0.08), Color("8a5a2c"))
			for y in [0.35, 1.15, 1.95]:
				k.box(LP.METAL, Vector3(0, y, z), Vector3(1.5, 0.07, 0.07), Color("8a5a2c"))
		for y in [0.40, 1.20, 2.0]:
			for q in 5:
				for h in (3 if y < 1.9 else 1 + q % 2):
					if r.randf() < 0.85:
						k.box(LP.WOOD, Vector3(-0.56 + q * 0.28, y + 0.05 + h * 0.105, r.randf_range(-0.15, 0.15)), Vector3(0.24, 0.095, 5.2 + r.randf_range(-0.3, 0.3)), Color("c09a62").darkened(r.randf() * 0.25))
		d._solid(p, Vector3(1.6, 2.2, 5.0))
	# pallets, bricks, gravel
	for i in 3:
		var p := Vector3(122.6, 0, -13.6 - i * 2.0)
		var k := d._kit(p, 4.0 * i)
		for y in 3 - i:
			for q in 6:
				k.box(LP.WOOD, Vector3(-0.5 + q * 0.2, 0.12 + y * 0.15, 0), Vector3(0.12, 0.025, 1.1), Color("a58a5c"))
			for z in [-0.48, 0.0, 0.48]:
				k.box(LP.WOOD, Vector3(0, 0.06 + y * 0.15, z), Vector3(1.12, 0.09, 0.08), Color("8d7550"))
		if i == 1:
			for y in 5:
				for a in 4:
					for b in 5:
						k.slab(LP.BRICK, Vector3(-0.36 + a * 0.24, 0.40 + y * 0.085, -0.42 + b * 0.21), Vector3(0.23, 0.08, 0.2), Color("9c5138").darkened(r.randf() * 0.2), 0.006)
		d._solid(p, Vector3(1.15, 0.9 if i == 1 else 0.45, 1.15))
	var g := Vector3(133.5, 0, -25.5)
	var gk := d._kit(g)
	for i in 5:
		gk.ball(LP.CONCRETE, Vector3(r.randf_range(-0.9, 0.9), 0.1, r.randf_range(-0.7, 0.7)), Vector3(1.7, 1.0 - i * 0.12, 1.5), Color("8b857a").darkened(0.06 * i), 12)
	d._solid(g, Vector3(3.4, 0.9, 3.0))
	_shipping_box(Vector3(127.6, 0, -26.0), 90, Color("a8482f"))
	var lp := LP.new(77)
	lp.mat = LP.WOOD
	for f in [[120.5, -29.5, 138, -29.5], [138, -29.5, 138, -11], [126, -11, 138, -11]]:
		town._fence(lp, Vector3(f[0], 0, f[1]), Vector3(f[2], 0, f[3]))
	for q in [Vector3(134.6, 0, -15.0), Vector3(135.3, 0, -15.6), Vector3(134.8, 0, -16.2), Vector3(122.0, 0, -28.0)]:
		d._drum(q, RED)
	d._cone(Vector3(121.0, 0, -11.0)); d._cone(Vector3(125.2, 0, -10.8), true)

func _shipping_box(p: Vector3, yaw: float, col: Color) -> void:
	var k := d._kit(p, yaw)
	for i in 20:
		var z := -2.9 + i * 0.305
		for s in [-1.0, 1.0]:
			k.box(LP.CAR, Vector3((1.18 + 0.03 * (i % 2)) * s, 1.3, z), Vector3(0.05, 2.45, 0.31), col.darkened(0.12 * (i % 2)))
		k.box(LP.CAR, Vector3(0, 2.55 + 0.02 * (i % 2), z), Vector3(2.42, 0.05, 0.31), col.darkened(0.1 * (i % 2)))
	for i in 8:
		k.box(LP.CAR, Vector3(-1.05 + i * 0.30, 1.3, -3.03 - 0.03 * (i % 2)), Vector3(0.30, 2.45, 0.05), col.darkened(0.1 * (i % 2)))
	k.box(LP.WOOD, Vector3(0, 0.08, 0), Vector3(2.36, 0.08, 6.0), Color("6e5a45"))
	for s in [-1.0, 1.0]:
		k.box(LP.CAR, Vector3(1.18 * s, 1.3, 3.05), Vector3(0.12, 2.6, 0.12), col.darkened(0.25))
		k.slab(LP.CAR, Vector3(1.75 * s, 1.3, 3.25), Vector3(1.12, 2.4, 0.06), col.darkened(0.05), 0.01, Basis(Vector3.UP, 0.25 * -s))
	k.box(LP.CAR, Vector3(0, 2.55, 3.05), Vector3(2.4, 0.14, 0.12), col.darkened(0.25))
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	for s in [-1.0, 1.0]:
		d._solid(p + b * Vector3(1.2 * s, 0, 0), Vector3(0.12, 2.6, 6.1), deg_to_rad(yaw))
	d._solid(p + b * Vector3(0, 0, -3.03), Vector3(2.4, 2.6, 0.12), deg_to_rad(yaw))
	BuildKit.add_box_shape(town._colliders, Transform3D(b, p), Vector3(0, 2.6, 0), Vector3(2.42, 0.1, 6.1))

# === caravan park =========================================================

func _caravan(p: Vector3, yaw: float, stripe: Color, loot := "") -> void:
	var k := d._kit(p, yaw)
	var cream := Color("ddd6c2")
	k.slab(LP.ENAMEL, Vector3(0, 1.35, 0), Vector3(4.6, 1.85, 2.1), cream, 0.26)
	k.slab(LP.ENAMEL, Vector3(0, 1.02, 0), Vector3(4.64, 0.26, 2.14), stripe, 0.03)
	k.slab(LP.METAL, Vector3(0, 0.46, 0), Vector3(4.2, 0.1, 1.9), Color("4a4f50"), 0.01)
	for q in [[-1.35, 1.03], [1.25, 1.03], [-0.9, -1.03], [1.0, -1.03]]:
		k.slab(LP.EYE, Vector3(q[0], 1.6, q[1] * 1.022), Vector3(0.9, 0.55, 0.02), Color("1c2426"), 0.01)
		for s in [-1.0, 1.0]:
			k.box(LP.CLOTH, Vector3(q[0] + 0.34 * s, 1.6, q[1] * 1.030), Vector3(0.16, 0.5, 0.01), Color("a8714e"))
	k.slab(LP.EYE, Vector3(2.305, 1.65, 0), Vector3(0.02, 0.55, 1.3), Color("1c2426"), 0.01)
	# door ajar and a step
	k.slab(LP.ENAMEL, Vector3(0.05, 1.25, 1.06), Vector3(0.7, 1.55, 0.02), Color("171a1b"), 0.02)
	k.slab(LP.ENAMEL, Vector3(-0.42, 1.25, 1.38), Vector3(0.7, 1.55, 0.04), cream.darkened(0.06), 0.02, Basis(Vector3.UP, 1.15))
	k.slab(LP.WOOD, Vector3(0.05, 0.22, 1.4), Vector3(0.8, 0.08, 0.4), Color("7a5f40"))
	# wheels, tow bar, gas bottles, roof hatch
	for s in [-1.0, 1.0]:
		k.tube(LP.RUBBER, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0.45, 0.32, 0.92 * s)), [[-0.09, 0.001, 0.001], [-0.09, 0.30, 0.30], [0.09, 0.30, 0.30], [0.09, 0.001, 0.001]], Color("1a1b1c"), 18, 8)
		k.rod(LP.METAL, Vector3(-2.2, 0.45, 0.7 * s), Vector3(-3.3, 0.45, 0), 0.035, Color("4a4f50"))
	k.rod(LP.METAL, Vector3(-3.25, 0, 0), Vector3(-3.25, 0.5, 0), 0.03, Color("8a8f8f"))
	k.slab(LP.PLASTIC, Vector3(0.6, 2.32, 0), Vector3(0.6, 0.10, 0.6), cream.lightened(0.1), 0.03)
	# striped awning
	for i in 10:
		k.box(LP.CLOTH, Vector3(-1.62 + i * 0.36, 2.02, 2.15), Vector3(0.36, 0.015, 2.35), stripe.lightened(0.15) if i % 2 else Color("e6dfca"), Basis(Vector3.RIGHT, 0.13))
	for x in [-1.75, 1.75]:
		k.rod(LP.METAL, Vector3(x, 0, 3.25), Vector3(x, 1.88, 3.25), 0.022, Color("a8afae"))
	# table and two folding chairs
	var out := k.t
	d._open("camp_table", out * Vector3(1.0, 0, 2.4))
	k = d._kit(p, yaw)
	k.slab(LP.PLASTIC, Vector3(1.0, 0.68, 2.4), Vector3(0.9, 0.035, 0.6), Color("cfcabb"))
	for a in [-0.38, 0.38]:
		k.rod(LP.METAL, Vector3(1.0 + a, 0, 2.15), Vector3(1.0 - a * 0.6, 0.67, 2.62), 0.012, Color("a8afae"))
	d._shut()
	for c in [[Vector3(1.9, 0, 2.6), -1.9], [Vector3(0.2, 0, 2.95), 0.5]]:
		d._open("chair", out * (c[0] as Vector3))
		k = d._kit(p, yaw)
		var cb := Basis(Vector3.UP, c[1])
		k.box(LP.CLOTH, c[0] + Vector3(0, 0.42, 0), Vector3(0.5, 0.03, 0.45), stripe, cb)
		k.box(LP.CLOTH, c[0] + cb * Vector3(0, 0.72, -0.25), Vector3(0.5, 0.55, 0.03), stripe, cb * Basis(Vector3.RIGHT, -0.2))
		for a in [-0.24, 0.24]:
			k.rod(LP.METAL, c[0] + cb * Vector3(a, 0, 0.24), c[0] + cb * Vector3(a, 0.98, -0.3), 0.012, Color("a8afae"))
			k.rod(LP.METAL, c[0] + cb * Vector3(a, 0, -0.24), c[0] + cb * Vector3(a, 0.45, 0.22), 0.012, Color("a8afae"))
		d._shut()
	d._solid(p, Vector3(4.6, 2.3, 2.1), deg_to_rad(yaw))
	d._gas_bottle(p + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(-2.75, 0, 0.3), Color("9aa3a0"))
	if loot != "":
		var at := p + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(-1.2, 0, 2.5)
		town._put(loot, "crate", at.x, at.z, yaw)

func _caravans() -> void:
	_caravan(Vector3(-126, 0, 18.5), 8, Color("a8482f"), "camp")
	_caravan(Vector3(-114, 0, 20), -12, Color("3f7080"))
	_caravan(Vector3(-137, 0, 31), 80, Color("5f7d42"), "camp")
	_caravan(Vector3(-111, 0, 34), -95, Color("c79a34"), "camp")
	_caravan(Vector3(-122, 0, 45), 175, Color("6a4a7a"), "fuel")
	# campfire in the middle, still smouldering, with logs to sit on
	var c := Vector3(-123, 0, 31)
	var k := d._kit(c)
	for i in 9:
		var a := TAU * i / 9
		k.ball(LP.CONCRETE, Vector3(cos(a) * 0.6, 0.09, sin(a) * 0.6), Vector3(0.18, 0.15, 0.16), Color("7b7770"), 8)
	for i in 4:
		var q := Vector3(cos(i * 1.57), 0, sin(i * 1.57))
		k.rod(LP.BARK, q * 0.5 + Vector3(0, 0.06, 0), q * -0.05 + Vector3(0, 0.5, 0), 0.06, Color("33241a"))
	for i in 3:
		var a := 0.6 + i * 2.1
		var m := Vector3(cos(a), 0, sin(a)) * 2.1
		var side := Vector3(-sin(a), 0, cos(a)) * 0.9
		k.rod(LP.BARK, m - side + Vector3(0, 0.22, 0), m + side + Vector3(0, 0.22, 0), 0.2, Color("6b5542"), -1.0, 10)
	d.fire(c + Vector3(0, 0.2, 0), 0.8)
	d._solid(c, Vector3(1.0, 0.4, 1.0))
	# coloured lights strung between poles
	var posts := [Vector3(-118.5, 0, 26), Vector3(-128.5, 0, 26), Vector3(-128, 0, 38), Vector3(-117, 0, 38.5)]
	for i in 4:
		var a: Vector3 = posts[i]
		var b: Vector3 = posts[(i + 1) % 4]
		var pk := d._kit(a)
		pk.rod(LP.WOOD, Vector3.ZERO, Vector3(0, 3.0, 0), 0.05, Color("6e5a45"))
		d._solid(a, Vector3(0.15, 3, 0.15))
		var last := a + Vector3(0, 2.95, 0)
		var wk := d._kit(Vector3(a.x, 0, a.z))
		for s in range(1, 9):
			var t := s / 8.0
			var q := a.lerp(b, t) + Vector3(0, 2.95 - sin(t * PI) * 0.6, 0)
			wk.rod(LP.RUBBER, last - a, q - a, 0.008, Color("1d1e1f"), -1.0, 4)
			last = q
			if s < 8:
				var col := [Color("ff7a4a"), Color("ffd05a"), Color("7fd08a"), Color("6fb8ff")][(s + i) % 4] as Color
				var bulb := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.045
				sm.height = 0.10
				sm.radial_segments = 8
				sm.rings = 4
				bulb.mesh = sm
				bulb.material_override = LP.glow(col, 2.2)
				bulb.position = q - Vector3(0, 0.07, 0)
				bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				bulb.visibility_range_end = 90.0
				add_child(bulb)
	d._bin(Vector3(-134.2, 0, 15.6), 0, false); d._bin(Vector3(-133.6, 0, 16.6), 20, true)
	d._litter(Vector3(-122, 0.02, 30), 8.0, 24)
	d._drum(Vector3(-107.4, 0, 24.0), RED)

# === footy oval ===========================================================

func _oval() -> void:
	var white := Color("e2dfd2")
	const RX := 26.0
	const RZ := 19.0
	var n := 46
	for i in n:
		var gate := i % 12 in [5, 6]
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := OVAL + Vector3(cos(a0) * RX, 0, sin(a0) * RZ)
		var p1 := OVAL + Vector3(cos(a1) * RX, 0, sin(a1) * RZ)
		var k := d._kit(p0)
		k.rod(LP.METAL, Vector3.ZERO, Vector3(0, 1.0, 0), 0.035, white)
		if gate:
			continue
		k.rod(LP.METAL, Vector3(0, 1.0, 0), p1 - p0 + Vector3(0, 1.0, 0), 0.03, white)
		var mid := (p0 + p1) / 2
		var way := p1 - p0
		d._solid(mid, Vector3(way.length(), 1.05, 0.08), atan2(-way.z, way.x))
	# goals: two tall posts and two short ones at each end
	for e in [-1.0, 1.0]:
		for i in 4:
			var p := OVAL + Vector3((RX - 3.0) * e, 0, -9.0 + i * 6.0)
			var tall := 9.0 if i in [1, 2] else 5.5
			var k := d._kit(p)
			k.rod(LP.PAINT, Vector3.ZERO, Vector3(0, tall, 0), 0.09, white, 0.07)
			k.tube(LP.CLOTH, Transform3D(), [[0.0, 0.16, 0.16], [0.02, 0.2, 0.2], [1.8, 0.2, 0.2], [1.82, 0.10, 0.10]], Color("8a2f33") if e < 0 else Color("2f4a72"), 14, 6)
			d._solid(p, Vector3(0.3, tall, 0.3))
	# chalk lines
	var lk := d._kit(OVAL)
	for i in 40:
		var a := TAU * i / 40
		lk.box(LP.ROADPAINT, Vector3(cos(a) * 5.0, 0.012, sin(a) * 5.0), Vector3(0.10, 0.02, 0.60), white, Basis(Vector3.UP, -a))
		if i < 30:
			lk.box(LP.ROADPAINT, Vector3(0, 0.012, -14.5 + i), Vector3(0.10, 0.02, 0.7), white)
	# scoreboard
	var s := OVAL + Vector3(16, 0, -21.5)
	var k := d._kit(s)
	for x in [-2.2, 2.2]:
		k.box(LP.WOOD, Vector3(x, 1.7, 0), Vector3(0.2, 3.4, 0.2), Color("6e5a45"))
	k.slab(LP.PAINT, Vector3(0, 3.1, 0), Vector3(5.2, 2.3, 0.14), Color("27433a"), 0.02)
	d._paint_words(s + Vector3(0, 3.75, 0.08), 0, "PINEBROOK OVAL", 70, Color("efe8d2"))
	d._paint_words(s + Vector3(0, 2.85, 0.08), 0, "HOME  11     THEM  214", 78, Color("efe8d2"))
	d._paint_words(s + Vector3(0.2, 2.35, 0.09), 0, "game over", 90, Color("8a1f1a"), false, 0.06)
	d._solid(s, Vector3(4.8, 4.2, 0.3))
	# team bench, eskies, a ball
	for x in [-6.0, 6.0]:
		d._car_seat_bench(OVAL + Vector3(x, 0, 17.0), 180)
	var bk := d._kit(OVAL + Vector3(-3.6, 0, 16.6))
	bk.slab(LP.PLASTIC, Vector3(0, 0.22, 0), Vector3(0.7, 0.42, 0.42), Color("2f6c96"), 0.03); bk.slab(LP.PLASTIC, Vector3(0.1, 0.46, 0.05), Vector3(0.72, 0.07, 0.44), white, 0.02, Basis(Vector3.UP, 0.4))
	var ball := d._kit(OVAL + Vector3(2.0, 0.09, 3.0))
	ball.ball(LP.LEATHER, Vector3.ZERO, Vector3(0.145, 0.09, 0.09), Color("a33a28"), 12)
	var sb := d._kit(Vector3(-99, 2.25, 129.30))
	sb.box(LP.PAINT, Vector3.ZERO, Vector3(5.4, 0.52, 0.05), Color("1d2230"))
	sb.box(LP.PAINT, Vector3(0, 0, -0.01), Vector3(5.24, 0.38, 0.05), Color("26304a"))
	d._paint_words(Vector3(-99, 2.25, 129.255), 180, "PINEBROOK MAGPIES", 80, Color("f4ecd8"))
	d._litter_inside(-99, 136.5, 10, 7, 16)
	d._counter(-96.4, 135.0, -90, 2.4)

# === corn =================================================================

func _corn_field() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 63
	var x := CORN.position.x
	while x < CORN.end.x:
		var z := CORN.position.y
		while z < CORN.end.y:
			var p := Vector3(x + r.randf_range(-0.2, 0.2), 0, z + r.randf_range(-0.2, 0.2))
			if not _lane(p.x, p.z) and r.randf() < 0.93:
				corn.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.85, 1.15)), p))
			z += 0.62
		x += 0.95
	# a scarecrow in the middle, watching
	var s := Vector3(CORN.position.x + 23, 0, CORN.position.y + 21)
	var k := d._kit(s, 215)
	k.rod(LP.WOOD, Vector3.ZERO, Vector3(0, 2.3, 0), 0.05, Color("6e5a45"))
	k.rod(LP.WOOD, Vector3(-0.95, 1.75, 0), Vector3(0.95, 1.75, 0), 0.04, Color("6e5a45"))
	k.tube(LP.CHECKS, Transform3D(), [[1.0, 0.22, 0.15], [1.4, 0.20, 0.14], [1.78, 0.24, 0.13], [1.86, 0.08, 0.08]], Color("7e4234"), 14, 8)
	for a in [-1.0, 1.0]:
		k.tube(LP.CHECKS, Transform3D(Basis(Vector3.BACK, PI / 2 * -a), Vector3(0.2 * a, 1.75, 0)), [[0.0, 0.09, 0.09], [0.55, 0.075, 0.075]], Color("7e4234"), 10, 4)
		for i in 5:
			k.rod(LP.HAIR, Vector3(0.75 * a, 1.75, 0), Vector3((0.95 + 0.03 * i) * a, 1.62 + 0.06 * i, 0.03 * (i - 2)), 0.008, Color("cdb97a"))
		k.tube(LP.DENIM, Transform3D(Basis(), Vector3(0.1 * a, 0, 0)), [[0.45, 0.08, 0.08], [1.05, 0.10, 0.10]], Color("44546b"), 10, 5)
	k.ball(LP.CLOTH, Vector3(0, 2.04, 0), Vector3(0.15, 0.18, 0.15), Color("b8a06e"), 14)
	for a in [-1.0, 1.0]:
		k.box(LP.CLOTH, Vector3(0.055 * a, 2.08, 0.142), Vector3(0.045, 0.012, 0.01), Color("17120f"), Basis(Vector3.BACK, 0.7)); k.box(LP.CLOTH, Vector3(0.055 * a, 2.08, 0.142), Vector3(0.045, 0.012, 0.01), Color("17120f"), Basis(Vector3.BACK, -0.7))
	for i in 7:
		k.box(LP.CLOTH, Vector3(-0.06 + i * 0.02, 1.97 + 0.012 * absf(i - 3), 0.142), Vector3(0.006, 0.03, 0.01), Color("17120f"))
	k.tube(LP.LEATHER, Transform3D(), [[2.12, 0.30, 0.30], [2.14, 0.30, 0.30], [2.15, 0.16, 0.16], [2.32, 0.12, 0.12], [2.34, 0.001, 0.001]], Color("6b5338"), 18, 10)
	d._solid(s, Vector3(0.4, 2.2, 0.4))
	d._crow(s + Vector3(0.7, 1.79, 0.5), true, 31)
	d._hay(Vector3(CORN.position.x - 3.5, 0, 121), 20, 3); d._hay(Vector3(CORN.position.x - 3.2, 0, 116.0), -15, 2)
	d._paint_words(Vector3(CORN.position.x - 0.6, 1.2, 112.0), -90, "DON'T GO IN", 80, Color("4a1410"), false, 0.05)
	var bk := d._kit(Vector3(CORN.position.x - 0.5, 0, 112.0), -90)
	bk.slab(LP.WOOD, Vector3(0, 1.2, 0), Vector3(2.0, 0.6, 0.05), Color("9b8258"))
	for a in [-0.8, 0.8]:
		bk.box(LP.WOOD, Vector3(a, 0.7, -0.05), Vector3(0.09, 1.4, 0.06), Color("6e5a45"))

## One corn plant: stalk, long curling leaves, cobs and a feathery top.
static func corn_mesh() -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var add := func(pts: Array, col: Color, up: Vector3) -> void:
		for p in pts:
			v.append(p)
			n.append(up)
			c.append(col)
			uv.append(Vector2(0, p.y))
	for s in 2:
		var base := Vector3(-0.13 + s * 0.27, 0, 0.08 - s * 0.2)
		var tall := 2.25 - s * 0.35
		for q in 3:
			var a := TAU * q / 3.0
			var o0 := Vector3(cos(a), 0, sin(a)) * 0.016
			var o1 := Vector3(cos(a + TAU / 3.0), 0, sin(a + TAU / 3.0)) * 0.016
			add.call([base + o0, base + o1, base + Vector3(0, tall, 0)], Color("8a8a4a"), o0.normalized())
		for i in 8:
			var a := i * 2.4 + s
			var o := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-o.z, 0, o.x) * 0.035
			var y := 0.35 + i * 0.21
			var long := r.randf_range(0.45, 0.7)
			var p0 := base + Vector3(0, y, 0)
			var p1 := p0 + o * long * 0.45 + Vector3(0, 0.24, 0)
			var p2 := p0 + o * long * 0.85 + Vector3(0, 0.10, 0)
			var p3 := p0 + o * long * 1.05 + Vector3(0, -0.22, 0)
			var col := Color("6f7a3c").lerp(Color("b59a56"), clampf(1.0 - y / 1.5 + r.randf_range(-0.2, 0.3), 0, 1))
			var up := (Vector3.UP + o * 0.4).normalized()
			add.call([p0 - side * 0.5, p0 + side * 0.5, p1 + side, p0 - side * 0.5, p1 + side, p1 - side], col, up)
			add.call([p1 - side, p1 + side, p2 + side * 0.8, p1 - side, p2 + side * 0.8, p2 - side * 0.8], col.lightened(0.06), up)
			add.call([p2 - side * 0.8, p2 + side * 0.8, p3], col.lightened(0.12), up)
		for i in 2:
			var a := 1.0 + i * 2.6 + s
			var o := Vector3(cos(a), 0, sin(a))
			var p := base + Vector3(0, 0.95 + i * 0.22, 0) + o * 0.03
			for q in 4:
				var b0 := Vector3(cos(TAU * q / 4), 0, sin(TAU * q / 4)) * 0.035
				var b1 := Vector3(cos(TAU * (q + 1) / 4), 0, sin(TAU * (q + 1) / 4)) * 0.035
				add.call([p + b0, p + b1, p + o * 0.07 + Vector3(0, 0.27, 0)], Color("c9a94a"), (b0 + o * 0.05).normalized())
		for i in 7:
			var a := i * 0.9
			var top := base + Vector3(0, tall - 0.06, 0)
			var o := Vector3(cos(a), 0, sin(a))
			add.call([top - o.rotated(Vector3.UP, 1.57) * 0.008, top + o.rotated(Vector3.UP, 1.57) * 0.008, top + o * 0.14 + Vector3(0, 0.22, 0)], Color("c2a45e"), Vector3.UP)
	return Nature._plain_mesh(v, n, c, uv)

# === crashed helicopter ===================================================

func _helicopter() -> void:
	var p := HELI
	# burnt ground and the furrow it dug
	var gk := d._kit(p, 25)
	var r := gk.lp.rng
	for i in 26:
		var a := r.randf() * TAU
		var q := r.randf_range(0.0, 5.0)
		gk.ball(LP.DIRT, Vector3(cos(a) * q, -0.06, sin(a) * q * 0.8), Vector3(r.randf_range(0.8, 1.9), 0.09, r.randf_range(0.7, 1.5)), Color("1f1915").lightened(r.randf() * 0.06), 10)
	for i in 9:
		gk.ball(LP.DIRT, Vector3(r.randf_range(-0.7, 0.7), -0.03, 5.0 + i * 0.9), Vector3(0.8, 0.16, 0.7), Color("4a2a1b"), 8)
	# body, nose down on its side
	var k := Dressing.Kit.new(d._at(p), p, 25)
	k.t = k.t * Transform3D(Basis(Vector3.BACK, 0.32) * Basis(Vector3.RIGHT, -0.10), Vector3(0, 0.15, 0))
	var olive := Color("4b5239")
	var along := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 1.25, 0))      # local y runs to the tail
	k.tube(LP.CAR, along, [[-3.2, 0.02, 0.02, 0, 0.35], [-3.05, 0.45, 0.35, 0, 0.30], [-2.5, 0.85, 0.72, 0, 0.12], [-1.6, 1.08, 1.02], [0.2, 1.12, 1.08], [1.7, 1.05, 1.0, 0, -0.05], [2.6, 0.6, 0.6, 0, -0.32], [3.1, 0.34, 0.36, 0, -0.45]], olive, 22, 22)
	k.tube(LP.CAR, along, [[3.1, 0.34, 0.36, 0, -0.45], [5.2, 0.24, 0.26, 0, -0.52]], olive.darkened(0.1), 14, 6)
	for s in [-1.0, 1.0]:
		k.slab(LP.EYE, Vector3(0.62 * s, 1.55, -2.35), Vector3(0.62, 0.62, 0.9), Color("151b1c"), 0.12, Basis(Vector3.UP, 0.5 * -s))
		k.slab(LP.EYE, Vector3(1.09 * s, 1.35, -0.1), Vector3(0.10, 1.35, 1.9), Color("0e1011"), 0.03)
		k.slab(LP.CAR, Vector3(1.16 * s, 1.35, 1.35), Vector3(0.06, 1.35, 1.2), olive.lightened(0.05), 0.03)
		k.rod(LP.METAL, Vector3(1.05 * s, 0.05, -2.1), Vector3(1.15 * s, 0.05, 1.6), 0.05, Color("3b3f3c"))
		for z in [-1.2, 0.9]:
			k.rod(LP.METAL, Vector3(1.1 * s, 0.05, z), Vector3(0.55 * s, 0.55, z), 0.04, Color("3b3f3c"))
	k.slab(LP.METAL, Vector3(0, 2.45, -0.1), Vector3(0.9, 0.5, 1.9), olive.darkened(0.2), 0.12)
	k.rod(LP.METAL, Vector3(0, 2.6, -0.2), Vector3(0, 3.1, -0.2), 0.09, Color("55595a"))
	for i in 4:
		var a := 0.4 + i * PI / 2
		var o := Vector3(cos(a), 0, sin(a))
		var long: float = [4.8, 2.1, 4.6, 1.5][i]
		var at := Vector3(0, 3.08, -0.2)
		k.box(LP.METAL, at + o * long * 0.30, Vector3(long * 0.62, 0.035, 0.26), Color("26292a"), Basis(Vector3.UP, -a))
		var kink := Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -0.35)
		k.box(LP.METAL, at + o * long * 0.60 + kink * Vector3(long * 0.2, 0, 0), Vector3(long * 0.42, 0.035, 0.26), Color("26292a"), kink)
	# tail torn off, further back
	var tk := Dressing.Kit.new(d._at(p), p + Vector3(-1.5, 0.3, 9.2), 70)
	tk.tube(LP.CAR, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO), [[-1.4, 0.26, 0.28], [0.8, 0.18, 0.2], [1.6, 0.14, 0.16]], olive.darkened(0.1), 14, 7)
	tk.slab(LP.CAR, Vector3(0, 0.75, 1.45), Vector3(0.10, 1.4, 0.7), olive, 0.03, Basis(Vector3.RIGHT, 0.4))
	for i in 3:
		tk.box(LP.METAL, Vector3(0.16, 0.95, 1.5), Vector3(0.03, 1.5, 0.13), Color("26292a"), Basis(Vector3.RIGHT, i * TAU / 3))
	d._solid(p + Vector3(-1.5, 0, 9.2), Vector3(0.9, 1.2, 3.2), deg_to_rad(70))
	d._solid(p, Vector3(2.4, 2.8, 5.6), deg_to_rad(25)); d._solid(p + Basis(Vector3.UP, deg_to_rad(25)) * Vector3(0, 0, 4.0), Vector3(0.7, 1.9, 2.6), deg_to_rad(25))
	var front := Basis(Vector3.UP, deg_to_rad(25))
	d.fire(p + front * Vector3(0.2, 2.5, 0.8), 1.5)
	d.fire(p + front * Vector3(-2.6, 0.1, 2.6), 0.7)
	d._smoke_column(p + Vector3(0, 5, 0), 0.45)
	for i in 14:
		var a := r.randf() * TAU
		var q := Vector3(cos(a), 0, sin(a)) * r.randf_range(4.0, 10.0)
		gk.slab(LP.RUST, q + Vector3(0, 0.06, 0), Vector3(r.randf_range(0.2, 0.8), 0.05, r.randf_range(0.2, 0.7)), olive.darkened(r.randf() * 0.5), 0.01, Basis(Vector3.UP, r.randf() * 3.0) * Basis(Vector3.RIGHT, r.randf_range(-0.3, 0.3)))
	d._suitcase(p + Vector3(6.0, 0, 6.0), Color("4b5239"))

# === army camp ============================================================

func _army_camp() -> void:
	var c := CAMP
	d._tent(c + Vector3(-7.5, 0, 3.0), 90); d._tent(c + Vector3(7.5, 0, 2.6), 90); d._tent(c + Vector3(-8.5, 0, -6.0), 0)
	for q in [[-3.5, 11.5, 0, 6, 5], [3.8, 11.5, 0, 6, 5], [-12.8, 8.5, 90, 6, 5], [12.8, 8.0, 90, 7, 5], [12.8, -4.0, 90, 6, 4], [-12.8, -3.5, 90, 7, 5], [4.5, -12.0, 0, 9, 5], [-6.0, -12.0, 0, 9, 4]]:
		d._sandbags(c + Vector3(q[0], 0, q[1]), q[2], q[3], q[4])
	d._jersey(c + Vector3(1.6, 0, 14.5), 20); d._jersey(c + Vector3(-3.4, 0, 15.0), -30)
	_watchtower(c + Vector3(4.0, 0, -6.0))
	d._fire_drum(c + Vector3(0.6, 0, 3.6))
	for q in [Vector3(-10.6, 0, 9.6), Vector3(-10.0, 0, 9.1), Vector3(10.9, 0, -8.9), Vector3(11.2, 0, 5.2)]:
		d._drum(c + q, RED)
	# flag pole, folding table with a map, ration boxes
	var k := d._kit(c)
	k.rod(LP.METAL, Vector3(-2.5, 0, 8.5), Vector3(-2.5, 6.0, 8.5), 0.04, Color("b5b9b6"))
	for i in 7:
		k.box(LP.CLOTH, Vector3(-2.35 + i * 0.18, 5.45 - i * 0.05, 8.5 + sin(i * 1.1) * 0.07), Vector3(0.19, 0.8, 0.02), Color("4b5239").darkened(0.08 * (i % 2)), Basis(Vector3.UP, cos(i * 1.1) * 0.35))
	d._solid(c + Vector3(-2.5, 0, 8.5), Vector3(0.12, 6, 0.12))
	var tb := c + Vector3(-1.8, 0, -1.6)
	var tk := d._kit(tb, 12)
	tk.slab(LP.WOOD, Vector3(0, 0.76, 0), Vector3(1.8, 0.05, 0.8), Color("7b6b48"))
	for a in [-0.8, 0.8]:
		for b in [-0.33, 0.33]:
			tk.rod(LP.METAL, Vector3(a, 0, b), Vector3(a, 0.75, b), 0.016, Color("5d6263"))
	tk.box(LP.PAPER, Vector3(-0.1, 0.79, 0), Vector3(1.0, 0.004, 0.62), Color("d3c69c"), Basis(Vector3.UP, 0.1))
	tk.slab(LP.PLASTIC, Vector3(0.65, 0.93, 0.05), Vector3(0.36, 0.28, 0.24), Color("454b38"), 0.02)
	tk.rod(LP.METAL, Vector3(0.78, 1.05, 0.0), Vector3(0.9, 1.75, 0.0), 0.005, Color("2b2d2e"))
	d._solid(tb, Vector3(1.8, 0.85, 0.8), deg_to_rad(12))
	for q in [Vector3(9.2, 0, 8.4), Vector3(10.4, 0, 8.5), Vector3(9.7, 0.55, 8.45), Vector3(-10.8, 0, -1.4)]:
		d._crate(c + q, d.k_yaw(q) * 0.05)
	var s := c + Vector3(5.6, 0, 13.6)
	var sk := d._kit(s)
	for x in [-0.8, 0.8]:
		sk.box(LP.METAL, Vector3(x, 0.8, 0), Vector3(0.06, 1.6, 0.06), Color("7f8686"))
	sk.slab(LP.PAINT, Vector3(0, 1.35, 0.04), Vector3(2.0, 0.95, 0.04), Color("4b5239"), 0.01)
	d._paint_words(s + Vector3(0, 1.35, 0.075), 0, "SAFE CAMP 7\nALL WELCOME", 34, Color("f0e9d6"))
	d._paint_words(s + Vector3(0.1, 1.3, 0.085), 0, "LOST", 120, Color("7a1a14"), false, 0.12)
	d._solid(s, Vector3(2.0, 1.8, 0.12))

func _watchtower(p: Vector3) -> void:
	var k := d._kit(p)
	var wood := Color("7b6148")
	const H := 3.0
	for a in [-1.5, 1.5]:
		for b in [-1.5, 1.5]:
			k.box(LP.WOOD, Vector3(a, 2.6, b), Vector3(0.18, 5.2, 0.18), wood)
			d._solid(p + Vector3(a, 0, b), Vector3(0.2, 3.0, 0.2))
	for i in 11:
		k.box(LP.WOOD, Vector3(-1.5 + i * 0.3, H - 0.05, 0), Vector3(0.28, 0.08, 3.3), wood.lightened(0.05 * (i % 3)))
	BuildKit.add_box_shape(town._colliders, Transform3D(Basis(), p), Vector3(0, H - 0.05, 0), Vector3(3.3, 0.1, 3.3))
	# braces and a waist-high wall, open where the stairs arrive
	for s in [-1.0, 1.0]:
		k.box(LP.WOOD, Vector3(1.5 * s, 1.5, 0), Vector3(0.08, 0.14, 4.1), wood.darkened(0.1), Basis(Vector3.RIGHT, 0.75))
	for w in [[Vector3(0, 0, -1.6), Vector3(3.2, 1.0, 0.08)], [Vector3(-1.6, 0, 0), Vector3(0.08, 1.0, 3.2)], [Vector3(1.6, 0, 0), Vector3(0.08, 1.0, 3.2)]]:
		var c: Vector3 = w[0]
		k.slab(LP.WOOD, c + Vector3(0, H + 0.5, 0), w[1], Color("5c6243"), 0.01)
		BuildKit.add_box_shape(town._colliders, Transform3D(Basis(), p), c + Vector3(0, H + 0.5, 0), w[1])
	# tin roof
	for i in 12:
		k.box(LP.TIN, Vector3(0, 5.25 + 0.03 * (i % 2), -1.9 + i * 0.345), Vector3(3.9, 0.04, 0.35), Color("8f9a9b"), Basis(Vector3.BACK, 0.08))
	# stairs up the front
	for i in 10:
		k.box(LP.WOOD, Vector3(0, 0.15 + i * 0.3, 4.55 - i * 0.3), Vector3(1.4, 0.07, 0.34), wood.lightened(0.08))
	for s in [-1.0, 1.0]:
		k.box(LP.WOOD, Vector3(0.74 * s, 1.42, 3.2), Vector3(0.09, 0.28, 4.2), wood, Basis(Vector3.RIGHT, PI / 4))
	BuildKit.add_box_shape(town._colliders, Transform3D(Basis(), p) * Transform3D(Basis(Vector3.RIGHT, PI / 4), Vector3(0, 1.50, 3.2)), Vector3.ZERO, Vector3(1.5, 0.12, 4.3))
	town.solid.append(Rect2(p.x - 0.8, p.z + 1.7, 1.6, 3.0))
	town.keep_clear.append(Rect2(p.x - 2.2, p.z - 2.2, 4.4, 7.5))
	# searchlight, still working some nights
	k.rod(LP.METAL, Vector3(1.3, H + 1.0, -1.5), Vector3(1.3, H + 1.45, -1.5), 0.03, Color("3b3f3c"))
	k.tube(LP.METAL, Transform3D(Basis(Vector3.RIGHT, -1.75), Vector3(1.3, H + 1.6, -1.5)), [[-0.18, 0.001, 0.001], [-0.16, 0.12, 0.12], [0.15, 0.20, 0.20], [0.17, 0.17, 0.17]], Color("3b3f3c"), 14, 8)
	var l := SpotLight3D.new()
	l.light_color = Color("e6eeff")
	l.spot_range = 34.0
	l.spot_angle = 15.0
	l.position = p + Vector3(1.3, H + 1.6, -1.7)
	l.rotation = Vector3(-0.28, 0.5, 0)
	l.light_volumetric_fog_energy = 2.0
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70.0
	l.distance_fade_length = 20.0
	d.add_child(l)
	d._lamps.append({"light": l, "bulb": null, "base": 14.0, "faulty": 1, "seed": 6.6})
