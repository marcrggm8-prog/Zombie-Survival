class_name Settlement
extends TownMap
## One generated town, cattle station, roadhouse or camp. Land decides where it
## is and which buildings stand on which block; this puts them up, out of the
## same walls, roofs and furniture as Pinebrook. It is built on a spare
## processor core and slipped into the world a little at a time.

## Buildings as they look from the street: cells wide and deep, which letters each
## side gets (see TownMap._house), and where things go. Front is +z, x runs left to right.
const PLANS := {
	"home": {"w": 4, "d": 3, "s": "NWDN", "n": "DNWN", "e": "WNW", "o": "WNW", "inner": [[2, 0, 1, "W"], [2, 1, 1, "D"], [2, 2, 1, "W"]], "home": true, "porch": true},
	"cottage": {"w": 3, "d": 3, "s": "NDN", "n": "WNW", "e": "WNW", "o": "WDW", "inner": [], "home": true, "porch": true},
	"servo": {"w": 4, "d": 3, "s": "NDNN", "n": "WWDW", "e": "WNW", "o": "WWW", "inner": [], "back": 3},
	"store": {"w": 5, "d": 4, "s": "NNDNN", "n": "WDWWW", "e": "WNWW", "o": "WWNW", "inner": [], "porch": true},
	"police": {"w": 4, "d": 3, "s": "NDWN", "n": "WWWN", "e": "WNW", "o": "WNW", "inner": [[2, 0, 1, "W"], [2, 1, 1, "D"], [2, 2, 1, "W"]]},
	"clinic": {"w": 5, "d": 4, "s": "NWDNN", "n": "WNWWN", "e": "WWNW", "o": "WNNW", "inner": [[3, 0, 1, "W"], [3, 1, 1, "D"], [3, 2, 1, "W"], [3, 3, 1, "W"]]},
	"hardware": {"w": 5, "d": 4, "s": "NWDDN", "n": "WNWDW", "e": "WDWW", "o": "WWNW", "inner": []},
	"pub": {"w": 6, "d": 4, "s": "NNDNDN", "n": "WWNWDW", "e": "WNNW", "o": "WNNW", "inner": [[4, 0, 1, "W"], [4, 1, 1, "D"], [4, 2, 1, "W"], [4, 3, 1, "W"]], "porch": true},
	"garage": {"w": 4, "d": 4, "s": "WDDW", "n": "WNNW", "e": "WNWD", "o": "WWWW", "inner": []},
	"shed": {"w": 4, "d": 5, "s": "WDDW", "n": "WWDW", "e": "WWNWW", "o": "WWWWW", "inner": []},
	"hall": {"w": 4, "d": 5, "s": "NDDN", "n": "WWWW", "e": "NWNWN", "o": "NWNWN", "inner": []},
}
const SIGNS := {"servo": "SERVO", "store": "GENERAL STORE", "police": "POLICE", "clinic": "MEDICAL CENTRE", "hardware": "HARDWARE", "pub": "HOTEL", "garage": "MECHANIC", "hall": "MEMORIAL HALL"}
const WALLS := [Color("cdbf9d"), Color("8fa79a"), Color("b98f7a"), Color("c9c2b2"), Color("a9b3b8"), Color("c7a66a"), Color("9a8f7c"), Color("b3a0a0")]
const ROOFS := [Color("9a4b35"), Color("8f9a9b"), Color("5f6f63"), Color("7e4638"), Color("4d5f6b"), Color("6d4a3a")]
const LININGS := [Color("a99a72"), Color("7f9480"), Color("8593a0"), Color("a98074"), Color("b9ab8c")]

var info := {}
var grid: AStarGrid2D
var r := RandomNumberGenerator.new()
var _ox := 0.0
var _oz := 0.0
var _w := 0.0
var _d := 0.0
var _turn := false                # faces north
var _mirror := false

# === which building goes where (only sums, used by Land and by the grass) ====

