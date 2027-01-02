class_name Beast
extends CharacterBody3D
## One animal. The host does its thinking; other PCs show where the host says it is.
## Ids are below zero, so a hit on one travels the same way as a hit on a zombie.

enum {IDLE, WALK, RUN, CROSS}          # CROSS: it has had enough of you
var world: Node
var wild: Node
var zid := 0
var kind := "roo"
var stats: Dictionary
var hp := 10.0
var state := IDLE
var body: BeastArt
var dead := false
var carved := false
var herd := 0                          # the id of the first one of its mob
var home := Vector3.ZERO               # its patch: a pond, a tree, or where it was born
var pond := []
# thinking
var target_id := 0
var goal := Vector3.ZERO
var has_goal := false
var cooldown := 0.0
var fright := 0.0                      # seconds of bolting left
var fear := Vector3.ZERO               # from where
var temper := 0.0                      # seconds of fighting left
var warned := 0.0
var calm := 0.0                        # seconds in which it takes no notice of people
var shove := Vector3.ZERO
var rush := Vector3.ZERO               # a pig doesn't turn once it is going
var _rush_t := 0.0
var _think_t := 0.0
var _rest := 0.0
var _stuck := 0.0
var _side := 0.0
var _last := Vector3.ZERO
var _swoop := 0.0
var _up := Vector3.UP
var _spot := Vector3.ZERO
# on other PCs
var net_pos := Vector3.ZERO
var net_yaw := 0.0
var shown_speed := 0.0

func setup(p_wild: Node, id: int, p_kind: String, pos: Vector3, p_herd: int) -> void:
	wild = p_wild
	world = wild.world
	zid = id
	kind = p_kind
	herd = p_herd
	stats = Data.BEASTS[kind]
	hp = stats.hp
	name = "B%d" % -id
	position = pos
	net_pos = pos
	home = pos
	_last = pos
	_spot = pos
	collision_layer = 4
	collision_mask = 0 if flies() else 1 | 8 | World.BARS | Ute.LAYER
	floor_max_angle = deg_to_rad(52)
	floor_snap_length = 0.35
	set_meta("zid", id)
	var s: Vector3 = stats.size
	# a ball to walk on, and a box as big as the animal to hit
	var low: float = 0.0 if s.y < 0.7 else s.y * 0.25
	var box := BoxShape3D.new()
	box.size = Vector3(s.x, s.y - low, s.z)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position.y = low + box.size.y / 2
	add_child(cs)
	if low > 0.0:
		var ball := SphereShape3D.new()
		ball.radius = s.x * 0.45
		cs = CollisionShape3D.new()
		cs.shape = ball
		cs.position.y = ball.radius
		add_child(cs)
	if kind == "croc":
		pond = Land.pond_at(pos, 12.0)
	body = BeastArt.create(kind, -id)
	add_child(body)
	rotation.y = fposmod(id * 2.4, TAU)
	net_yaw = rotation.y
	_think_t = fposmod(-id * 0.13, 0.4)
	_rest = randf_range(0.0, 6.0)

func flies() -> bool:
	return stats.mind == "swoop"

func eyes() -> float:
	return stats.size.y * 0.8

func is_head(at: Vector3) -> bool:
	var j: Node3D = body.joints.get("head", body.joints.get("neck", body.joints.get("s0")))
	return j != null and j.global_position.distance_to(at) < (0.34 if stats.size.y > 0.5 else 0.14)

func _physics_process(delta: float) -> void:
	if dead:
		return
	if world.is_host():
		_think(delta)
	else:
		var before := global_position
		global_position = global_position.lerp(net_pos, minf(1.0, delta * 10.0)) if global_position.distance_to(net_pos) < 9.0 else net_pos
		rotation.y = lerp_angle(rotation.y, net_yaw, minf(1.0, delta * 10.0))
		shown_speed = lerpf(shown_speed, before.distance_to(global_position) / delta, 0.2)

