class_name Prop
extends StaticBody3D
## One thing in town that can be smashed: a sofa, a fence, a fuel drum, the tail
## of the helicopter. It is made of separate parts, and they come off one by one
## as it takes a beating. What each kind is worth is in Data.PROPS.

const LOOSE := 256           # small things: you can hit them but not trip over them
var id := 0
var kind := ""
var hp := 1.0
var lp: LP
var rects: Array[Rect2] = []  # the ground it takes up, for the zombies' path grid
var keep := 0                 # this many parts are the frame and never come off
var lamps := []               # lights that go out with it
var gone := 0                 # parts that have come off
var _mesh: MeshInstance3D
var _order := []              # parts, in the order they come off
var _size := []               # part -> its box

func info() -> Dictionary:
	return Data.PROPS[kind]

## Call once everything is drawn and the colliders are on.
func finish() -> void:
	hp = info().hp
	if lp.cuts.is_empty() or lp.cuts[-1] < lp.v.size():
		lp.cuts.append(lp.v.size())
	_mesh = MeshInstance3D.new()
	_mesh.mesh = lp.mesh()
	_mesh.position = -position        # the shapes were drawn where they stand in town
	add_child(_mesh)
	var box := _mesh.mesh.get_aabb()
	_mesh.visibility_range_end = clampf(30.0 + box.size.length() * 22.0, 45.0, 400.0)
	collision_mask = 0
	collision_layer = TownMap.L_SOLID
	if get_child_count() == 1 or not find_children("*", "CollisionShape3D", false, false):
		collision_layer = LOOSE
		BuildKit.add_box_shape(self, Transform3D(), box.get_center() - position, box.size)
	set_meta("prop", id)

func broken() -> bool:
	return hp <= 0.0

func middle() -> Vector3:
	return _mesh.global_transform * _mesh.mesh.get_aabb().get_center() if _mesh.mesh.get_surface_count() else global_position

func _sort_parts() -> void:
	if _size:
		return
	var first := 0
	for c in lp.cuts:
		var box := AABB(lp.v[first], Vector3.ZERO) if first < c else AABB()
		for i in range(first, c):
			box = box.expand(lp.v[i])
		_size.append(box)
		first = c
	for i in range(keep, _size.size()):
		_order.append(i)
	# little bits first, with some luck in it, and the same on every PC
	var r := RandomNumberGenerator.new()
	r.seed = id * 77 + 5
	var score := {}
	for i in _order:
		score[i] = _size[i].size.length() * r.randf_range(0.5, 1.5)
	_order.sort_custom(func(a, b): return score[a] < score[b])

## from = where the blow came from, INF when it was already like this.
func set_hp(v: float, debris: Debris, from: Vector3) -> void:
	hp = v
	_sort_parts()
	var want := _order.size() if hp <= 0.0 else int(_order.size() * 0.55 * (1.0 - hp / info().hp))
	if want > gone:
		if debris and from.is_finite():
			_throw(_order.slice(gone, want), debris, from)
		gone = want
		_redraw()
	if hp <= 0.0:
		if keep > 0:
			for c in get_children():
				if c is Label3D:
					c.visible = false
		if keep == 0:
			collision_layer = 0
			for c in get_children():
				if c is Label3D or c is Hose:
					c.visible = false
		for l in lamps:
			l.light.visible = false
			l.base = 0.0

func _throw(list: Array, debris: Debris, from: Vector3) -> void:
	# the biggest ones are worth showing; the rest is dust
	var most := maxi(3, int(16 * debris.share()))
	if list.size() > most:
		list = list.duplicate()
		list.sort_custom(func(a, b): return _size[a].size.length_squared() > _size[b].size.length_squared())
		list = list.slice(0, most)
	for i in list:
		var bit := LP.new()
		_copy(bit, i)
		debris.part(bit.mesh(), _mesh.global_transform, _size[i].size, from, randf_range(1.6, 3.6) if hp <= 0.0 else 2.0, _size[i].get_center())

func _copy(to: LP, part: int) -> void:
	var a: int = lp.cuts[part - 1] if part > 0 else 0
	var b: int = lp.cuts[part]
	to.v.append_array(lp.v.slice(a, b))
	to.n.append_array(lp.n.slice(a, b))
	to.c.append_array(lp.c.slice(a, b))
	to.uv.append_array(lp.uv.slice(a, b))

func _redraw() -> void:
	var left := LP.new()
	for i in keep:
		_copy(left, i)
	for k in range(gone, _order.size()):
		_copy(left, _order[k])
	_mesh.mesh = left.mesh()

func rattle() -> void:
	var t := create_tween()
	t.tween_property(_mesh, "position", -position + Vector3(randf_range(-0.04, 0.04), 0, randf_range(-0.04, 0.04)), 0.05)
	t.tween_property(_mesh, "position", -position, 0.1)
