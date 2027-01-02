class_name Zombie
extends CharacterBody3D
## The host runs the thinking. Other PCs just show where the host says it is.

enum {IDLE, WALK, CHASE, ATTACK}
var world: Node
var zid := 0
var type := "walker"
var stats: Dictionary
var hp := 80.0
var state := IDLE
var horde := false
var body: Humanoid
var dead := false
# host thinking
var target_id := 0
var goal := Vector3.ZERO
var has_goal := false
var path := PackedVector2Array()
var path_i := 0
var think := 0.0
var repath := 0.0
var cooldown := 0.0
var stuck := 0.0
var shove := Vector3.ZERO
var scream_cd := 0.0
var spike_cd := 0.0
var last_pos := Vector3.ZERO
var speed_mul := 1.0
var helmet := 0.0             # riot gear: what the helmet can still take
var spit_cd := 2.0
var mix := 0                  # the number that makes this one different from the rest
var traits := []
var bonus := 0                # extra XP
var clawed := 0.0             # how far it is through the earth in front of it
var asleep := false
var _mad := false
var _sink := 0.0
var _leap := 0.0
var _heading := Vector3.FORWARD
# shown on other PCs
var net_pos := Vector3.ZERO
var net_yaw := 0.0
var shown_speed := 0.0
var groan := 0.0

func setup(p_world: Node, id: int, p_type: String, pos: Vector3, is_horde: bool, p_mix := 0) -> void:
	world = p_world
	mix = p_mix
	zid = id
	type = p_type
	horde = is_horde
	stats = Data.ZOMBIES[type]
	_be_odd()
	hp = stats.hp
	helmet = stats.get("helmet", 0.0)
	name = "Z%d" % id
	position = pos
	net_pos = pos
	last_pos = pos
	speed_mul = 0.85 + (id % 7) * 0.05
	collision_layer = 4
	collision_mask = 1 | 8 | World.BARS
	floor_max_angle = deg_to_rad(50)
	set_meta("zid", id)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34 * minf(stats.scale, 1.2) if not stats.has("tall") else stats.tall * 0.49
	cap.height = stats.get("tall", 1.8 * stats.scale)
	cs.shape = cap
	cs.position.y = cap.height / 2
	add_child(cs)
	collision_mask |= Ute.LAYER
	body = Humanoid.create(true, type, id % 12, mix)
	body.scale = Vector3.ONE * stats.scale * body.stretch
	if asleep:
		body.drowse = 1.0
	if stats.has("glow"):
		body.shine(stats.glow, traits.has("burning"))
	add_child(body)
	rotation.y = randf() * TAU
	net_yaw = rotation.y
	groan = randf_range(2, 9)
	think = randf() * 0.4

## Every PC works the same traits and the same body out of the same number.
func _be_odd() -> void:
	if mix == 0:
		return
	var names := Data.TRAITS.keys()
	for k in [mix & 15, mix >> 4 & 15]:
		if k > 0 and k <= names.size() and not names[k - 1] in traits:
			traits.append(names[k - 1])
	stats = stats.duplicate()
	var r := RandomNumberGenerator.new()
	r.seed = mix
	stats.speed *= r.randf_range(0.90, 1.14)
	stats.hp *= r.randf_range(0.88, 1.18)
	for t in traits:
		var d: Dictionary = Data.TRAITS[t]
		bonus += d.xp
		for k in d:
			match k:
				"share", "day", "xp":
					pass
				"speed", "hp", "scale", "dmg", "wall", "sight":
					stats[k] *= d[k]
				"vest":
					stats.vest = minf(d.vest, stats.get("vest", 1.0))
				_:
					stats[k] = d[k]
	# some are found lying about or nodding on their feet until something wakes them
	asleep = not horde and traits.has("sleepy")

func wake() -> void:
	if asleep:
		asleep = false
		if body:
			body.drowse = 0.0

