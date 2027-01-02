class_name Ute
extends CharacterBody3D
## The one car that still goes, once it's fixed. Whoever drives works out where
## it is and tells the host; the host decides who sits where and who gets run over.

const LAYER := 128
const PARKED := Vector3(-16.5, 0.05, -10.8)
const PARKED_YAW := 1.35
## Where feet go: driver (right-hand side), passenger, and two standing in the tray.
const SEATS := [Vector3(0.38, -0.44, 0.06), Vector3(-0.38, -0.44, 0.06), Vector3(-0.38, 0.64, 1.15), Vector3(0.38, 0.64, 1.75)]

var world: Node
var seats := [0, 0, 0, 0]
var fuel := Data.UTE.start_fuel as float
var fixed := false
var speed := 0.0
var steer := 0.0
var yaw := PARKED_YAW
var lights := false
var net_pos := PARKED
var net_yaw := PARKED_YAW
var _art: CarArt
var _wheels := []
var _lamps := []
var _engine: AudioStreamPlayer3D
var _send := 0.0
var _crash_cd := 0.0
var _hit_cd := {}
var _dust: GPUParticles3D

func setup(p_world: Node) -> void:
	world = p_world
	name = "Ute"
	collision_layer = LAYER
	collision_mask = 1 | 8
	floor_max_angle = deg_to_rad(45)
	floor_snap_length = 0.4
	position = PARKED
	rotation.y = yaw
	set_meta("ute", true)
	BuildKit.add_box_shape(self, Transform3D(), Vector3(0, 0.62, 0), Vector3(1.75, 1.2, 4.4))
	_art = CarArt.create(5)
	add_child(_art)
	# wheels need to turn about their own middles
	for k in ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]:
		var mi: MeshInstance3D = _art.parts[k]
		var hub := Node3D.new()
		hub.position = Vector3(0.76 * (-1.0 if k.ends_with("l") else 1.0), 0.335, -1.42 if k[6] == "f" else 1.38)
		_art.add_child(hub)
		mi.reparent(hub, false)
		mi.position = -hub.position
		_wheels.append(hub)
	for s in [-1.0, 1.0]:
		var l := SpotLight3D.new()
		l.position = Vector3(0.6 * s, 0.75, -2.25)
		l.rotation = Vector3(-0.05, 0.05 * -s, 0)
		l.spot_range = 38.0
		l.spot_angle = 32.0
		l.light_energy = 9.0
		l.light_color = Color("ffeccb")
		l.shadow_enabled = s > 0.0
		l.visible = false
		add_child(l)
		_lamps.append(l)
	_engine = AudioStreamPlayer3D.new()
	var st := (Game.stream("engine") as AudioStreamWAV).duplicate() as AudioStreamWAV
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_end = int(st.get_length() * st.mix_rate)
	_engine.stream = st
	_engine.max_distance = 70.0
	_engine.unit_size = 6.0
	add_child(_engine)
	if Gfx.screen:
		_dust = Dressing._puffs(26, 1.8, 1.5, false)
		var pm: ParticleProcessMaterial = _dust.process_material
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.8, 0.05, 0.2)
		pm.initial_velocity_min = 0.3
		pm.initial_velocity_max = 0.9
		pm.color_ramp = Dressing._fade([[0.0, Color(0.5, 0.33, 0.2, 0.0)], [0.2, Color(0.5, 0.34, 0.22, 0.26)], [1.0, Color(0.55, 0.42, 0.3, 0.0)]])
		pm.scale_curve = Dressing._grow(0.4, 1.8)
		_dust.position = Vector3(0, 0.15, 2.1)
		_dust.preprocess = 0.0
		_dust.emitting = false
		add_child(_dust)

func driver() -> int:
	return seats[0]

func mine() -> bool:
	return world.me != null and seats[0] == world.me.peer

func seat_of(peer: int) -> int:
	return seats.find(peer)

func seat_pos(i: int) -> Vector3:
	return global_transform * (SEATS[i] as Vector3)