static func plan(t: Dictionary, seed_value: int) -> void:
	var q := RandomNumberGenerator.new()
	q.seed = seed_value * 977 + t.i * 131 + 3
	var lots := []
	match t.kind:
		"town":
			var n := int(t.half.x / 12.0)
			n -= 1 - n % 2                         # an odd number, so the middle block is in the middle
			var shops := ["servo", "store", "pub"]
			shops.append_array([["police", "clinic"], ["clinic", "hardware"], ["police", "hardware"], ["garage", "clinic"]][q.randi() % 4])
			if n > 5:
				shops.append_array(["hardware" if not shops.has("hardware") else "garage", "hall"])
			while shops.size() < n * 2:
				shops.append(["home", "cottage", "home"][q.randi() % 3])
			for i in range(shops.size() - 1, 0, -1):
				var k := q.randi() % (i + 1)
				var was: String = shops[i]
				shops[i] = shops[k]
				shops[k] = was
			for i in n * 2:
				var kind: String = shops[i]
				lots.append(_lot(kind, t.at.x - n * 12.0 + (i % n) * 24.0 + 3.0 + 1.5 * (q.randi() % 3), t.at.y, i < n, 12.0 + PLANS[kind].get("back", 0), q.randi()))
			lots.append(_lot("shed", t.at.x - 30.0, t.at.y, true, 30.0, q.randi()))
		"station":
			lots.append(_lot("home", t.at.x - 21.0, t.at.y, true, 12.0, q.randi()))
			lots.append(_lot("shed", t.at.x + 12.0, t.at.y, true, 9.0, q.randi()))
			lots.append(_lot("garage", t.at.x + 15.0, t.at.y, false, 9.0, q.randi()))
		"roadhouse":
			lots.append(_lot("servo", t.at.x - 21.0, t.at.y, true, 15.0, q.randi()))
			lots.append(_lot("pub", t.at.x + 9.0, t.at.y, true, 12.0, q.randi()))
	t.lots = lots

static func _lot(kind: String, x: float, mid: float, north: bool, back: float, dice: int) -> Dictionary:
	var p: Dictionary = PLANS[kind]
	var d: float = p.d * 3.0
	return {"kind": kind, "x": x, "z": mid - back - d if north else mid + back, "w": p.w * 3.0, "d": d, "north": north, "dice": dice}

## Where no grass grows.
static func bare(t: Dictionary) -> Array:
	var out := []
	if t.kind == "town":
		out.append(Rect2(t.at.x - t.half.x, t.at.y - 5.9, t.half.x * 2, 11.8))
	else:
		out.append(Rect2(t.at.x - 4, t.at.y - 7, 8, 14))
	for l in t.lots:
		out.append(Rect2(l.x - 0.3, l.z - 0.3, l.w + 0.6, l.d + 0.6))
		var front: float = l.z + l.d if l.north else l.z
		if PLANS[l.kind].has("porch"):
			out.append(Rect2(l.x, front if l.north else front - 2.7, l.w, 2.7))
		if l.kind == "servo":
			out.append(Rect2(l.x - 1.5, front + 2.0 if l.north else front - 8.8, 15, 6.8))
	return out

# === putting it up =========================================================

func prepare(t: Dictionary) -> void:
	info = t
	base = (int(t.i) + 1) * 10000
	r.seed = Land.seed_ * 313 + int(t.i) * 7
	rng.seed = r.randi()
	_colliders = StaticBody3D.new()
	_colliders.collision_layer = L_SOLID
	_colliders.collision_mask = 0
	add_child(_colliders)
	dressing = Dressing.new()
	dressing.town = self
	add_child(dressing)
	outskirts = Outskirts.new()           # only for the things it knows how to draw
	outskirts.town = self
	outskirts.d = dressing
	add_child(outskirts)
	for l in t.lots:
		_lay(l)
	match t.kind:
		"town": _street()
		"station": _station()
		"roadhouse": _roadhouse()
		"camp": _camp()
	_gardens()
	dressing.flush()
	_paths()

func _at(x: float, z: float) -> Vector2:
	if _mirror:
		x = _w - x
	return Vector2(_ox + _w - x, _oz + _d - z) if _turn else Vector2(_ox + x, _oz + z)

func _yaw(a: float) -> float:
	return (-a if _mirror else a) + (180.0 if _turn else 0.0)

static func _back(s: String) -> String:
	return s.reverse()