func _process(delta: float) -> void:
	if world.me == null or world.me.global_position.distance_to(global_position) > 200.0:
		return
	body.alarm = move_toward(body.alarm, 1.0 if state == CROSS and shown_speed < 2.5 else 0.0, delta * 3.0)
	body.graze = move_toward(body.graze, 1.0 if state == IDLE and fposmod(Time.get_ticks_msec() * 0.001 + zid * 3.7, 14.0) < 9.0 else 0.0, delta * 1.2)
	if stats.mind == "drop":
		body.air = 1.0 if state == RUN and not _grounded() else 0.0
	elif flies():
		body.air = move_toward(body.air, 1.0 if state == RUN else 0.0, delta * 4.0)
	if kind == "croc":
		body.sunk = 1.0 if world.water_depth(global_position) > 0.2 else 0.0
	body.animate(delta, shown_speed)
	# four-legged ones lean with the hill
	if not dead and not flies() and stats.size.z > stats.size.y * 0.95:
		var p := global_position
		var want := Vector3.UP
		if body.sunk < 0.5 and not Land.in_core(p.x, p.z) and p.distance_to(_spot) > 0.4:
			_spot = p
			_up = Land.normal(p.x, p.z)
		want = _up if body.sunk < 0.5 else Vector3.UP
		var flat := (Basis(Vector3.UP, rotation.y).inverse() * want).normalized()
		body.rotation.x = lerpf(body.rotation.x, asin(clampf(flat.z, -0.6, 0.6)), minf(1.0, delta * 6.0))
		body.rotation.z = lerpf(body.rotation.z, -asin(clampf(flat.x, -0.6, 0.6)), minf(1.0, delta * 6.0))

func _grounded() -> bool:
	return global_position.y < maxf(0.0, Land.height(global_position.x, global_position.z)) + 0.5

# === thinking (host) ======================================================

func scare(from: Vector3, secs := 6.0) -> void:
	if dead or stats.mind in ["croc", "spider", "swoop", "drop"]:
		return
	fright = maxf(fright, secs)
	fear = from

func provoke(who: int, from: Vector3) -> void:
	match stats.mind:
		"graze":
			wild.startle(self, from)
		"boxer", "charge", "croc", "snake", "drop", "spider":
			target_id = who
			temper = 14.0
			warned = 9.0
			if hp < stats.hp * 0.25 and stats.mind != "croc":
				temper = 0.0
				scare(from, 12.0)
		"pack":
			if hp < stats.hp * 0.5 or wild.mob(herd).size() < 2:
				temper = 0.0
				scare(from, 14.0)
			else:
				for b in wild.mob(herd):
					b.target_id = who
					b.temper = 16.0
		"swoop":
			fright = 30.0

