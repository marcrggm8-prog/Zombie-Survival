class_name World
extends Node3D
## The running game. The host owns zombies, buildings, loot and the clock.
## Players ask the host with req_* calls; the host tells everyone the result.

const MAX_ZOMBIES := 42

var backdrop := false            # true = just scenery behind the main menu
var options := {"death": "respawn", "needs": "light"}
var town: TownMap
var hud: Hud
var me: Player
var players := {}                # peer id -> Player
var ready_peers := []            # clients that have finished loading (host only)
var pieces := {}                 # slot id -> Piece
var zombies := {}                # id -> Zombie
var containers := []             # {node, mesh, spec, open}
var harvest := []                # {node, mesh, spec, hits}
var bags := {}                   # id -> {node, items}
var clock := 8.0
var day := 1
var nav := AStarGrid2D.new()
var _nav_touched := []
var _next_zid := 1
var _next_bag := 1
var _send_p := 0.0
var _send_z := 0.0
var _send_t := 0.0
var _spawn_t := 3.0
var _horde_left := 0
var _horde_t := 0.0
var _sky_t := 0.0
var _was_night := false
var _warned := false
var _over_dead := 0.0
var weather: SkyRig
var debris: Debris
var ambience: AudioStreamPlayer
var ambience_night: AudioStreamPlayer
var done_goals := {}

func is_host() -> bool:
	return multiplayer.is_server()

func _ready() -> void:
	_make_sky()
	Humanoid.prepare()                  # build every look now, not when the first one walks up
	town = TownMap.new()
	add_child(town)
	town.build()
	debris = Debris.new()
	add_child(debris)
	_make_props()
	if backdrop:
		_update_sky()
		return
	_make_nav()
	ambience = AudioStreamPlayer.new()
	ambience_night = AudioStreamPlayer.new()
	for a in [[ambience, "day"], [ambience_night, "night"]]:
		var st := (Game.stream(a[1]) as AudioStreamWAV).duplicate() as AudioStreamWAV
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_end = int(st.get_length() * st.mix_rate)
		a[0].stream = st
		a[0].volume_db = -60.0
		add_child(a[0])
		a[0].play()
	hud = Hud.new()
	hud.world = self
	add_child(hud)
	multiplayer.peer_disconnected.connect(_peer_left)
	if is_host():
		options = Game.options.duplicate()
		_add_player(1, Game.player_name)
		_update_sky()
		_spawn_roamers(7)
		hud.toast("Day 1. Gather wood, search houses, and be ready by dark.", 7.0)
	else:
		_update_sky()
		rpc_id(1, "hello", Game.player_name)

# === sending ============================================================

## Host: run a function on every PC, this one included.
func _all(method: String, args := []) -> void:
	callv(method, args)
	for id in ready_peers:
		callv("rpc_id", [id, method] + args)

func _from() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()

@rpc("any_peer", "reliable")
func hello(p_name: String) -> void:
	if not is_host():
		return
	var id := _from()
	p_name = p_name.strip_edges().left(16)
	if p_name == "":
		p_name = "Survivor"
	var plist := {}
	for k in players:
		plist[k] = players[k].pname
	var plist2 := []
	for p in pieces.values():
		plist2.append([p.kind, p.gx, p.level, p.gz, p.rot, p.metal, p.is_open, p.hp])
	var open := []
	for i in containers.size():
		if containers[i].open:
			open.append(i)
	var hits := {}
	for i in harvest.size():
		if harvest[i].hits > 0:
			hits[i] = harvest[i].hits
	var bl := {}
	for b in bags:
		bl[b] = [bags[b].node.position, bags[b].items]
	var zl := []
	for z in zombies.values():
		zl.append([z.zid, z.type, z.global_position, z.horde])
	var hurt := {}
	for w in town.walls:
		if w.hp < TownWall.HP or (w.type == "window" and not w.glass):
			hurt[w.wid] = [w.hp, w.glass]
	rpc_id(id, "snapshot", options, day, clock, plist, plist2, open, hits, bl, zl, hurt)
	ready_peers.append(id)
	_all("add_player", [id, p_name])

@rpc("authority", "reliable")
func snapshot(p_options: Dictionary, p_day: int, p_clock: float, plist: Dictionary, plist2: Array, open: Array, hits: Dictionary, bl: Dictionary, zl: Array, hurt: Dictionary) -> void:
	options = p_options
	day = p_day
	clock = p_clock
	_was_night = Data.is_night(clock)
	for id in plist:
		_add_player(id, plist[id])
	for p in plist2:
		add_piece(p[0], p[1], p[2], p[3], p[4], p[5], true)
		var pc: Piece = pieces[Piece.slot_id(p[0], p[1], p[2], p[3], p[4])]
		pc.hp = p[7]
		pc.set_open(p[6], true)
	for i in open:
		set_container(i, true)
	for i in hits:
		set_harvest(i, hits[i], Vector3.ZERO)
	for b in bl:
		add_bag(b, bl[b][0], bl[b][1])
	for i in hurt:
		wall_state(i, hurt[i][0], hurt[i][1], Vector3.INF)
	for z in zl:
		z_spawn(z[0], z[1], z[2], z[3])
	_update_sky()

@rpc("authority", "reliable")
func add_player(id: int, p_name: String) -> void:
	_add_player(id, p_name)
	if id != multiplayer.get_unique_id():
		hud.toast("%s joined" % p_name)

func _add_player(id: int, p_name: String) -> void:
	if players.has(id):
		return
	var p := Player.new()
	var mine := id == multiplayer.get_unique_id()
	p.position = town.spawn_point + Vector3((players.size() % 2) * 1.5, 0, players.size() * 0.8)
	add_child(p)
	p.setup(self, id, p_name, mine, players.size())
	p.net_pos = p.position
	p.look.x = PI if mine else 0.0      # start facing your block
	players[id] = p
	if mine:
		me = p
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _peer_left(id: int) -> void:
	ready_peers.erase(id)
	if players.has(id):
		hud.toast("%s left" % players[id].pname)
		players[id].queue_free()
		players.erase(id)

@rpc("any_peer", "unreliable_ordered")
func my_state(pos: Vector3, look: Vector2, wpn: int, f: int, hp: float) -> void:
	var id := _from()
	if is_host() and players.has(id) and id != 1 and pos.is_finite():
		players[id].apply_net(pos, look, clampi(wpn, 0, 3), f, hp)

@rpc("authority", "unreliable_ordered")
func all_states(list: Array) -> void:
	for s in list:
		if players.has(s[0]) and s[0] != multiplayer.get_unique_id():
			players[s[0]].apply_net(s[1], s[2], s[3], s[4], s[5])

func _state_of(p: Player) -> Array:
	return [p.global_position if p.mine else p.net_pos, p.look if p.mine else p.net_look, Data.WEAPONS.find(p.weapon), p.flags(), p.hp]

# === main loop ==========================================================

