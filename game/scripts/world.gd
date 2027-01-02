class_name World
extends Node3D
## The running game. The host owns zombies, buildings, loot and the clock.
## Players ask the host with req_* calls; the host tells everyone the result.

const MAX_ZOMBIES := 46
const BARS := 512                 # stops bodies, not bullets
const NAV_R := int(Data.MAP_HALF / Data.NAV)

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
var outback: Outback
var away := {"walls": {}, "props": {}, "open": {}, "hits": {}}      # how things are, for places that may not be loaded: number -> state
var land_seed := 1
var _nav_touched := []
var _nav_dug := {}                # path cells with a hole or a heap in them -> how much they put them off
var _last_dug := {}               # what the last bit of digging brought up (host only)
var _power_t := 0.0
var _gloom := 0.0                 # 1 when you are under the ground
var theme := {}                  # what tonight's horde is made of (host only)
var _wave_dir := 0.0
var _wave_left := 0
var _event_on := 0               # the day of the last odd happening
var _ring_ms := -99999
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
var ute: Ute                    # the one by the servo
var wild: Wildlife
var rides := []                 # everything with wheels, the ute first
var drops := {}                  # id -> {node, taken: [peers]}
var saved := {}                  # player name -> their things, for coming back later (host only)
var kills := 0
var _next_drop := 1
var _dropped_on := 0             # the day of the last supply drop
var _visited := {}               # haunts woken today
var _haunt_t := 0.0
var _piece_t := 0.0
var _save_t := 0.0
var lure := {}                   # {pos}: a ticking bomb they can't resist (host only)
var sleepers := []               # who is in bed
var fast := false                # everyone is asleep: the night flies by
var marks: Marks

func is_host() -> bool:
	return multiplayer.is_server()

func _ready() -> void:
	_make_sky()
	Humanoid.prepare()                  # build every look now, not when the first one walks up
	if backdrop:
		land_seed = maxi(1, Land.seed_)
	else:
		if not Game.loading.is_empty():
			Game.land_seed = Game.loading.get("seed", 1)
		elif Game.land_seed == 0:
			Game.land_seed = randi() % 900000 + 2
		land_seed = Game.land_seed
	Land.make(land_seed)
	town = TownMap.new()
	outback = Outback.new()
	add_child(outback)
	var start: Vector3 = Game.loading.get("me", {}).get("pos", town.spawn_point)
	outback.begin(self, start)
	add_child(town)
	town.build()
	town.dig.outback = outback
	debris = Debris.new()
	add_child(debris)
	marks = Marks.new()
	add_child(marks)
	_make_props()
	outback.finish(start)
	if backdrop:
		_update_sky()
		return
	set_up_grid(nav, Rect2i(-NAV_R, -NAV_R, NAV_R * 2 + 1, NAV_R * 2 + 1), town.solid)
	for q in Land.rides():
		var v := Ute.new()
		add_child(v)
		v.setup(self, rides.size(), q)
		rides.append(v)
	ute = rides[0]
	wild = Wildlife.new()
	wild.world = self
	add_child(wild)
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
		if Game.loading.is_empty():
			_spawn_roamers(7)
			hud.toast("Day 1. Gather wood, search houses, and be ready by dark.", 7.0)
		else:
			load_state(Game.loading)
			saved = Game.loading.get("people", {})
			_horde_left = Game.loading.get("horde_left", 0)
			kills = Game.loading.get("kills", 0)
			_dropped_on = Game.loading.get("dropped_on", 0)
			_visited = Game.loading.get("visited", {})
			done_goals = Game.loading.get("goals", {})
			hud.refresh_goals()
			var mine: Dictionary = Game.loading.get("me", {})
			if mine:
				me.unpack(mine)
			Game.loading = {}
			_spawn_roamers(9)
			hud.toast("Welcome back. Day %d." % day, 5.0)
		_update_sky()
	else:
		_update_sky()
		rpc_id(1, "hello", Game.player_name)

# === sending ============================================================

## Everything that can be shot, trodden on by a mine or run over.
func foes() -> Array:
	return zombies.values() + wild.beasts.values()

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
	var plain := p_name.left(16)
	for i in range(2, 9):              # two friends with the same name would share one save
		if not players.values().any(func(p): return p.pname == p_name):
			break
		p_name = "%s %d" % [plain, i]
	p_name = p_name.strip_edges().left(16)
	if p_name == "":
		p_name = "Survivor"
	var d := state()
	d.players = {}
	for k in players:
		d.players[k] = players[k].pname
	d.zombies = []
	for z in zombies.values():
		d.zombies.append([z.zid, z.type, z.global_position, z.horde, z.helmet, z.mix])
	d.beasts = wild.pack()
	d.drops = []
	for k in drops:
		d.drops.append([k, drops[k].node.land, drops[k].node._t])
	d.seats = rides.map(func(v): return v.seats)
	rpc_id(id, "snapshot", d)
	Game.patience(id, false)
	ready_peers.append(id)
	_all("add_player", [id, p_name])
	if saved.has(p_name):
		rpc_id(id, "your_things", saved[p_name])

## Everything about the world that lasts. Sent to someone joining, and saved to disk.
func state() -> Dictionary:
	var d := {"options": options, "day": day, "clock": clock, "pieces": [], "open": [], "hits": {}, "bags": [], "walls": {}, "props": {}, "v": 7, "dug": town.dig.pack(), "seed": land_seed, "away": away}
	for p in pieces.values():
		d.pieces.append([p.kind, p.gx, p.level, p.gz, p.rot, p.metal, p.is_open, p.hp, p.num, p.store])
	for i in containers.size():
		if containers[i].open:
			d.open.append(i)
	for i in harvest.size():
		if harvest[i].hits > 0:
			d.hits[i] = harvest[i].hits
	for b in bags:
		d.bags.append([b, bags[b].node.position, bags[b].items])
	for w in town.walls:
		if w.hp < TownWall.HP or (w.type == "window" and not w.glass):
			d.walls[w.wid] = [w.hp, w.glass]
	for p in town.props:
		if p.hp < p.info().hp:
			d.props[p.id] = p.hp
	d.rides = rides.map(func(v): return [v.global_position, v.yaw, v.fuel, v.fixed])
	return d

func load_state(d: Dictionary) -> void:
	options = d.options
	day = d.day
	clock = d.clock
	_was_night = Data.is_night(clock)
	town.dig.unpack(d.get("dug", {}))
	_nav_dig(town.dig.tiles.keys())
	for p in d.pieces:
		if not Data.PIECES.has(p[0]):
			continue
		add_piece(p[0], p[1], p[2], p[3], p[4], int(p[5]), true)
		var pc: Piece = pieces.get(Piece.slot_id(p[0], p[1], p[2], p[3], p[4]))
		if pc:
			pc.hp = p[7]
			pc.set_open(p[6], true)
			pc.store = p[9]
			pc.set_num(p[8] if d.get("v", 4) >= 5 or p[0] != "campfire" else Data.FIRE.start)
	for i in d.open:
		set_container(i, true)
	for i in d.hits:
		if i < harvest.size():
			set_harvest(i, d.hits[i], Vector3.ZERO)
	var far: Dictionary = d.get("away", {})
	for i in far.get("open", {}):
		set_container(i, true)
	for i in far.get("hits", {}):
		set_harvest(i, far.hits[i], Vector3.ZERO)
	for i in far.get("walls", {}):
		wall_state(i, far.walls[i][0], far.walls[i][1], Vector3.INF)
	for i in far.get("props", {}):
		prop_state(i, far.props[i], Vector3.INF)
	for b in d.bags:
		add_bag(b[0], b[1], b[2])
		_next_bag = maxi(_next_bag, b[0] + 1)
	for i in d.walls:
		if i < town.walls.size():
			wall_state(i, d.walls[i][0], d.walls[i][1], Vector3.INF)
	for i in d.get("props", {}):
		if i < town.props.size():
			prop_state(i, d.props[i], Vector3.INF)
	var left: Array = d.rides if d.has("rides") else [d.ute]     # saves before 0.8 only knew the ute
	for i in mini(left.size(), rides.size()):
		rides[i].place(left[i][0], left[i][1])
		rides[i].fuel = left[i][2]
		rides[i].fixed = left[i][3]
	_refresh_nav()

@rpc("authority", "reliable")
func snapshot(d: Dictionary) -> void:
	Game.patience(1, false)
	for id in d.players:
		_add_player(id, d.players[id])
	load_state(d)
	for z in d.zombies:
		z_spawn(z[0], z[1], z[2], z[3], z[5])
		if z[4] <= 0.0:
			zombies[z[0]].lose_helmet(false)
	wild.unpack(d.beasts)
	for q in d.drops:
		drop_in(q[0], q[1], q[2])
	for i in d.seats.size():
		set_seats(d.seats[i], i)
	_update_sky()

# === saving =============================================================

func save_now(quietly := true) -> bool:
	if not is_host() or Game.save_slot == 0 or me == null or backdrop:
		return false
	var d := state()
	d.me = me.pack()
	d.people = saved
	# whoever is still out there of the horde comes back with it
	d.horde_left = _horde_left + zombies.values().filter(func(z): return z.horde).size()
	d.kills = kills
	d.dropped_on = _dropped_on
	d.visited = _visited
	d.goals = done_goals
	var fine := SaveGame.write(Game.save_slot, d)
	if not fine:
		hud.toast("Could not save the game. Is the disk full?", 5.0)
	elif not quietly:
		hud.toast("Game saved")
	return fine

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not backdrop and is_inside_tree():
		save_now()

## Friends send the host what they carry now and then, so it can be saved.
@rpc("any_peer", "reliable")
func my_things(d: Dictionary) -> void:
	var id := _from()
	if is_host() and players.has(id) and var_to_bytes(d).size() < 20000:
		saved[players[id].pname] = d

@rpc("authority", "reliable")
func your_things(d: Dictionary) -> void:
	if me:
		me.unpack(d)
		hud.toast("Welcome back. Your things are as you left them.", 5.0)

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
	if is_host() and ride_of(id):
		req_seat_for(id, -1)
	if players.has(id):
		hud.toast("%s left" % players[id].pname)
		players[id].queue_free()
		players.erase(id)

@rpc("any_peer", "unreliable_ordered")
func my_state(pos: Vector3, look: Vector2, wpn: int, f: int, hp: float) -> void:
	var id := _from()
	if is_host() and players.has(id) and id != 1 and pos.is_finite():
		players[id].apply_net(pos, look, clampi(wpn, 0, Data.WEAPONS.size() - 1), f, hp)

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
	clock += delta * (Data.HOUR_NIGHT if Data.is_night(clock) else Data.HOUR_DAY) * (30.0 if fast else 1.0)
	if clock >= 24.0:
		clock -= 24.0
	var night := Data.is_night(clock)
	for g in [players, zombies]:
		for b in g.values():
			_wade(b)
	for v in rides:
		if v.is_physics_processing():
			_wade(v)
	if is_host():
		for q in players.values():
			q.leave_trail(town.dig)
		_host_tick(delta, night)
	elif me:
		_send_p += delta
		if _send_p > 0.05:
			_send_p = 0.0
			callv("rpc_id", [1, "my_state"] + _state_of(me))
		_save_t += delta
		if _save_t > 12.0:
			_save_t = 0.0
			rpc_id(1, "my_things", me.pack())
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
	return clampf((Nature.WATER_Y - pos.y) / 0.9, 0.0, 1.0) if Nature.in_dam(pos) or not Land.pond_at(pos).is_empty() else 0.0

func _process(delta: float) -> void:
	if me:
		RenderingServer.global_shader_parameter_set("gfx_player", me.global_position)
		var in_ground := town.dig.covered(me.global_position + Vector3.UP) or me.global_position.y < -2.0 and under_roof(me.global_position)
		_gloom = move_toward(_gloom, 1.0 if in_ground else 0.0, delta * 1.3)
		weather.gloom = _gloom
	_power_t -= delta
	if _power_t <= 0.0 and not backdrop:
		_power_t = 0.5
		_share_power()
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
			_horde_left = mini(40, 8 + 4 * players.size() + 3 * day)
			_horde_t = 4.0
			_wave_left = 0
			theme = pick_theme()
			_all("announce", ["THE HORDE IS COMING", "Get inside and hold on until 6:00" if theme.name == "" else "%s. Hold on until 6:00" % theme.name, "siren"])
		else:
			_all("announce", ["Night falls", "More of them wander in the dark", ""])
	elif not night and _was_night:
		day += 1
		_horde_left = 0
		theme = {}
		_visited.clear()
		for id in drops.keys():
			_all("drop_gone", [id])
		_all("new_day", [day])
		_save_t = 55.0
	if not night and clock > 17.5 and clock < 18.0 and Data.is_horde_night(day):
		if not _warned:
			_warned = true
			_all("announce", ["Horde tonight", "Sunset is at 20:00", ""])
	else:
		_warned = false
	_save_t += delta
	if _save_t > 60.0:
		_save_t = 0.0
		save_now()
	_piece_tick(delta)
	_sleep_tick()
	_haunt_t -= delta
	if _haunt_t <= 0.0:
		_haunt_t = 1.0
		_wake_haunts()
		_wake_towns()
	if day % 2 == 0 and _dropped_on != day and clock > 9.5 and clock < 16.0:
		_dropped_on = day
		call_drop(_drop_spot())
	_odd_things()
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
		var want := (14 if night else 9) + 2 * (players.size() - 1) + mini(day, 6)
		if players.values().all(func(p): return not Land.in_core(p.global_position.x, p.global_position.z) and Land.town_at(p.global_position, 60.0).is_empty()):
			want = want / 3             # not many make it out into the bush
		if roam < want and _horde_left == 0:
			_spawn_roamers(1)
	if _horde_left > 0:
		_horde_t -= delta
		if _horde_t <= 0.0 and zombies.size() < MAX_ZOMBIES:
			_horde_t = randf_range(0.8, 2.2)
			_horde_left -= 1
			# they come in waves, each from its own side
			if _wave_left <= 0:
				_wave_left = randi_range(4, 9)
				_wave_dir = randf() * TAU
				_horde_t = randf_range(3.0, 7.0)
			_wave_left -= 1
			spawn_zombie(_roll_type(true), _spawn_spot(42.0, 60.0, _wave_dir), true, roll_mix(theme.get("trait", "")))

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
	for i in away.open.keys():
		set_container(i, false)
	for i in away.hits.keys():
		set_harvest(i, 0, Vector3.ZERO)