func _lay(l: Dictionary) -> void:
	var p: Dictionary = PLANS[l.kind]
	_ox = l.x
	_oz = l.z
	_w = l.w
	_d = l.d
	_turn = not l.north
	_mirror = l.dice % 2 == 1
	r.seed = l.dice
	var s: String = p.s
	var n: String = p.n
	var e: String = p.e
	var o: String = p.o
	var inner := []
	for q in p.inner:
		var a := [q[0], q[1], q[2], q[3]]
		if _mirror:
			a[0] = p.w - a[0] - (1 if a[2] == 0 else 0)
		if _turn:
			a[0] = p.w - a[0] - (1 if a[2] == 0 else 0)
			a[1] = p.d - a[1] - (1 if a[2] == 1 else 0)
		inner.append(a)
	if _mirror:
		s = _back(s)
		n = _back(n)
		var was := e
		e = o
		o = was
	if _turn:
		var was := [s, n, e, o]
		s = _back(was[1])
		n = _back(was[0])
		e = _back(was[3])
		o = _back(was[2])
	var wall: Color = WALLS[r.randi() % WALLS.size()]
	var roof: Color = ROOFS[r.randi() % ROOFS.size()]
	var opts := {"inner": inner}
	if p.has("porch"):
		opts.veranda = "n" if _turn else "s"
	match l.kind:
		"home", "cottage":
			opts.merge({"home": true, "lining": LININGS[r.randi() % LININGS.size()]})
		"servo":
			wall = Color("d8d4c6")
			roof = [Color("a83b2c"), Color("2f5f8a"), Color("b8862f")][r.randi() % 3]
			opts.merge({"tiles": true, "trim": roof, "floor": Color("8a8a85")})
		"store":
			opts.merge({"skin": LP.WOOD, "lining": Color("c0b18e"), "trim": Color("3f5b4d")})
		"police":
			wall = Color("96543f")
			opts.merge({"skin": LP.BRICK, "tiles": true, "trim": Color("2f4a72")})
		"clinic":
			wall = Color("d9dcd6")
			opts.merge({"tiles": true, "trim": Color("2f7f7a"), "lining": Color("a8bdb6")})
		"hardware", "garage":
			opts.merge({"skin": LP.TIN, "trim": Color("4b4f50"), "lining": Color.BLACK, "floor": Color("77736b")})
		"pub":
			wall = [Color("b27a52"), Color("a86f4c"), Color("96543f")][r.randi() % 3]
			opts.merge({"skin": LP.BRICK, "trim": Color("e3ddc8"), "lining": Color("8a6a4a")})
		"shed":
			wall = Color("8a3f32") if r.randf() < 0.5 else Color("8f9a9b")
			opts.merge({"skin": LP.WOOD if wall.r > 0.55 and wall.g < 0.4 else LP.TIN, "lining": Color.BLACK, "trim": Color("d8cfba"), "floor": Color("8b6a45")})
		"hall":
			opts.merge({"skin": LP.WOOD, "lining": Color("b9b6a4"), "trim": Color("7a4436")})
	_house(l.x, l.z, p.w, p.d, {"s": s, "n": n, "e": e, "w": o}, wall, roof, opts)
	if SIGNS.has(l.kind):
		var words: String = SIGNS[l.kind]
		if l.kind == "pub":
			words = "%s %s" % [String(info.name).split(" ")[0].to_upper(), words]
		_shop_sign(words, opts.trim if l.kind != "pub" else Color("6a2f2a"), p.has("porch"))
	call("_in_" + l.kind, opts)

## A sign over the front door, whichever way that faces.
func _shop_sign(words: String, col: Color, porch: bool) -> void:
	var mid := Vector2(_ox + _w / 2, _oz - (2.62 if porch else 0.16)) if _turn else Vector2(_ox + _w / 2, _oz + _d + (2.62 if porch else 0.16))
	var wide := clampf(words.length() * 0.36 + 0.5, 2.6, _w - 1.0)
	var lp := LP.new(9)
	lp.bevel = 0.015
	lp.box(Vector3.ZERO, Vector3(wide, 0.6, 0.08), col)
	lp.box(Vector3(0, 0, -0.01), Vector3(wide + 0.12, 0.72, 0.06), Color("e4ddcc"))
	var n := lp.node()
	n.position = Vector3(mid.x, 3.05 if porch else 2.68, mid.y)
	n.rotation.y = PI if _turn else 0.0
	add_child(n)
	var l := Label3D.new()
	l.text = words
	l.font_size = 80
	l.pixel_size = 0.006
	l.modulate = Color("f4ecd8")
	l.outline_size = 10
	l.outline_modulate = Color(0.08, 0.08, 0.08)
	l.position = Vector3(0, 0, 0.06)
	l.shaded = true
	l.double_sided = false
	n.add_child(l)
	houses[-1].boards.append(n)

func _box(kind: String, look: String, x: float, z: float, yaw: float) -> void:
	var p := _at(x, z)
	_put(kind, look, p.x, p.y, _yaw(yaw))

func _bed_at(x: float, z: float) -> void:
	var p := _at(x, z)
	_bed(p.x, p.y)

func _table_at(x: float, z: float) -> void:
	var p := _at(x, z)
	_table(p.x, p.y)

func _rubbish(x: float, z: float, w: float, d: float, n: int) -> void:
	var p := _at(x, z)
	dressing._litter_inside(p.x, p.y, w, d, n)

## A piece of furniture from Dressing that takes (x, z, yaw, ...).
func _put_in(what: String, x: float, z: float, yaw: float, more := []) -> void:
	var p := _at(x, z)
	dressing.callv(what, [p.x, p.y, _yaw(yaw)] + more)