func _physics_process(delta: float) -> void:
	if backdrop:
		return
	clock += delta * (Data.HOUR_NIGHT if Data.is_night(clock) else Data.HOUR_DAY)
	if clock >= 24.0:
		clock -= 24.0
	var night := Data.is_night(clock)
	for g in [players, zombies]:
		for b in g.values():
			_wade(b)
	if is_host():
		_host_tick(delta, night)
	elif me:
		_send_p += delta
		if _send_p > 0.05:
			_send_p = 0.0
			callv("rpc_id", [1, "my_state"] + _state_of(me))
	_was_night = night

## The ground is one endless flat floor. Inside the dam it is switched off for
## whoever is in there, so they stand on the muddy bowl below instead.
func _wade(b: CharacterBody3D) -> void:
	var into := Nature.in_dam(b.global_position)
	if into != b.get_meta("in_dam", false):
		b.set_meta("in_dam", into)
		if into:
			b.add_collision_exception_with(town.ground_body)
		else:
			b.remove_collision_exception_with(town.ground_body)
			b.global_position.y = maxf(b.global_position.y, 0.0)

## 0 on dry land, 1 up to the waist.
func water_depth(pos: Vector3) -> float:
	return clampf((Nature.WATER_Y - pos.y) / 0.9, 0.0, 1.0) if Nature.in_dam(pos) else 0.0

func _process(delta: float) -> void:
	if me:
		RenderingServer.global_shader_parameter_set("gfx_player", me.global_position)
	_sky_t += delta
	if _sky_t > 0.1 and not backdrop:
		_sky_t = 0.0
		_update_sky()
		var n := 1.0 if Data.is_night(clock) else 0.0
		ambience.volume_db = lerpf(ambience.volume_db, lerpf(-9.0, -45.0, n), 0.04)
		ambience_night.volume_db = lerpf(ambience_night.volume_db, lerpf(-45.0, -7.0, n), 0.04)

func _host_tick(delta: float, night: bool) -> void:
	if night and not _was_night:
		if Data.is_horde_night(day):
			_horde_left = mini(34, 8 + 4 * players.size() + 3 * day)
			_horde_t = 4.0
			_all("announce", ["THE HORDE IS COMING", "Get inside and hold on until 6:00", "siren"])
		else:
			_all("announce", ["Night falls", "More of them wander in the dark", ""])
	elif not night and _was_night:
		day += 1
		_horde_left = 0
		_all("new_day", [day])
	if not night and clock > 17.5 and clock < 18.0 and Data.is_horde_night(day):
		if not _warned:
			_warned = true
			_all("announce", ["Horde tonight", "Sunset is at 20:00", ""])
	else:
		_warned = false
	_send_t += delta
	if _send_t > 2.0:
		_send_t = 0.0
		for id in ready_peers:
			rpc_id(id, "set_time", day, clock)
	_send_p += delta
	if _send_p > 0.05 and ready_peers:
		_send_p = 0.0
		var list := []
		for id in players:
			list.append([id] + _state_of(players[id]))
		for id in ready_peers:
			rpc_id(id, "all_states", list)
	_send_z += delta
	if _send_z > 0.083 and ready_peers:
		_send_z = 0.0
		_send_zombies()
	# spawning
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = 3.0
		_tidy_zombies()
		var roam := 0
		for z in zombies.values():
			roam += 0 if z.horde else 1
		var want := (13 if night else 8) + 2 * (players.size() - 1) + mini(day, 5)
		if roam < want and _horde_left == 0:
			_spawn_roamers(1)
	if _horde_left > 0:
		_horde_t -= delta
		if _horde_t <= 0.0 and zombies.size() < MAX_ZOMBIES:
			_horde_t = randf_range(0.8, 2.2)
			_horde_left -= 1
			spawn_zombie(_roll_type(true), _spawn_spot(42.0, 60.0), true)

func _send_zombies() -> void:
	var buf := PackedFloat32Array()
	for z in zombies.values():
		var p: Vector3 = z.global_position
		buf.append_array([z.zid, p.x, p.y, p.z, z.rotation.y, z.state])
		if buf.size() >= 240:
			for id in ready_peers:
				rpc_id(id, "z_states", buf)
			buf = PackedFloat32Array()
	if buf:
		for id in ready_peers:
			rpc_id(id, "z_states", buf)

@rpc("authority", "unreliable")
func z_states(b: PackedFloat32Array) -> void:
	for i in range(0, b.size() - 5, 6):
		var z: Zombie = zombies.get(int(b[i]))
		if z:
			z.net_pos = Vector3(b[i + 1], b[i + 2], b[i + 3])
			z.net_yaw = b[i + 4]
			z.state = int(b[i + 5])

@rpc("authority", "reliable")
func set_time(p_day: int, p_clock: float) -> void:
	day = p_day
	clock = p_clock

@rpc("authority", "reliable")
func announce(title: String, sub: String, sound: String) -> void:
	hud.banner(title, sub)
	if sound != "":
		Game.play(sound, -6.0, 1.0)

@rpc("authority", "reliable")
func new_day(d: int) -> void:
	day = d
	hud.banner("Day %d" % d, "You made it through the night. Houses have been restocked.")
	if me and not me.dead:
		progress("night")
	for i in containers.size():
		set_container(i, false)
	for i in harvest.size():
		if harvest[i].hits > 0:
			set_harvest(i, 0, Vector3.ZERO)

# === zombies (host) =====================================================

func _roll_type(is_horde: bool) -> String:
	var r := randf()
	var night := Data.is_night(clock)
	var brute := 0.07 + 0.02 * day if is_horde else (0.05 if night else 0.02)
	var scream := 0.07 if night else 0.0
	var run := minf(0.45, 0.16 + 0.05 * day) if night else 0.12
	if r < brute:
		return "brute"
	if r < brute + scream:
		return "screamer"
	if r < brute + scream + run:
		return "runner"
	return "walker"

func _spawn_spot(near: float, far: float) -> Vector3:
	var who: Array = players.values()
	var c: Vector3 = who[randi() % who.size()].global_position if who else Vector3.ZERO
	for i in 30:
		var a := randf() * TAU
		var p := c + Vector3(cos(a), 0, sin(a)) * randf_range(near, far)
		if absf(p.x) > 97 or absf(p.z) > 97 or nav.is_point_solid(_nav_id(p)):
			continue
		var ok := true
		for q in who:
			if q.global_position.distance_to(p) < near * 0.9:
				ok = false
		if ok:
			return p + Vector3.UP * 0.1
	return Vector3(90 if c.x < 0 else -90, 0.1, 2)

func _spawn_roamers(n: int) -> void:
	for i in n:
		spawn_zombie(_roll_type(false), _spawn_spot(32.0, 75.0), false)

func spawn_zombie(type: String, pos: Vector3, is_horde: bool) -> Zombie:
	var id := _next_zid
	_next_zid += 1
	_all("z_spawn", [id, type, pos, is_horde])
	return zombies[id]

