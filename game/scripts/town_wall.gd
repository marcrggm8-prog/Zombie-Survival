class_name TownWall
extends StaticBody3D
## One 3 m stretch of a town building. Takes damage, loses boards, then comes
## down. The host decides how hurt it is; every PC draws the result.

const HP := 260.0
var wid := 0
var house: House
var type := "wall"            # wall, window or door
var inner := false
var hp := HP
var glass := false
var solids: Array[Rect2] = []
var wall_col: Color
var trim_col: Color
var skin := LP.WOOD
var _mesh: MeshInstance3D
var _pane: MeshInstance3D
var _pane_body: StaticBody3D

func setup(p_house: House, id: int, t: Transform3D, p_type: String, is_inner: bool) -> void:
	house = p_house
	wid = id
	type = p_type
	inner = is_inner
	wall_col = house.wall_col
	trim_col = house.trim_col
	skin = house.skin
	transform = t
	collision_layer = 1 | 32
	collision_mask = 0
	set_meta("wid", id)
	_mesh = MeshInstance3D.new()
	add_child(_mesh)
	for b in BuildKit.wall_boxes(type):
		BuildKit.add_box_shape(self, Transform3D(), b[0], b[1])
	for q in ([[0.0, 0.7], [2.3, 3.0]] if type == "door" else [[0.0, 3.0]]):
		var a := t * Vector3(q[0], 0, 0)
		var b := t * Vector3(q[1], 0, 0)
		solids.append(Rect2(minf(a.x, b.x), minf(a.z, b.z), absf(a.x - b.x), absf(a.z - b.z)).grow(0.05))
	if type == "window":
		_add_glass()
	draw()

func _add_glass() -> void:
	glass = true
	_pane = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.36, 1.06, 0.012)
	_pane.mesh = bm
	_pane.position = Vector3(1.5, 1.56, 0)
	_pane.material_override = glass_material()
	_pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pane)
	# on a layer of its own: only bullets notice it
	_pane_body = StaticBody3D.new()
	_pane_body.collision_layer = 64
	_pane_body.collision_mask = 0
	_pane_body.set_meta("wid", wid)
	BuildKit.add_box_shape(_pane_body, Transform3D(), _pane.position, Vector3(1.4, 1.1, 0.03))
	add_child(_pane_body)

static var _glass_mat: StandardMaterial3D
static func glass_material() -> StandardMaterial3D:
	if _glass_mat == null:
		_glass_mat = StandardMaterial3D.new()
		_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass_mat.albedo_color = Color(0.42, 0.52, 0.52, 0.30)
		_glass_mat.roughness = 0.06
		_glass_mat.metallic_specular = 0.9
		_glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _glass_mat

func centre() -> Vector3:
	return global_transform * Vector3(1.5, 1.4, 0)

func broken() -> bool:
	return hp <= 0.0

func break_glass() -> void:
	if glass:
		glass = false
		_pane.visible = false
		_pane_body.collision_layer = 0
		draw()

## Boards that make up the wall: [centre, size, colour, turn]
func boards(damage: float) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = wid * 131 + 7
	var out := []
	for b in BuildKit.wall_boxes(type):
		var c: Vector3 = b[0]
		var s: Vector3 = b[1]
		var n := maxi(1, roundi(s.y / 0.25))
		var h := s.y / n
		for i in n:
			var k := r.randf_range(0.93, 1.05)
			var lost := r.randf() < damage * 0.55
			var hang := r.randf_range(-0.10, 0.10) * damage
			if lost:
				continue
			# each board leans out a touch, so it overlaps the one below
			var turn := Basis(Vector3.BACK, hang) * Basis(Vector3.RIGHT, 0.07)
			out.append([Vector3(c.x, c.y - s.y / 2 + h * (i + 0.5), c.z), Vector3(s.x, h * 1.02, s.z - 0.035), Color(wall_col.r * k, wall_col.g * k, wall_col.b * k), turn])
	return out

func draw() -> void:
	var lp := LP.new(wid + 40)
	lp.mat = skin
	if broken():
		# splintered stumps along the floor
		for i in 9:
			var h := lp.rng.randf_range(0.06, 0.42)
			lp.box(Vector3(0.18 + i * 0.33, h / 2, 0), Vector3(0.27, h, 0.12), wall_col.darkened(lp.rng.randf() * 0.2), Basis(Vector3.BACK, lp.rng.randf_range(-0.12, 0.12)))
		_mesh.mesh = lp.mesh()
		return
	var hurt := clampf(1.0 - hp / HP, 0.0, 1.0)
	hurt = 0.0 if hurt < 0.3 else hurt
	for b in boards(hurt):
		lp.box(b[0], b[1], b[2], b[3])
	if hurt > 0.0:
		lp.mat = LP.WOOD
		for x in [0.25, 1.0, 2.0, 2.75]:
			lp.box(Vector3(x, 1.5, 0), Vector3(0.09, 3.0, 0.09), Color("8a6b48"))      # the frame shows through
	lp.mat = LP.PAINT
	# skirting board
	if type != "door":
		for z in [-0.115, 0.115]:
			lp.box(Vector3(1.5, 0.12, z), Vector3(3.0, 0.16, 0.02), trim_col)
	if type != "wall":
		_frame(lp)
	_mesh.mesh = lp.mesh()

func _frame(lp: LP) -> void:
	var lo := 0.0 if type == "door" else 1.0
	var hi := 2.2 if type == "door" else 2.1
	var T := BuildKit.T
	for x in [0.76, 2.24]:
		lp.box(Vector3(x, (lo + hi) / 2, 0), Vector3(0.13, hi - lo + 0.12, T + 0.06), trim_col)
	lp.box(Vector3(1.5, hi + 0.05, 0), Vector3(1.72, 0.13, T + 0.09), trim_col)
	if type == "door":
		lp.mat = LP.WOOD
		lp.box(Vector3(1.5, 0.075, 0), Vector3(1.4, 0.03, T + 0.1), Color("6d5236"))
		return
	lp.box(Vector3(1.5, lo - 0.02, 0), Vector3(1.8, 0.06, T + 0.24), trim_col)
	lp.box(Vector3(1.5, lo - 0.09, 0), Vector3(1.6, 0.09, T + 0.07), trim_col)
	# sash bars
	lp.box(Vector3(1.5, 1.56, 0), Vector3(0.04, 1.06, 0.05), trim_col)
	lp.box(Vector3(1.5, 1.56, 0), Vector3(1.36, 0.05, 0.06), trim_col)
	for x in [0.85, 2.15]:
		lp.box(Vector3(x, 1.56, 0), Vector3(0.05, 1.06, 0.05), trim_col)
	if not glass:
		# teeth of glass left in the frame
		lp.mat = LP.GLASS
		for i in 9:
			var x := 0.9 + i * 0.15
			var h := lp.rng.randf_range(0.03, 0.17)
			var y := 1.04 if i % 2 == 0 else 2.08
			var tip := Vector3(x + lp.rng.randf_range(-0.04, 0.04), y + (h if y < 1.5 else -h), 0)
			for s in [1, -1]:
				lp.tri(Vector3(x - 0.06 * s, y, 0), tip, Vector3(x + 0.06 * s, y, 0), Color("9fb8b6"))

func fall_down() -> void:
	break_glass()
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", true)
	set_deferred("collision_layer", 0)
	draw()

func shake() -> void:
	var t := create_tween()
	t.tween_property(_mesh, "position", Vector3(0, 0, randf_range(-0.05, 0.05)), 0.05)
	t.tween_property(_mesh, "position", Vector3.ZERO, 0.1)