func _rug_at(x: float, z: float, w: float, d: float) -> void:
	var p := _at(x, z)
	dressing._rug(p.x, p.y, w, d, [Color("7d3a30"), Color("3f5664"), Color("4d5f52"), Color("76603a")][r.randi() % 4])

func _wall_art(x: float, z: float, yaw: float) -> void:
	var p := _at(x, z)
	dressing._picture(p.x, 1.72, p.y, _yaw(yaw), r.randf_range(0.5, 0.95), r.randf_range(0.45, 0.7), r.randf_range(-0.1, 0.1))

const SOFAS := [Color("7a5440"), Color("5c6e50"), Color("4d5670"), Color("6d3f38")]

func _in_home(_o: Dictionary) -> void:
	_box("kitchen", "fridge", 11.3, 0.8, 0); _box("kitchen", "cupboard", 8.3, 0.6, 0); _box("bedroom", "drawers", 0.7, 7.4, 90)
	_bed_at(2.0, 1.6); _table_at(9.3, 5.0)
	_put_in("_sofa", 11.45, 7.35, -90, [SOFAS[r.randi() % 4]])
	_put_in("_tv", 6.42, 7.55, 90)
	_put_in("_bench", 10.05, 0.4, 0, [1.0, r.randf() < 0.5])
	_put_in("_books", 4.6, 8.64, 180)
	_put_in("_wardrobe", 5.55, 1.4, -90)
	_rug_at(9.3, 6.4, 2.6, 1.8); _rug_at(3.1, 4.6, 2.2, 1.5)
	_wall_art(6.13, 5.9, 90); _wall_art(11.87, 2.4, -90)
	var p := _at(11.5, 8.5)
	dressing._floor_lamp(p.x, p.y, r.randf() < 0.3)
	_rubbish(8.8, 4.0, 4.5, 5, 8); _rubbish(3, 5, 4, 6, 6)
	_outside_home()

func _in_cottage(_o: Dictionary) -> void:
	_box("kitchen", "fridge", 0.8, 8.0, 90); _box("bedroom", "drawers", 8.4, 1.4, -90)
	_table_at(4.5, 3.5); _bed_at(1.3, 1.7)
	_put_in("_sofa", 8.45, 7.2, -90, [SOFAS[r.randi() % 4]])
	_put_in("_bench", 2.65, 8.58, 180, [1.1, r.randf() < 0.5])
	_rug_at(5.6, 5.9, 2.2, 1.6)
	_wall_art(0.13, 5.4, 90)
	_rubbish(4.5, 4.5, 6, 6, 11)
	_outside_home()

## Tank, washing and pickets. Dressing only knows houses that face north.
func _outside_home() -> void:
	if _turn:
		dressing._yard(_ox, _oz, _w, _d)
		return
	dressing._bin(Vector3(_ox + _w + 0.9, 0, _oz + _d - 0.8), r.randf_range(-20, 20), r.randf() < 0.5)
	dressing._gas_bottle(Vector3(_ox - 0.4, 0, _oz + 2.0), Color("c9c7bd"))
	dressing._gas_bottle(Vector3(_ox - 0.4, 0, _oz + 2.5), Color("c9c7bd"))
	var z := _oz + _d + 4.4
	var lp := LP.new(int(_ox))
	_fence(lp, Vector3(_ox - 2.0, 0, z), Vector3(_ox + _w * 0.5 - 1.5, 0, z))
	_fence(lp, Vector3(_ox + _w * 0.5 + 1.5, 0, z), Vector3(_ox + _w + 2.0, 0, z))

func _in_servo(o: Dictionary) -> void:
	_box("shop", "fridge", 0.8, 1.2, 90); _box("shop", "shelf", 5.0, 3.5, 0); _box("shop", "shelf", 7.5, 3.5, 0); _box("tools", "toolbox", 11.0, 1.1, 0)
	_put_in("_counter", 10.0, 6.8, 180, [2.4])
	_put_in("_rack", 1.1, 6.4, 90)
	_rubbish(6, 5.5, 9, 4, 12)
	var z := _oz - 5.4 if _turn else _oz + _d + 5.4
	_canopy(_ox + 6.0, z)
	for i in 2:
		dressing._drum(Vector3(_ox - 1.3 - 0.8 * i, 0, _oz + 2.0), Outskirts.RED)
	var p := _at(1.4, _d + 0.8)
	_put("fuel", "crate", p.x, p.y, 12)
	var _unused := o