@rpc("authority", "reliable")
func z_spawn(id: int, type: String, pos: Vector3, is_horde: bool) -> void:
	if zombies.has(id):
		return
	var z := Zombie.new()
	z.setup(self, id, type, pos, is_horde)
	zombies[id] = z
	add_child(z)

func _tidy_zombies() -> void:
	for id in zombies.keys():
		var z: Zombie = zombies[id]
		if not z.horde and nearest_dist(z.global_position) > 95.0:
			_all("z_gone", [id])
		elif z.horde and not Data.is_night(clock):
			z.horde = false        # the horde loses its focus at sunrise

@rpc("authority", "reliable")
func z_gone(id: int) -> void:
	if zombies.has(id):
		zombies[id].queue_free()
		zombies.erase(id)

func zombie_swing(z: Zombie) -> void:
	_all("z_swing", [z.zid])

@rpc("authority", "unreliable")
func z_swing(id: int) -> void:
	if zombies.has(id):
		zombies[id].body.swing()
		Game.play_at(self, "swing", zombies[id].global_position + Vector3.UP * 1.4, -8.0, 18.0, 0.7)

func scream(z: Zombie) -> void:
	_all("z_scream", [z.zid])
	for o in zombies.values():
		if o != z and o.target_id == 0 and o.global_position.distance_to(z.global_position) < 55.0:
			o.wander_to(z.goal)

@rpc("authority", "reliable")
func z_scream(id: int) -> void:
	if zombies.has(id):
		Game.play_at(self, "scream", zombies[id].global_position + Vector3.UP * 1.6, 2.0, 80.0)

func spike_hit(z: Zombie, pid: String) -> void:
	_hit_zombie(z, 24.0, z.global_position + Vector3.UP * 0.4, "spikes", z.global_position + z.transform.basis.z)
	damage_piece(pid, 5.0)

@rpc("any_peer", "call_local", "reliable")
func req_hit(id: int, dmg: float, pos: Vector3, wpn: String) -> void:
	if not is_host() or not zombies.has(id) or not players.has(_from()):
		return
	var who := _from()
	var from: Vector3 = players[who].global_position
	dmg = clampf(dmg, 0.0, 400.0)
	var z: Zombie = zombies[id]
	z.target_id = who
	_hit_zombie(z, dmg, pos, wpn, from)
	if wpn == "zapper":
		# lightning jumps to the closest few
		var left: int = Data.WEAPON.zapper.chain
		var arcs := PackedVector3Array()
		var near: Array = zombies.values().filter(func(o): return o != z and o.global_position.distance_to(z.global_position) < 6.0)
		near.sort_custom(func(a, b): return a.global_position.distance_squared_to(z.global_position) < b.global_position.distance_squared_to(z.global_position))
		for o in near:
			if left <= 0:
				break
			left -= 1
			arcs.append(pos)
			arcs.append(o.global_position + Vector3.UP * 1.2)
			_hit_zombie(o, dmg * 0.6, o.global_position + Vector3.UP * 1.2, wpn, from)
		if arcs:
			_all("fx_arcs", [arcs])

func _hit_zombie(z: Zombie, dmg: float, pos: Vector3, wpn: String, from: Vector3) -> void:
	if z.dead:
		return
	z.hp -= dmg
	var push := (z.global_position - from)
	push.y = 0
	var weight := 0.25 if z.type == "brute" else 1.0
	z.shove += push.normalized() * weight * clampf(dmg / 18.0, 0.8, 5.5)
	_all("z_hurt", [pos, wpn])
	if z.hp <= 0.0:
		_all("z_die", [z.zid, from])

@rpc("authority", "unreliable")
func z_hurt(pos: Vector3, wpn: String) -> void:
	Game.play_at(self, "flesh", pos, -5.0, 25.0)
	if wpn == "zapper":
		burst(pos, Color("8fefff"), 10, 3.5, true)
	elif Game.show_blood:
		burst(pos, Color("6e1f1c"), 7, 2.0)
	else:
		burst(pos, Color("8b8a7a"), 7, 2.0)

@rpc("authority", "reliable")
func z_die(id: int, from: Vector3) -> void:
	if zombies.has(id):
		zombies[id].die(from)
		zombies.erase(id)

@rpc("any_peer", "call_local", "unreliable")
func req_noise(pos: Vector3, radius: float) -> void:
	if not is_host():
		return
	for z in zombies.values():
		if z.target_id == 0 and z.global_position.distance_to(pos) < minf(radius, 80.0):
			z.wander_to(pos + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))

func target_info(id: int):
	var p: Player = players.get(id)
	if p == null or not p.alive():
		return null
	return {"pos": p.global_position}

func nearest_player(pos: Vector3, reach: float) -> int:
	var best := 0
	for id in players:
		var p: Player = players[id]
		var d := p.global_position.distance_to(pos)
		if p.alive() and d < reach:
			reach = d
			best = id
	return best

func nearest_dist(pos: Vector3) -> float:
	var best := 9999.0
	for p in players.values():
		best = minf(best, p.global_position.distance_to(pos))
	return best

func pick_target(z: Zombie) -> int:
	var best := 0
	var best_d := 9999.0
	for id in players:
		var p: Player = players[id]
		if not p.alive():
			continue
		var d := p.global_position.distance_to(z.global_position)
		var see: float = z.stats.sight
		if Data.is_night(clock):
			see *= 0.75
			if p.torch_on:
				see += 9.0
		if p.crouching:
			see *= 0.5
		if id == z.target_id:
			see = 42.0           # once it has seen you it keeps coming
		elif not (d < 4.0 or (d < see and clear_line(z.global_position + Vector3.UP * 1.6, p.eye()))):
			continue
		if d < see and d < best_d:
			best_d = d
			best = id
	return best

func hurt_player(id: int, dmg: float, from: Vector3) -> void:
	if players.has(id):
		rpc_id(id, "take_hit", dmg, from)

@rpc("authority", "call_local", "reliable")
func take_hit(dmg: float, from: Vector3) -> void:
	if me:
		me.hurt(dmg, from)

# === rays ===============================================================

func _ray(a: Vector3, b: Vector3, mask: int, skip: Array[RID] = []) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, mask, skip))

func clear_line(a: Vector3, b: Vector3) -> bool:
	return _ray(a, b, 1 | 8).is_empty()

func piece_between(a: Vector3, b: Vector3) -> String:
	var h := _ray(a, b, 8)
	return h.collider.get_meta("pid") if h else ""

func clear_walk(a: Vector3, b: Vector3) -> bool:
	var side := (b - a).cross(Vector3.UP).normalized() * 0.36
	for s in [side, -side]:
		if not clear_line(a + s + Vector3.UP * 0.5, b + s + Vector3.UP * 0.5):
			return false
	return true