func _think(delta: float) -> void:
	cooldown -= delta
	temper -= delta
	fright -= delta
	_think_t -= delta
	_rest -= delta
	calm -= delta
	if flies():
		_fly(delta)
		return
	if stats.mind == "drop" and state == IDLE and temper <= 0.0:
		_lurk()
		return
	if _think_t <= 0.0:
		_think_t = 0.25 + randf() * 0.1
		_look()
	var t = world.target_info(target_id) if target_id else null
	var want := Vector3.ZERO
	var speed := 0.0
	if t and temper > 0.0 and fright <= 0.0:
		var to: Vector3 = t.pos - global_position
		var flat := Vector3(to.x, 0, to.z)
		state = CROSS
		if flat.length() < stats.reach and absf(to.y) < 2.0:
			_face(flat, delta * 2.0)
			if cooldown <= 0.0 and _clear(t.pos):
				_strike(target_id)
		elif stats.mind == "charge" and _rush_t > 0.0:
			_rush_t -= delta
			want = rush
			speed = stats.speed
			if _rush_t <= 0.0 or is_on_wall():
				_rush_t = 0.0
				cooldown = maxf(cooldown, 0.9)
		elif stats.mind == "charge":
			_face(flat, delta * 1.3)
			if cooldown <= 0.0:
				rush = flat.normalized()
				_rush_t = clampf(flat.length() / stats.speed + 0.5, 0.7, 2.2)
				wild.say(self, 1.0)
		elif stats.mind == "pack" and cooldown > 0.0 and flat.length() < 7.0:
			# circle, just out of reach, until it is its turn
			var round_ := flat.normalized().cross(Vector3.UP) * (1.0 if zid % 2 else -1.0)
			want = (round_ + flat.normalized() * clampf((flat.length() - 5.0) * 0.5, -1.0, 1.0)).normalized()
			speed = stats.speed * 0.55
		elif stats.mind == "snake":
			_face(flat, delta * 2.0)            # it holds its ground; it doesn't chase
		else:
			want = flat.normalized()
			speed = stats.speed * (1.0 if stats.mind != "spider" else 0.6)
	elif fright > 0.0:
		state = RUN
		var away := global_position - fear
		away.y = 0.0
		want = away.normalized().rotated(Vector3.UP, sin(zid * 1.7) * 0.35)
		speed = stats.speed * (0.92 + 0.02 * (absi(zid) % 7))
	elif has_goal:
		var to := Vector3(goal.x - global_position.x, 0, goal.z - global_position.z)
		state = WALK
		want = to.normalized()
		speed = stats.walk * (1.0 if kind != "croc" else 2.0)
		if to.length() < 0.8:
			has_goal = false
			_rest = randf_range(3.0, 14.0)
	else:
		state = IDLE
		if stats.mind == "snake" and warned > 0.0:
			state = CROSS
	if speed > 0.0:
		want = _round(want, speed, delta)
		_face(want, delta * (1.0 if speed < 3.0 else 1.4))
	shove = shove.lerp(Vector3.ZERO, minf(1.0, delta * 6.0))
	var v: Vector3 = want * speed * (1.0 - 0.3 * world.water_depth(global_position) * float(stats.mind != "croc")) + shove
	velocity.x = lerpf(velocity.x, v.x, minf(1.0, delta * 7.0))
	velocity.z = lerpf(velocity.z, v.z, minf(1.0, delta * 7.0))
	velocity.y = velocity.y - 18.0 * delta if not is_on_floor() else -1.0
	var wet: float = Nature.WATER_Y - 0.34
	if stats.mind == "croc" and world.water_depth(global_position) > 0.25 and global_position.y < wet + 0.05:
		velocity.y = (wet - global_position.y) * 4.0          # it floats, just its eyes and back showing
	if speed == 0.0 and is_on_floor() and shove.length() < 0.1 and Vector2(velocity.x, velocity.z).length() < 0.05:
		shown_speed = 0.0
		return                         # lying about costs nothing
	move_and_slide()
	shown_speed = Vector2(velocity.x, velocity.z).length()
	if global_position.y < Dig.Y0 and Land.in_core(global_position.x, global_position.z) or global_position.y < Land.height(global_position.x, global_position.z) - 3.0:
		global_position.y = Land.height(global_position.x, global_position.z) + 0.3

## Round whatever is in the way: try one side for a while, then the other.
func _round(want: Vector3, speed: float, delta: float) -> Vector3:
	var moved := global_position.distance_to(_last)
	_last = global_position
	_stuck = _stuck + delta if moved < speed * delta * 0.3 else maxf(0.0, _stuck - delta)
	if _stuck > 0.3:
		_stuck = 0.0
		_side = (1.35 if randf() < 0.5 else -1.35) if absf(_side) < 0.5 else -_side
		if state == WALK and randf() < 0.3:
			has_goal = false
	_side = move_toward(_side, 0.0, delta * 1.1)
	return want.rotated(Vector3.UP, _side)

func _face(d: Vector3, delta: float) -> void:
	if Vector2(d.x, d.z).length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(1.0, delta * 6.0))

func _clear(p: Vector3) -> bool:
	return world._ray(global_position + Vector3.UP * minf(0.9, eyes() + 0.2), p + Vector3.UP * minf(1.0, eyes() + 0.3), 1 | 8 | World.BARS).is_empty()