func _physics_process(delta: float) -> void:
	if dead:
		return
	groan -= delta
	if groan <= 0.0:
		groan = randf_range(6, 16) if state != CHASE else randf_range(3, 8)
		Game.play_at(world, "groan%d" % randi_range(1, 3), global_position + Vector3.UP * 1.5, -4.0, 32.0, {"brute": 0.7, "bloater": 0.6, "screamer": 1.2, "spitter": 1.12, "crawler": 1.3}.get(type, 1.0))
	if world.is_host():
		_think(delta)
	else:
		var before := global_position
		global_position = global_position.lerp(net_pos, minf(1.0, delta * 10.0)) if global_position.distance_to(net_pos) < 6.0 else net_pos
		rotation.y = lerp_angle(rotation.y, net_yaw, minf(1.0, delta * 10.0))
		shown_speed = lerpf(shown_speed, before.distance_to(global_position) / delta, 0.2)
	if asleep and shown_speed > 0.4 and not world.is_host():          # on a friend's PC: it has got going
		wake()
	body.animate(delta, shown_speed, state >= CHASE)

func _think(delta: float) -> void:
	cooldown -= delta
	repath -= delta
	think -= delta
	scream_cd -= delta
	spike_cd -= delta
	spit_cd -= delta
	if think <= 0.0:
		think = 0.4 + randf() * 0.15
		_look()
		if stats.has("mend") and hp < stats.hp:
			hp = minf(stats.hp, hp + stats.mend * 0.5)
		if stats.has("rage") and not _mad and hp < stats.hp * 0.55:
			_mad = true
			speed_mul *= stats.rage
			Game.play_at(world, "scream", global_position + Vector3.UP * 1.5, -8.0, 40.0, 0.8)
	var target = world.target_info(target_id)
	var dir := Vector3.ZERO
	var speed := 0.0
	if target:
		goal = target.pos
		has_goal = true
		var to: Vector3 = goal - global_position
		var flat := Vector2(to.x, to.z).length()
		var reach: float = 1.25 * stats.scale + 0.15
		if flat < reach and absf(to.y) < 1.9 and _can_touch(goal):
			_face(to, delta * 2.0)
			state = ATTACK
			if cooldown <= 0.0:
				cooldown = stats.rate
				world.zombie_swing(self)
				world.hurt_player(target_id, stats.dmg, global_position)
		else:
			state = CHASE
			speed = stats.speed * speed_mul
			dir = _steer(target.who)
			if stats.has("spit") and flat < stats.spit and world.clear_line(global_position + Vector3.UP * 1.65, goal + Vector3.UP * 1.3):
				# keeps its distance and lobs goo
				if flat < 10.0:
					speed = 0.0
					_face(to, delta)
				if spit_cd <= 0.0 and flat > 3.0:
					spit_cd = randf_range(2.6, 3.8)
					world.spit(self, goal)
			# target is up on a roof or tower: tear at whatever is close
			if flat < 3.5 and absf(to.y) > 1.9 and cooldown <= 0.0:
				var pid: String = world.piece_near(global_position, 2.2)
				if to.y < 0.0:            # or down in a cellar: go for the boards underfoot
					pid = world.piece_between(global_position + Vector3.UP * 0.4, global_position + Vector3.DOWN * 0.7)
				if pid != "":
					_bash(pid)
				elif flat < 2.2 and world.claw(self, global_position + (Vector3.DOWN * 0.45 if to.y < 0.0 else Vector3.UP * 1.9)):
					cooldown = stats.rate
			if type == "screamer" and scream_cd <= 0.0 and flat < 24.0:
				scream_cd = 14.0
				world.scream(self)
	elif has_goal:
		state = WALK
		speed = minf(stats.speed, 1.9) * 0.75 * speed_mul
		if horde:
			speed = stats.speed * speed_mul
		dir = _steer()
		if Vector2(goal.x - global_position.x, goal.z - global_position.z).length() < 1.6:
			has_goal = false
	else:
		state = IDLE
	if dir != Vector3.ZERO:
		_face(dir, delta)
		_heading = dir
	shove = shove.lerp(Vector3.ZERO, minf(1.0, delta * 6.0))
	var want := dir * speed + shove
	want *= 1.0 - 0.45 * world.water_depth(global_position)
	var wire: Piece = world.wire_at(global_position)
	if wire:
		want *= 0.3
		if spike_cd <= 0.0:
			spike_cd = 0.8
			world._hit_zombie(self, 9.0, global_position + Vector3.UP * 0.4, "spikes", global_position + global_basis.z, wire.owner_id)
			world.damage_piece(wire.pid, 3.0)
			if dead:
				return
	velocity.x = lerpf(velocity.x, want.x, minf(1.0, delta * 8.0))
	velocity.z = lerpf(velocity.z, want.z, minf(1.0, delta * 8.0))
	velocity.y = velocity.y - 18.0 * delta if not is_on_floor() else -1.0
	if _leap > 0.0:
		velocity = Vector3(_heading.x * 2.4, _leap, _heading.z * 2.4)
		_leap = 0.0
	move_and_slide()
	shown_speed = Vector2(velocity.x, velocity.z).length()
	_touching(delta, speed)
	if global_position.y < Dig.Y0:
		global_position.y = 0.5