func shoot_ray(from: Vector3, dir: Vector3, reach: float, who: Player) -> Dictionary:
	var h := _ray(from, from + dir * reach, 1 | 4 | 8, [who.get_rid()])
	var out := {"pos": h.position if h else from + dir * reach}
	# glass on the way breaks but doesn't stop anything
	var g := _ray(from, out.pos, 64)
	if g:
		out.glass = g.collider.get_meta("wid")
		out.glass_pos = g.position
	if h.is_empty():
		return out
	out.solid = true
	var c: Object = h.collider
	if c.has_meta("wid"):
		out.wid = c.get_meta("wid")
	if c.has_meta("zid"):
		var z := c as Zombie
		out.zid = z.zid
		out.head = h.position.y - z.global_position.y > 1.5 * z.stats.scale
	elif c.has_meta("hid"):
		out.hid = c.get_meta("hid")
	return out

func look_ray(from: Vector3, dir: Vector3, who: Player) -> Dictionary:
	var reach := 7.0 if who.build_mode else 3.0
	var h := _ray(from, from + dir * reach, 1 | 2 | 8 | 16, [who.get_rid()])
	if h.is_empty():
		return {}
	var c: Object = h.collider
	if c.has_meta("pid"):
		var p := c as Piece
		var out := {"pid": p.pid, "text": ""}
		if who.build_mode:
			var fix := "G repair (%s)" % Data.cost_text(Data.REPAIR_COST) if p.hp < p.max_hp - 1 else ("G upgrade to metal (%s)" % Data.cost_text(Data.METAL_COST) if p.can_metal() else "")
			out.text = "%s  %d/%d    X take apart    %s" % [Data.PIECES[p.kind].name, p.hp, p.max_hp, fix]
		elif p.kind == "door":
			out.merge({"act": "door", "id": p.pid, "text": "E  %s door" % ("Close" if p.is_open else "Open")}, true)
		elif p.kind == "bedroll":
			out.merge({"act": "bed", "id": p.pid, "text": "E  Respawn here" if who.bed != p.pid else "This is your respawn point"}, true)
		elif p.kind == "workbench" or p.kind == "campfire":
			out.text = "Tab  Craft here"
		return out
	if who.build_mode and h.position.distance_to(from) > 3.0:
		return {}
	if c.has_meta("cid"):
		var i: int = c.get_meta("cid")
		if containers[i].open:
			return {"text": "Empty. Restocked tomorrow"}
		return {"act": "loot", "id": i, "hold": 0.8, "text": "Hold E  Search %s" % containers[i].spec.look}
	if c.has_meta("hid"):
		var t: String = harvest[c.get_meta("hid")].spec.kind
		return {"text": "Hit with the hatchet (1) for %s" % ("wood" if t == "tree" else "scrap metal")}
	if c.has_meta("bag"):
		return {"act": "bag", "id": c.get_meta("bag"), "text": "E  Pick up bag"}
	if c.has_meta("peer"):
		var p := c as Player
		if p.downed:
			return {"act": "revive", "id": p.peer, "hold": 2.5, "text": "Hold E  Help %s up" % p.pname}
	return {}

func interact(info: Dictionary) -> void:
	match info.act:
		"loot": rpc_id(1, "req_loot", info.id)
		"door": rpc_id(1, "req_door", info.id)
		"bag": rpc_id(1, "req_take_bag", info.id)
		"revive": rpc_id(1, "req_revive", info.id)
		"bed":
			me.bed = info.id
			Game.play("cloth", -4.0)
			hud.toast("You will wake up here if you die")

# === breakable town buildings ===========================================

@rpc("any_peer", "call_local", "reliable")
func req_wall(id: int, dmg: float, pos: Vector3) -> void:
	if is_host():
		damage_wall(id, clampf(dmg, 0.0, 120.0), pos)

@rpc("any_peer", "call_local", "reliable")
func req_glass(id: int, pos: Vector3) -> void:
	if is_host() and id >= 0 and id < town.walls.size() and town.walls[id].glass:
		_all("wall_state", [id, town.walls[id].hp, false, pos])
		req_noise(pos, 16.0)

func damage_wall(id: int, dmg: float, pos: Vector3) -> void:
	if id < 0 or id >= town.walls.size() or town.walls[id].broken():
		return
	var w := town.walls[id]
	_all("wall_state", [id, maxf(0.0, w.hp - dmg), false, pos])
	if w.broken():
		req_noise(pos, 30.0)

## from = where the blow came from; INF means "it was already like this".
@rpc("authority", "reliable")
func wall_state(id: int, hp: float, glass: bool, from: Vector3) -> void:
	var w := town.walls[id]
	var fresh := from.is_finite()
	var had_glass := w.glass
	var was := w.hp
	w.hp = hp
	if had_glass and not glass:
		w.break_glass()
		if fresh:
			Game.play_at(self, "glass", w.centre(), -2.0, 40.0)
			for i in 3:
				burst(w.global_transform * Vector3(1.0 + i * 0.5, 1.6, 0), Color("b9d2d0"), 9, 2.6)
	if hp <= 0.0 and was > 0.0:
		w.fall_down()
		if fresh:
			Game.play_at(self, "break", w.centre(), 1.0, 50.0, 0.85)
			dust(w.centre(), 1.6)
			debris.wall(w, from)
		_open_nav(w)
		if not w.house.fallen and w.house.outer_left() < 0.55:
			_drop_roof(w.house, fresh)
		weather.roofs_changed()
	elif hp < was:
		w.draw()
		if fresh:
			w.shake()
			Game.play_at(self, "thud", w.centre(), -1.0, 35.0, 0.8)
			burst(from, w.wall_col, 6, 2.2)

func _drop_roof(h: House, fresh: bool) -> void:
	if fresh:
		var mid := h.global_position + Vector3(h.W / 2, 2.5, h.D / 2)
		Game.play_at(self, "break", mid, 5.0, 90.0, 0.55)
		for c in h.roof_chunks(int(34 * debris.share())):
			debris.box(c[0], c[1], c[2], c[3], mid + Vector3(0, 3, 0), 1.6)
		for i in 5:
			dust(h.global_position + Vector3(randf() * h.W, 0.8, randf() * h.D), 3.0)
	h.drop_roof()

## Zombies may now walk through the gap.
func _open_nav(w: TownWall) -> void:
	for r in w.solids:
		town.solid.erase(r)
	for r in w.solids:
		var a := Vector2i((r.position / Data.NAV).floor()) - Vector2i.ONE
		var b := Vector2i((r.end / Data.NAV).ceil()) + Vector2i.ONE
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1):
				if nav.is_in_bounds(x, y):
					var cell := Rect2(Vector2(x, y) * Data.NAV - Vector2(0.5, 0.5), Vector2.ONE)
					nav.set_point_solid(Vector2i(x, y), town.solid.any(func(q): return q.intersects(cell)))

func town_wall_between(a: Vector3, b: Vector3) -> int:
	var h := _ray(a, b, 1)
	return h.collider.get_meta("wid") if h and h.collider.has_meta("wid") else -1

# === trees, wrecks, containers, bags ====================================