# === zombies (host) =====================================================

func _roll_type(is_horde: bool) -> String:
	if is_horde and theme.has("kinds") and randf() < 0.85:
		return pick_kind(theme)
	var r := randf()
	var night := Data.is_night(clock)
	var brute := 0.07 + 0.02 * day if is_horde else (0.05 if night else 0.02)
	var scream := 0.07 if night else 0.0
	var run := minf(0.40, 0.16 + 0.05 * day) if night else 0.12
	# the odd ones turn up a day at a time
	for q in [["crawler", 1, 0.08], ["spitter", 2, 0.07], ["bloater", 2, 0.06], ["riot", 3, 0.08]]:
		if day >= q[1]:
			var share: float = q[2] * (1.3 if is_horde and q[0] != "crawler" else 1.0)
			if r < share:
				return q[0]
			r -= share
	if r < brute:
		return "brute"
	if r < brute + scream:
		return "screamer"
	if r < brute + scream + run:
		return "runner"
	return "walker"

func pick_kind(t: Dictionary) -> String:
	var left := randi() % 100
	for k in t.kinds:
		left -= t.kinds[k]
		if left < 0:
			return k
	return "walker"

func pick_theme() -> Dictionary:
	return Data.THEMES.filter(func(t): return day >= t.day).pick_random()

## A number that every PC turns into the same odd zombie. 0 = nothing special about this one.
## Bits: 1 to 255 which two traits, then a seed for its looks.
func roll_mix(first := "", chance := 0.0) -> int:
	var all_ := Data.TRAITS.keys()
	var some := all_.filter(func(t): return day >= Data.TRAITS[t].day)
	var pick := func() -> int:
		var sum := 0
		for t in some:
			sum += Data.TRAITS[t].share
		var left := randi() % maxi(1, sum)
		for t in some:
			left -= Data.TRAITS[t].share
			if left < 0:
				return all_.find(t) + 1
		return 0
	var odds := chance if chance > 0.0 else minf(0.75, 0.38 + 0.05 * day)
	var a := 0
	if first != "" and randf() < 0.8:
		a = all_.find(first) + 1
	elif randf() < odds:
		a = pick.call()
	var b: int = pick.call() if a and randf() < 0.10 + 0.04 * day else 0
	return a | (0 if b == a else b) << 4 | (randi() % 0xffffff + 1) << 8

## Now and then something out of the ordinary, so no two days go the same.
func _odd_things() -> void:
	if _event_on == day or day < 2 or players.is_empty() or _horde_left > 0:
		return
	if clock < 10.0 or clock > 23.0 or randf() > 0.00035:
		return
	_event_on = day
	var who: Player = players.values().pick_random()
	match randi() % 4:
		0:          # a pack on the move, all of a kind
			var t := pick_theme()
			while not t.has("kinds"):
				t = Data.THEMES[2] if day < 2 else pick_theme()
			var at := _spawn_spot(55.0, 75.0)
			for i in 6 + mini(day, 6):
				if zombies.size() < MAX_ZOMBIES:
					var z := spawn_zombie(pick_kind(t), _near_open(at, 5.0), false, roll_mix(t.get("trait", "")))
					z.wander_to(who.global_position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)))
			_all("announce", ["A pack is on the move", t.name, "scream"])
		1:          # they come up out of the ground
			var spots := 0
			for i in 24:
				var p := _near_open(who.global_position, 16.0)
				if spots < 3 + mini(3, day / 2) and nearest_dist(p) > 7.0 and town.dig.why_not(false, Dig.BALL, PackedFloat32Array([p.x, -0.2, p.z, 1.0])) == "" and _dig_block(AABB(p - Vector3.ONE, Vector3.ONE * 2)) == "":
					spots += 1
					come_up(p)
			if spots:
				_all("announce", ["The ground is moving", "They dug their way here", "thunder"])
		2:          # one enormous one with company
			var at := _spawn_spot(48.0, 65.0)
			spawn_zombie("brute", at, false, (Data.TRAITS.keys().find("huge") + 1) | (Data.TRAITS.keys().find("loaded") + 1) << 4 | (randi() % 0xffff + 1) << 8).wander_to(who.global_position)
			for i in 3:
				spawn_zombie("walker", _near_open(at, 4.0), false, roll_mix()).wander_to(who.global_position)
			_all("announce", ["Something big is out there", "It carries what it has taken", "groan1"])
		3:          # a second plane, if nothing is waiting already
			if drops.is_empty() and clock < 18.0:
				call_drop(_drop_spot())
			else:
				_event_on = 0

func _near_open(at: Vector3, r: float) -> Vector3:
	for i in 12:
		var p := at + Vector3(randf_range(-r, r), 0, randf_range(-r, r))
		if walkable(p):
			return Vector3(p.x, maxf(town.dig.top(p.x, p.z), -Dig.TILE) + 0.1, p.z)
	return at

## Breaks the surface here and climbs out.
func come_up(p: Vector3) -> void:
	_all("ground", [false, Dig.BALL, PackedFloat32Array([p.x, -0.35, p.z, 1.05])])
	spawn_zombie("walker" if randf() < 0.7 else "runner", Vector3(p.x, town.dig.top(p.x, p.z) + 0.1, p.z), false, roll_mix("digger"))

func _spawn_spot(near: float, far: float, toward := INF) -> Vector3:
	var who: Array = players.values()
	var c: Vector3 = who[randi() % who.size()].global_position if who else Vector3.ZERO
	for i in 30:
		var a := randf() * TAU if toward == INF or i > 20 else toward + randf_range(-0.45, 0.45)
		var p := c + Vector3(cos(a), 0, sin(a)) * randf_range(near, far)
		p.y = 0.0
		if not walkable(p):
			continue
		var ok := true
		for q in who:
			if q.global_position.distance_to(p) < near * 0.9:
				ok = false
		if ok:
			return Vector3(p.x, maxf(0.0, town.dig.top(p.x, p.z)) + 0.1, p.z)
	var q := _near_open(c + Vector3(0, 0, near), 20.0)
	return Vector3(q.x, town.dig.top(q.x, q.z) + 0.1, q.z)

## Somewhere a zombie or an animal could stand in the open.
func walkable(p: Vector3) -> bool:
	return Land.inside(p, 40.0) and not blocked(p) and (Land.in_core(p.x, p.z) or Land.normal(p.x, p.z).y > 0.84 and Land.pond_at(p, 1.0).is_empty())

func _spawn_roamers(n: int) -> void:
	for i in n:
		spawn_zombie(_roll_type(false), _spawn_spot(32.0, 75.0), false, roll_mix())

## mix: 0 for a plain one, or a number from roll_mix().
func spawn_zombie(type: String, pos: Vector3, is_horde: bool, mix := 0) -> Zombie:
	var id := _next_zid
	_next_zid += 1
	_all("z_spawn", [id, type, pos, is_horde, mix])
	return zombies[id]

@rpc("authority", "reliable")
func z_spawn(id: int, type: String, pos: Vector3, is_horde: bool, mix := 0) -> void:
	if zombies.has(id):
		return
	var z := Zombie.new()
	z.setup(self, id, type, pos, is_horde, mix)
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
	_hit_zombie(z, 24.0 if not pieces.has(pid) or pieces[pid].kind != "punji" else 62.0, z.global_position + Vector3.UP * 0.4, "spikes", z.global_position + z.transform.basis.z)
	if pid == "":
		return
	damage_piece(pid, 5.0)

@rpc("any_peer", "call_local", "reliable")
func req_hit(id: int, dmg: float, pos: Vector3, wpn: String, head := false) -> void:
	if not is_host() or not players.has(_from()) or not zombies.has(id) and not wild.beasts.has(id):
		return
	var who := _from()
	var from: Vector3 = players[who].global_position
	dmg = clampf(dmg, 0.0, 400.0)
	if id < 0:
		_hit_zombie(wild.beasts[id], dmg, pos, wpn, from, who, head)
		return
	var z: Zombie = zombies[id]
	z.target_id = who
	_hit_zombie(z, dmg, pos, wpn, from, who, head)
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
			_hit_zombie(o, dmg * 0.6, o.global_position + Vector3.UP * 1.2, wpn, from, who)
		if arcs:
			_all("fx_arcs", [arcs])

func _hit_zombie(z: CharacterBody3D, dmg: float, pos: Vector3, wpn: String, from: Vector3, who := 0, head := false) -> void:
	if z is Beast:
		wild.hit(z, dmg * (1.5 if head else 1.0), pos, wpn, from, who)
		return
	if z.dead:
		return
	var bullet := wpn in ["pistol", "shotgun", "rifle", "turret", "hatchet", "nailgun", "machete", "axe", "spear"]
	z.wake()
	if head and z.helmet > 0.0:
		z.helmet -= dmg
		_all("z_helmet", [z.zid, z.helmet <= 0.0, from])
		return
	if bullet and z.stats.has("vest") and not head:
		dmg *= z.stats.vest if wpn != "rifle" else 0.7
	z.hp -= dmg
	var push := (z.global_position - from)
	push.y = 0
	var weight := 0.25 if z.type == "brute" else (0.5 if z.type in ["bloater", "riot"] else 1.0)
	z.shove += push.normalized() * weight * clampf(dmg / 18.0, 0.8, 5.5) * Data.WEAPON.get(wpn, {}).get("push", 1.0)
	_all("z_hurt", [pos, wpn])
	if z.hp <= 0.0:
		kills += 1
		var at := z.global_position
		var bang: float = z.stats.get("burst", 0.0)
		_all("z_die", [z.zid, from])
		if who and players.has(who):
			rpc_id(who, "gain_xp", Data.XP[z.type] + z.bonus, true)
		if z.traits.has("loaded"):
			req_bag(at + Vector3(0, 0.05, 0), _roll_loot("pockets"))
		if z.traits.has("burning"):
			_all("hazard", ["fire", at + Vector3(0, 0.03, 0), 1.2, 4.0, who])
		if bang > 0.0:
			_burst_open(at, bang, who)

## A bloater going off hurts everyone close: people, zombies and walls.
func _burst_open(at: Vector3, r: float, who: int) -> void:
	_all("z_pop", [at])
	for id in players:
		var far: float = players[id].global_position.distance_to(at)
		if far < r and players[id].alive():
			hurt_player(id, lerpf(34.0, 8.0, far / r), at)
	for o in foes():
		if o.global_position.distance_to(at) < r:
			_hit_zombie(o, 60.0, o.global_position + Vector3.UP, "goo", at, who)
	for p in pieces.values():
		if not p.flat and p.middle().distance_to(at) < r:
			damage_piece(p.pid, 45.0)
	_all("hazard", ["goo", at + Vector3(0, 0.03, 0), 1.9, 4.0, 0])

@rpc("authority", "reliable")
func z_pop(at: Vector3) -> void:
	Game.play_at(self, "splat", at + Vector3.UP, 4.0, 60.0)
	burst(at + Vector3.UP, Color("8fae35"), 34, 6.0)
	if Game.show_blood:
		burst(at + Vector3.UP, Color("6e1f1c"), 14, 4.0)
	if me and me.global_position.distance_to(at) < 9.0:
		me.shake_t = 0.4

@rpc("authority", "reliable")
func z_helmet(id: int, off: bool, from: Vector3) -> void:
	if not zombies.has(id):
		return
	var z: Zombie = zombies[id]
	Game.play_at(self, "clang", z.global_position + Vector3.UP * 1.7, -2.0, 35.0, 1.3)
	burst(z.global_position + Vector3.UP * 1.75, Color("ffd58a"), 6, 3.0, true)
	if off:
		z.lose_helmet(true, from)

@rpc("authority", "call_local", "reliable")
func gain_xp(n: int, kill: bool) -> void:
	if me:
		me.gain(n)
		if kill:
			me.kills += 1

@rpc("authority", "unreliable")
func z_hurt(pos: Vector3, wpn: String) -> void:
	Game.play_at(self, "flesh", pos, -5.0, 25.0)
	if wpn == "bat":
		Game.play_at(self, "bat", pos, 0.0, 30.0)
	if wpn == "zapper":
		burst(pos, Color("8fefff"), 10, 3.5, true)
	elif wpn == "goo":
		pass
	elif Game.show_blood:
		burst(pos, Color("6e1f1c"), 7, 2.0)
		if randf() < 0.5:
			marks.splat(pos + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)), randf_range(0.25, 0.6))
	else:
		burst(pos, Color("8b8a7a"), 7, 2.0)

@rpc("authority", "reliable")
func z_die(id: int, from: Vector3) -> void:
	if zombies.has(id):
		marks.splat(zombies[id].global_position + Vector3.UP * 0.5, randf_range(0.8, 1.3))
		zombies[id].die(from)
		zombies.erase(id)

@rpc("any_peer", "call_local", "unreliable")
func req_noise(pos: Vector3, radius: float) -> void:
	if not is_host():
		return
	wild.noise(pos, minf(radius, 80.0))
	for z in zombies.values():
		if z.target_id == 0 and z.global_position.distance_to(pos) < minf(radius, 80.0):
			z.wake()
			z.wander_to(pos + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))

func target_info(id: int):
	var p: Player = players.get(id)
	if p == null or not p.alive():
		return null
	return {"pos": p.global_position, "who": p}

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
		if Outskirts.in_corn(p.global_position):
			see *= 0.45
		if id == z.target_id:
			see = 42.0           # once it has seen you it keeps coming
		elif not (d < 4.0 or (d < see and clear_line(z.global_position + Vector3.UP * z.eyes(), p.eye()))):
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
	var h := _ray(a, b, 8 | BARS)
	return h.collider.get_meta("pid") if h else ""

func clear_walk(a: Vector3, b: Vector3) -> bool:
	var side := (b - a).cross(Vector3.UP).normalized() * 0.36
	for s in [side, -side]:
		if not _ray(a + s + Vector3.UP * 0.5, b + s + Vector3.UP * 0.5, 1 | 8 | BARS).is_empty():
			return false
	return true