## Things we bumped into this step: spikes hurt, walls get bashed.
func _touching(delta: float, speed: float) -> void:
	# spikes hurt whoever stands in them or pushes up against them
	if spike_cd <= 0.0:
		for at in [global_position, global_position + _heading * 0.7]:
			var trap: Piece = world.trap_at(at)
			if trap:
				spike_cd = 0.7
				world.spike_hit(self, trap.pid)
				if dead:
					return
				break
	# something built is right in front: hit it. A ray is used because
	# move_and_slide doesn't always report a wall it is pressed against.
	if speed > 0.1 and cooldown <= 0.0 and (state == CHASE or horde):
		var d := _heading * (0.75 * maxf(1.0, stats.scale))
		for h in [0.5, 1.4]:
			var at: String = world.piece_between(global_position + Vector3.UP * h, global_position + Vector3.UP * h + d)
			if at != "":
				_bash(at)
				break
		if type == "brute" and cooldown <= 0.0:
			var chest := global_position + Vector3.UP * 1.2
			var wall: int = world.town_wall_between(chest, chest + _heading * 1.3)
			if wall >= 0:
				cooldown = stats.rate
				state = ATTACK
				world.zombie_swing(self)
				world.damage_wall(wall, stats.wall, chest)
	# something to pull down: a scarecrow
	if cooldown <= 0.0 and state == WALK:
		var d: Piece = world.decoy_near(global_position, 1.7)
		if d:
			_face(d.global_position - global_position, delta * 3.0)
			_bash(d.pid)
	# a bank of earth ahead: scramble up it, or tear it down when it is too high
	if speed > 0.1 and is_on_wall() and world.town.dig.tiles.size() > 0:
		_sink += delta
		if _sink > 0.35:
			var dig: Dig = world.town.dig
			var ahead := global_position + _heading * 0.75
			if dig.solid(ahead + Vector3.UP * 0.6) or dig.solid(ahead + Vector3.UP * 1.3):
				if not dig.solid(ahead + Vector3.UP * 2.1) and not dig.solid(global_position + Vector3.UP * 2.3) and is_on_floor():
					_leap = 7.2
					_sink = -0.5
				elif cooldown <= 0.0 and state == CHASE:
					var up := clampf(goal.y - global_position.y, -1.0, 1.0) * 0.5
					if world.claw(self, ahead + _heading * 0.35 + Vector3.UP * (1.15 + up)):
						cooldown = stats.rate
						stuck = 0.0
	else:
		_sink = maxf(0.0, _sink)
	# not getting anywhere? step sideways and think again
	if speed > 0.1:
		var moved := global_position.distance_to(last_pos)
		last_pos = global_position
		stuck = stuck + delta if moved < speed * delta * 0.25 else maxf(0.0, stuck - delta * 2.0)
		if stuck > 1.2 and cooldown < -0.6:
			stuck = 0.0
			repath = 0.0
			shove = transform.basis.x * (3.0 if randf() < 0.5 else -3.0)

func _bash(pid: String) -> void:
	cooldown = stats.rate
	state = ATTACK
	world.zombie_swing(self)
	world.damage_piece(pid, stats.wall)

func _face(d: Vector3, delta: float) -> void:
	if Vector2(d.x, d.z).length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(1.0, delta * 7.0))

func _can_touch(p: Vector3) -> bool:
	return world._ray(global_position + Vector3.UP * minf(1.2, eyes()), p + Vector3.UP * minf(1.0, eyes() + 0.3), 1 | 8 | World.BARS).is_empty()

func eyes() -> float:
	return 1.6 * stats.scale if not stats.has("tall") else 0.45

func is_head(at: Vector3) -> bool:
	if stats.has("tall"):        # lying down: the head is the front end
		return (at - global_position).dot(-global_basis.z) > 0.12 and at.y - global_position.y > 0.3
	return at.y - global_position.y > 1.5 * stats.scale