func _in_store(_o: Dictionary) -> void:
	_box("shop", "shelf", 3.5, 6.5, 90); _box("shop", "shelf", 8.0, 6.5, 90); _box("shop", "fridge", 14.1, 1.2, -90)
	_box("electronics", "crate", 1.2, 0.9, 0); _box("bedroom", "crate", 11.8, 8.8, 40)
	_put_in("_counter", 12.6, 6.0, -90, [2.6])
	_put_in("_rack", 5.75, 6.4, 90); _put_in("_rack", 1.0, 6.0, 90)
	_rubbish(7, 7, 11, 8, 18)
	var p := _at(13.4, _d + 3.6)
	dressing._trolley(Vector3(p.x, 0, p.y), r.randf() * 360.0, r.randf() < 0.5)

func _in_police(_o: Dictionary) -> void:
	_box("police", "locker", 11.2, 1.1, -90); _box("crate", "crate", 7.2, 1.0, 0); _box("police", "locker", 7.0, 7.9, 180)
	_table_at(2.4, 4.0)
	_put_in("_desk", 2.6, 6.8, 0)
	_put_in("_books", 2.0, 0.36, 0)
	_rubbish(3, 4, 5, 6, 12); _rubbish(9, 4.5, 4, 6, 6)

func _in_clinic(_o: Dictionary) -> void:
	_box("medical", "cupboard", 2.0, 0.6, 0); _box("medical", "locker", 14.5, 3.5, -90); _box("medical", "fridge", 10.2, 0.7, 0)
	_put_in("_counter", 6.0, 8.8, 0, [2.6])
	for q in [[11.2, 10.0, 180, true], [13.4, 10.0, 180, false], [4.7, 1.8, 90, true]]:
		var p := _at(q[0], q[1])
		outskirts._hospital_bed(p.x, p.y, _yaw(q[2]), q[3])
	_rubbish(4.5, 6, 8, 9, 14); _rubbish(12, 6, 5, 9, 9)
	if r.randf() < 0.6:
		var z := -4.0 if _turn else _d + 4.0
		outskirts._ambulance(Vector3(_ox + 2.0, 0, _oz + z), 90 + r.randf_range(-14, 14))

func _in_hardware(_o: Dictionary) -> void:
	_box("hardware", "shelf", 3.4, 3.6, 90); _box("hardware", "shelf", 7.6, 3.6, 90); _box("hardware", "toolbox", 14.3, 9.4, -90); _box("tools", "crate", 1.2, 10.8, 15)
	_put_in("_counter", 12.4, 3.4, -90, [2.4])
	_put_in("_rack", 4.6, 1.1, 0); _put_in("_rack", 8.6, 1.1, 0)
	_rubbish(7.5, 7, 12, 9, 14)
	for i in 2:
		dressing._tyres(Vector3(_ox + _w + 1.0, 0, _oz + 3.0 + i * 1.1), 2 + r.randi() % 4)

func _in_garage(_o: Dictionary) -> void:
	_box("tools", "toolbox", 1.0, 1.1, 0); _box("tools", "shelf", 4.0, 0.7, 0); _box("electronics", "crate", 10.8, 1.2, 0)
	for q in [[0.8, 10.7, 5], [1.7, 10.9, 3]]:
		var p := _at(q[0], q[1])
		dressing._tyres(Vector3(p.x, 0.06, p.y), q[2])
	for i in 2:
		var p := _at(11.0, 6.2 - i * 0.8)
		dressing._drum(Vector3(p.x, 0.06, p.y), Color("3f5f7a") if i else Outskirts.RED)
	var e := _at(6.0, 5.5)
	dressing._engine_block(Vector3(e.x, Dressing.F, e.y))
	_rubbish(6, 7, 8, 7, 9)

func _in_shed(_o: Dictionary) -> void:
	_box("tools", "toolbox", 1.2, 1.1, 0); _box("crate", "crate", 10.6, 13.4, -90); _box("fuel", "crate", 1.1, 12.6, 90)
	for q in [[1.4, 6.6, 3], [1.4, 8.0, 2], [10.6, 5.4, 4]]:
		var p := _at(q[0], q[1])
		dressing._hay(Vector3(p.x, Dressing.F, p.y), r.randf_range(-6, 6), q[2])
	var d := _at(10.9, 8.4)
	dressing._drum(Vector3(d.x, Dressing.F, d.y), Color("5f6b45"))