func shoot_ray(from: Vector3, dir: Vector3, reach: float, who: Player) -> Dictionary:
	var h := _ray(from, from + dir * reach, 1 | 4 | 8 | Prop.LOOSE, [who.get_rid()])
	var out := {"pos": h.position if h else from + dir * reach}
	# glass on the way breaks but doesn't stop anything
	var g := _ray(from, out.pos, 64)
	if g:
		out.glass = g.collider.get_meta("wid")
		out.glass_pos = g.position
	if h.is_empty():
		return out
	out.solid = true
	out.normal = h.normal
	if h.collider.has_meta("dirt"):
		out.dirt = true
	var c: Object = h.collider
	if c.has_meta("prop"):
		out.prop = c.get_meta("prop")
	if c.has_meta("wid"):
		out.wid = c.get_meta("wid")
	if c.has_meta("zid"):
		var z = c                     # a zombie or an animal
		out.zid = z.zid
		out.head = z.is_head(h.position)
	elif c.has_meta("hid"):
		out.hid = c.get_meta("hid")
	return out

func look_ray(from: Vector3, dir: Vector3, who: Player) -> Dictionary:
	var reach := 7.0 if who.build_mode else 3.0
	var h := _ray(from, from + dir * reach, 1 | 2 | 8 | 16 | BARS | Ute.LAYER | Prop.LOOSE, [who.get_rid()])
	if not who.build_mode:
		var wet := _look_water(from, dir, h.position if h else from + dir * 11.0, who)
		if wet:
			return wet
	if h.is_empty():
		return {}
	var c: Object = h.collider
	if c.has_meta("pid"):
		var p: Piece = pieces.get(c.get_meta("pid"))
		if p == null:
			return {}
		var out := {"pid": p.pid, "text": ""}
		if who.build_mode:
			var fix := "G repair (%s)" % Data.cost_text(Data.REPAIR_COST) if p.hp < p.max_hp - 1 else ("G upgrade to %s (%s)" % [Data.GRADES[p.metal + 1].name, Data.cost_text(Data.GRADES[p.metal + 1].cost)] if p.can_metal() else "")
			out.text = "%s  %d/%d    X take apart    %s" % [Data.PIECES[p.kind].name, p.hp, p.max_hp, fix]
		elif p.kind in Data.DOORS:
			out.merge({"act": "door", "id": p.pid, "text": "E  %s %s" % ["Close" if p.is_open else "Open", {"door": "door", "gate": "gate", "hatch": "trapdoor"}[p.kind]]}, true)
		elif p.kind in ["bedroll", "bed"]:
			out.merge({"act": "bed", "id": p.pid, "text": "E  Respawn here"}, true)
			if who.bed == p.pid:
				var no := sleep_why_not(who)
				out.merge({"act": "sleep", "hold": 1.0, "text": "Hold E  Sleep until morning"} if no == "" else {"act": "", "text": "Your respawn point. " + no}, true)
				if no != "":
					out.erase("act")
		elif p.kind == "workbench":
			out.text = "Tab  Craft, upgrade and fix weapons here"
		elif p.kind == "furnace":
			var left := "burns %d more hours" % ceili(p.num) if p.num > 0.0 else "it is out"
			out.text = "Tab  Smelt here     %s" % left
			if p.num < Data.FIRE.most - 1.0 and (who.count("coal") > 0 or who.count("wood") > 0):
				out.merge({"act": "stoke", "id": p.pid, "text": "E  Add %s (%s)     Tab  Smelt" % ["coal" if who.count("coal") > 0 else "wood", left]}, true)
		elif p.kind == "generator":
			out.text = "Generator: %s" % ("%d hours of fuel" % ceili(p.num) if p.num > 0.0 else "out of fuel. It needs a fuel can")
			if who.count("fuel") > 0 and p.num < Data.GENERATOR.holds - 4.0:
				out.merge({"act": "gen", "id": p.pid, "hold": 1.0, "text": "Hold E  Pour in a can of fuel (%d hours left)" % ceili(p.num)}, true)
		elif p.kind == "shotgun_trap":
			out.text = "Shotgun trap: %d shells" % int(p.num)
			if who.count("shells") > 0 and p.num < Data.SHOT_TRAP.holds:
				out.merge({"act": "shells", "id": p.pid, "text": "E  Load shells (%d inside)" % int(p.num)}, true)
		elif p.kind == "ladder":
			out.text = "Walk into the ladder to climb. Look down to climb down"
		elif p.kind in Data.POWERED and p.kind != "pump":
			out.text = "%s: %s" % [Data.PIECES[p.kind].name, "on" if p.powered else "no power. Put a fuelled generator within %d m" % int(Data.GENERATOR.reach)]
		elif p.kind in ["campfire", "stove"]:
			var left := "burns %d more hours" % ceili(p.num) if p.num > 0.0 else "it has gone out"
			out.text = "Tab  Cook here     %s" % left
			if who.count("wood") > 0 and p.num < Data.FIRE.most - 1.0:
				out.merge({"act": "stoke", "id": p.pid, "text": "E  Add wood (%s)     Tab  Cook" % left}, true)
		elif p.kind in Data.CHESTS:
			out.merge({"act": "chest", "id": p.pid, "text": "E  Open %s" % p.kind}, true)
		elif p.kind in ["tank", "pump"]:
			out.text = "Rain tank: %d of %d bottles" % [int(p.num), int(Data.TANK_HOLDS)] if p.kind == "tank" else "Water bore: %d of %d bottles%s" % [int(p.num), int(Data.PUMP_HOLDS), "" if p.powered else ". It needs power"]
			if p.num >= 1.0:
				out.merge({"act": "tank", "id": p.pid, "text": "E  Fill a bottle (%d left)" % int(p.num)}, true)
		elif p.kind == "garden":
			if p.num >= 1.0:
				out.merge({"act": "garden", "id": p.pid, "hold": 0.8, "text": "Hold E  Pick the veggies"}, true)
			else:
				out.text = "Growing: %d%%" % int(p.num * 100)
		elif p.kind == "turret":
			var have := mini(who.count("ammo_9mm"), mini(Data.TURRET.load, Data.TURRET.holds - int(p.num)))
			out.text = "Turret: %d rounds" % int(p.num)
			if have > 0:
				out.merge({"act": "turret", "id": p.pid, "text": "E  Load %d pistol rounds (%d inside)" % [have, int(p.num)]}, true)
		return out
	if who.build_mode and h.position.distance_to(from) > 3.0:
		return {}
	if c.has_meta("dirt"):
		return who.look_dirt(h)
	if c is Ute:
		return _look_ride(c, h.position, who)
	if c.has_meta("drop"):
		var q: Dictionary = drops[c.get_meta("drop")]
		if who.peer in q.taken or not q.node.landed():
			return {"text": "You already took your share"} if q.node.landed() else {}
		return {"act": "drop", "id": c.get_meta("drop"), "hold": 1.6, "text": "Hold E  Open the supply drop"}
	if c.has_meta("cid"):
		var i: int = c.get_meta("cid")
		var box := box_of(i)
		if box.is_empty():
			return {}
		if box.open:
			return {"text": "Empty. Restocked tomorrow"}
		return {"act": "loot", "id": i, "hold": 0.8, "text": "Hold E  Search %s" % box.spec.look}
	if c.has_meta("hid"):
		var crop := crop_of(c.get_meta("hid"))
		if crop.is_empty():
			return {}
		var t: String = crop.spec.kind
		if t == "berries":
			return {"act": "pick", "id": c.get_meta("hid"), "hold": 0.6, "text": "Hold E  Pick berries"}
		return {"text": "Hit with the hatchet or axe (1) for %s" % {"tree": "wood", "wreck": "scrap metal", "boulder": "stone", "mound": "clay"}[t]}
	if c.has_meta("prop"):
		var q := prop_of(c.get_meta("prop"))
		if q == null or not Data.WEAPON[who.weapon].has("melee"):
			return {}
		var inside: Dictionary = q.info()
		var get_ := "something" if inside.has("loot") else ", ".join(PackedStringArray(inside.give.keys().map(func(k): return String(Data.ITEMS[k].name).to_lower())))
		return {"text": "%s%s     %d%%" % [inside.name, "  smash it for %s" % get_ if get_ != "" else "", ceili(q.hp / inside.hp * 100.0)]}
	if c.has_meta("carcass"):
		return wild.look_body(c.get_meta("carcass"))
	if c.has_meta("bag"):
		return {"act": "bag", "id": c.get_meta("bag"), "text": "E  Pick up bag"}
	if c.has_meta("peer"):
		var p := c as Player
		if p.downed:
			return {"act": "revive", "id": p.peer, "hold": 2.5 / (1.0 + who.skill("medic")), "text": "Hold E  Help %s up" % p.pname}
	return {}

func _look_ride(v: Ute, at: Vector3, who: Player) -> Dictionary:
	var called: String = v.spec.name
	if not v.fixed:
		var cost: Dictionary = v.spec.fix
		if who.can_pay(cost):
			return {"act": "fix", "ride": v.num, "hold": 2.5, "text": "Hold E  Fix %s (%s)" % [called.to_lower(), Data.cost_text(cost)]}
		return {"text": "%s could go again. It needs %s" % [called.replace("The ", "This "), Data.cost_text(cost)]}
	var local := v.global_transform.affine_inverse() * at
	var legs := v.kind == "pushbike"
	var back := local.z > (0.55 if v.spec.sit < 4 and not v.spec.has("open") else 1.2)
	if not legs and v.fuel < 90.0 and who.count("fuel") > 0 and (back or v.fuel < 1.0 or v.spec.has("open") and (who.crouching or v.fuel < 25.0)):
		return {"act": "fuel", "ride": v.num, "hold": 1.2, "text": "Hold E  Pour in a can of fuel (tank %d%%)" % int(v.fuel)}
	var seat := _free_seat(v, local)
	if seat < 0:
		return {"text": "%s is full" % called}
	return {"act": "seat", "id": seat, "ride": v.num, "text": "E  %s%s" % [("Ride" if v.spec.track == 0.0 else "Drive") if seat == 0 else ("Hop in the tray" if v.kind == "ute" and seat > 1 else ("Hop on the back" if v.spec.has("open") else "Ride along")), "" if legs else "     Fuel %d%%" % int(v.fuel)]}

## The driver's seat first, unless you're at the back.
func _free_seat(v: Ute, local: Vector3) -> int:
	var order := range(v.seats.size())
	if v.seats.size() == 4:
		order = [2, 3, 0, 1] if local.z > 0.55 else ([1, 0, 2, 3] if local.x < 0.0 and v.seats[0] != 0 else [0, 1, 2, 3])
	for i in order:
		if v.seats[i] == 0:
			return i
	return -1

## What somebody is sitting in, or null.
func ride_of(peer: int) -> Ute:
	for v in rides:
		if v.seat_of(peer) >= 0:
			return v
	return null

func interact(info: Dictionary) -> void:
	match info.act:
		"chest": hud.open_chest(info.id)
		"tank": rpc_id(1, "req_tank", info.id)
		"garden": rpc_id(1, "req_garden", info.id)
		"turret":
			var n := mini(me.count("ammo_9mm"), mini(Data.TURRET.load, Data.TURRET.holds - int(pieces[info.id].num) if pieces.has(info.id) else 0))
			if n > 0:
				me.add("ammo_9mm", -n)
				rpc_id(1, "req_turret", info.id, n)
		"drop": rpc_id(1, "req_drop", info.id)
		"carve": wild.rpc_id(1, "req_carve", info.id)
		"seat": rpc_id(1, "req_seat", info.id, info.get("ride", 0))
		"fix":
			if me.can_pay(rides[info.get("ride", 0)].spec.fix):
				me.pay(rides[info.get("ride", 0)].spec.fix)
				rpc_id(1, "req_fix_ute", info.get("ride", 0))
		"fuel":
			me.add("fuel", -1)
			rpc_id(1, "req_fuel", info.get("ride", 0))
		"loot": rpc_id(1, "req_loot", info.id)
		"pick":
			if crop_of(info.id):
				rpc_id(1, "req_harvest", info.id, crop_of(info.id).node.global_position + Vector3.UP * 0.5)
		"stoke":
			var coal: bool = pieces.has(info.id) and pieces[info.id].kind == "furnace" and me.count("coal") > 0
			if me.count("coal" if coal else "wood") > 0:
				me.add("coal" if coal else "wood", -1)
				rpc_id(1, "req_stoke", info.id, coal)
		"gen":
			if me.count("fuel") > 0:
				me.add("fuel", -1)
				rpc_id(1, "req_gen", info.id)
				progress("power")
		"shells":
			var k := mini(me.count("shells"), Data.SHOT_TRAP.holds - int(pieces[info.id].num) if pieces.has(info.id) else 0)
			if k > 0:
				me.add("shells", -k)
				rpc_id(1, "req_shells", info.id, k)
		"sleep": rpc_id(1, "req_sleep", true)
		"scoop":
			me.add("dirty_water", 1)
			Game.play("eat", -4.0, 0.7)
			hud.toast("+1 dirty water. Boil it at a campfire before you drink it")
		"fish":
			if randf() < 0.62:
				me.add("fish", 1)
				me.gain(4)
				Game.play("pickup", -4.0)
				hud.toast("Got one! +1 raw fish. Grill it at a campfire")
				progress("fish")
			else:
				Game.play("cloth", -6.0, 0.7)
				hud.toast("It got away")
			marks.splash(info.at)
			Game.play_at(self, "splash", info.at, -4.0, 30.0)
		"door": rpc_id(1, "req_door", info.id)
		"bag": rpc_id(1, "req_take_bag", info.id)
		"revive": rpc_id(1, "req_revive", info.id)
		"bed":
			me.bed = info.id
			Game.play("cloth", -4.0)
			hud.toast("You will wake up here if you die")
			progress("bed")

# === breakable town buildings ===========================================

@rpc("any_peer", "call_local", "reliable")
func req_wall(id: int, dmg: float, pos: Vector3) -> void:
	if is_host():
		damage_wall(id, clampf(dmg, 0.0, 120.0), pos)

@rpc("any_peer", "call_local", "reliable")
func req_glass(id: int, pos: Vector3) -> void:
	if is_host() and id >= 0 and wall_of(id) and wall_of(id).glass:
		_all("wall_state", [id, wall_of(id).hp, false, pos])
		req_noise(pos, 16.0)

