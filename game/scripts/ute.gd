class_name Ute
extends CharacterBody3D
## Anything with wheels: the ute by the servo, and the wagons, four-wheel drives,
## bikes, quads and tractors about the country. Whoever drives works out where it is
## and tells the host; the host decides who sits where and who gets run over.

const LAYER := 128
const PARKED := Vector3(-16.5, 0.05, -10.8)
const PARKED_YAW := 1.35
const SEE := 190.0                 # drawn when you're this close

var world: Node
var kind := "ute"
var num := 0                       # place in world.rides
var spec: Dictionary
var seats := [0]
var fuel := 30.0
var fixed := false
var speed := 0.0
var steer := 0.0
var yaw := 0.0
var lights := false
var home := PARKED                 # where it stood at the start
var net_pos := PARKED
var net_yaw := 0.0
var _tilt := Vector2.ZERO          # nose up, and leaning left
var _art: RideArt
var _lean: Node3D
var _lamps := []
var _engine: AudioStreamPlayer3D
var _send := 0.0
var _crash_cd := 0.0
var _noise_t := 0.0
var _awake_t := 0.0
var _hit_cd := {}
var _dust: GPUParticles3D

func setup(p_world: Node, p_num: int, from: Array) -> void:
	world = p_world
	num = p_num
	kind = from[0]
	spec = Data.RIDES[kind]
	name = "Ride%d" % num
	seats.resize(spec.seats.size())
	seats.fill(0)
	collision_layer = LAYER
	collision_mask = 1 | 8
	floor_max_angle = deg_to_rad(48)
	floor_snap_length = 0.4
	home = from[1]
	fixed = from[3]
	fuel = from[4]
	position = home
	yaw = from[2]
	net_pos = home
	net_yaw = yaw
	rotation.y = yaw
	set_meta("ride", num)
	BuildKit.add_box_shape(self, Transform3D(), spec.box[0], spec.box[1])
	# it rests on a ball in the middle and leans to suit the ground
	var ball := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.36
	ball.shape = sph
	ball.position.y = 0.36
	add_child(ball)
	_lean = Node3D.new()
	add_child(_lean)
	set_physics_process(false)

## The looks, lamps and noise are only made when somebody first comes near.
func _dress() -> void:
	_art = RideArt.create(kind)
	_lean.add_child(_art)
	for p in _art.lamps:
		var l := SpotLight3D.new()
		l.position = p
		l.rotation = Vector3(-0.05, -0.05 * signf(p.x), 0)
		l.spot_range = 38.0
		l.spot_angle = 32.0
		l.light_energy = 9.0
		l.light_color = Color("ffeccb")
		l.shadow_enabled = p.x >= 0.0
		l.visible = false
		_lean.add_child(l)
		_lamps.append(l)
	if spec.pitch > 0.0:
		_engine = AudioStreamPlayer3D.new()
		var st := (Game.stream("engine") as AudioStreamWAV).duplicate() as AudioStreamWAV
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_end = int(st.get_length() * st.mix_rate)
		_engine.stream = st
		_engine.max_distance = 70.0
		_engine.unit_size = 6.0
		add_child(_engine)
	if Gfx.screen and kind != "pushbike":
		var w: float = spec.box[1].x
		_dust = Dressing._puffs(26, 1.8, 1.5, false)
		var pm: ParticleProcessMaterial = _dust.process_material
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(w * 0.45, 0.05, 0.2)
		pm.initial_velocity_min = 0.3
		pm.initial_velocity_max = 0.9
		pm.color_ramp = Dressing._fade([[0.0, Color(0.5, 0.33, 0.2, 0.0)], [0.2, Color(0.5, 0.34, 0.22, 0.26)], [1.0, Color(0.55, 0.42, 0.3, 0.0)]])
		pm.scale_curve = Dressing._grow(0.4, 1.8)
		_dust.position = Vector3(0, 0.15, spec.box[1].z * 0.48)
		_dust.preprocess = 0.0
		_dust.emitting = false
		add_child(_dust)

## Parked out of everybody's way, it takes no work at all.
func _stir() -> void:
	var near := 9999.0
	for p in world.players.values():
		near = minf(near, p.global_position.distance_to(global_position))
	var on: bool = seats[0] != 0 or near < 90.0 and world.outback.ready_at(global_position)
	if on and not is_physics_processing() and seats[0] == 0:
		global_position.y = maxf(global_position.y, Land.height(global_position.x, global_position.z) + 0.05)
	set_physics_process(on)
	if world.me:
		visible = world.me.global_position.distance_to(global_position) < SEE
	if visible and _art == null and world.me:
		_dress()

func driver() -> int:
	return seats[0]

func mine() -> bool:
	return world.me != null and seats[0] == world.me.peer

func seat_of(peer: int) -> int:
	return seats.find(peer)

func seat_pos(i: int) -> Vector3:
	return _lean.global_transform * (spec.seats[i] as Vector3)