func lose_helmet(fly: bool, from := Vector3.ZERO) -> void:
	helmet = 0.0
	if body and body.hat:
		if fly:
			world.debris.part(body.hat.mesh, body.hat.global_transform, Vector3(0.3, 0.25, 0.3), from, 3.0, Vector3(0, 0.15, 0))
		body.hat.queue_free()
		body.hat = null

func _look() -> void:
	if asleep:
		# a sound sleeper: only footsteps close by, or a noise, wake it
		if world.nearest_player(global_position, 4.5) != 0 or has_goal:
			wake()
		else:
			return
	var d: Piece = world.decoy_near(global_position, 13.0)
	if d and world.nearest_player(global_position, 5.0) == 0:
		target_id = 0
		if goal.distance_to(d.global_position) > 1.0 or not has_goal:
			wander_to(d.global_position)
		return
	if world.lured(self):
		target_id = 0
		if goal.distance_to(world.lure.pos) > 1.0 or not has_goal:
			wander_to(world.lure.pos)
		return
	target_id = world.pick_target(self)
	if target_id == 0 and horde:
		target_id = world.nearest_player(global_position, 999.0)
	if target_id == 0 and not has_goal and randf() < 0.12:
		wander_to(global_position + Vector3(randf_range(-14, 14), 0, randf_range(-14, 14)))

func wander_to(p: Vector3) -> void:
	var most := Land.HALF - 40.0
	goal = Vector3(clampf(p.x, -most, most), minf(p.y, maxf(0.0, Land.height(p.x, p.z))), clampf(p.z, -most, most))
	has_goal = true
	repath = 0.0

## Along the way the other one went, step by step: how it gets through tunnels and down ramps.
func _follow(who: Player) -> Vector3:
	var t := who.trail
	for i in range(t.size() - 1, -1, -1):
		if t[i].distance_to(global_position) < 7.0 and absf(t[i].y - global_position.y) < 2.5 and world.clear_walk(global_position, t[i]):
			var d := t[i] - global_position
			d.y = 0
			if d.length() > 0.45:
				return d.normalized()
			return ((t[i + 1] if i + 1 < t.size() else who.global_position) - global_position).normalized() * Vector3(1, 0, 1)
	return Vector3.ZERO

func _steer(who: Player = null) -> Vector3:
	# one of us is under the ground, where the map of paths knows nothing
	if who and (goal.y < -1.0 or global_position.y < -1.0) and Land.pond_at(goal).is_empty() and not world.clear_walk(global_position, goal):
		var f := _follow(who)
		if f != Vector3.ZERO:
			path.clear()
			return f
		if global_position.y > -1.0 and goal.y < -1.0:
			goal = who.mouth            # walk to where it went down
	var flat := Vector3(goal.x - global_position.x, 0, goal.z - global_position.z)
	# a brute this close doesn't bother with the door
	if type == "brute" and state == CHASE and flat.length() < 7.0:
		if world.town_wall_between(global_position + Vector3.UP * 1.2, goal + Vector3.UP * 1.2) >= 0:
			path.clear()
			return flat.normalized()
	if flat.length() < 7.0 and world.clear_walk(global_position, goal):
		path.clear()
		return flat.normalized()
	if repath <= 0.0:
		repath = 0.9 + randf() * 0.5 + (0.8 if flat.length() > 40.0 else 0.0)
		path = world.find_path(global_position, goal)
		path_i = 1 if path.size() > 1 else 0
	var here := Vector2(global_position.x, global_position.z)
	while path_i < path.size() and here.distance_to(path[path_i]) < 0.6:
		path_i += 1
	if path_i < path.size():
		var d := path[path_i] - here
		return Vector3(d.x, 0, d.y).normalized()
	return flat.normalized() if flat.length() > 0.5 else Vector3.ZERO

func die(from: Vector3) -> void:
	if dead:
		return
	dead = true
	collision_layer = 0
	collision_mask = 0
	var toward := (global_position - from).dot(-transform.basis.z) > 0.0
	body.fall(toward)
	Game.play_at(world, "groan2", global_position + Vector3.UP, -2.0, 35.0, 0.75)
	var t := create_tween()
	t.tween_interval(9.0)
	t.tween_property(body, "position:y", -0.6, 2.0)
	t.tween_callback(queue_free)