func on_road() -> bool:
	return absf(global_position.z) < 5.0 or absf(global_position.x) < 4.0

func place(pos: Vector3, p_yaw: float) -> void:
	global_position = pos
	net_pos = pos
	yaw = p_yaw
	net_yaw = p_yaw
	rotation.y = yaw
	speed = 0.0

func _physics_process(delta: float) -> void:
	_crash_cd -= delta
	if seats[0] != 0 and mine():
		_drive(delta)
	elif seats[0] != 0:
		global_position = global_position.lerp(net_pos, minf(1.0, delta * 14.0)) if global_position.distance_to(net_pos) < 9.0 else net_pos
		yaw = lerp_angle(yaw, net_yaw, minf(1.0, delta * 14.0))
		rotation.y = yaw
	else:
		# nobody driving: roll to a stop
		if absf(speed) > 0.1 or not is_on_floor():
			speed = move_toward(speed, 0.0, delta * 9.0)
			_roll(delta)
	if world.is_host() and absf(speed) > 3.0:
		_run_over()
	for i in 4:
		var hub: Node3D = _wheels[i]
		if i < 2:
			hub.rotation.y = steer * 0.5
		hub.rotation.x = wrapf(hub.rotation.x - speed * delta / 0.335, -PI, PI)

func _drive(delta: float) -> void:
	var gas := 0.0
	var turn := 0.0
	if not world.ui_open() and world.me.alive():
		gas = Input.get_action_strength("forward") - Input.get_action_strength("back")
		turn = Input.get_action_strength("left") - Input.get_action_strength("right")
	if fuel <= 0.0:
		gas = minf(gas, 0.0) if speed > 0.5 else 0.0
	var deep: float = world.water_depth(global_position)
	var top: float = Data.UTE.top * (1.0 if on_road() else 0.75) * (1.0 - 0.8 * deep)
	if gas > 0.0 and speed >= -0.2:
		speed = move_toward(speed, top, delta * 7.5 * (1.0 - 0.6 * clampf(speed / top, 0, 1))) if speed < top else move_toward(speed, top, delta * 8.0)
	elif gas < 0.0 and speed > 0.2:
		speed = move_toward(speed, 0.0, delta * 15.0)
	elif gas < 0.0:
		speed = move_toward(speed, -5.0, delta * 5.0)
	elif gas > 0.0:
		speed = move_toward(speed, 0.0, delta * 15.0)
	else:
		speed = move_toward(speed, 0.0, delta * 2.6)
	if Input.is_action_pressed("jump") and not world.ui_open():      # handbrake
		speed = move_toward(speed, 0.0, delta * 13.0)
	steer = lerpf(steer, turn, minf(1.0, delta * 6.0))
	var bend := steer * speed * 0.19 / (1.0 + absf(speed) * 0.045) * delta
	yaw = wrapf(yaw + bend, -PI, PI)
	fuel = maxf(0.0, fuel - absf(speed) * delta * Data.UTE.burn)
	_roll(delta)
	_send += delta
	if _send > 0.05:
		_send = 0.0
		if world.is_host():
			world.ute_tell(global_position, yaw, speed, steer, fuel, lights)
		else:
			world.rpc_id(1, "req_ute_state", global_position, yaw, speed, steer, fuel, lights)