func _in_pub(_o: Dictionary) -> void:
	_box("club", "fridge", 1.0, 0.9, 0); _box("club", "cupboard", 3.2, 0.7, 0); _box("bedroom", "drawers", 17.3, 6.6, -90); _box("bedroom", "crate", 13.0, 11.0, 200)
	_put_in("_counter", 3.0, 3.4, 0, [4.0])
	_table_at(3.0, 8.0); _table_at(8.4, 8.4); _table_at(8.6, 4.0)
	_bed_at(16.6, 2.0)
	_put_in("_wardrobe", 12.5, 1.6, 90)
	_put_in("_sofa", 0.75, 9.6, 90, [SOFAS[r.randi() % 4]])
	_rug_at(6.0, 6.4, 3.0, 2.0)
	_wall_art(7.5, 0.13, 0); _wall_art(0.13, 6.0, 90); _wall_art(11.87, 9.0, -90)
	_rubbish(6, 6, 10, 9, 16); _rubbish(15, 6, 5, 8, 7)

func _in_hall(_o: Dictionary) -> void:
	_box("shop", "fridge", 1.0, 1.0, 0); _box("crate", "crate", 10.8, 1.2, 0); _box("medical", "crate", 10.9, 13.2, -80)
	_table_at(4.0, 1.9); _table_at(7.4, 1.9)
	for i in 4:
		for k in 2:
			var p := _at(3.2 + k * 5.4, 5.4 + i * 1.9)
			dressing._car_seat_bench(Vector3(p.x, Dressing.F, p.y), _yaw(180))
	_rubbish(6, 8, 9, 11, 20)

# === out in the open ========================================================

func _wreck(x: float, z: float, yaw: float, look: int) -> void:
	harvest.append({"pos": Vector3(x, 0, z), "yaw": deg_to_rad(yaw), "kind": "wreck", "look": look})
	solid.append(Rect2(x - 1.3, z - 1.3, 2.6, 2.6))
	keep_clear.append(Rect2(x - 3, z - 3, 6, 6))

func _street() -> void:
	r.seed = Land.seed_ + int(info.i) * 17
	var c: Vector2 = info.at
	var hx: float = info.half.x
	var lp := LP.new(4)
	lp.jitter = 0.02
	for s in [-1.0, 1.0]:
		for i in int(hx * 2 / 6.0):
			var x := c.x - hx + i * 6.0
			lp.mat = LP.CONCRETE
			for k in 4:
				lp.box(Vector3(x + 0.75 + k * 1.5, 0.0, c.y + 4.9 * s), Vector3(1.47, 0.09, 1.6), Color("9b958a"))
			lp.box(Vector3(x + 3, 0.0, c.y + 4.06 * s), Vector3(6, 0.12, 0.14), Color("a8a297"))
	# poles and wires down one side
	lp.mat = LP.WOOD
	var prev := Vector3.INF
	for i in int(hx * 2 / 24.0) + 1:
		var p := Vector3(c.x - hx + 2.0 + i * 24.0, 0, c.y + 7.2)
		lp.mat = LP.WOOD
		lp.cyl(p, p + Vector3(0, 8, 0), 0.16, 0.11, 6, Color("6e5a45"))
		lp.box(p + Vector3(0, 7.4, 0), Vector3(0.12, 0.14, 2.2), Color("6e5a45"))
		BuildKit.add_box_shape(_colliders, Transform3D(), p + Vector3(0, 4, 0), Vector3(0.3, 8, 0.3))
		keep_clear.append(Rect2(p.x - 1, p.z - 1, 2, 2))
		if prev.is_finite():
			for e in [-0.95, 0.95]:
				var last := prev + Vector3(0, 7.5, e)
				for k in range(1, 7):
					var t := k / 6.0
					var q := (prev + Vector3(0, 7.5, e)).lerp(p + Vector3(0, 7.5, e), t) - Vector3(0, sin(t * PI) * 0.8, 0)
					lp.cyl(last, q, 0.015, 0.015, 3, Color("1f1f1f"))
					last = q
		prev = p
	add_child(lp.node())
	keep_clear.append(Rect2(c.x - hx - 8, c.y - 6.5, hx * 2 + 16, 13))
	# what people left behind
	for i in 3 + r.randi() % 3:
		_wreck(c.x + r.randf_range(-hx + 8, hx - 8), c.y + [-2.0, 2.0, 1.8][r.randi() % 3], 90 + r.randf_range(-25, 25), r.randi() % 4)
	for i in 4:
		var x := c.x + r.randf_range(-hx + 6, hx - 6)
		dressing._litter(Vector3(x, 0.05, c.y + 4.6 * (1 if i % 2 else -1)), 1.5, 6)
	match r.randi() % 3:
		0:
			dressing._barricade(Vector3(c.x + r.randf_range(-20, 20), 0.03, c.y))
			dressing._fire_drum(Vector3(c.x + hx * 0.5, 0.02, c.y - 3.0))
		1:
			for q in [[0.0, -2.9, 90], [0.3, 0.0, 84], [0.8, 3.4, 100]]:
				dressing._jersey(Vector3(c.x + hx - 10 + q[0], 0.02, c.y + q[1]), q[2])
			dressing._sandbags(Vector3(c.x + hx - 13, 0.02, c.y - 4.0), 90, 5, 5)
			_put("army", "crate", c.x + hx - 15.0, c.y - 4.6, 20)
			dressing._fire_drum(Vector3(c.x + hx - 15.0, 0.02, c.y + 4.4))
		2:
			dressing._tent(Vector3(c.x - hx + 14, 0, c.y + 34), 90)
			_put("medical", "crate", c.x - hx + 18, c.y + 31, -15); _put("army", "crate", c.x - hx + 11, c.y + 30, 30)
			dressing._fire_drum(Vector3(c.x - hx + 19, 0.02, c.y + 35))
	for i in 3:
		dressing._suitcase(Vector3(c.x + r.randf_range(-hx, hx) * 0.8, 0.05, c.y + r.randf_range(-3, 3)), [Color("7a4a2c"), Color("3f5566"), Color("6a2f34")][i])
	_sign_post(Vector3(c.x - hx - 3.0, 0, c.y + 7.0), "WELCOME TO\n%s\nPop. %d" % [String(info.name).to_upper(), 40 + r.randi() % 300], -90.0)
	_sign_post(Vector3(c.x + hx + 3.0, 0, c.y - 7.0), "WELCOME TO\n%s\nDrive slowly" % String(info.name).to_upper(), 90.0)