func _make_props() -> void:
	var meshes := {}
	for i in town.harvest.size():
		var s: Dictionary = town.harvest[i]
		var key := "%s%d" % [s.kind, s.look]
		if not meshes.has(key):
			meshes[key] = [TownMap.tree_mesh(s.look), TownMap.tree_mesh(s.look, true)] if s.kind == "tree" else null
		var b := StaticBody3D.new()
		b.collision_layer = 1 | 32
		b.collision_mask = 0
		b.position = s.pos
		b.rotation.y = s.yaw
		b.set_meta("hid", i)
		var mi: Node3D
		if s.kind == "tree":
			mi = MeshInstance3D.new()
			mi.mesh = meshes[key][0]
			mi.visibility_range_end = 38.0
			var far := MeshInstance3D.new()
			far.mesh = meshes[key][1]
			far.visibility_range_begin = 38.0
			mi.add_child(far)
		else:
			mi = CarArt.create(s.look)
		b.add_child(mi)
		if s.kind == "tree":
			mi.scale = Vector3.ONE * (0.85 + 0.35 * fposmod(s.yaw * 7.3, 1.0))
			BuildKit.add_box_shape(b, Transform3D(), Vector3(0, 1.5, 0), Vector3(0.45, 3.0, 0.45))
		else:
			BuildKit.add_box_shape(b, Transform3D(), Vector3(0, 0.5, 0), Vector3(1.8, 1.0, 4.3))
			BuildKit.add_box_shape(b, Transform3D(), Vector3(0, 1.1, 0.0), Vector3(1.4, 0.75, 1.9))
		add_child(b)
		harvest.append({"node": b, "mesh": mi, "spec": s, "hits": 0})
	for i in town.containers.size():
		var s: Dictionary = town.containers[i]
		var m := TownMap.container_mesh(s.look, false)
		var b := StaticBody3D.new()
		b.collision_layer = 1 | 32
		b.collision_mask = 0
		b.position = s.pos
		b.rotation.y = s.yaw
		b.set_meta("cid", i)
		var mi := MeshInstance3D.new()
		mi.mesh = m[0]
		b.add_child(mi)
		BuildKit.add_box_shape(b, Transform3D(), Vector3(0, m[1].y / 2, 0), m[1])
		add_child(b)
		containers.append({"node": b, "mesh": mi, "spec": s, "open": false})

@rpc("any_peer", "call_local", "reliable")
func req_loot(i: int) -> void:
	if not is_host() or i < 0 or i >= containers.size() or containers[i].open:
		return
	_all("set_container", [i, true])
	var got := {}
	for row in Data.LOOT[containers[i].spec.kind]:
		if randf() * 100.0 < row[3]:
			got[row[0]] = randi_range(row[1], row[2])
	if got.is_empty():
		got["cloth"] = 1
	rpc_id(_from(), "give", got, "loot")

@rpc("authority", "reliable")
func set_container(i: int, open: bool) -> void:
	var c: Dictionary = containers[i]
	if c.open != open:
		c.open = open
		c.mesh.mesh = TownMap.container_mesh(c.spec.look, open)[0]
		if open:
			Game.play_at(self, "door", c.node.global_position + Vector3.UP, -8.0, 14.0)

@rpc("authority", "call_local", "reliable")
func give(got: Dictionary, why: String) -> void:
	if me == null:
		return
	var parts := PackedStringArray()
	for k in got:
		if Data.ITEMS[k].has("weapon") and me.count(k) > 0:
			parts.append("spare %s (left behind)" % String(Data.ITEMS[k].name).to_lower())
			continue
		me.add(k, got[k])
		parts.append("+%d %s" % [got[k], String(Data.ITEMS[k].name).to_lower()])
	hud.toast("  ".join(parts), 3.5)
	Game.play("pickup", -6.0)
	if why == "loot":
		progress("loot")
	elif why == "harvest" and me.count("wood") >= 16:
		progress("wood")

@rpc("any_peer", "call_local", "reliable")
func req_harvest(i: int, pos: Vector3) -> void:
	if not is_host() or i < 0 or i >= harvest.size():
		return
	var h: Dictionary = harvest[i]
	var info: Dictionary = Data.HARVEST[h.spec.kind]
	if h.hits >= info.hits:
		if h.spec.kind == "wreck":
			rpc_id(_from(), "note", "Nothing useful left on this wreck today")
		return
	_all("set_harvest", [i, h.hits + 1, pos])
	rpc_id(_from(), "give", {info.item: info.per_hit}, "harvest")
	req_noise(pos, 12.0)

@rpc("authority", "call_local", "reliable")
func note(text: String) -> void:
	hud.toast(text)

