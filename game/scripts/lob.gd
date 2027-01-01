class_name Lob
extends Node3D
## Something thrown in an arc: a fire bottle, a ticking bomb, or a spitter's goo. Every PC
## shows it, and the host decides what happens where it lands.

const GRAVITY := 14.0
var world: Node
var kind := "bottle"
var vel := Vector3.ZERO
var by := 0
var _age := 0.0
var _model: Node3D

func setup(p_world: Node, p_kind: String, from: Vector3, p_vel: Vector3, p_by: int) -> void:
	world = p_world
	kind = p_kind
	vel = p_vel
	by = p_by
	position = from
	if kind != "goo":
		_model = WeaponArt.make("molotov" if kind == "bottle" else "bomb")
	else:
		var lp := LP.new(5)
		lp.mat = LP.EYE
		lp.ball(Vector3.ZERO, Vector3(0.13, 0.11, 0.17), Color("8fae35"), 10, 7)
		lp.ball(Vector3(0.03, 0.02, 0.16), Vector3(0.07, 0.06, 0.09), Color("a6bf48"), 8, 6)
		_model = lp.node()
	add_child(_model)
	if kind == "bottle" and Gfx.screen:
		var l := OmniLight3D.new()
		l.light_color = Color("ff9440")
		l.omni_range = 6.0
		l.light_energy = 1.6
		add_child(l)

static func aim(from: Vector3, to: Vector3, speed: float) -> Vector3:
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var t := maxf(0.25, flat.length() / speed)
	return flat / t + Vector3.UP * ((to.y - from.y) / t + GRAVITY * t / 2.0)

func _physics_process(delta: float) -> void:
	_age += delta
	_model.rotate_x(-delta * 9.0)
	var next := global_position + vel * delta
	vel.y -= GRAVITY * delta
	var h: Dictionary = world._ray(global_position, next, 1 | 8 | (0 if kind == "goo" else 4))
	var hit := 0
	if kind == "goo":
		for id in world.players:
			var p: Player = world.players[id]
			if p.alive() and (p.global_position + Vector3.UP).distance_to(next) < 0.85:
				hit = id
	if h or hit or _age > 6.0:
		if world.is_host() and _age <= 6.0:
			world.lob_landed(kind, h.position if h else next, h.normal if h else Vector3.UP, by, hit)
		queue_free()
		return
	global_position = next