func _tank_and_mill(x: float, z: float) -> void:
	var lp := LP.new(91)
	lp.mat = LP.TIN
	for i in 10:
		lp.cyl(Vector3(x, 0.05 + i * 0.21, z), Vector3(x, 0.26 + i * 0.21, z), 1.9 if i % 2 else 1.86, 1.86 if i % 2 else 1.9, 20, Color("93a0a0"))
	lp.cyl(Vector3(x, 2.15, z), Vector3(x, 2.6, z), 2.0, 0.2, 20, Color("7f8b8b"))
	BuildKit.add_box_shape(_colliders, Transform3D(), Vector3(x, 1.1, z), Vector3(3.4, 2.2, 3.4))
	solid.append(Rect2(x - 1.8, z - 1.8, 3.6, 3.6))
	var wp := Vector3(x + 5.0, 0, z)
	lp.mat = LP.METAL
	for a in 4:
		var off := Vector3(1.1, 0, 1.1).rotated(Vector3.UP, a * PI / 2)
		lp.cyl(wp + off, wp + off * 0.12 + Vector3(0, 9, 0), 0.06, 0.04, 4, Color("8c9090"))
	for y in [2.0, 4.2, 6.2]:
		lp.box(wp + Vector3(0, y, 0), Vector3(1, 0.05, 1) * (2.2 - y * 0.23), Color("8c9090"))
	BuildKit.add_box_shape(_colliders, Transform3D(), wp + Vector3(0, 4, 0), Vector3(1.9, 8, 1.9))
	solid.append(Rect2(wp.x - 1.2, wp.z - 1.2, 2.4, 2.4))
	keep_clear.append(Rect2(x - 3, z - 3, 11, 6))
	add_child(lp.node())
	var fan := LP.new(91)
	fan.mat = LP.METAL
	fan.cyl(Vector3(0, 0, -0.12), Vector3(0, 0, 0.08), 0.12, 0.09, 10, Color("8c9090"))
	for i in 14:
		var bl := Basis(Vector3.BACK, TAU * i / 14)
		fan.box(bl * Vector3(0, 1.05, 0), Vector3(0.28, 1.4, 0.03), Color("a5abab"), bl * Basis(Vector3.UP, 0.5))
	windmill = fan.node()
	windmill.position = wp + Vector3(0, 9, 0.35)
	add_child(windmill)

func _paddock(a: Rect2) -> void:
	var lp := LP.new(int(a.position.x))
	for e in [[a.position, Vector2(a.end.x, a.position.y)], [Vector2(a.position.x, a.end.y), a.end], [a.position, Vector2(a.position.x, a.end.y)], [Vector2(a.end.x, a.position.y), a.end]]:
		_fence(lp, Vector3(e[0].x, 0, e[0].y), Vector3(e[1].x, 0, e[1].y))