@rpc("authority", "reliable")
func set_harvest(i: int, hits: int, pos: Vector3) -> void:
	var h: Dictionary = harvest[i]
	var tree: bool = h.spec.kind == "tree"
	h.hits = hits
	if pos != Vector3.ZERO:
		Game.play_at(self, "chop" if tree else "clang", pos, -3.0, 28.0)
		burst(pos, Color("c9a878") if tree else Color("ffcf7a"), 8, 2.5)
	if not tree:
		(h.mesh as CarArt).strip(hits, debris if pos != Vector3.ZERO else null, pos)
		return
	var gone: bool = hits >= Data.HARVEST.tree.hits
	h.node.collision_layer = 0 if gone else (1 | 32)
	if gone and pos != Vector3.ZERO:
		Game.play_at(self, "break", pos, 0.0, 40.0, 0.7)
		var t := create_tween()
		t.tween_property(h.mesh, "rotation:x", PI / 2 * 0.97, 1.1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_interval(1.5)
		t.tween_callback(func(): h.mesh.visible = h.hits < Data.HARVEST.tree.hits)
	else:
		h.mesh.visible = not gone
		h.mesh.rotation.x = 0.0

@rpc("any_peer", "call_local", "reliable")
func req_bag(pos: Vector3, items: Dictionary) -> void:
	if not is_host() or items.is_empty():
		return
	var clean := {}
	for k in items:
		if Data.ITEMS.has(k):
			clean[k] = clampi(int(items[k]), 1, 999)
	_all("add_bag", [_next_bag, pos, clean])
	_next_bag += 1

@rpc("authority", "reliable")
func add_bag(id: int, pos: Vector3, items: Dictionary) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 16
	b.collision_mask = 0
	b.set_meta("bag", id)
	var lp := LP.new(id)
	lp.blob(Vector3(0, 0.26, 0), Vector3(0.3, 0.28, 0.24), Color("8a7440"), 8)
	lp.cyl(Vector3(0, 0.5, 0), Vector3(0, 0.62, 0), 0.07, 0.1, 6, Color("6d5a30"))
	b.add_child(lp.node())
	var l := OmniLight3D.new()
	l.light_color = Color("ffd27a")
	l.light_energy = 0.8
	l.omni_range = 2.5
	l.position.y = 0.8
	b.add_child(l)
	BuildKit.add_box_shape(b, Transform3D(), Vector3(0, 0.35, 0), Vector3(0.8, 0.8, 0.8))
	b.position = pos
	add_child(b)
	bags[id] = {"node": b, "items": items}

@rpc("any_peer", "call_local", "reliable")
func req_take_bag(id: int) -> void:
	if is_host() and bags.has(id):
		rpc_id(_from(), "give", bags[id].items, "bag")
		_all("remove_bag", [id])

@rpc("authority", "reliable")
func remove_bag(id: int) -> void:
	if bags.has(id):
		bags[id].node.queue_free()
		bags.erase(id)

# === building ===========================================================

func aim_piece(p: Player, kind: String) -> Dictionary:
	var from := p.cam.global_position
	var dir := p.aim_dir()
	var h := _ray(from, from + dir * 7.0, 1 | 8)
	var at: Vector3 = h.position if h else from + dir * 4.5
	var near := at - dir * 0.3         # step back so we stay on our side of a wall
	var x := floori(near.x / 3.0)
	var z := floori(near.z / 3.0)
	var slot: String = Data.PIECES[kind].slot
	var l := 0
	var hit_wall: bool = h and h.collider.has_meta("pid") and (h.collider as Piece).pid.begins_with("w")
	if slot == "f":
		l = roundi(at.y / 3.0) if not hit_wall else (h.collider as Piece).level + (1 if at.y - (h.collider as Piece).level * 3.0 > 1.4 else 0)
	else:
		l = floori((at.y + 0.4) / 3.0)
		if slot == "w" and hit_wall and at.y - (h.collider as Piece).level * 3.0 > 1.8:
			l = (h.collider as Piece).level + 1
	l = clampi(l, 0, 4)
	if slot != "w":
		return {"x": x, "l": l, "z": z, "r": p.build_rot if slot == "o" else 0}
	if hit_wall and l == (h.collider as Piece).level + 1:
		var w := h.collider as Piece
		return {"x": w.gx, "l": l, "z": w.gz, "r": w.rot}
	var fx := near.x / 3.0 - x
	var fz := near.z / 3.0 - z
	var opts := [[fz, x, z, 0], [1.0 - fz, x, z + 1, 0], [fx, x, z, 1], [1.0 - fx, x + 1, z, 1]]
	opts.sort_custom(func(a, b): return a[0] < b[0])
	return {"x": opts[0][1], "l": l, "z": opts[0][2], "r": opts[0][3]}

func why_not(kind: String, x: int, l: int, z: int, r: int) -> String:
	if absi(x) > 32 or absi(z) > 32 or l < 0 or l > 4:
		return "Too far out"
	if pieces.has(Piece.slot_id(kind, x, l, z, r)):
		return "Something is already there"
	if l > 0 and not _held_up(kind, x, l, z, r):
		return "Needs a wall or floor to hold it up"
	var slot: String = Data.PIECES[kind].slot
	var t := Piece.place_xform(kind, x, l, z, r)
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	var centre := Vector3(0, 0.7, 0)
	match slot:
		"w":
			box.size = Vector3(1.0, 1.8, 0.1)
			centre = Vector3(1.5, 1.2, 0)
		"f":
			box.size = Vector3(2.5, 0.4, 2.5) if l == 0 else Vector3(2.4, 0.06, 2.4)
			centre = Vector3(0, 0.4, 0) if l == 0 else Vector3(0, 0.05, 0)
		"o":
			box.size = Vector3(0.9, 1.0, 0.9) if kind in ["lantern", "campfire", "bedroll"] else Vector3(1.9, 1.0, 1.2)
	q.shape = box
	q.transform = Transform3D(t.basis, t * centre)
	q.collision_mask = 32
	var space := get_world_3d().direct_space_state
	if not space.intersect_shape(q, 1).is_empty():
		return "Something is in the way"
	if slot != "f" and not kind in ["spikes", "bedroll", "lantern"]:
		if slot == "w":
			box.size = Vector3(2.9, 2.0, 0.2)
			q.transform = Transform3D(t.basis, t * Vector3(1.5, 1.2, 0))
		q.collision_mask = 2 | 4
		if not space.intersect_shape(q, 1).is_empty():
			return "Someone is standing there"
	return ""

func _held_up(kind: String, x: int, l: int, z: int, r: int) -> bool:
	var probe := Piece.new()
	probe.kind = kind
	probe.gx = x
	probe.level = l
	probe.gz = z
	probe.rot = r
	var reach := _support_map()
	var ok := false
	for s in probe.supports():
		if reach.has(s[0]) and reach[s[0]] + s[1] <= 2 and (not s[0].begins_with("o") or pieces[s[0]].kind == "stairs"):
			ok = true
	probe.free()
	return ok

## slot id -> how many floors it hangs out from something solid below
func _support_map() -> Dictionary:
	var reach := {}
	for p in pieces.values():
		if p.level == 0:
			reach[p.pid] = 0
	var changed := true
	while changed:
		changed = false
		for p in pieces.values():
			if p.level == 0:
				continue
			for s in p.supports():
				if not reach.has(s[0]) or (s[0].begins_with("o") and pieces[s[0]].kind != "stairs"):
					continue
				var d: int = reach[s[0]] + s[1]
				if d <= 2 and d < reach.get(p.pid, 99):
					reach[p.pid] = d
					changed = true
	return reach

@rpc("any_peer", "call_local", "reliable")
func req_place(kind: String, x: int, l: int, z: int, r: int) -> void:
	if not is_host() or not Data.PIECES.has(kind):
		return
	r = posmod(r, 2 if Data.PIECES[kind].slot == "w" else 4)
	var why := why_not(kind, x, l, z, r)
	if why != "":
		rpc_id(_from(), "note", why)
		rpc_id(_from(), "give", Data.PIECES[kind].cost, "refund")
		return
	_all("add_piece", [kind, x, l, z, r, false, false])
	rpc_id(_from(), "placed", kind)

@rpc("authority", "call_local", "reliable")
func placed(kind: String) -> void:
	done_goals["n_built"] = done_goals.get("n_built", 0) + 1
	if done_goals["n_built"] >= 5:
		progress("build")
	if kind == "workbench":
		progress("bench")

@rpc("authority", "reliable")
func add_piece(kind: String, x: int, l: int, z: int, r: int, metal: bool, quiet: bool) -> void:
	var p := Piece.new()
	p.setup(kind, x, l, z, r, metal)
	if pieces.has(p.pid):
		p.free()
		return
	pieces[p.pid] = p
	add_child(p)
	weather.roofs_changed()
	if not quiet:
		Game.play_at(self, "build", p.global_position + Vector3.UP, 0.0, 35.0)
	_refresh_nav()

@rpc("any_peer", "call_local", "reliable")
func req_dismantle(pid: String) -> void:
	if not is_host() or not pieces.has(pid):
		return
	var back := {}
	var cost: Dictionary = Data.PIECES[pieces[pid].kind].cost
	for k in cost:
		back[k] = maxi(1, cost[k] / 2)
	rpc_id(_from(), "give", back, "refund")
	_break_piece(pid)

@rpc("any_peer", "call_local", "reliable")
func req_upgrade(pid: String, to_metal: bool) -> void:
	if is_host() and pieces.has(pid):
		var p: Piece = pieces[pid]
		_all("piece_state", [pid, p.metal or (to_metal and p.can_metal()), p.max_hp, true])

@rpc("authority", "reliable")
func piece_state(pid: String, metal: bool, hp: float, fixed: bool) -> void:
	var p: Piece = pieces.get(pid)
	if p == null:
		return
	if metal != p.metal:
		p.set_metal(metal)
		hp = p.max_hp
		_refresh_nav()
	p.hp = hp
	var at := p.global_transform * Vector3(1.5 if p.pid.begins_with("w") else 0.0, 1.0, 0)
	if fixed:
		Game.play_at(self, "build", at, 0.0, 30.0)
	else:
		p.shake()
		Game.play_at(self, "clang" if p.metal else "thud", at, -1.0, 35.0, 0.8)
		burst(at, Color("9aa0a0") if p.metal else Color("b08a58"), 5, 2.0)

@rpc("any_peer", "call_local", "reliable")
func req_door(pid: String) -> void:
	if is_host() and pieces.has(pid) and pieces[pid].kind == "door":
		_all("set_door", [pid, not pieces[pid].is_open])

@rpc("authority", "reliable")
func set_door(pid: String, open: bool) -> void:
	if pieces.has(pid):
		pieces[pid].set_open(open)
		Game.play_at(self, "door", pieces[pid].global_position + Vector3.UP, -4.0, 20.0)
		_refresh_nav()

func damage_piece(pid: String, dmg: float) -> void:
	var p: Piece = pieces.get(pid)
	if p == null:
		return
	p.hp -= dmg
	if p.hp <= 0.0:
		_break_piece(pid)
	else:
		_all("piece_state", [pid, p.metal, p.hp, false])

func _break_piece(pid: String) -> void:
	_all("remove_piece", [pid])
	# anything left hanging in the air comes down too
	var reach := _support_map()
	for id in pieces.keys():
		if not reach.has(id):
			_all("remove_piece", [id])

@rpc("authority", "reliable")
func remove_piece(pid: String) -> void:
	var p: Piece = pieces.get(pid)
	if p == null:
		return
	var at := p.global_transform * Vector3(1.5 if pid.begins_with("w") else 0.0, 1.2, 0)
	Game.play_at(self, "break", at, 0.0, 45.0)
	burst(at, Color("9aa0a0") if p.metal else Color("a07a4c"), 14, 4.0)
	for i in int(12 * debris.share()):
		var flat := p.kind == "floor"
		var spot := Vector3(randf_range(-1.3, 1.3), 0.1, randf_range(-1.3, 1.3)) if not p.pid.begins_with("w") else Vector3(randf_range(0.3, 2.7), randf_range(0.2, 2.8), 0)
		debris.box(p.global_transform * Transform3D(Basis(), spot), Vector3(randf_range(0.5, 1.3), 0.05 if flat else 0.26, 0.26 if flat else 0.05), Color("7f8a8e") if p.metal else Color("a07a4c"), LP.METAL if p.metal else LP.WOOD, at, 2.4)
	weather.roofs_changed.call_deferred()
	pieces.erase(pid)
	p.queue_free()
	_refresh_nav()

func piece_near(pos: Vector3, reach: float) -> String:
	var best := ""
	for p in pieces.values():
		if p.level > 0 or p.kind == "floor":
			continue
		var c: Vector3 = p.global_transform * Vector3(1.5 if p.pid.begins_with("w") else 0.0, 0, 0)
		var d := Vector2(c.x - pos.x, c.z - pos.z).length()
		if d < reach:
			reach = d
			best = p.pid
	return best

func piece_kind_near(pos: Vector3, kind: String, reach: float) -> bool:
	for p in pieces.values():
		if p.kind == kind and p.global_position.distance_to(pos) < reach:
			return true
	return false

# === zombie path grid ===================================================

func _nav_id(p: Vector3) -> Vector2i:
	return Vector2i(clampi(roundi(p.x / Data.NAV), -68, 68), clampi(roundi(p.z / Data.NAV), -68, 68))

func _make_nav() -> void:
	nav.region = Rect2i(-68, -68, 137, 137)
	nav.cell_size = Vector2(Data.NAV, Data.NAV)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	nav.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	nav.update()
	for r in town.solid:
		var a := Vector2i((r.position / Data.NAV).floor()) - Vector2i.ONE
		var b := Vector2i((r.end / Data.NAV).ceil()) + Vector2i.ONE
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1):
				if nav.is_in_bounds(x, y) and r.intersects(Rect2(Vector2(x, y) * Data.NAV - Vector2(0.5, 0.5), Vector2.ONE)):
					nav.set_point_solid(Vector2i(x, y))

