extends Node
## Two copies of the game talking over the network.
## Run both: godot --headless --path game res://tests/test_net.tscn -- host
##           godot --headless --path game res://tests/test_net.tscn -- join
## The host checks what the joiner did, the joiner checks what it was sent.

var w: World
var fails := 0
var main: Node
var role := "host"

func ok(cond: bool, what: String) -> void:
	print("%s  [%s] %s" % ["PASS" if cond else "FAIL", role, what])
	if not cond:
		fails += 1

func wait(s: float) -> void:
	await get_tree().create_timer(s, false, true).timeout

func until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call():
			return true
		await wait(0.1)
		t += 0.1
	return false

func _ready() -> void:
	role = OS.get_cmdline_user_args()[0]
	main = load("res://scenes/main.tscn").instantiate()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	await get_tree().process_frame
	Game.player_name = role
	if role == "host":
		await _host()
	else:
		await _join()
	print("RESULT %s: %s" % [role, "OK" if fails == 0 else "FAILED"])
	get_tree().quit(1 if fails else 0)

func _host() -> void:
	Game.options = {"death": "lose", "needs": "normal"}
	ok(Game.start_host() == OK, "hosting")
	Game.land_seed = 1
	main._start_world()
	w = main.world
	for id in w.zombies.keys():
		w.z_gone(id)
	w._spawn_t = 9999.0
	w.wild.off = true
	for i in Outskirts.HAUNTS.size():
		w._visited[i] = true
	w.me.invulnerable = 9999.0
	# things that exist before the friend joins
	w.rpc_id(1, "req_place", "wall", 5, 0, 8, 0)
	w.rpc_id(1, "req_place", "door", 5, 0, 9, 0)
	w.rpc_id(1, "req_door", "w:5:0:9:0")
	w.rpc_id(1, "req_loot", 3)
	w.damage_wall(4, 999.0, Vector3.ZERO)
	w.damage_wall(9, 60.0, Vector3.ZERO)
	w.rpc_id(1, "req_place", "chest", 7, 0, 12, 0)
	w.rpc_id(1, "req_chest", "o:7:0:12:0", "wood", 9)
	w.rpc_id(1, "req_fix_ute")
	w.rpc_id(1, "req_fuel")
	w.saved["join"] = {"items": {"wood": 77, "hatchet": 1, "pistol": 1, "ammo_9mm": 30}, "mags": {"pistol": 12}, "weapon": "pistol", "hp": 90.0, "hunger": 80.0, "thirst": 80.0,
		"pos": Vector3(9, 0.1, 21), "yaw": 0.0, "bed": "", "level": 3, "xp": 5, "points": 1, "skills": {"fit": 2}, "kills": 4}
	w.call_drop(Vector3(24, 0, 36))
	var sofa: Prop = w.town.props.filter(func(p): return p.kind == "sofa")[0]
	w.damage_prop(sofa.id, 999.0, sofa.middle())
	w.clock = 15.0
	var roo: Beast = w.wild.add("boomer", Vector3(34, 0.1, 40))
	roo.set_physics_process(false)
	ok(await until(func(): return w.players.size() == 2 and w.ready_peers.size() == 1, 30.0), "friend joined")
	var f: Player = w.players.values().filter(func(p): return not p.mine)[0]
	ok(f.pname == "join", "friend's name arrived")
	ok(await until(func(): return f.global_position.distance_to(Vector3(20, 0, 30)) < 1.0, 10.0), "friend's movement shows on host")
	ok(await until(func(): return w.ute.seats[0] == f.peer, 8.0), "friend gets behind the wheel")
	var ux := w.ute.global_position.x
	ok(await until(func(): return w.ute.global_position.x > ux + 4.0, 8.0) and f.global_position.distance_to(w.ute.global_position) < 2.5, "friend's driving shows on host")
	w.rpc_id(1, "req_seat", 1)
	ok(w.me.seat == 1 and w.ute.seats == [f.peer, 1, 0, 0], "host rides along")
	w.rpc_id(1, "req_seat", -1)
	ok(await until(func(): return w.ute.seats[0] == 0, 8.0), "friend gets out")
	ok(await until(func(): return w.pieces["o:7:0:12:0"].store.get("wood", 0) == 4, 8.0), "friend takes wood from the shared chest")
	ok(await until(func(): return w.pieces.has("w:6:0:8:0"), 12.0), "friend's wall appears on host")
	ok(await until(func(): return w.town.walls[12].hp < TownWall.HP, 8.0), "friend can damage a town wall")
	ok(await until(func(): return w.saved["join"].items.get("wood", 0) < 90 and w.saved["join"].level >= 3, 14.0), "friend's things are kept for the save")
	ok(await until(func(): return w.town.props.any(func(p): return p.kind == "bin" and p.broken()), 10.0), "friend can smash a bin")
	ok(await until(func(): return w.town.props.filter(func(p): return p.kind == "fuel_drum" and p.broken()).size() > 0, 10.0), "friend can set off a fuel drum")
	var z := w.spawn_zombie("walker", Vector3(20, 0.1, 25), false)
	z.speed_mul = 0.0
	ok(await until(func(): return not w.zombies.has(z.zid), 12.0), "friend can kill a zombie")
	ok(await until(func(): return w.wild.beasts.is_empty() and w.wild.bodies.is_empty(), 12.0), "friend can hunt and carve a kangaroo")
	ok(await until(func(): return w.outback.sites.has(2) and w.outback.sites[2].up, 40.0), "the town a friend drives to comes up on the host")
	ok(await until(func(): return not w.away.open.is_empty(), 20.0), "and they can search it")
	ok(await until(func(): return w.rides.any(func(v): return v.num > 0 and v.seats[0] == f.peer), 15.0), "and ride off on something they find")
	await until(func(): return f.global_position.distance_to(Vector3(20, 0, 30)) < 3.0, 20.0)
	# hurt the friend until they go down, then help them up
	await wait(4.2)
	w.hurt_player(f.peer, 500.0, Vector3.ZERO)
	ok(await until(func(): return f.downed, 4.0), "friend goes down instead of dying")
	w.me.global_position = f.global_position + Vector3(1, 0, 0)
	w.rpc_id(1, "req_revive", f.peer)
	ok(await until(func(): return f.alive() and f.hp > 30.0, 4.0), "friend helped back up")
	w.clock = 19.98
	ok(await until(func(): return w.zombies.size() >= 3, 15.0), "horde spawns in co-op")
	ok(await until(func(): return w.players.size() == 1, 20.0), "friend leaving is noticed")