func damage_wall(id: int, dmg: float, pos: Vector3) -> void:
	var w := wall_of(id)
	if w == null or w.broken():
		return
	_all("wall_state", [id, maxf(0.0, w.hp - dmg), false, pos])
	if w.broken():
		req_noise(pos, 30.0)

## from = where the blow came from; INF means "it was already like this".
@rpc("authority", "reliable")
func wall_state(id: int, hp: float, glass: bool, from: Vector3) -> void:
	if id >= 10000:
		away.walls[id] = [hp, glass]
	var w := wall_of(id)
	if w == null:
		return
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
		marks.wipe(w.centre(), 1.9)
		if fresh:
			Game.play_at(self, "break", w.centre(), 1.0, 50.0, 0.85)
			dust(w.centre(), 1.6)
			debris.wall(w, from)
		_open_nav(w.solids, w.house.get_parent())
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
func _open_nav(rects: Array[Rect2], whose: TownMap) -> void:
	for r in rects:
		whose.solid.erase(r)
	var g: AStarGrid2D = whose.grid if whose is Settlement else nav
	if not is_host() or g == null:
		return
	for r in rects:
		var a := Vector2i((r.position / Data.NAV).floor()) - Vector2i.ONE
		var b := Vector2i((r.end / Data.NAV).ceil()) + Vector2i.ONE
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1):
				if g.is_in_bounds(x, y):
					var cell := Rect2(Vector2(x, y) * Data.NAV - Vector2(0.5, 0.5), Vector2.ONE)
					g.set_point_solid(Vector2i(x, y), whose.solid.any(func(q): return q.intersects(cell)))

# --- finding a thing by its number, whichever town it is in --------------

func wall_of(id: int) -> TownWall:
	if id < 10000:
		return town.walls[id] if id >= 0 and id < town.walls.size() else null
	var t := outback.site_of(id)
	return t.walls[id - t.base] if t and id - t.base < t.walls.size() else null

func prop_of(id: int) -> Prop:
	if id < 10000:
		return town.props[id] if id >= 0 and id < town.props.size() else null
	var t := outback.site_of(id)
	return t.props[id - t.base] if t and id - t.base < t.props.size() else null

## {} when it isn't loaded.
func box_of(id: int) -> Dictionary:
	if id < 10000:
		return containers[id] if id >= 0 and id < containers.size() else {}
	return outback.boxes.get(id, {})

func crop_of(id: int) -> Dictionary:
	if id < 10000:
		return harvest[id] if id >= 0 and id < harvest.size() else {}
	return outback.crops.get(id, {})

func town_wall_between(a: Vector3, b: Vector3) -> int:
	var h := _ray(a, b, 1)
	return h.collider.get_meta("wid") if h and h.collider.has_meta("wid") else -1

# === everything else you can smash =======================================

@rpc("any_peer", "call_local", "reliable")
func req_prop(id: int, dmg: float, pos: Vector3) -> void:
	if is_host():
		damage_prop(id, clampf(dmg, 0.0, 200.0), pos, _from())

func damage_prop(id: int, dmg: float, pos: Vector3, who := 0) -> void:
	var p := prop_of(id)
	if p == null or p.broken():
		return
	_all("prop_state", [id, maxf(0.0, p.hp - dmg), pos])
	req_noise(pos, 12.0)
	if not p.broken():
		return
	if Data.BLAST.has(p.kind):
		# the next one along goes a moment later
		var at := p.middle()
		get_tree().create_timer(0.16 if who else randf_range(0.15, 0.45), false).timeout.connect(func(): blast(at, p.kind, who))
	elif who and players.has(who):
		var got: Dictionary = _roll_loot(p.info().loot) if p.info().has("loot") else p.info().give
		if got:
			rpc_id(who, "give", got, "smash")

@rpc("authority", "reliable")
func prop_state(id: int, hp: float, from: Vector3) -> void:
	if id >= 10000:
		away.props[id] = hp
	var p := prop_of(id)
	if p == null or p.broken():
		return
	var fresh := from.is_finite()
	p.set_hp(hp, debris, from)
	var made: String = p.info().made
	if fresh:
		var at := p.middle()
		var col: Color = {"wood": Color("b08a58"), "metal": Color("9aa0a0"), "soft": Color("a59c8a"), "glass": Color("b9d2d0")}[made]
		burst(from if from.distance_to(at) < 3.0 else at, col, 14 if p.broken() else 5, 2.6)
		if p.broken():
			Game.play_at(self, {"metal": "clang", "glass": "glass"}.get(made, "break"), at, 0.0, 45.0, 0.8 if made == "metal" else 1.05)
			if p.info().hp >= 60:
				dust(at, 1.1)
		else:
			p.rattle()
			Game.play_at(self, {"metal": "clang", "wood": "chop", "glass": "thud"}.get(made, "thud"), from, -4.0, 30.0, 0.95)
	if p.broken():
		marks.wipe(p.middle(), 0.9)
		if p.keep == 0:
			_open_nav(p.rects, p.get_parent())

## Fuel, gas and home-made bombs. Hurts everything near it, and sets off more.
func blast(at: Vector3, kind: String, who := 0) -> void:
	var r: float = Data.BLAST[kind][0]
	var most: float = Data.BLAST[kind][1]
	_all("boom", [at, r, kind])
	req_noise(at, 80.0)
	var near := func(p: Vector3) -> float: return clampf(1.0 - p.distance_to(at) / r, 0.0, 1.0)
	for id in players:
		var k: float = near.call(players[id].global_position + Vector3.UP * 0.9)
		if k > 0.0 and players[id].alive():
			hurt_player(id, 8.0 + 55.0 * k, at)
	for z in foes():
		var k: float = near.call(z.global_position + Vector3.UP * 0.9)
		if k > 0.0:
			_hit_zombie(z, most * (0.35 + 0.65 * k), z.global_position + Vector3.UP, "blast", at, who)
	for p in pieces.values():
		var k: float = near.call(p.middle() + Vector3.UP * 0.8)
		if k > 0.0 and not p.flat:
			damage_piece(p.pid, most * 0.7 * k)
	for place in outback.places_near(at, 30.0):
		for w in place.walls:
			var k: float = near.call(w.centre())
			if k > 0.0:
				damage_wall(w.wid, most * 0.8 * k, at)
		for p in place.props:
			if not p.broken() and p.position.distance_to(at) < r + 3.0:
				var k: float = near.call(p.middle())
				if k > 0.0:
					damage_prop(p.id, most * (0.3 + k), at)
	if kind in ["fuel_drum", "gas"]:
		var g := _ray(at + Vector3.UP * 0.2, at + Vector3.DOWN * 3.0, 1 | 8)
		_all("hazard", ["fire", (g.position if g else Vector3(at.x, 0.0, at.z)) + Vector3.UP * 0.04, 2.0 if kind == "fuel_drum" else 1.3, 6.0, who])
	# and it leaves a hole in the ground
	var hole := {"bomb": 1.9, "mine": 1.4, "fuel_drum": 1.5}.get(kind, 0.0) as float
	if hole > 0.0:
		var q := PackedFloat32Array([at.x, at.y + hole * 0.25, at.z, hole])
		if town.dig.why_not(false, Dig.BALL, q) == "" and _dig_block(Dig.bounds(Dig.BALL, q)) == "":
			_all("ground", [false, Dig.BALL, q])

@rpc("authority", "reliable")
func boom(at: Vector3, r: float, _kind: String) -> void:
	Game.play_at(self, "boom", at, 6.0, 160.0)
	marks.fireball(at, r)
	dust(at, r * 0.7)
	for i in int(14 * debris.share()):
		debris.box(Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), at + Vector3(randf_range(-0.3, 0.3), 0.2, randf_range(-0.3, 0.3))), Vector3(randf_range(0.05, 0.3), 0.02, randf_range(0.05, 0.22)), Color("3a3230"), LP.RUST, at - Vector3.UP * 0.5, randf_range(4.0, 9.0))
	if me:
		var far := me.global_position.distance_to(at)
		if far < 30.0:
			me.shake_t = maxf(me.shake_t, lerpf(1.1, 0.1, far / 30.0))

# === water: fill a bottle, or fish =======================================

func _look_water(from: Vector3, dir: Vector3, until: Vector3, who: Player) -> Dictionary:
	if dir.y > -0.05:
		return {}
	var t := (from.y - Nature.WATER_Y) / -dir.y
	var at := from + dir * t
	var wet := Land.pond_at(at, -1.0)
	if wet and t <= 11.0 and t < from.distance_to(until) + 1.2:
		pass
	elif t > 11.0 or not Nature.in_dam(at) or t > from.distance_to(until) + 0.3 and until.y > Nature.WATER_Y + 0.05 and not (Nature.in_dam(until) and absf(until.y) < 0.02):      # the flat ground carries on over the dam
		return {}
	if wet.is_empty() and Vector2(at.x - Nature.DAM.x, at.z - Nature.DAM.z).length() > Nature.DAM_R - 1.2:
		return {}
	if t < 3.2:
		return {"act": "scoop", "id": "water", "hold": 0.9, "text": "Hold E  Fill a bottle with dirty water%s" % ("" if who.count("rod") == 0 else "     Look further out to fish")}
	if who.count("rod") > 0:
		return {"act": "fish", "id": "water", "at": at, "hold": 5.0, "text": "Hold E  Fish"}
	return {}

# === fires, sleep ========================================================

func fire_near(pos: Vector3, reach: float) -> Piece:
	for p in pieces.values():
		if p.kind in Data.FIRES and p.num > 0.0 and p.global_position.distance_to(pos) < reach:
			return p
	return null

## What you can make here: {"workbench": true, "campfire": false}
func nearby(pos: Vector3) -> Dictionary:
	return {"workbench": piece_kind_near(pos, "workbench", 4.0), "campfire": pieces.values().any(func(p): return p.kind in ["campfire", "stove"] and p.num > 0.0 and p.global_position.distance_to(pos) < 4.0),
		"furnace": pieces.values().any(func(p): return p.kind == "furnace" and p.num > 0.0 and p.global_position.distance_to(pos) < 4.0)}

func hazards_near(pos: Vector3) -> bool:
	return get_tree().get_nodes_in_group("fires").any(func(h): return h.global_position.distance_to(pos) < 4.0)

## Did one of them do that, close up?
func bitten(from: Vector3) -> bool:
	return zombies.values().any(func(z): return z.global_position.distance_to(from) < 1.6) and me.global_position.distance_to(from) < 3.5

func under_roof(pos: Vector3) -> bool:
	return not _ray(pos + Vector3.UP * 1.0, pos + Vector3.UP * 12.0, 1 | 8).is_empty()

@rpc("any_peer", "call_local", "reliable")
func req_stoke(pid: String, coal := false) -> void:
	if is_host() and pieces.has(pid) and pieces[pid].kind in Data.FIRES:
		_all("piece_num", [pid, minf(Data.FIRE.most, pieces[pid].num + (Data.FIRE.coal if coal else Data.FIRE.wood))])
		_all("fx_stoke", [pid])

@rpc("authority", "reliable")
func fx_stoke(pid: String) -> void:
	if pieces.has(pid):
		Game.play_at(self, "whoosh", pieces[pid].global_position, -14.0, 20.0, 1.4)
		burst(pieces[pid].global_position + Vector3.UP * 0.6, Color("ffb25a"), 8, 2.2, true)

func sleep_why_not(p: Player) -> String:
	if clock < 20.0 and clock >= 5.0:
		return "You can sleep here after dark"
	if _horde_left > 0 or zombies.values().any(func(z): return z.horde and not z.dead) or is_host() == false and Data.is_horde_night(day) and clock >= 20.0:
		return "Nobody sleeps on a horde night"
	for z in zombies.values():
		if z.global_position.distance_to(p.global_position) < 18.0:
			return "Too close to them to sleep"
	return ""

@rpc("any_peer", "call_local", "reliable")
func req_sleep(on: bool) -> void:
	var who := _from()
	if not is_host() or not players.has(who):
		return
	if on and sleep_why_not(players[who]) != "":
		rpc_id(who, "note", sleep_why_not(players[who]))
		return
	var list := sleepers.duplicate()
	list.erase(who)
	if on:
		list.append(who)
	_all("asleep", [list, _all_in_bed(list)])

func _all_in_bed(list: Array) -> bool:
	return not list.is_empty() and players.keys().all(func(id): return id in list or not players[id].alive())

@rpc("authority", "reliable")
func asleep(list: Array, all_: bool) -> void:
	sleepers = list
	fast = all_
	if me:
		var was := me.sleeping
		me.sleeping = me.peer in list
		if me.sleeping and not was:
			Game.play("cloth", -6.0)
			if not all_:
				hud.toast("In bed. The night passes once everyone is asleep. Move to get up", 5.0)
		elif was and not me.sleeping and not Data.is_night(clock):
			me.slept()

func _sleep_tick() -> void:
	if sleepers.is_empty():
		return
	var list := sleepers.filter(func(id): return players.has(id) and players[id].alive())
	if clock >= 6.0 and clock < 20.0:
		list = []
	else:
		for z in zombies.values():
			if list.any(func(id): return z.global_position.distance_to(players[id].global_position) < 9.0):
				list = []
				_all("announce", ["Something is outside", "You wake with a start", ""])
				break
	if list != sleepers or _all_in_bed(list) != fast:
		_all("asleep", [list, _all_in_bed(list)])

# === trees, wrecks, containers, bags ====================================

func _make_props() -> void:
	for i in town.harvest.size():
		harvest.append(make_crop(town.harvest[i], i, self))
	for i in town.containers.size():
		containers.append(make_box(town.containers[i], i, self))

