class_name Debris
extends Node3D
## Loose bits: boards, roof tin, car parts. They tumble, settle and fade away.
## Only for show, so each PC works out its own.

const MOST := [16, 60, 140]
var _bits: Array[RigidBody3D] = []

func share() -> float:
	return [0.3, 0.7, 1.0][Gfx.v.debris]

## One loose box. from = where the blow came from.
func box(t: Transform3D, size: Vector3, col: Color, mat: int, from: Vector3, power := 2.5) -> void:
	var lp := LP.new(randi() % 5000)
	lp.mat = mat
	lp.box(Vector3.ZERO, size, col)
	part(lp.mesh(), t, size, from, power)

func part(mesh: Mesh, t: Transform3D, size: Vector3, from: Vector3, power := 2.5, middle := Vector3.ZERO) -> void:
	if not Gfx.screen:
		return
	while _bits.size() >= MOST[Gfx.v.debris]:
		_bits.pop_front().queue_free()
	var b := RigidBody3D.new()
	b.collision_layer = 0
	b.collision_mask = 1
	b.mass = clampf(size.x * size.y * size.z * 300.0, 0.3, 25.0)
	b.angular_damp = 0.6
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size.max(Vector3.ONE * 0.05)
	cs.shape = bs
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = -middle
	b.add_child(mi)
	add_child(b)
	b.global_transform = Transform3D(t.basis.orthonormalized(), t * middle)
	var away := (b.global_position - from).normalized()
	b.linear_velocity = (away + Vector3(randf_range(-0.4, 0.4), randf_range(0.3, 0.9), randf_range(-0.4, 0.4))) * power
	b.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * power * 1.6
	_bits.append(b)
	var tw := b.create_tween()
	tw.tween_interval(randf_range(9.0, 14.0))
	tw.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.6)
	tw.tween_callback(func():
		_bits.erase(b)
		b.queue_free())

## A wall coming down: every board snaps into two or three.
func wall(w: TownWall, from: Vector3) -> void:
	for b in w.boards(0.0):
		if randf() > share():
			continue
		var size: Vector3 = b[1]
		var cuts := clampi(int(size.x / 0.8), 1, 3)
		for i in cuts:
			var at: Vector3 = b[0] + Vector3(size.x * ((i + 0.5) / cuts - 0.5), 0, 0)
			box(w.global_transform * Transform3D(b[3], at), Vector3(size.x / cuts * randf_range(0.75, 0.98), size.y, 0.05), b[2], w.skin, from, randf_range(1.5, 4.0))