func on_road() -> bool:
	if Land.in_core(global_position.x, global_position.z):
		return absf(global_position.z) < 5.0 or absf(global_position.x) < 4.0
	return Land.road_dist(Vector2(global_position.x, global_position.z)) < 4.5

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
	_settle(delta)
	if _art:
		_art.turn(speed * delta, steer)

## Lean to suit the ground under the wheels, and into the bends on two of them.
func _settle(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var flat := Basis(Vector3.UP, yaw)
	var h := func(off: Vector3) -> float:
		var at := global_position + flat * off
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.1, at - Vector3.UP * 1.3, 1)
		q.exclude = get_collision_exceptions().map(func(b): return b.get_rid())
		var hit := space.intersect_ray(q)
		return hit.position.y if hit else at.y - 0.35
	var want := Vector2.ZERO
	var b: float = spec.base / 2
	var f: float = h.call(Vector3(0, 0, -b))
	var k: float = h.call(Vector3(0, 0, b))
	want.x = atan2(f - k, b * 2)
	var bike: bool = spec.track == 0.0
	if bike:
		want.y = steer * clampf(speed * 0.045, -0.5, 0.5) if seats[0] != 0 else 0.13
	else:
		var t: float = spec.track / 2
		want.y = -atan2(h.call(Vector3(-t, 0, 0)) - h.call(Vector3(t, 0, 0)), t * 2) + steer * clampf(speed * 0.004, -0.05, 0.05)
	want = want.clampf(-0.7, 0.7)
	_tilt = _tilt.lerp(want, minf(1.0, delta * 9.0))
	_lean.basis = Basis(Vector3.RIGHT, _tilt.x) * Basis(Vector3.BACK, _tilt.y)
	_lean.position.y = clampf((f + k) / 2 - global_position.y, -0.25, 0.25)

func _drive(delta: float) -> void:
	var gas := 0.0
	var turn := 0.0
	if not world.ui_open() and world.me.alive():
		gas = Input.get_action_strength("forward") - Input.get_action_strength("back")
		turn = Input.get_action_strength("left") - Input.get_action_strength("right")
	var legs := kind == "pushbike"
	if fuel <= 0.0 and not legs:
		gas = minf(gas, 0.0) if speed > 0.5 else 0.0
	var deep: float = world.water_depth(global_position)
	var top: float = spec.top * (1.0 if on_road() else spec.off) * (1.0 - 0.8 * deep) * clampf(1.0 - _tilt.x * (1.6 if legs else 0.9), 0.3, 1.25)
	if legs and gas > 0.0 and Input.is_action_pressed("sprint") and world.me.stamina > 1.0:
		top *= 1.55
		world.me.stamina = maxf(0.0, world.me.stamina - delta * 26.0)
	if gas > 0.0 and speed >= -0.2:
		speed = move_toward(speed, top, delta * spec.pull * (1.0 - 0.6 * clampf(speed / top, 0, 1))) if speed < top else move_toward(speed, top, delta * 8.0)
	elif gas < 0.0 and speed > 0.2:
		speed = move_toward(speed, 0.0, delta * 15.0)
	elif gas < 0.0:
		speed = move_toward(speed, -1.5 if legs else -5.0, delta * 5.0)
	elif gas > 0.0:
		speed = move_toward(speed, 0.0, delta * 15.0)
	else:
		speed = move_toward(speed, 0.0, delta * 2.6)
	if Input.is_action_pressed("jump") and not world.ui_open():      # handbrake
		speed = move_toward(speed, 0.0, delta * 13.0)
	steer = lerpf(steer, turn, minf(1.0, delta * 6.0))
	var bend: float = steer * speed * spec.turn / (1.0 + absf(speed) * 0.045) * delta
	yaw = wrapf(yaw + bend, -PI, PI)
	fuel = maxf(0.0, fuel - absf(speed) * delta * spec.burn)
	_roll(delta)
	_send += delta
	if _send > 0.05:
		_send = 0.0
		if world.is_host():
			world.ute_tell(global_position, yaw, speed, steer, fuel, lights, num)
		else:
			world.rpc_id(1, "req_ute_state", global_position, yaw, speed, steer, fuel, lights, num)