func _refresh_nav() -> void:
	if not is_host():
		return
	for id in _nav_touched:
		nav.set_point_weight_scale(id, 1.0)
	_nav_touched.clear()
	var w := {}
	for p in pieces.values():
		if p.level > 0 or p.kind == "floor":
			continue
		var cost: float = Data.PIECES[p.kind].nav
		if p.pid.begins_with("w"):
			for i in 3:
				var id := Vector2i(p.gx * 2 + (i if p.rot == 0 else 0), p.gz * 2 + (i if p.rot == 1 else 0))
				var c := 16.0 if i != 1 else (1.0 if p.is_open else cost * (2.0 if p.metal else 1.0))
				w[id] = maxf(w.get(id, 1.0), c)
		elif cost > 0.0:
			w[Vector2i(p.gx * 2 + 1, p.gz * 2 + 1)] = cost
	for id in w:
		if nav.is_in_boundsv(id):
			nav.set_point_weight_scale(id, w[id])
			_nav_touched.append(id)

func _open_id(p: Vector3) -> Vector2i:
	var id := _nav_id(p)
	if not nav.is_point_solid(id):
		return id
	for r in [1, 2]:
		var best := Vector2i(999, 999)
		var bd := 99.0
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				var q := id + Vector2i(x, y)
				if nav.is_in_boundsv(q) and not nav.is_point_solid(q):
					var d := (Vector2(q) * Data.NAV).distance_to(Vector2(p.x, p.z))
					if d < bd:
						bd = d
						best = q
		if bd < 99.0:
			return best
	return id

func find_path(a: Vector3, b: Vector3) -> PackedVector2Array:
	# start from a cell on our own side, never from inside a wall we're touching
	var start := _open_id(a)
	if nav.get_point_weight_scale(start) > 1.0:
		var bd := 99.0
		var here := start
		for x in range(-1, 2):
			for y in range(-1, 2):
				var q := here + Vector2i(x, y)
				if not nav.is_in_boundsv(q) or nav.is_point_solid(q) or nav.get_point_weight_scale(q) > 1.0:
					continue
				var c := Vector3(q.x * Data.NAV, 0.5, q.y * Data.NAV)
				var d := Vector2(c.x - a.x, c.z - a.z).length()
				if d < bd and _ray(Vector3(a.x, 0.5, a.z), c, 8).is_empty():
					bd = d
					start = q
	return nav.get_point_path(start, _open_id(b), true)