static var _trees := {}
static var _rocks := {}
## Anything that can be chopped, stripped, mined or picked. i is its number.
func make_crop(s: Dictionary, i: int, parent: Node) -> Dictionary:
	if s.kind == "berries":
		return _berry_bush(s, i, parent)
	var b := StaticBody3D.new()
	b.collision_layer = 1 | 32
	b.collision_mask = 0
	b.position = s.pos
	b.rotation.y = s.yaw
	b.set_meta("hid", i)
	var mi: Node3D
	match s.kind:
		"tree":
			if not _trees.has(s.look):
				_trees[s.look] = [TownMap.tree_mesh(s.look), TownMap.tree_mesh(s.look, true), Nature._mulga(0), Nature.plant_material(0.12)]
				_trees[s.look][3].set_shader_parameter("reach", 1500.0)
			mi = MeshInstance3D.new()
			mi.mesh = _trees[s.look][0]
			mi.visibility_range_end = 38.0
			var far := MeshInstance3D.new()
			far.mesh = _trees[s.look][1]
			far.visibility_range_begin = 38.0
			mi.add_child(far)
			if i >= Outback.WILD:          # further still, the same shape the horizon is dotted with
				far.visibility_range_end = 150.0
				var dot := MeshInstance3D.new()
				dot.mesh = _trees[s.look][2]
				dot.material_override = _trees[s.look][3]
				dot.scale = Vector3.ONE * 1.9
				dot.visibility_range_begin = 150.0
				dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.add_child(dot)
			mi.scale = Vector3.ONE * (0.85 + 0.35 * fposmod(s.yaw * 7.3, 1.0))
			BuildKit.add_box_shape(b, Transform3D(), Vector3(0, 1.5, 0), Vector3(0.45, 3.0, 0.45))
		"wreck":
			mi = CarArt.create(s.look)
			BuildKit.add_box_shape(b, Transform3D(), Vector3(0, 0.5, 0), Vector3(1.8, 1.0, 4.3))
			BuildKit.add_box_shape(b, Transform3D(), Vector3(0, 1.1, 0.0), Vector3(1.4, 0.75, 1.9))
		"boulder", "mound":
			var key := "%s%d" % [s.kind, s.look]
			if not _rocks.has(key):
				_rocks[key] = Nature._rock(s.look) if s.kind == "boulder" else Nature.termites(s.look)
			mi = MeshInstance3D.new()
			mi.mesh = _rocks[key]
			mi.visibility_range_end = 220.0
			mi.scale = Vector3.ONE * s.size
			b.position.y -= 0.12 * s.size
			if s.kind == "boulder":
				BuildKit.add_box_shape(b, Transform3D(Basis(Vector3.UP, 0.4), Vector3.ZERO), Vector3(0, 0.34, 0) * s.size, Vector3(1.35, 0.72, 1.1) * s.size)
			else:
				BuildKit.add_box_shape(b, Transform3D(), Vector3(0, 0.55, 0) * s.size, Vector3(0.6, 1.3, 0.6) * s.size)
	b.add_child(mi)
	parent.add_child(b)
	return {"node": b, "mesh": mi, "spec": s, "hits": 0}

func make_box(s: Dictionary, i: int, parent: Node) -> Dictionary:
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
	parent.add_child(b)
	return {"node": b, "mesh": mi, "spec": s, "open": false}

## Leaves that stay, and berries that go when somebody picks them.
func _berry_bush(s: Dictionary, i: int, parent: Node) -> Dictionary:
	var b := StaticBody3D.new()
	b.collision_layer = 16
	b.collision_mask = 0
	b.position = s.pos
	b.rotation.y = s.yaw
	b.set_meta("hid", i)
	var lp := LP.new(900 + i)
	var fruit := LP.new(950 + i)
	fruit.mat = LP.PLASTIC
	var k := Dressing.Kit.new(lp, Vector3.ZERO, 0.0)
	for q in 3:
		var at := Vector3(cos(q * 2.1) * 0.28, 0.12, sin(q * 2.1) * 0.28)
		town.dressing._shrub(k, at, 0.42, lp.rng)
		for n in 9:
			var d := Vector3(lp.rng.randf_range(-1, 1), lp.rng.randf_range(0.1, 1), lp.rng.randf_range(-1, 1)).normalized()
			fruit.ball(at + d * Vector3(0.46, 0.60, 0.46), Vector3.ONE * lp.rng.randf_range(0.024, 0.036), Color("8c1f3a").lerp(Color("4a1c4f"), lp.rng.randf()), 7, 5)
	var leaves := lp.node()
	var mi := fruit.node()
	for m in [leaves, mi]:
		m.visibility_range_end = 60.0
		b.add_child(m)
	BuildKit.add_box_shape(b, Transform3D(), Vector3(0, 0.45, 0), Vector3(1.1, 0.9, 1.1))
	parent.add_child(b)
	return {"node": b, "mesh": mi, "spec": s, "hits": 0}

@rpc("any_peer", "call_local", "reliable")
func req_loot(i: int) -> void:
	var box := box_of(i)
	if not is_host() or box.is_empty() or box.open:
		return
	_all("set_container", [i, true])
	var got := _roll_loot(box.spec.kind)
	rpc_id(_from(), "give", got, "loot")

@rpc("authority", "reliable")
func set_container(i: int, open: bool) -> void:
	if i >= 10000:
		if open:
			away.open[i] = true
		else:
			away.open.erase(i)
	var c := box_of(i)
	if c and c.open != open:
		c.open = open
		c.mesh.mesh = TownMap.container_mesh(c.spec.look, open)[0]
		if open:
			Game.play_at(self, "door", c.node.global_position + Vector3.UP, -8.0, 14.0)

@rpc("authority", "call_local", "reliable")
func give(got: Dictionary, why: String) -> void:
	if me == null:
		return
	var parts := PackedStringArray()
	if why in ["loot", "harvest", "smash", "dig"]:
		got = got.duplicate()
		for k in got:
			if not Data.single(k):
				var more: float = got[k] * me.skill("scav")
				got[k] += int(more) + int(randf() < fposmod(more, 1.0))
		if why != "dig" or randf() < 0.34:
			me.gain(4 if why == "loot" else 1)
	for k in got:
		if Data.single(k) and me.count(k) > 0:
			parts.append("spare %s (left behind)" % String(Data.ITEMS[k].name).to_lower())
			continue
		me.add(k, got[k])
		parts.append("+%d %s" % [got[k], String(Data.ITEMS[k].name).to_lower()])
	hud.toast("  ".join(parts), 3.5 if why != "dig" else 1.3)
	Game.play("pickup", -6.0 if why != "dig" else -14.0)
	if why == "loot":
		progress("loot")
	elif why == "harvest" and me.count("wood") >= 16:
		progress("wood")
	elif why == "drop":
		progress("drop")
	elif why == "smash":
		progress("smash")

@rpc("any_peer", "call_local", "reliable")
func req_harvest(i: int, pos: Vector3, hard := 1) -> void:
	var h := crop_of(i)
	if not is_host() or h.is_empty():
		return
	var info: Dictionary = Data.HARVEST[h.spec.kind]
	var times := clampi(hard, 1, 2)
	if h.hits >= info.hits:
		if h.spec.kind in ["wreck", "berries"]:
			rpc_id(_from(), "note", "Nothing useful left on this wreck today" if h.spec.kind == "wreck" else "Picked bare. More tomorrow")
		return
	times = mini(times, info.hits - h.hits)
	_all("set_harvest", [i, h.hits + times, pos])
	rpc_id(_from(), "give", {info.item: info.per_hit * times}, "harvest")
	req_noise(pos, 12.0)

@rpc("authority", "call_local", "reliable")
func note(text: String) -> void:
	hud.toast(text)

@rpc("authority", "reliable")
func set_harvest(i: int, hits: int, pos: Vector3) -> void:
	if i >= 10000:
		if hits > 0:
			away.hits[i] = hits
		else:
			away.hits.erase(i)
	var h := crop_of(i)
	if h.is_empty():
		return
	var tree: bool = h.spec.kind == "tree"
	h.hits = hits
	if h.spec.kind in ["boulder", "mound"]:
		var most: int = Data.HARVEST[h.spec.kind].hits
		if pos != Vector3.ZERO:
			Game.play_at(self, "clang" if h.spec.kind == "boulder" else "chop", pos, -5.0, 28.0, 0.7)
			burst(pos, Color("a5714c"), 9, 2.5)
		h.mesh.scale = Vector3.ONE * h.spec.size * lerpf(1.0, 0.55, float(hits) / most)
		h.mesh.visible = hits < most
		h.node.collision_layer = (1 | 32) if hits < most else 0
		return
	if h.spec.kind == "berries":
		h.mesh.visible = hits == 0
		if pos != Vector3.ZERO:
			Game.play_at(self, "cloth", pos, -8.0, 12.0)
		return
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
	# from up here a floor goes over the hole, not into it
	if slot == "f" and l < 0 and from.y > 0.7 and dir.y < -0.05:
		var over := from + dir * (from.y / -dir.y)
		if over.distance_to(from) < 7.0:
			l = 0
			x = floori(over.x / 3.0)
			z = floori(over.z / 3.0)
	elif slot != "f" and l == -1 and at.y > -1.4:
		l = 0
	l = clampi(l, -2, 4)
	if slot != "w":
		return {"x": x, "l": l, "z": z, "r": p.build_rot if slot == "o" or kind in ["roof", "hatch"] else 0}
	if hit_wall and l == (h.collider as Piece).level + 1:
		var w := h.collider as Piece
		return {"x": w.gx, "l": l, "z": w.gz, "r": w.rot}
	var fx := near.x / 3.0 - x
	var fz := near.z / 3.0 - z
	var opts := [[fz, x, z, 0], [1.0 - fz, x, z + 1, 0], [fx, x, z, 1], [1.0 - fx, x + 1, z, 1]]
	opts.sort_custom(func(a, b): return a[0] < b[0])
	return {"x": opts[0][1], "l": l, "z": opts[0][2], "r": opts[0][3]}

func why_not(kind: String, x: int, l: int, z: int, r: int) -> String:
	if l < -2 or l > 4 or not Land.inside(Vector3(x * 3.0, 0, z * 3.0), 40.0):
		return "Too far out"
	if not Land.in_core(x * 3.0, z * 3.0) and not Dig.inside(Dig.tile_of(x * 3.0 + 1.5, z * 3.0 + 1.5)):
		return "The ground is too uneven to build on here"
	if pieces.has(Piece.slot_id(kind, x, l, z, r)):
		return "Something is already there"
	var slot: String = Data.PIECES[kind].slot
	var t := Piece.place_xform(kind, x, l, z, r)
	# earth in the way?
	for c in {"w": [[0.5, 1.0], [1.5, 1.0], [2.5, 1.0], [1.5, 2.2]], "f": [[0.0, 0.0], [-0.9, -0.9], [0.9, 0.9], [-0.9, 0.9], [0.9, -0.9]], "o": [[0.0, 0.0], [0.5, 0.3], [-0.5, -0.3]]}[slot]:
		if slot == "w":
			if kind in ["lowwall", "rail"] and c[1] > 2.0:
				continue
			if town.dig.solid(t * Vector3(c[0], c[1], 0.45)) and town.dig.solid(t * Vector3(c[0], c[1], -0.45)):
				return "Dig that out first"
		elif town.dig.solid(t * Vector3(c[0], 0.5 if slot == "f" else 0.75, c[1])):
			return "Dig that out first"
	if not _held_up(kind, x, l, z, r):
		return "Needs a wall or floor to hold it up" if l > 0 else "Needs firm ground, a wall or a floor under it"
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	var centre := Vector3(0, 0.7, 0)
	match slot:
		"w":
			box.size = Vector3(1.0, 1.8, 0.1)
			centre = Vector3(1.5, 1.2, 0)
		"f":
			box.size = Vector3(2.5, 0.4, 2.5) if l <= 0 else Vector3(2.4, 0.06, 2.4)
			centre = Vector3(0, 0.4, 0) if l <= 0 else Vector3(0, 0.05, 0)
		"o":
			box.size = Vector3(0.9, 1.0, 0.9) if kind in ["lantern", "campfire", "bedroll", "turret", "tank", "flood", "stove", "mine", "ladder", "pillar", "bell", "lamp", "decoy", "pump", "shotgun_trap", "generator", "flame_trap"] else Vector3(1.9, 1.0, 1.2)
	q.shape = box
	q.transform = Transform3D(t.basis, t * centre)
	q.collision_mask = 32 | Ute.LAYER
	var space := get_world_3d().direct_space_state
	if not space.intersect_shape(q, 1).is_empty():
		return "Something is in the way"
	if slot != "f" and not kind in Data.FLAT:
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
		if reach.has(s[0]) and reach[s[0]] + s[1] <= 2 and (not s[0].begins_with("o") or pieces[s[0]].kind in ["stairs", "pillar"]):
			ok = true
	ok = ok or on_earth(kind, x, l, z, r)
	probe.free()
	return ok

## Is there ground to stand on right under it?
func on_earth(kind: String, x: int, l: int, z: int, r: int) -> bool:
	if l > 0:
		return false
	var slot: String = Data.PIECES[kind].slot
	if l == 0 and not town.dig.tiles.has(Dig.tile_of(x * 3.0 + 1.5, z * 3.0 + 1.5)) and slot != "w":
		return true
	var t := Piece.place_xform(kind, x, l, z, r)
	var n := 0
	for c in {"w": [[0.25, 0.0], [0.9, 0.3], [1.5, -0.3], [2.1, 0.3], [2.75, 0.0]], "f": [[0, 0], [1.3, 0], [-1.3, 0], [0, 1.3], [0, -1.3], [1.3, 1.3], [-1.3, 1.3], [1.3, -1.3], [-1.3, -1.3]], "o": [[0, 0], [0.5, 0], [-0.5, 0], [0, 0.5], [0, -0.5]]}[slot]:
		if town.dig.solid(t * Vector3(c[0], -0.45, c[1])) or town.dig.solid(t * Vector3(c[0], -0.85, c[1])):
			n += 1
	return n >= (2 if slot != "f" else 1)

## slot id -> how many floors it hangs out from something solid below
func _support_map() -> Dictionary:
	var reach := {}
	for p in pieces.values():
		if on_earth(p.kind, p.gx, p.level, p.gz, p.rot):
			reach[p.pid] = 0
	var changed := true
	while changed:
		changed = false
		for p in pieces.values():
			if reach.get(p.pid, 99) == 0:
				continue
			for s in p.supports():
				if not reach.has(s[0]) or (s[0].begins_with("o") and not pieces[s[0]].kind in ["stairs", "pillar"]):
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
	_all("add_piece", [kind, x, l, z, r, 0, false])
	var pid := Piece.slot_id(kind, x, l, z, r)
	if pieces.has(pid):
		pieces[pid].owner_id = _from()
		if kind in Data.FIRES:
			_all("piece_num", [pid, Data.FIRE.start])
	rpc_id(_from(), "placed", kind)