func _strike(who: int) -> void:
	cooldown = stats.rate
	wild.strike(self, who)
	if stats.mind in ["snake", "spider"]:       # one bite is the point made
		temper = 0.0
		fright = 5.0
		fear = world.players[who].global_position if world.players.has(who) else global_position
	elif stats.mind == "charge":
		_rush_t = 0.45                          # carries on past
	elif stats.mind == "pack":
		cooldown = randf_range(1.6, 3.0)

func _look() -> void:
	var who: int = world.nearest_player(global_position, 45.0) if calm <= 0.0 else 0
	var p: Player = world.players.get(who)
	var d := 999.0
	var loud := false
	if p:
		d = p.global_position.distance_to(global_position)
		loud = p.seat >= 0
	match stats.mind:
		"graze":
			var shy: float = stats.shy * (0.55 if p and p.crouching else 1.0) * (2.0 if loud else 1.0)
			if d < shy and fright <= 1.0 and _clear(p.global_position):
				wild.startle(self, p.global_position)
			if stats.dmg > 0.0 and d < stats.reach and cooldown <= 0.0 and not loud:
				_strike(who)                    # cornered
		"boxer", "charge":
			if temper <= 0.0 and fright <= 0.0 and d < stats.near and not loud and _clear(p.global_position):
				state = CROSS
				has_goal = false
				if warned <= 0.0:
					wild.say(self, 1.0)
				warned += 0.3
				_face(p.global_position - global_position, 0.4)
				if warned > stats.warn or d < stats.near * 0.4:
					target_id = who
					temper = 11.0
			elif d > stats.near * 1.5:
				warned = maxf(0.0, warned - 0.2)
			if d > 34.0:
				temper = 0.0
			if loud and d < 14.0 and temper <= 0.0:
				scare(p.global_position, 4.0)
		"pack":
			var bold: bool = Data.is_night(world.clock) or wild.mob(herd).size() >= 4
			if loud and d < 25.0:
				scare(p.global_position, 5.0)
			elif bold and d < stats.near and temper <= 0.0 and fright <= 0.0:
				if randf() < 0.3:
					wild.say(self, 1.0)
				for b in wild.mob(herd):
					b.target_id = who
					b.temper = 12.0
			elif not bold and temper <= 0.0 and d < 12.0:
				scare(p.global_position, 4.0)
			if d > 42.0:
				temper = 0.0
		"snake":
			if loud and d < 7.0:
				scare(p.global_position, 4.0)
			elif d < stats.near and fright <= 0.0 and absf(p.global_position.y - global_position.y) < 1.5:
				has_goal = false
				if warned <= 0.0:
					wild.say(self, 1.0)
				warned = 2.0
				if d < stats.reach + 0.4:
					target_id = who
					temper = 2.5
			else:
				warned = maxf(0.0, warned - 0.3)
		"spider":
			if d < stats.near and not loud and fright <= 0.0 and absf(p.global_position.y - global_position.y) < 0.8:
				target_id = who
				temper = 1.5
		"croc":
			if pond.is_empty():
				return
			var mid := Vector3(pond[0].x, 0, pond[0].y)
			var out := Vector2(global_position.x - mid.x, global_position.z - mid.z).length()
			if p and not loud and temper <= 0.0 and d < stats.near and Vector2(p.global_position.x - mid.x, p.global_position.z - mid.z).length() < pond[1] + 4.0:
				target_id = who
				temper = 6.0
				wild.say(self, 1.0)
			elif p and not loud and temper <= 0.0 and d < 34.0 and Vector2(p.global_position.x - mid.x, p.global_position.z - mid.z).length() < pond[1] + 3.0:
				# it has seen you: a slow, quiet drift to the nearest bit of bank
				goal = mid + ((p.global_position - mid) * Vector3(1, 0, 1)).limit_length(pond[1] * 0.72)
				has_goal = goal.distance_to(global_position) > 1.5
				_rest = 3.0
			if out > pond[1] + 6.0 or temper <= 0.0 and out > pond[1] * 0.85:
				temper = 0.0
				goal = mid + (global_position - mid).normalized() * pond[1] * 0.5 * Vector3(1, 0, 1)
				has_goal = true
	if not has_goal and _rest <= 0.0 and temper <= 0.0 and fright <= 0.0 and state != CROSS:
		_wander()