# === going down, dying, coming back =====================================

func local_down() -> void:
	if not me.alive():
		return
	var helper := false
	for p in players.values():
		if p != me and p.alive():
			helper = true
	if me.build_mode:
		me.toggle_build()
	if helper:
		me.downed = true
		me.down_time = 25.0
		me.hp = 0.0
		hud.close_panels()
	else:
		local_died()

func local_died() -> void:
	if me.dead:
		return
	me.downed = false
	me.dead = true
	me.hp = 0.0
	hud.close_panels()
	if options.death == "lose":
		var drop := me.items.duplicate()
		rpc_id(1, "req_bag", Vector3(me.global_position.x, maxf(0.0, me.global_position.y), me.global_position.z), drop)
		me.items = Data.RESPAWN_ITEMS.duplicate()
		me.mags = {"pistol": 12, "shotgun": 0, "zapper": 0}
		me.equip("pistol")
	hud.show_death(options.death == "lose")
	get_tree().create_timer(5.0, false).timeout.connect(_respawn)

func _respawn() -> void:
	if me == null or not me.dead:
		return
	var at := town.spawn_point
	if pieces.has(me.bed):
		at = pieces[me.bed].global_position + Vector3.UP * 0.3
	else:
		me.bed = ""
	me.global_position = at
	me.velocity = Vector3.ZERO
	me.hp = 100.0
	me.stamina = 100.0
	me.hunger = maxf(me.hunger, 60.0)
	me.thirst = maxf(me.thirst, 60.0)
	me.invulnerable = 4.0
	me.dead = false
	hud.hide_death()

@rpc("any_peer", "call_local", "reliable")
func req_revive(id: int) -> void:
	if is_host() and players.has(id) and players[id].downed:
		rpc_id(id, "revived", players[_from()].pname if players.has(_from()) else "A friend")

@rpc("authority", "call_local", "reliable")
func revived(by: String) -> void:
	if me and me.downed:
		me.downed = false
		me.hp = 40.0
		me.invulnerable = 2.5
		hud.toast("%s helped you up" % by)

# === effects ============================================================

@rpc("any_peer", "unreliable")
func fx_swing(id: int) -> void:
	if players.has(id) and players[id].body:
		players[id].body.swing()

@rpc("any_peer", "unreliable")
func fx_shot(id: int, wpn: String, from: Vector3, ends: PackedVector3Array) -> void:
	if not Data.WEAPON.has(wpn) or ends.size() > 12:
		return
	if not (players.has(id) and players[id].mine) and players.has(id) and players[id].body and players[id].body.held:
		from = (players[id].body.held.get_node("Muzzle") as Node3D).global_position
	var zap := wpn == "zapper"
	Game.play_at(self, wpn, from, 2.0, 110.0)
	var l := OmniLight3D.new()
	l.light_color = Color("7fe9ff") if zap else Color("ffc873")
	l.light_energy = 4.0
	l.omni_range = 9.0
	add_child(l)
	l.global_position = from
	get_tree().create_timer(0.05).timeout.connect(l.queue_free)
	if zap:
		for e in ends:
			_bolt(from, e)
	else:
		var f := MeshInstance3D.new()
		var lp := LP.new(randi())
		lp.blob(Vector3.ZERO, Vector3.ONE * (0.05 if wpn == "pistol" else 0.09), Color.WHITE, 5)
		f.mesh = lp.mesh()
		f.material_override = LP.glow(Color("ffd58a"), 5.0)
		add_child(f)
		f.global_position = from
		get_tree().create_timer(0.04).timeout.connect(f.queue_free)
		for e in ends:
			_line(from, e, 0.008, LP.glow(Color("ffdf9a"), 2.0), 0.05)
			if from.distance_to(e) < Data.WEAPON[wpn].range - 1.0:
				burst(e, Color("b5a58a"), 3, 1.5)

@rpc("authority", "unreliable")
func fx_arcs(list: PackedVector3Array) -> void:
	for i in range(0, list.size() - 1, 2):
		_bolt(list[i], list[i + 1])

func _bolt(a: Vector3, b: Vector3) -> void:
	var n := clampi(int(a.distance_to(b) / 0.9), 3, 16)
	var last := a
	for i in range(1, n + 1):
		var q := a.lerp(b, float(i) / n)
		if i < n:
			q += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.13
		_line(last, q, 0.016, LP.glow(Color("7fe9ff"), 5.0), 0.1)
		last = q

func _line(a: Vector3, b: Vector3, w: float, mat: Material, life: float) -> void:
	var d := a.distance_to(b)
	if d < 0.05:
		return
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, w, d)
	m.mesh = bm
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.global_position = (a + b) / 2
	m.look_at(b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
	get_tree().create_timer(life).timeout.connect(m.queue_free)

static var _dust_mat: StandardMaterial3D
## A soft puff of plaster dust.
func dust(pos: Vector3, size: float) -> void:
	if not Gfx.screen:
		return
	if _dust_mat == null:
		_dust_mat = StandardMaterial3D.new()
		_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_dust_mat.vertex_color_use_as_albedo = true
		_dust_mat.proximity_fade_enabled = true
		_dust_mat.proximity_fade_distance = 0.6
		var gt := GradientTexture2D.new()
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.gradient = Gradient.new()
		gt.gradient.set_color(0, Color(1, 1, 1, 0.5))
		gt.gradient.set_color(1, Color(1, 1, 1, 0.0))
		_dust_mat.albedo_texture = gt
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	q.material = _dust_mat
	p.mesh = q
	p.amount = 12
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 2.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size * 0.5
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.3
	p.gravity = Vector3(0, 0.15, 0)
	p.damping_min = 0.6
	p.damping_max = 1.0
	var c := Curve.new()
	c.add_point(Vector2(0, 0.5))
	c.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = c
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.62, 0.55, 0.46, 0.75))
	ramp.set_color(1, Color(0.62, 0.55, 0.46, 0.0))
	p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)

func burst(pos: Vector3, col: Color, n: int, speed: float, bright := false) -> void:
	var p := CPUParticles3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.045
	p.mesh = bm
	if bright:
		p.material_override = LP.glow(col, 3.0)
	else:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		p.material_override = m
	p.amount = n
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.55
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)

# === sky ================================================================

func _make_sky() -> void:
	weather = SkyRig.new()
	weather.backdrop = backdrop
	add_child(weather)
	weather.set_clock(day, clock)

func _update_sky() -> void:
	weather.set_clock(day, clock)
	town.daylight = smoothstep(-0.12, 0.22, weather.sun_dir.y)

# === small things =======================================================

func ui_open() -> bool:
	return hud == null or hud.panel_open()

func progress(id: String) -> void:
	if not done_goals.has(id):
		done_goals[id] = true
		if hud:
			hud.refresh_goals()