func _roll(delta: float) -> void:
	rotation.y = yaw
	var fwd := -global_basis.z
	velocity.x = fwd.x * speed
	velocity.z = fwd.z * speed
	velocity.y = velocity.y - 18.0 * delta if not is_on_floor() else -1.0
	move_and_slide()
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if absf(c.get_normal().y) > 0.6:
			continue
		var into := -c.get_normal().dot(fwd) * speed
		if into < 0.5 and speed > 0.0:
			continue
		var who := c.get_collider()
		if absf(speed) > 6.0 and _crash_cd <= 0.0 and mine():
			_crash_cd = 0.4
			Game.play("clang", -1.0, 0.7)
			Game.play("break", -4.0, 0.8)
			world.me.shake_t = 0.45
			if who and who.has_meta("wid"):
				world.rpc_id(1, "req_wall", who.get_meta("wid"), 120.0, c.get_position())
				world.rpc_id(1, "req_wall", who.get_meta("wid"), clampf(absf(speed) * 11.0, 40.0, 120.0), c.get_position())
			elif who and who.has_meta("prop"):
				var q: Prop = world.town.props[who.get_meta("prop")]
				var hit := absf(speed) * 16.0
				world.rpc_id(1, "req_prop", q.id, hit, c.get_position())
				if hit >= q.hp:
					_crash_cd = 0.05
					speed *= 0.86          # straight through it
					break
			elif who and who.has_meta("pid"):
				world.rpc_id(1, "req_ram", who.get_meta("pid"), absf(speed) * 14.0)
		speed = move_toward(speed, 0.0, maxf(absf(into) * 0.7, delta * 20.0))
		break
	if global_position.y < Dig.Y0:
		place(PARKED, PARKED_YAW)

func _run_over() -> void:
	var inv := global_transform.affine_inverse()
	for z in world.zombies.values():
		var q: Vector3 = inv * z.global_position
		if absf(q.x) > 1.25 or absf(q.z) > 2.75 or absf(q.y) > 1.5:
			continue
		var now := Time.get_ticks_msec()
		if now - int(_hit_cd.get(z.zid, -9999)) < 500:
			continue
		_hit_cd[z.zid] = now
		world._hit_zombie(z, absf(speed) * 11.0, z.global_position + Vector3.UP * 0.8, "ute", global_position - velocity.normalized() * 2.0, seats[0])
	# bins, cones, chairs: small things go flying
	var ahead := PhysicsShapeQueryParameters3D.new()
	var front := BoxShape3D.new()
	front.size = Vector3(1.9, 1.0, 1.2)
	ahead.shape = front
	ahead.transform = global_transform * Transform3D(Basis(), Vector3(0, 0.7, -2.1 if speed > 0.0 else 2.1))
	ahead.collision_mask = Prop.LOOSE
	for h in get_world_3d().direct_space_state.intersect_shape(ahead, 4):
		if h.collider.has_meta("prop"):
			world.damage_prop(h.collider.get_meta("prop"), absf(speed) * 16.0, global_transform * Vector3(0, 0.3, 0))
	if _hit_cd.size() > 60:
		_hit_cd.clear()

func _process(delta: float) -> void:
	var on: bool = seats[0] != 0 and fuel > 0.0
	if on != _engine.playing:
		_engine.playing = on
	if on:
		_engine.pitch_scale = lerpf(_engine.pitch_scale, 0.75 + absf(speed) * 0.075, minf(1.0, delta * 5.0))
		_engine.volume_db = -11.0 + absf(speed) * 0.35
	for l in _lamps:
		l.visible = lights and on
	if _dust:
		_dust.emitting = absf(speed) > 5.0 and not on_road() and Gfx.v.air > 0
	# a little body roll and rattle
	_art.rotation.z = lerpf(_art.rotation.z, steer * clampf(speed * 0.004, -0.05, 0.05), minf(1.0, delta * 6.0))
	_art.position.y = sin(Time.get_ticks_msec() * 0.045) * 0.004 * float(on)

## A free spot beside the car to step out on to.
func way_out(seat: int) -> Vector3:
	var side := 1.0 if seat in [0, 3] else -1.0
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.7
	q.shape = cap
	q.collision_mask = 1 | 8
	for c in [Vector3(1.55 * side, 0, 0.1), Vector3(-1.55 * side, 0, 0.1), Vector3(1.55 * side, 0, 1.6), Vector3(-1.55 * side, 0, 1.6), Vector3(0, 0, 3.0), Vector3(0, 0, -3.1)]:
		var at: Vector3 = global_transform * c
		q.transform = Transform3D(Basis(), at + Vector3.UP * 1.0)
		if space.intersect_shape(q, 1).is_empty():
			return at + Vector3.UP * 0.1
	return global_position + Vector3.UP * 1.7