@rpc("authority", "call_local", "reliable")
func placed(kind: String) -> void:
	done_goals["n_built"] = done_goals.get("n_built", 0) + 1
	if done_goals["n_built"] >= 5:
		progress("build")
	if kind == "workbench":
		progress("bench")
	if kind == "furnace":
		progress("furnace")
	if me and me.global_position.y < -1.5:
		progress("cellar")
	if me:
		me.gain(3)

@rpc("authority", "reliable")
func add_piece(kind: String, x: int, l: int, z: int, r: int, metal: int, quiet: bool) -> void:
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
		_all("piece_state", [pid, p.metal + (1 if to_metal and p.can_metal() else 0), p.max_hp, true])

@rpc("authority", "reliable")
func piece_state(pid: String, metal: int, hp: float, fixed: bool) -> void:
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
	if is_host() and pieces.has(pid) and pieces[pid].kind in Data.DOORS:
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
	_spill(pid)
	_all("remove_piece", [pid])
	# anything left hanging in the air comes down too
	var reach := _support_map()
	for id in pieces.keys():
		if not reach.has(id):
			_spill(id)
			_all("remove_piece", [id])

## A broken chest leaves what was in it.
func _spill(pid: String) -> void:
	var p: Piece = pieces.get(pid)
	if p and p.store:
		req_bag(p.global_position + Vector3(0, 0.05, 0), p.store)
	if p and p.kind == "turret" and p.num >= 1.0:
		req_bag(p.global_position + Vector3(0, 0.05, 0), {"ammo_9mm": int(p.num)})
	if p and p.kind == "shotgun_trap" and p.num >= 1.0:
		req_bag(p.global_position + Vector3(0, 0.05, 0), {"shells": int(p.num)})

@rpc("authority", "reliable")
func remove_piece(pid: String) -> void:
	var p: Piece = pieces.get(pid)
	if p == null:
		return
	var at := p.global_transform * Vector3(1.5 if pid.begins_with("w") else 0.0, 1.2, 0)
	Game.play_at(self, "break", at, 0.0, 45.0)
	burst(at, Color("9aa0a0") if p.metal else Color("a07a4c"), 14, 4.0)
	for i in int(12 * debris.share()):
		var flat := p.flat
		var spot := Vector3(randf_range(-1.3, 1.3), 0.1, randf_range(-1.3, 1.3)) if not p.pid.begins_with("w") else Vector3(randf_range(0.3, 2.7), randf_range(0.2, 2.8), 0)
		debris.box(p.global_transform * Transform3D(Basis(), spot), Vector3(randf_range(0.5, 1.3), 0.05 if flat else 0.26, 0.26 if flat else 0.05), Color("7f8a8e") if p.metal else Color("a07a4c"), LP.METAL if p.metal else LP.WOOD, at, 2.4)
	weather.roofs_changed.call_deferred()
	marks.wipe(at, 1.7)
	pieces.erase(pid)
	p.queue_free()
	_refresh_nav()

func piece_near(pos: Vector3, reach: float) -> String:
	var best := ""
	for p in pieces.values():
		if p.flat or absf(p.global_position.y - pos.y) > 1.7:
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
	return Vector2i(roundi(p.x / Data.NAV), roundi(p.z / Data.NAV))

static func set_up_grid(g: AStarGrid2D, region: Rect2i, solid: Array[Rect2]) -> void:
	g.region = region
	g.cell_size = Vector2(Data.NAV, Data.NAV)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	for r in solid:
		var a := Vector2i((r.position / Data.NAV).floor()) - Vector2i.ONE
		var b := Vector2i((r.end / Data.NAV).ceil()) + Vector2i.ONE
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1):
				if g.is_in_bounds(x, y) and r.intersects(Rect2(Vector2(x, y) * Data.NAV - Vector2(0.5, 0.5), Vector2.ONE)):
					g.set_point_solid(Vector2i(x, y))

## The path grid this cell is in: Pinebrook's, another town's, or none in the bush.
func grid_at(id: Vector2i) -> AStarGrid2D:
	return nav if nav.is_in_boundsv(id) else outback.grid_at(id)

func blocked(p: Vector3) -> bool:
	var id := _nav_id(p)
	var g := grid_at(id)
	return g != null and g.is_point_solid(id)

func _refresh_nav() -> void:
	if not is_host():
		return
	for id in _nav_touched:
		var g := grid_at(id)
		if g:
			g.set_point_weight_scale(id, 1.0)
	_nav_touched.clear()
	var w := _nav_dug.duplicate()
	for p in pieces.values():
		if p.level != 0 or p.flat:
			continue
		var cost: float = Data.PIECES[p.kind].nav
		if p.pid.begins_with("w"):
			for i in 3:
				var id := Vector2i(p.gx * 2 + (i if p.rot == 0 else 0), p.gz * 2 + (i if p.rot == 1 else 0))
				var c := 16.0 if i != 1 else (1.0 if p.is_open else cost * (2.0 if p.metal else 1.0))
				w[id] = maxf(w.get(id, 1.0), c)
		elif cost > 0.0:
			var id := Vector2i(p.gx * 2 + 1, p.gz * 2 + 1)
			w[id] = maxf(w.get(id, 1.0), cost)
	for id in w:
		var g := grid_at(id)
		if g:
			g.set_point_weight_scale(id, w[id])
			_nav_touched.append(id)

func _open_id(nav_: AStarGrid2D, p: Vector3) -> Vector2i:
	var id := _nav_id(p)
	if not nav_.is_in_boundsv(id) or not nav_.is_point_solid(id):
		return id
	for r in [1, 2]:
		var best := Vector2i(999, 999)
		var bd := 99.0
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				var q := id + Vector2i(x, y)
				if nav_.is_in_boundsv(q) and not nav_.is_point_solid(q):
					var d := (Vector2(q) * Data.NAV).distance_to(Vector2(p.x, p.z))
					if d < bd:
						bd = d
						best = q
		if bd < 99.0:
			return best
	return id

func find_path(a: Vector3, b: Vector3) -> PackedVector2Array:
	var nav_ := grid_at(_nav_id(a))
	if nav_ == null:
		nav_ = grid_at(_nav_id(b))
		if nav_ == null:
			return PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z)])      # open country: straight there
	# one end may lie outside this grid: go by way of its edge
	var box := Rect2(Vector2(nav_.region.position) * Data.NAV, Vector2(nav_.region.size - Vector2i.ONE) * Data.NAV).grow(-0.1)
	var a2 := Vector2(a.x, a.z).clamp(box.position, box.end)
	var b2 := Vector2(b.x, b.z).clamp(box.position, box.end)
	if a2.distance_to(Vector2(a.x, a.z)) > 1.0:
		return PackedVector2Array([Vector2(a.x, a.z), a2])
	b = Vector3(b2.x, b.y, b2.y)
	# start from a cell on our own side, never from inside a wall we're touching
	var start := _open_id(nav_, a)
	if nav_.get_point_weight_scale(start) > 1.0:
		var bd := 99.0
		var here := start
		for x in range(-1, 2):
			for y in range(-1, 2):
				var q := here + Vector2i(x, y)
				if not nav_.is_in_boundsv(q) or nav_.is_point_solid(q) or nav_.get_point_weight_scale(q) > 1.0:
					continue
				var c := Vector3(q.x * Data.NAV, 0.5, q.y * Data.NAV)
				var d := Vector2(c.x - a.x, c.z - a.z).length()
				if d < bd and _ray(Vector3(a.x, 0.5, a.z), c, 8 | BARS).is_empty():
					bd = d
					start = q
	return nav_.get_point_path(start, _open_id(nav_, b), true)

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
	if me.seat >= 0:
		rpc_id(1, "req_seat", -1)
	me.hp = 0.0
	hud.close_panels()
	if options.death == "lose":
		var drop := me.items.duplicate()
		rpc_id(1, "req_bag", Vector3(me.global_position.x, maxf(Dig.Y0, me.global_position.y), me.global_position.z), drop)
		me.items = Data.RESPAWN_ITEMS.duplicate()
		me.mags = Player.FULL_MAGS.duplicate()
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
	me.hp = me.max_hp()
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
		rpc_id(_from(), "gain_xp", 15, false)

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
func fx_shot(id: int, wpn: String, from: Vector3, ends: PackedVector3Array, quiet := false) -> void:
	if not Data.WEAPON.has(wpn) or ends.size() > 12:
		return
	if not (players.has(id) and players[id].mine) and players.has(id) and players[id].body and players[id].body.held:
		from = (players[id].body.held.get_node("Muzzle") as Node3D).global_position
	var zap := wpn == "zapper"
	if wpn == "nailgun":
		Game.play_at(self, "crossbow", from, -3.0, 45.0, 1.7)
	else:
		Game.play_at(self, wpn, from, -12.0 if quiet else (-6.0 if wpn == "crossbow" else 2.0), 30.0 if quiet or wpn == "crossbow" else 110.0, 1.25 if quiet else 1.0)
	for e in ends:
		if wpn != "crossbow":
			_hole(from, e, zap)
	if wpn == "crossbow":
		_line(from, ends[0], 0.006, LP.glow(Color("8a7a5c"), 0.4), 0.07)
		burst(ends[0], Color("b5a58a"), 2, 1.0)
		return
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
		marks.muzzle(from, (ends[0] - from).normalized(), wpn)
		var p: Player = players.get(id)
		var held: Node3D = (p.gun if p.mine else p.body.held) if p else null
		if held:
			marks.shell(wpn, held.global_transform.orthonormalized() * Transform3D(Basis(), Vector3(0.03, 0.08, -0.06)))
		for e in ends:
			_line(from, e, 0.008, LP.glow(Color("ffdf9a"), 2.0), 0.05)
			if from.distance_to(e) < Data.WEAPON[wpn].range - 1.0:
				burst(e, Color("b5a58a"), 3, 1.5)

## The mark a shot leaves on whatever stands still.
func _hole(from: Vector3, at: Vector3, zap: bool) -> void:
	var d := (at - from).normalized()
	var h := _ray(at - d * 0.25, at + d * 0.15, 1 | 8)
	if h and not h.collider.has_meta("prop") and not (h.collider is Piece and h.collider.kind == "door"):
		marks.put(Marks.SCORCH if zap else Marks.HOLE, h.position, h.normal, 0.22 if zap else randf_range(0.10, 0.15))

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
	p.position = pos
	add_child(p)
	p.finished.connect(p.queue_free)

func burst(pos: Vector3, col: Color, n: int, speed: float, bright := false) -> void:
	var p := CPUParticles3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.045
	p.mesh = bm
	if bright:
		# sparks: thin streaks along the way they fly
		bm.size = Vector3(0.016, 0.15, 0.016)
		p.particle_flag_align_y = true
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
	for q in outback.sites.values():
		q.s.daylight = town.daylight

# === small things =======================================================

func ui_open() -> bool:
	return hud == null or hud.panel_open()

func progress(id: String) -> void:
	if not done_goals.has(id):
		done_goals[id] = true
		if me:
			me.gain(15)
		if hud:
			hud.refresh_goals()

# === things you build that do something =================================

func _piece_tick(delta: float) -> void:
	_piece_t += delta
	var slow := _piece_t > 1.0
	var hours := _piece_t * (Data.HOUR_NIGHT if Data.is_night(clock) else Data.HOUR_DAY)
	if slow:
		_piece_t = 0.0
	for p in pieces.values():
		match p.kind:
			"tank":
				if slow and p.num < Data.TANK_HOLDS:
					var rain := weather.rain_at(SkyRig.seconds(day, clock), p.global_position)
					_grow_num(p, minf(Data.TANK_HOLDS, p.num + hours * (Data.TANK_HOUR + rain * 5.0)))
			"garden":
				if slow and p.num < 1.0:
					_grow_num(p, minf(1.0, p.num + hours / Data.GARDEN_HOURS))
			"turret":
				_turret(p, delta)
			"generator":
				if slow and p.num > 0.0:
					_grow_num(p, maxf(0.0, p.num - hours))
					req_noise(p.global_position, 14.0)
			"pump":
				if slow and p.powered and p.num < Data.PUMP_HOLDS:
					_grow_num(p, minf(Data.PUMP_HOLDS, p.num + hours * 2.5))
			"bell":
				if slow and Time.get_ticks_msec() > p.wait_noise and zombies.values().any(func(z): return z.global_position.distance_to(p.global_position) < 15.0):
					p.wait_noise = Time.get_ticks_msec() + 7000
					_all("ring", [p.pid])
			"efence":
				p.wait -= delta
				if p.wait <= 0.0 and p.powered:
					p.wait = 0.55
					for z in foes():
						if absf(z.global_position.y - p.global_position.y) < 1.4 and z.global_position.distance_to(p.global_position) < 1.75:
							_all("fx_arcs", [PackedVector3Array([p.global_position + Vector3.UP, z.global_position + Vector3.UP])])
							_hit_zombie(z, 34.0, z.global_position + Vector3.UP, "zapper", p.global_position, p.owner_id)
			"flame_trap":
				p.wait -= delta
				if p.wait <= 0.0 and p.powered:
					p.wait = 0.3
					if zombies.values().any(func(z): return absf(z.global_position.y - p.global_position.y) < 1.4 and z.global_position.distance_to(p.global_position) < 2.3):
						p.wait = 4.0
						_all("hazard", ["fire", p.global_position + Vector3.UP * 0.05, 2.1, 3.2, p.owner_id])
			"shotgun_trap":
				_shot_trap(p, delta)
			"campfire", "stove", "furnace":
				if slow and p.num > 0.0:
					var burn: float = hours * (Data.FIRE[p.kind] if p.kind != "campfire" else 1.0)
					if p.kind == "campfire" and weather.rain_at(SkyRig.seconds(day, clock), p.global_position) > 0.15 and not under_roof(p.global_position):
						burn *= Data.FIRE.rain
					_grow_num(p, maxf(0.0, p.num - burn))
			"mine":
				if slow:
					continue
				for z in foes():
					if z.global_position.distance_to(p.global_position) < 1.3:
						var at: Vector3 = p.global_position + Vector3.UP * 0.25
						var who: int = p.owner_id
						_break_piece(p.pid)
						blast(at, "mine", who)
						return