func _roll(delta: float) -> void:
	rotation.y = yaw
	var fwd := -global_basis.z
	velocity.x = fwd.x * speed
	velocity.z = fwd.z * speed
	var was := velocity.y
	velocity.y = velocity.y - 18.0 * delta if not is_on_floor() else -1.0
	move_and_slide()
	if is_on_floor() and was < -11.0 and mine():          # off a ledge
		Game.play("clang", -2.0, 0.6)
		world.me.shake_t = 0.5
		speed *= 0.6
		world.me.hurt((-was - 9.0) * (4.0 if spec.has("open") else 2.0), global_position)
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
			if spec.has("open") and absf(into) > 7.5:
				world.me.hurt((absf(into) - 6.0) * (2.6 if spec.track == 0.0 else 1.5), c.get_position())
				world.hud.toast("Ouch! Ease off before the bends", 2.5)
			if who and who.has_meta("wid"):
				world.rpc_id(1, "req_wall", who.get_meta("wid"), 120.0, c.get_position())
				world.rpc_id(1, "req_wall", who.get_meta("wid"), clampf(absf(speed) * spec.ram, 40.0, 120.0), c.get_position())
			elif who and who.has_meta("prop"):
				var q: Prop = world.prop_of(who.get_meta("prop"))
				var hit: float = absf(speed) * (spec.ram + 5.0)
				world.rpc_id(1, "req_prop", q.id, hit, c.get_position())
				if hit >= q.hp:
					_crash_cd = 0.05
					speed *= 0.86          # straight through it
					break
			elif who and who.has_meta("pid"):
				world.rpc_id(1, "req_ram", who.get_meta("pid"), absf(speed) * (spec.ram + 3.0))
		speed = move_toward(speed, 0.0, maxf(absf(into) * 0.7, delta * 20.0))
		break
	if global_position.y < Dig.Y0 and Land.in_core(global_position.x, global_position.z):
		place(home, yaw)
	elif global_position.y < Land.height(global_position.x, global_position.z) - 4.0:
		place(Vector3(global_position.x, Land.height(global_position.x, global_position.z) + 0.3, global_position.z), yaw)

func _run_over() -> void:
	var inv := global_transform.affine_inverse()
	for z in world.foes():
		var q: Vector3 = inv * z.global_position
		if absf(q.x) > spec.box[1].x * 0.5 + 0.38 or absf(q.z) > spec.box[1].z * 0.5 + 0.55 or absf(q.y) > 1.5:
			continue
		var now := Time.get_ticks_msec()
		if now - int(_hit_cd.get(z.zid, -9999)) < 500:
			continue
		_hit_cd[z.zid] = now
		if z is Beast and z.stats.size.y > 0.6 and seats[0] != 0:          # a roo through the radiator
			world._all("bump", [num, clampf(z.stats.hp / 400.0, 0.08, 0.6)])
		world._hit_zombie(z, absf(speed) * spec.ram, z.global_position + Vector3.UP * 0.8, "ute", global_position - velocity.normalized() * 2.0, seats[0])
	# bins, cones, chairs: small things go flying
	var ahead := PhysicsShapeQueryParameters3D.new()
	var front := BoxShape3D.new()
	front.size = Vector3(spec.box[1].x + 0.15, 1.0, 1.2)
	ahead.shape = front
	ahead.transform = global_transform * Transform3D(Basis(), Vector3(0, 0.7, (spec.box[1].z * 0.5 - 0.1) * (-1.0 if speed > 0.0 else 1.0)))
	ahead.collision_mask = Prop.LOOSE
	for h in get_world_3d().direct_space_state.intersect_shape(ahead, 4):
		if h.collider.has_meta("prop"):
			world.damage_prop(h.collider.get_meta("prop"), absf(speed) * (spec.ram + 5.0), global_transform * Vector3(0, 0.3, 0))
	if _hit_cd.size() > 60:
		_hit_cd.clear()

func _process(delta: float) -> void:
	_awake_t -= delta
	if _awake_t <= 0.0:
		_awake_t = 0.4 + num * 0.007
		_stir()
	if _art == null:
		return
	var on: bool = seats[0] != 0 and fuel > 0.0
	if _engine:
		if on != _engine.playing:
			_engine.playing = on
		if on:
			_engine.pitch_scale = lerpf(_engine.pitch_scale, (0.75 + absf(speed) * 0.075) * spec.pitch, minf(1.0, delta * 5.0))
			_engine.volume_db = -11.0 + absf(speed) * 0.35
	if on and world.is_host() and spec.noise > 0.0:
		_noise_t -= delta
		if _noise_t <= 0.0:
			_noise_t = 1.5
			world.req_noise(global_position, spec.noise * (0.5 + 0.5 * absf(speed) / spec.top))
	for l in _lamps:
		l.visible = lights and (on or kind == "pushbike" and seats[0] != 0)
	if _dust:
		_dust.emitting = absf(speed) > 5.0 and not on_road() and Gfx.v.air > 0
	# a little rattle
	_art.position.y = sin(Time.get_ticks_msec() * 0.045) * 0.004 * float(on and spec.pitch > 0.0)

## A free spot beside the car to step out on to.
func way_out(seat: int) -> Vector3:
	var side := 1.0 if seat == 0 or spec.seats[seat].x > 0.0 else -1.0
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.7
	q.shape = cap
	q.collision_mask = 1 | 8
	var x: float = spec.box[1].x * 0.5 + 0.67
	var l: float = spec.box[1].z * 0.5 + 0.8
	for c in [Vector3(x * side, 0, 0.1), Vector3(-x * side, 0, 0.1), Vector3(x * side, 0, 1.6), Vector3(-x * side, 0, 1.6), Vector3(0, 0, l), Vector3(0, 0, -l)]:
		var at: Vector3 = global_transform * c
		q.transform = Transform3D(Basis(), at + Vector3.UP * 1.0)
		if space.intersect_shape(q, 1).is_empty():
			return at + Vector3.UP * 0.1
	return global_position + Vector3.UP * 1.7