func _wander() -> void:
	_rest = randf_range(4.0, 12.0)
	if stats.mind == "croc":
		var a := randf() * TAU
		goal = Vector3(pond[0].x, 0, pond[0].y) + Vector3(cos(a), 0, sin(a)) * pond[1] * randf_range(0.3, 0.75) if pond else global_position
		has_goal = true
		return
	var lead: Beast = wild.beasts.get(herd)
	var mid: Vector3 = lead.goal if lead and lead != self and lead.has_goal else (lead.global_position if lead and lead != self else global_position)
	var far: float = 9.0 if lead and lead != self else 22.0
	if stats.size.y < 0.5:
		far = 6.0
	for i in 6:
		var p := mid + Vector3(randf_range(-far, far), 0, randf_range(-far, far))
		if world.walkable(p):
			goal = p
			has_goal = true
			return

## Up in its tree after dark, waiting.
func _lurk() -> void:
	shown_speed = 0.0
	var who: int = world.nearest_player(global_position, 14.0)
	var p: Player = world.players.get(who)
	if p == null or p.seat >= 0:
		return
	var d := Vector2(p.global_position.x - home.x, p.global_position.z - home.z).length()
	if d < stats.near:
		target_id = who
		temper = 15.0
		state = RUN
		wild.say(self, 1.0)
		shove = (p.global_position - global_position) * Vector3(1, 0, 1) * 1.6

## Magpies have a tree and a grudge.
func _fly(delta: float) -> void:
	var who: int = world.nearest_player(home, stats.near)
	var p: Player = world.players.get(who)
	var before := global_position
	if p and (world.under_roof(p.global_position) or p.seat in [0, 1] and not p.vehicle().spec.has("open")):
		p = null
	if fright > 0.0:
		state = RUN
		global_position += (Vector3(sin(zid), 0.35, cos(zid)) * stats.speed) * delta
		_face(Vector3(sin(zid), 0, cos(zid)), delta)
		if fright < 24.0:
			wild.gone_for_good(self)
		return
	if p and _swoop <= 0.0 and cooldown <= 0.0:
		_swoop = 2.6
		target_id = p.peer
		fear = global_position
		wild.say(self, 1.0)
	if _swoop > 0.0:
		state = RUN
		_swoop -= delta
		var q: Player = world.players.get(target_id)
		if q == null:
			_swoop = 0.0
			return
		var head := q.global_position + Vector3.UP * 1.75
		if _swoop > 1.1:
			var to := head - global_position
			global_position += to.normalized() * minf(to.length(), stats.speed * delta)
			_face(to, delta * 3.0)
			if to.length() < stats.reach and cooldown <= 0.0:
				_strike(target_id)
				_swoop = 1.1
		else:
			var f := -global_basis.z
			global_position += (f * 0.75 + Vector3.UP * 0.65) * stats.speed * delta
		cooldown = maxf(cooldown, 0.0)
	else:
		var to := home - global_position
		if to.length() > 0.4:
			state = RUN
			global_position += to.normalized() * minf(to.length(), stats.speed * 0.6 * delta)
			_face(to, delta)
			if to.length() < 1.5 and cooldown <= 0.0:
				cooldown = 2.5
		else:
			state = IDLE
			global_position = home
	shown_speed = before.distance_to(global_position) / maxf(delta, 0.001)

func die(_from: Vector3) -> void:
	if dead:
		return
	dead = true
	body.night(false)
	collision_layer = 16 if stats.gives else 0
	collision_mask = 0
	remove_meta("zid")
	set_meta("carcass", zid)
	if flies() or global_position.y > maxf(0.0, Land.height(global_position.x, global_position.z)) + 0.6 and kind == "dropbear":
		var t := create_tween()
		t.tween_property(self, "global_position:y", maxf(0.0, Land.height(global_position.x, global_position.z)), 0.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	body.dead = true