## Tell the others only when it shows: a whole bottle, or a tenth grown.
func _grow_num(p: Piece, v: float) -> void:
	var step := 1.0 if p.kind != "garden" else 0.1
	if floorf(v / step) != floorf(p.num / step) or v == 0.0 and p.num > 0.0:
		_all("piece_num", [p.pid, v])
	else:
		p.num = v

@rpc("authority", "reliable")
func piece_num(pid: String, v: float) -> void:
	if pieces.has(pid):
		pieces[pid].set_num(v)

func _turret(p: Piece, delta: float) -> void:
	p.wait -= delta
	if p.wait > 0.0 or p.num < 1.0:
		return
	p.wait = 0.25
	var from: Vector3 = p.global_position + Vector3.UP * 1.12
	var best: CharacterBody3D = null
	var reach: float = Data.TURRET.range
	for z in zombies.values() + wild.beasts.values().filter(func(b): return b.temper > 0.0 and b.stats.dmg > 5.0):
		var d: float = z.global_position.distance_to(p.global_position)
		if d < reach and clear_line(from, z.global_position + Vector3.UP * z.eyes() * 0.75):
			reach = d
			best = z
	if best == null:
		return
	p.wait = 1.0 / Data.TURRET.rate
	var at: Vector3 = best.global_position + Vector3.UP * best.eyes() * 0.75
	_all("fx_turret", [p.pid, at, p.num - 1.0])
	_hit_zombie(best, Data.TURRET.dmg, at, "turret", from, p.owner_id)
	if p.wait_noise < Time.get_ticks_msec():
		p.wait_noise = Time.get_ticks_msec() + 3000
		req_noise(p.global_position, 30.0)

@rpc("authority", "reliable")
func fx_turret(pid: String, at: Vector3, left: float) -> void:
	var p: Piece = pieces.get(pid)
	if p == null:
		return
	p.set_num(left)
	var from := p.turn_to(at)
	Game.play_at(self, "turret", from, -3.0, 60.0)
	_line(from, at, 0.008, LP.glow(Color("ffdf9a"), 2.0), 0.05)

@rpc("any_peer", "call_local", "reliable")
func req_turret(pid: String, n: int) -> void:
	if is_host() and pieces.has(pid) and pieces[pid].kind == "turret":
		pieces[pid].owner_id = _from()
		_all("piece_num", [pid, minf(Data.TURRET.holds, pieces[pid].num + clampi(n, 0, Data.TURRET.load))])

@rpc("any_peer", "call_local", "reliable")
func req_tank(pid: String) -> void:
	if is_host() and pieces.has(pid) and pieces[pid].kind in ["tank", "pump"] and pieces[pid].num >= 1.0:
		_all("piece_num", [pid, pieces[pid].num - 1.0])
		rpc_id(_from(), "give", {"water": 1}, "tank")

@rpc("any_peer", "call_local", "reliable")
func req_garden(pid: String) -> void:
	if is_host() and pieces.has(pid) and pieces[pid].kind == "garden" and pieces[pid].num >= 1.0:
		_all("piece_num", [pid, 0.0])
		rpc_id(_from(), "give", {"veg": 3}, "harvest")

## n above 0 puts in, below 0 takes out. What goes in has already left the player's bag.
@rpc("any_peer", "call_local", "reliable")
func req_chest(pid: String, id: String, n: int) -> void:
	if not is_host() or not Data.ITEMS.has(id):
		return
	var p: Piece = pieces.get(pid)
	if p == null or not p.kind in Data.CHESTS:
		if n > 0:
			rpc_id(_from(), "give", {id: n}, "refund")
		return
	var have: int = p.store.get(id, 0)
	n = clampi(n, -have, 999)
	if n == 0:
		return
	_all("chest_state", [pid, id, have + n])
	if n < 0:
		rpc_id(_from(), "give", {id: -n}, "chest")

@rpc("authority", "reliable")
func chest_state(pid: String, id: String, n: int) -> void:
	if pieces.has(pid):
		if n > 0:
			pieces[pid].store[id] = n
		else:
			pieces[pid].store.erase(id)

## Spikes at this spot, if any.
func trap_at(pos: Vector3) -> Piece:
	var l := floori((pos.y + 0.5) / Data.CELL)
	var p: Piece = pieces.get("o:%d:%d:%d:0" % [floori(pos.x / Data.CELL), l, floori(pos.z / Data.CELL)])
	if p == null or not p.kind in ["spikes", "punji"]:
		return null
	var at := (p.global_transform.affine_inverse() * pos).abs()
	return p if at.x < 1.35 and at.z < 1.35 and at.y < 1.1 else null

## Barbed wire under this spot, if any.
func wire_at(pos: Vector3) -> Piece:
	var l := floori((pos.y + 0.5) / Data.CELL)
	if pos.y - l * Data.CELL > 1.2:
		return null
	var p: Piece = pieces.get("o:%d:%d:%d:0" % [floori(pos.x / Data.CELL), l, floori(pos.z / Data.CELL)])
	return p if p and p.kind in ["wire", "efence"] else null

@rpc("any_peer", "call_local", "reliable")
func req_ram(pid: String, dmg: float) -> void:
	if is_host():
		damage_piece(pid, clampf(dmg, 0.0, 260.0))

# === fire bottles, goo ===================================================

@rpc("any_peer", "call_local", "reliable")
func req_throw(from: Vector3, vel: Vector3, kind := "bottle") -> void:
	if is_host() and vel.is_finite() and vel.length() < 40.0 and kind in ["bottle", "bomb"]:
		_all("throw", [kind, from, vel, _from()])

@rpc("authority", "reliable")
func throw(kind: String, from: Vector3, vel: Vector3, who: int) -> void:
	var l := Lob.new()
	l.setup(self, kind, from, vel, who)
	add_child(l)
	Game.play_at(self, "spit" if kind == "goo" else "swing", from, -3.0, 35.0)

func spit(z: Zombie, at: Vector3) -> void:
	zombie_swing(z)
	var from := z.global_position + Vector3.UP * 1.65 - z.global_basis.z * 0.4
	_all("throw", ["goo", from, Lob.aim(from, at + Vector3(randf_range(-0.6, 0.6), 0.9, randf_range(-0.6, 0.6)), 11.0), 0])

func lob_landed(kind: String, at: Vector3, normal: Vector3, by: int, hit: int) -> void:
	var spot := at + normal * 0.25
	# it runs down to whatever is underneath
	var g := _ray(spot, spot + Vector3.DOWN * 6.0, 1 | 8)
	spot = g.position + Vector3.UP * 0.03 if g else Vector3(spot.x, 0.03, spot.z)
	if kind == "bomb":
		_all("ticker", [spot, by])
	elif kind == "bottle":
		_all("hazard", ["fire", spot, 2.7, 7.0, by])
		req_noise(at, 30.0)
	else:
		if hit:
			hurt_player(hit, 11.0, at)
		_all("hazard", ["goo", spot, 1.3, 5.0, 0])

## Lies there beeping while they gather round, then goes off.
@rpc("authority", "reliable")
func ticker(at: Vector3, by: int) -> void:
	var b := WeaponArt.make("bomb")
	add_child(b)
	b.global_position = at + Vector3.UP * 0.05
	b.rotation.y = randf() * TAU
	if is_host():
		lure = {"pos": at}
	var t := create_tween()
	for i in 9:
		t.tween_callback(func():
			Game.play_at(self, "beep", at, 2.0, 60.0, 1.0 + i * 0.03)
			burst(at + Vector3.UP * 0.2, Color("ff5a3a"), 2, 0.8, true))
		t.tween_interval(lerpf(0.75, 0.25, i / 8.0))
	t.tween_callback(func():
		b.queue_free()
		if is_host():
			lure = {}
			blast(at + Vector3.UP * 0.3, "bomb", by))

## Are they being drawn away by a bomb right now?
func lured(z: Zombie) -> bool:
	return not lure.is_empty() and z.global_position.distance_to(lure.pos) < 28.0 and nearest_dist(z.global_position) > 2.0

@rpc("authority", "reliable")
func hazard(kind: String, pos: Vector3, r: float, secs: float, by: int) -> void:
	var h := Hazard.new()
	h.setup(self, kind, pos, r, secs, by)
	add_child(h)
	if kind == "fire":
		Game.play_at(self, "glass", pos, -2.0, 40.0)
		Game.play_at(self, "whoosh", pos, 2.0, 60.0)
	else:
		Game.play_at(self, "splat", pos, -6.0, 25.0)

func hazard_tick(h: Hazard) -> void:
	for id in players:
		if players[id].alive() and h.covers(players[id].global_position) and ride_of(id) == null:
			hurt_player(id, 5.0 if h.kind == "fire" else 3.0, h.global_position)
	if h.kind != "fire":
		return
	for z in foes():
		if h.covers(z.global_position):
			_hit_zombie(z, 17.0, z.global_position + Vector3.UP * 0.7, "fire", z.global_position + z.global_basis.z, h.by)
	for p in pieces.values():
		if not p.metal and not p.flat and p.kind != "flame_trap" and h.covers(p.middle()):
			damage_piece(p.pid, 5.0)
	for place in outback.places_near(h.global_position, 20.0):
		for p in place.props:
			if not p.broken() and p.info().made != "metal" and h.covers(p.position) or Data.BLAST.has(p.kind) and not p.broken() and h.covers(p.position):
				damage_prop(p.id, 6.0, h.global_position)

# === things with wheels ===================================================

@rpc("any_peer", "call_local", "reliable")
func req_seat(i: int, k := 0) -> void:
	req_seat_for(_from(), i, k)

func req_seat_for(who: int, i: int, k := 0) -> void:
	if not is_host():
		return
	var was := ride_of(who)
	if was and (i < 0 or was.num != k):
		var s: Array = was.seats.duplicate()
		s[s.find(who)] = 0
		_all("set_seats", [s, was.num])
	if i < 0 or k < 0 or k >= rides.size():
		return
	var v: Ute = rides[k]
	if i < v.seats.size() and v.fixed and v.seats[i] == 0:
		var s: Array = v.seats.duplicate()
		if s.has(who):
			s[s.find(who)] = 0
		s[i] = who
		_all("set_seats", [s, k])

@rpc("authority", "reliable")
func set_seats(s: Array, k := 0) -> void:
	var v: Ute = rides[k]
	for id in players:
		var was: int = v.seats.find(id)
		var now: int = s.find(id)
		if was != now:
			if was >= 0 and now < 0 and players[id].mine:
				players[id].global_position = v.way_out(was)
			players[id].ride = k
			players[id].set_seat(now)
	if v.seats[0] == 0 and s[0] != 0:
		if v.spec.pitch > 0.0:
			Game.play_at(self, "starter", v.global_position, 0.0, 50.0, sqrt(v.spec.pitch))
		v.lights = Data.is_night(clock) or v.lights
	if s[0] == 0:
		v.steer = 0.0
	v.seats = s
	v._stir()

@rpc("any_peer", "unreliable_ordered")
func req_ute_state(pos: Vector3, yaw: float, speed: float, steer: float, fuel: float, lights: bool, k := 0) -> void:
	if is_host() and k >= 0 and k < rides.size() and _from() == rides[k].seats[0] and pos.is_finite():
		ute_state(pos, yaw, speed, steer, fuel, lights, k)
		ute_tell(pos, yaw, speed, steer, fuel, lights, k)

func ute_tell(pos: Vector3, yaw: float, speed: float, steer: float, fuel: float, lights: bool, k: int) -> void:
	for id in ready_peers:
		if id != rides[k].seats[0]:
			rpc_id(id, "ute_state", pos, yaw, speed, steer, fuel, lights, k)

@rpc("authority", "unreliable_ordered")
func ute_state(pos: Vector3, yaw: float, speed: float, steer: float, fuel: float, lights: bool, k := 0) -> void:
	var v: Ute = rides[k]
	v.net_pos = pos
	v.net_yaw = yaw
	v.speed = speed
	v.steer = steer
	v.fuel = fuel
	v.lights = lights

@rpc("any_peer", "call_local", "reliable")
func req_fix_ute(k := 0) -> void:
	if is_host() and k >= 0 and k < rides.size() and not rides[k].fixed:
		_all("ute_fixed", [true, rides[k].fuel, k])
		rpc_id(_from(), "gain_xp", 30, false)

@rpc("any_peer", "call_local", "reliable")
func req_fuel(k := 0) -> void:
	if is_host() and k >= 0 and k < rides.size():
		_all("ute_fixed", [rides[k].fixed, minf(100.0, rides[k].fuel + Data.UTE.can), k])

@rpc("authority", "reliable")
func ute_fixed(on: bool, fuel: float, k := 0) -> void:
	var v: Ute = rides[k]
	if on and not v.fixed:
		Game.play_at(self, "starter", v.global_position, 0.0, 50.0, sqrt(maxf(v.spec.pitch, 0.5)))
		hud.toast("%s is going! Press E at the %s" % [v.spec.name, "seat to ride" if v.spec.has("open") else "door to drive"], 5.0)
		if k == 0:
			progress("ute")
	else:
		Game.play_at(self, "eat", v.global_position, 0.0, 20.0, 0.6)
	v.fixed = on
	v.fuel = fuel

## The driver feels it when something big goes over the bonnet.
@rpc("authority", "reliable")
func bump(k: int, much: float) -> void:
	var v: Ute = rides[k]
	Game.play_at(self, "thud", v.global_position, 2.0, 40.0, 0.7)
	if v.mine():
		me.shake_t = 0.4
		if v.spec.has("open") and absf(v.speed) > 7.0:
			me.hurt(absf(v.speed) * much * 2.5, v.global_position - v.global_basis.z)
		v.speed *= 1.0 - much

@rpc("any_peer", "call_local", "reliable")
func req_horn() -> void:
	var v := ride_of(_from()) if is_host() else null
	if v and v.seats[0] == _from():
		_all("horn", [v.num])
		req_noise(v.global_position, 15.0 if v.kind == "pushbike" else 55.0)