func _station() -> void:
	r.seed = Land.seed_ + int(info.i) * 17
	var c: Vector2 = info.at
	_tank_and_mill(c.x - 24, c.y + 12)
	_paddock(Rect2(c.x - 33, c.y + 17, 24, 15))
	for i in 3:
		dressing._hay(Vector3(c.x - 30 + i * 2.0, 0, c.y + 20), r.randf_range(-20, 20), 1 + r.randi() % 3)
	_wreck(c.x + 9, c.y + 7, 30, r.randi() % 4)
	dressing._tyres(Vector3(c.x + 11.5, 0, c.y - 6.5), 4)
	dressing._drum(Vector3(c.x + 27.0, 0, c.y - 5.5), Outskirts.RED)
	_sign_post(Vector3(c.x - 7.0, 0, c.y + (8.0 if r.randf() < 0.5 else -8.0)), "%s\nNO TRESPASSING" % String(info.name).to_upper().replace(" STATION", "\nSTATION"), 20.0)

func _roadhouse() -> void:
	r.seed = Land.seed_ + int(info.i) * 17
	var c: Vector2 = info.at
	for i in 2:
		_wreck(c.x + r.randf_range(8, 24), c.y + r.randf_range(0, 12), r.randf() * 360, r.randi() % 4)
	outskirts._caravan(Vector3(c.x - 20, 0, c.y + 14), 180 + r.randf_range(-10, 10), Color("2f7f8a"), "camp")
	outskirts._caravan(Vector3(c.x - 10, 0, c.y + 24), 200, Color("b8862f"), "camp")
	dressing._fire_drum(Vector3(c.x + 6, 0, c.y + 18))
	outskirts._shipping_box(Vector3(c.x + 24, 0, c.y + 20), 25, Color("8a4a2f"))
	_put("hardware", "crate", c.x + 24.3, c.y + 19.0, 25)
	_sign_post(Vector3(c.x + 5.0, 0, c.y - 8.5), "%s\nFuel  Pies  Beds" % String(info.name).to_upper(), 0.0)

func _camp() -> void:
	r.seed = Land.seed_ + int(info.i) * 17
	var c: Vector2 = info.at
	var army := r.randf() < 0.5
	for i in 3:
		var a := i * 1.5 + 0.6
		var p := Vector3(c.x + cos(a) * 11.0, 0, c.y + sin(a) * 11.0)
		if army:
			dressing._tent(p, rad_to_deg(-a) + 90)
		else:
			outskirts._caravan(p, rad_to_deg(-a) - 90, [Color("2f7f8a"), Color("a8402a"), Color("6b7a3a")][i], "camp")
	dressing._fire_drum(Vector3(c.x + 1.0, 0, c.y + 2.0))
	_put("army" if army else "camp", "crate", c.x - 7.0, c.y - 5.0, 30); _put("medical", "crate", c.x - 5.0, c.y - 8.0, 80)
	_put("army" if army else "tools", "locker" if army else "toolbox", c.x + 4.5, c.y + 6.5, 200); _put("fuel", "crate", c.x - 9.0, c.y + 3.0, -40)
	if army:
		dressing._sandbags(Vector3(c.x - 12, 0, c.y - 9), 30, 6, 4); dressing._sandbags(Vector3(c.x + 13, 0, c.y - 8), -40, 6, 4)
		outskirts._watchtower(Vector3(c.x - 14, 0, c.y + 14))
	else:
		_wreck(c.x + 12, c.y - 12, 70, 2)
	_sign_post(Vector3(c.x + 5.0, 0, c.y - 9.0), String(info.name).to_upper(), 0.0)

## Gum trees round the backs, and a few berries.
func _gardens() -> void:
	var c: Vector2 = info.at
	var h: Vector2 = info.half
	var placed := []
	for i in 400:
		if placed.size() >= (30 if info.kind == "town" else 12):
			break
		var p := c + Vector2(r.randf_range(-h.x, h.x), r.randf_range(-h.y, h.y))
		if not is_clear(p, 1.0) or absf(p.x - c.x) < 5.0 and info.kind != "town" or placed.any(func(q): return q.distance_to(p) < 5.5):
			continue
		if containers.any(func(q): return Vector2(q.pos.x, q.pos.z).distance_to(p) < 2.5):
			continue
		placed.append(p)
		harvest.append({"pos": Vector3(p.x, 0, p.y), "yaw": r.randf() * TAU, "kind": "tree" if placed.size() % 9 else "berries", "look": r.randi() % 4 if placed.size() % 9 else 0})

func _paths() -> void:
	grid = AStarGrid2D.new()
	var a := Vector2i(((info.at - info.half - Vector2(9, 9)) / Data.NAV).floor())
	var b := Vector2i(((info.at + info.half + Vector2(9, 9)) / Data.NAV).ceil())
	World.set_up_grid(grid, Rect2i(a, b - a), solid)