func _join() -> void:
	Game.listen_for_hosts(true)
	ok(await until(func(): return not Game.hosts.is_empty(), 15.0), "host found on the network without typing an address: %s" % [Game.hosts])
	Game.listen_for_hosts(false)
	main._connect("127.0.0.1")
	ok(await until(func(): return main.world != null and main.world.me != null, 20.0), "joined")
	w = main.world
	ok(w.options.death == "lose" and w.options.needs == "normal", "host's setup options arrived")
	ok(absf(w.clock - 15.0) < 1.5, "clock matches host")
	ok(w.pieces.size() == 3 and w.pieces["w:5:0:9:0"].is_open, "buildings and open door arrived")
	ok(w.containers[3].open, "searched container arrived")
	ok(w.town.walls[4].broken() and w.town.walls[9].hp == TownWall.HP - 60.0, "broken town walls arrived")
	ok(w.players.size() == 2, "can see the host")
	ok(w.town.props.filter(func(p): return p.broken()).map(func(p): return p.kind) == ["sofa"], "the smashed sofa arrived, and nothing else is smashed")
	ok(w.pieces["o:7:0:12:0"].store == {"wood": 9}, "what's in the chest arrived")
	ok(w.ute.fixed and w.ute.fuel > 70.0, "the fixed ute arrived")
	ok(w.drops.size() == 1, "the supply drop arrived")
	ok(await until(func(): return w.me.count("wood") == 77, 3.0) and w.me.level == 3 and w.me.skill("fit") > 0.0, "your things from last time are back")
	await wait(0.5)
	w.me.global_position = Vector3(20, 0.1, 30)
	await wait(1.0)
	w.rpc_id(1, "req_seat", 0)
	ok(await until(func(): return w.me.seat == 0, 4.0), "in the ute")
	w.ute.place(Vector3(-20, 0.1, -1.8), -PI / 2)
	Input.action_press("forward")
	await wait(3.0)
	Input.action_release("forward")
	ok(w.ute.global_position.x > -14.0, "driving it")
	await until(func(): return w.players[1].seat == 1, 6.0)
	await wait(0.5)
	w.rpc_id(1, "req_seat", -1)
	ok(await until(func(): return w.me.seat == -1, 4.0), "and out")
	w.me.global_position = Vector3(20, 0.1, 30)
	var wd := w.me.count("wood")
	w.rpc_id(1, "req_chest", "o:7:0:12:0", "wood", -5)
	ok(await until(func(): return w.me.count("wood") == wd + 5, 4.0) and w.pieces["o:7:0:12:0"].store.wood == 4, "wood from the chest")
	w.rpc_id(1, "req_place", "wall", 6, 0, 8, 0)
	ok(await until(func(): return w.pieces.has("w:6:0:8:0"), 4.0), "own wall confirmed by host")
	w.rpc_id(1, "req_wall", 12, 40.0, Vector3.ZERO)
	var n := w.me.count("scrap") + w.me.count("wood") + w.me.count("cloth") + w.me.count("food") + w.me.count("water") + w.me.count("ammo_9mm") + w.me.count("parts") + w.me.count("bandage")
	w.rpc_id(1, "req_loot", 5)
	await wait(0.5)
	ok(w.me.count("scrap") + w.me.count("wood") + w.me.count("cloth") + w.me.count("food") + w.me.count("water") + w.me.count("ammo_9mm") + w.me.count("parts") + w.me.count("bandage") > n, "loot goes to the one who searched")
	var bin: Prop = w.town.props.filter(func(p): return p.kind == "bin")[0]
	w.rpc_id(1, "req_prop", bin.id, 200.0, bin.middle())
	ok(await until(func(): return bin.broken(), 4.0), "a bin smashed by you breaks here too")
	var drum: Prop = w.town.props.filter(func(p): return p.kind == "fuel_drum")[0]
	w.rpc_id(1, "req_prop", drum.id, 200.0, drum.middle())
	ok(await until(func(): return drum.broken(), 4.0), "and so does a fuel drum")
	ok(await until(func(): return w.zombies.size() == 1, 20.0), "zombie appears for friend")
	await wait(0.4)
	w.me.equip("pistol")
	var z: Zombie = w.zombies.values()[0]
	for i in 6:
		w.me.look = Vector2(0, -atan2(0.6, w.me.global_position.distance_to(z.global_position)))
		w.me.global_position = Vector3(z.global_position.x, 0.1, z.global_position.z + 5)
		await wait(0.3)
		if w.zombies.is_empty():
			break
		w.me.fire()
	await wait(0.5)
	ok(w.zombies.is_empty(), "zombie dies on friend's screen too")
	ok(w.wild.beasts.size() == 1, "the host's kangaroo is here too")
	var roo: Beast = w.wild.beasts.values()[0]
	w.rpc_id(1, "req_hit", roo.zid, 300.0, roo.global_position, "rifle", false)
	ok(await until(func(): return w.wild.bodies.has(roo.zid), 4.0), "and can be hunted")
	w.interact({"act": "carve", "id": roo.zid})
	ok(await until(func(): return w.me.count("raw_meat") == 4 and w.wild.bodies.is_empty(), 4.0), "for its meat")
	# off to another town, far from the host
	var t: Dictionary = Land.towns[2]
	w.me.global_position = Vector3(t.at.x, 0.2, t.at.y)
	ok(await until(func(): return w.outback.sites.has(2) and w.outback.sites[2].up, 30.0), "the same town stands here")
	await wait(1.0)
	var shelf: int = w.outback.boxes.keys().filter(func(i): return w.outback.site_of(i) == w.outback.sites[2].s)[0]
	w.rpc_id(1, "req_loot", shelf)
	ok(await until(func(): return w.outback.boxes[shelf].open, 4.0), "a shelf in it gets searched")
	var bike: Ute = w.rides.filter(func(v): return v.kind != "ute")[0]
	w.rpc_id(1, "req_fix_ute", bike.num)
	w.rpc_id(1, "req_seat", 0, bike.num)
	ok(await until(func(): return w.me.seat == 0 and w.me.vehicle() == bike, 4.0), "riding the %s" % bike.kind)
	await wait(1.0)
	w.rpc_id(1, "req_seat", -1, bike.num)
	await until(func(): return w.me.seat == -1, 4.0)
	w.me.global_position = Vector3(20, 0.1, 30)
	w.me.hp = 100.0
	ok(await until(func(): return w.me.downed, 10.0), "went down")
	ok(await until(func(): return w.me.alive(), 5.0), "got helped up")
	ok(await until(func(): return w.zombies.size() >= 3, 15.0), "horde arrives on friend's screen")
	var z2: Zombie = w.zombies.values()[0]
	var p0 := z2.global_position
	await wait(1.0)
	ok(z2.global_position.distance_to(p0) > 0.3 or z2.dead, "horde zombies move on friend's screen")
	main.to_menu("")
	await wait(0.5)