@rpc("authority", "reliable")
func horn(k := 0) -> void:
	var v: Ute = rides[k]
	if v.kind == "pushbike":
		Game.play_at(self, "bell", v.global_position + Vector3.UP, 0.0, 40.0)
	else:
		Game.play_at(self, "horn", v.global_position + Vector3.UP, 3.0, 90.0, 0.8 if v.kind == "fourby" else (1.35 if v.spec.has("open") else 1.0))

# === supply drops, and who hangs about where =============================

func _drop_spot() -> Vector3:
	for i in 80:
		var a := randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * randf_range(35.0, 190.0)
		if players:                  # wherever somebody is
			p += players.values().pick_random().global_position
			p.y = 0.0
		if not walkable(p) or not Dig.inside(Dig.tile_of(p.x, p.z)) or Land.town_at(p, 4.0):
			continue
		if nearest_dist(p) > 130.0 or town.dig.touched(p.x, p.z) or Nature.in_dam(p) or nearest_dist(p) < 30.0 or not town.is_clear(Vector2(p.x, p.z), 0.0):
			continue
		var open := true
		for x in range(-2, 3):
			for y in range(-2, 3):
				open = open and not blocked(p + Vector3(x, 0, y) * 1.5)
		for h in harvest + outback.crops.values():
			open = open and h.node.position.distance_to(p) > 3.5
		if open:
			return p
	return Vector3(30, 0, -1.5)

func call_drop(pos: Vector3) -> void:
	_all("drop_in", [_next_drop, pos, 0.0])
	_next_drop += 1
	_all("announce", ["SUPPLY DROP", "Follow the orange smoke, or look for it on the map (M)", "plane"])
	# the noise brings company
	for z in zombies.values():
		if z.target_id == 0 and z.global_position.distance_to(pos) < 70.0 and randf() < 0.6:
			z.wander_to(pos + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)))

@rpc("authority", "reliable")
func drop_in(id: int, pos: Vector3, age: float) -> void:
	var s := SupplyDrop.new()
	s.setup(id, pos, age)
	add_child(s)
	drops[id] = {"node": s, "taken": []}

@rpc("any_peer", "call_local", "reliable")
func req_drop(id: int) -> void:
	var who := _from()
	if not is_host() or not drops.has(id) or who in drops[id].taken or not drops[id].node.landed():
		return
	_all("drop_taken", [id, who])
	rpc_id(who, "give", _roll_loot("drop"), "drop")
	rpc_id(who, "gain_xp", 25, false)

## Everyone gets a share of their own.
@rpc("authority", "reliable")
func drop_taken(id: int, who: int) -> void:
	if drops.has(id):
		drops[id].taken.append(who)
		if players.keys().all(func(p): return p in drops[id].taken):
			drop_gone(id)

@rpc("authority", "reliable")
func drop_gone(id: int) -> void:
	if drops.has(id):
		drops[id].node.queue_free()
		drops.erase(id)

func _roll_loot(kind: String) -> Dictionary:
	var got := {}
	for row in Data.LOOT[kind]:
		if randf() * 100.0 < row[3]:
			got[row[0]] = randi_range(row[1], row[2])
	if got.is_empty():
		got["cloth"] = 1
	return got

func _wake_haunts() -> void:
	var all_ := Outskirts.HAUNTS + Frontier.HAUNTS
	for i in all_.size():
		var h: Dictionary = all_[i]
		if _visited.has(i) or nearest_dist(h.at) > (78.0 if h.at.length() > 90.0 else 48.0) or nearest_dist(h.at) < 18.0:
			continue
		_visited[i] = true
		for type in h.who:
			if zombies.size() >= MAX_ZOMBIES:
				return
			for k in 12:
				var p: Vector3 = h.at + Vector3(randf_range(-13, 13), 0.1, randf_range(-13, 13))
				if h.has("deep"):
					p = h.at + Vector3(randf_range(-3, 3), 0.1, randf_range(-1, 4))
				elif town.dig.touched(p.x, p.z):
					p.y = town.dig.top(p.x, p.z) + 0.1
				if not blocked(p) and nearest_dist(p) > 16.0:
					spawn_zombie(type, p, false, roll_mix())
					break

## Every town out there has its own crowd, met once a day.
func _wake_towns() -> void:
	for t in Land.towns:
		var key := "t%d" % t.i
		var c := Vector3(t.at.x, 0, t.at.y)
		if _visited.has(key) or nearest_dist(c) > t.half.x + 55.0:
			continue
		_visited[key] = true
		var n: int = {"town": 9, "station": 4, "roadhouse": 5, "camp": 5}[t.kind] + mini(day, 5)
		for i in n:
			if zombies.size() >= MAX_ZOMBIES:
				return
			for k in 12:
				var p := c + Vector3(randf_range(-t.half.x, t.half.x), 0.1, randf_range(-t.half.y, t.half.y) * 0.8)
				if not blocked(p) and nearest_dist(p) > 24.0:
					spawn_zombie(_roll_type(false), p, false, roll_mix())
					break

# === digging ============================================================

## What stands on this bit of ground, if anything.
func _dig_block(b: AABB, fill := false) -> String:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(maxf(0.2, b.size.x - 0.3), b.size.y + 0.3, maxf(0.2, b.size.z - 0.3))
	q.shape = box
	q.transform = Transform3D(Basis(), b.get_center() + Vector3.UP * 0.2)
	q.collision_mask = (32 | 2 | 4 if fill else 32) | Ute.LAYER
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return "Something is in the way"
	if fill:
		return ""
	# what you have built keeps the ground it stands on, unless a floor carries it
	for p in pieces.values():
		if p.flat or p.level > 0:
			continue
		var m: Vector3 = p.middle() + Vector3.DOWN * 0.4
		if b.grow(0.3).has_point(m) and town.dig.solid(m):
			if p.supports().any(func(s): return pieces.has(s[0]) and not s[0].begins_with("o")):
				continue
			return "That would bring down your %s" % String(Data.PIECES[p.kind].name).split(" (")[0].to_lower()
	return ""

func dig_why(fill: bool, shape: int, q: PackedFloat32Array) -> String:
	var why := town.dig.why_not(fill, shape, q)
	return why if why != "" else _dig_block(Dig.bounds(shape, q), fill)

## cost = dirt the player has already handed over for filling.
@rpc("any_peer", "call_local", "reliable")
func req_dig(fill: bool, shape: int, q: PackedFloat32Array, cost: int) -> void:
	var who := _from()
	if not is_host() or not players.has(who) or not Dig.valid(shape, q):
		return
	var why := dig_why(fill, shape, q)
	if Dig.bounds(shape, q).grow(7.0).has_point(players[who].net_pos if who != 1 else players[who].global_position) == false:
		why = "Too far away"
	if why != "":
		rpc_id(who, "note", why)
		if cost > 0:
			rpc_id(who, "give", {"dirt": clampi(cost, 1, 60)}, "dig")
		return
	_all("ground", [fill, shape, q])
	req_noise(Dig.bounds(shape, q).get_center(), 7.0)
	if fill:
		return
	var got := {}
	for k in _last_dug:
		var n: float = _last_dug[k] * {"dirt": 0.45, "clay": 0.45, "stone": 0.45, "coal": 0.5, "iron_ore": 0.45, "gold": 0.16}[k]
		var whole := int(n) + int(randf() < fposmod(n, 1.0))
		if whole > 0:
			got[k] = whole
	if got:
		rpc_id(who, "give", got, "dig")

## Everyone changes their own copy of the ground in the same way.
@rpc("authority", "reliable")
func ground(fill: bool, shape: int, q: PackedFloat32Array) -> void:
	_last_dug = town.dig.edit(fill, shape, q)
	var b := Dig.bounds(shape, q)
	var mid := b.get_center()
	var col: Color = Dig.SOIL.dirt
	var most := 0
	for k in _last_dug:
		if _last_dug[k] > most:
			most = _last_dug[k]
			col = Dig.SOIL[k]
	var hard: bool = _last_dug.has("stone") or _last_dug.has("iron_ore")
	Game.play_at(self, "clang" if hard and not fill else "chop", mid, -7.0, 26.0, 0.55 if not hard else 0.8)
	Game.play_at(self, "step", mid, 0.0, 22.0, 0.6)
	burst(mid + Vector3.UP * 0.2, col, 12, 2.6)
	marks.wipe(mid, b.size.length() * 0.5)
	var list := []
	for x in range(floori(b.position.x / Dig.TILE), floori(b.end.x / Dig.TILE) + 1):
		for z in range(floori(b.position.z / Dig.TILE), floori(b.end.z / Dig.TILE) + 1):
			list.append(Vector2i(x, z))
	_nav_dig(list, Rect2(b.position.x, b.position.z, b.size.x, b.size.z).grow(1.6))
	_refresh_nav()
	if is_host():
		_cave_in.call_deferred()

## Anything left with nothing under it comes down.
func _cave_in() -> void:
	if pieces.is_empty():
		return
	var reach := _support_map()
	for id in pieces.keys():
		if not reach.has(id):
			_spill(id)
			_all("remove_piece", [id])

## Zombies would rather walk round holes and heaps.
func _nav_dig(list: Array, only := Rect2()) -> void:
	if not is_host():
		return
	for t in list:
		if not town.dig.tiles.has(t):
			continue
		for i in 9:
			for k in 9:
				var at := Vector2(t.x * Dig.TILE + i * Data.NAV, t.y * Dig.TILE + k * Data.NAV)
				if only.size != Vector2.ZERO and not only.has_point(at):
					continue
				var h := town.dig.top(at.x - 0.1, at.y - 0.1)
				var id := Vector2i((at / Data.NAV).round())
				if h < -1.0 or h > 1.1:
					_nav_dug[id] = 9.0 if h < -2.2 else 6.0
				else:
					_nav_dug.erase(id)

## A zombie tearing at the ground in front of it, above it or below it.
func claw(z: Zombie, at: Vector3) -> bool:
	var q := PackedFloat32Array([at.x, at.y, at.z, 0.95])
	if town.dig.why_not(false, Dig.BALL, q) != "" or _dig_block(Dig.bounds(Dig.BALL, q)) != "":
		return false
	zombie_swing(z)
	var hard: int = {"dirt": 6, "clay": 9, "stone": 18}.get(Dig.soil(at), 18)
	z.clawed += z.stats.get("claw", 1.0) * (2.0 if z.type == "brute" else 1.0)
	Game.play_at(self, "step", at, -4.0, 22.0, 0.55)
	if z.clawed >= hard:
		z.clawed = 0.0
		_all("ground", [false, Dig.BALL, q])
	return true

# === power, bells and the other contraptions =============================

func _share_power() -> void:
	var gens := pieces.values().filter(func(p): return p.kind == "generator" and p.num > 0.0)
	for p in pieces.values():
		if p.kind in Data.POWERED:
			p.set_power(gens.any(func(g): return g.global_position.distance_to(p.global_position) < Data.GENERATOR.reach))

@rpc("any_peer", "call_local", "reliable")
func req_gen(pid: String) -> void:
	if is_host() and pieces.has(pid) and pieces[pid].kind == "generator":
		_all("piece_num", [pid, minf(Data.GENERATOR.holds, pieces[pid].num + Data.GENERATOR.can)])

@rpc("any_peer", "call_local", "reliable")
func req_shells(pid: String, n: int) -> void:
	if is_host() and pieces.has(pid) and pieces[pid].kind == "shotgun_trap":
		pieces[pid].owner_id = _from()
		_all("piece_num", [pid, minf(Data.SHOT_TRAP.holds, pieces[pid].num + clampi(n, 0, Data.SHOT_TRAP.holds))])

@rpc("authority", "reliable")
func ring(pid: String) -> void:
	if not pieces.has(pid):
		return
	var at: Vector3 = pieces[pid].global_position
	pieces[pid].shake()
	for i in 4:
		get_tree().create_timer(0.22 * i + 0.01, false).timeout.connect(func(): Game.play_at(self, "clang", at + Vector3.UP * 1.6, 4.0, 120.0, 1.55))
	if me and me.global_position.distance_to(at) < 90.0 and Time.get_ticks_msec() - _ring_ms > 20000:
		_ring_ms = Time.get_ticks_msec()
		hud.toast("The alarm bell is ringing. Something is close", 4.0)

func _shot_trap(p: Piece, delta: float) -> void:
	p.wait -= delta
	if p.wait > 0.0 or p.num < 1.0:
		return
	p.wait = 0.2
	var from := p.global_position + Vector3.UP * 0.85
	var face := -p.global_basis.z
	var hit := []
	for z in zombies.values():
		var to: Vector3 = z.global_position + Vector3.UP * z.eyes() * 0.6 - from
		if to.length() < Data.SHOT_TRAP.range and to.normalized().dot(face) > 0.86 and clear_line(from + face * 0.5, from + to):
			hit.append(z)
	if hit.is_empty():
		return
	p.wait = 1.5
	_all("piece_num", [p.pid, p.num - 1.0])
	_all("fx_trap", [p.pid])
	for z in hit:
		_hit_zombie(z, Data.SHOT_TRAP.dmg, z.global_position + Vector3.UP, "shotgun", from, p.owner_id)
	req_noise(from, 40.0)

@rpc("authority", "reliable")
func fx_trap(pid: String) -> void:
	if pieces.has(pid):
		var p: Piece = pieces[pid]
		var from := p.global_position + Vector3.UP * 0.85 - p.global_basis.z * 0.75
		Game.play_at(self, "shotgun", from, 0.0, 90.0)
		marks.muzzle(from, -p.global_basis.z, "shotgun")

## A scarecrow close enough to be worth a look.
func decoy_near(pos: Vector3, reach: float) -> Piece:
	for p in pieces.values():
		if p.kind == "decoy" and p.global_position.distance_to(pos) < reach:
			return p
	return null

## The ladder this body is on, if any.
func ladder_at(pos: Vector3) -> Piece:
	for l in [floori((pos.y + 0.3) / 3.0), floori((pos.y - 0.65) / 3.0)]:
		var p: Piece = pieces.get("o:%d:%d:%d:0" % [floori(pos.x / Data.CELL), l, floori(pos.z / Data.CELL)])
		if p and p.kind == "ladder":
			var at := p.global_transform.affine_inverse() * pos
			if absf(at.x) < 0.75 and at.z < -0.35 and at.y > -0.4 and at.y < 3.65:
				return p
	return null
