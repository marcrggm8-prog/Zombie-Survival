extends "res://tests/test_solo.gd"
## Rules added in version 0.5: smashing things, explosions, staying alive, and upgrades.
## Run: godot --headless --fixed-fps 60 --path game res://tests/test_v05.tscn

func find(kind: String) -> Prop:
	for p in w.town.props:
		if p.kind == kind and not p.broken():
			return p
	return null

func stand(at: Vector3) -> void:
	w.me.global_position = at
	w.me.velocity = Vector3.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame

func _ready() -> void:
	SaveGame.folder = "user://test5_"
	main = load("res://scenes/main.tscn").instantiate()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	await get_tree().process_frame
	Game.options = {"death": "respawn", "needs": "normal"}
	Game.start_solo()
	Game.land_seed = 1
	main._start_world()
	await wait(0.6)
	w = main.world
	var p := w.me
	clear_zombies()
	w._spawn_t = 9999.0
	w.wild.off = true
	w._haunt_t = 9999.0
	p.invulnerable = 9999.0
	var spawn := w.town.spawn_point

	# --- smashing things
	var kinds := {}
	for q in w.town.props:
		kinds[q.kind] = kinds.get(q.kind, 0) + 1
	print("   %d things to smash: %s" % [w.town.props.size(), kinds])
	ok(w.town.props.size() > 250, "town is full of breakable things")
	ok(Data.PROPS.keys().all(func(k): return kinds.has(k)), "every kind in the list stands somewhere (missing: %s)" % [Data.PROPS.keys().filter(func(k): return not kinds.has(k))])
	ok(w.town.props.all(func(q): return q.id == w.town.props.find(q) and q.lp.v.size() > 0), "every one is drawn")
	var sofa := find("sofa")
	var had := p.count("cloth")
	w.rpc_id(1, "req_prop", sofa.id, 45.0, sofa.middle())
	ok(sofa.hp == 45.0 and sofa.gone > 0 and not sofa.broken(), "half a beating knocks parts off a sofa")
	w.rpc_id(1, "req_prop", sofa.id, 60.0, sofa.middle())
	ok(sofa.broken() and sofa.collision_layer == 0 and p.count("cloth") > had, "then it falls apart and gives cloth")
	var fence := find("fence")
	var cell := w._nav_id(fence.rects[0].get_center().x * Vector3.RIGHT + fence.rects[0].get_center().y * Vector3.BACK)
	var shut: bool = w.nav.is_point_solid(cell)
	w.rpc_id(1, "req_prop", fence.id, 200.0, fence.middle())
	ok(shut and not w.nav.is_point_solid(cell), "zombies can walk through a smashed fence")

	# hit one by hand: aim at a wheelie bin with the sledgehammer
	var bin := find("bin")
	p.add("sledge", 1)
	p.equip("sledge")
	var c := bin.middle()
	for a in 12:
		var from := c + Vector3(cos(a * TAU / 12), 0, sin(a * TAU / 12)) * 1.5
		await stand(Vector3(from.x, 0.05, from.z))
		var to := c - p.cam.global_position
		p.look = Vector2(atan2(-to.x, -to.z), asin(to.normalized().y))
		if w.shoot_ray(p.eye(), p.aim_dir(), 2.8, p).get("prop", -1) == bin.id:
			break
	p._melee_hit()
	await wait(0.1)
	ok(bin.broken(), "one swing of the sledgehammer finishes a wheelie bin")

	# the ute ploughs through the small things
	var cone: Prop = w.town.props.filter(func(q): return q.kind == "cone" and not q.broken() and q.collision_layer == Prop.LOOSE)[0]
	w.ute.place(Vector3(cone.middle().x + 2.1, 0.1, cone.middle().z), PI / 2)
	w.ute.speed = 9.0
	await get_tree().physics_frame
	w.ute._run_over()
	ok(cone.broken(), "the ute sends a road cone flying")
	w.ute.speed = 0.0
	w.ute.place(Ute.PARKED, Ute.PARKED_YAW)

	# the helicopter comes apart piece by piece, but its frame stays
	var tank := find("heli_tank")
	w.rpc_id(1, "req_prop", tank.id, 200.0, tank.middle())
	w.rpc_id(1, "req_prop", tank.id, 200.0, tank.middle())
	ok(tank.broken() and tank.find_children("*", "Node3D", true, false).filter(func(q): return q is Hose and q.visible).is_empty(), "smash the helicopter's water tank and its hose goes too")
	var hull := find("heli_body")
	for i in 6:
		w.rpc_id(1, "req_prop", hull.id, 200.0, hull.middle())
	ok(hull.broken() and hull.keep > 0 and hull.collision_layer != 0, "its skin comes off and the bare frame still stands")

	# --- explosions
	var drums := w.town.props.filter(func(q): return q.kind == "fuel_drum" and not q.broken())
	ok(drums.size() >= 6, "%d fuel drums around" % drums.size())
	var d: Prop = drums[0]
	await stand(d.position + Vector3(40, 0.2, 0) if absf(d.position.x) < 60 else spawn)
	w.spawn_zombie("walker", d.position + Vector3(1.6, 0.1, 0.4), false)
	var near := w.town.props.filter(func(q): return q != d and not q.broken() and q.middle().distance_to(d.middle()) < 2.5)
	w.rpc_id(1, "req_prop", d.id, 60.0, d.middle())
	await wait(1.2)
	ok(w.zombies.is_empty(), "a fuel drum going up kills what stands beside it")
	ok(near.all(func(q): return q.hp < q.info().hp), "and damages the %d things near it" % near.size())
	clear_zombies()

	# a ticking bomb: they come to it, then it goes off
	await stand(Vector3(0, 0.1, 60))
	w.spawn_zombie("walker", Vector3(0, 0.1, 40), false)
	var z: Zombie = w.zombies.values()[0]
	w._all("ticker", [Vector3(0, 0.05, 46), 1])
	await wait(3.0)
	ok(is_instance_valid(z) and z.global_position.distance_to(Vector3(0, 0, 46)) < 3.5, "a ticking bomb draws them in")
	await wait(2.6)
	for q in w.zombies.values():
		print("   left: ", q.type, " ", q.global_position, " hp ", q.hp)
	ok(w.zombies.is_empty(), "and then takes them with it")
	clear_zombies()

	# a boom trap
	p.add("scrap", 200); p.add("wood", 200); p.add("cloth", 100); p.add("parts", 40); p.add("fuel", 6)
	await stand(Vector3(10, 0.1, 60))
	ok(w.why_not("mine", 2, 0, 18, 0) == "", "boom trap can be placed: %s" % w.why_not("mine", 2, 0, 18, 0))
	w.rpc_id(1, "req_place", "mine", 2, 0, 18, 0)
	w.spawn_zombie("walker", Vector3(7.5, 0.1, 55.6), false)
	await wait(0.6)
	ok(w.zombies.is_empty() and not w.pieces.has("o:2:0:18:0"), "a boom trap goes off under a zombie")
	clear_zombies()

	# --- fires
	for q in [["stove", 1, 19], ["bed", 3, 21], ["lowwall", 1, 21], ["campfire", 3, 19]]:
		if w.why_not(q[0], q[1], 0, q[2], 0) != "":
			print("   %s: %s" % [q, w.why_not(q[0], q[1], 0, q[2], 0)])
	w.rpc_id(1, "req_place", "campfire", 3, 0, 19, 0)
	w.rpc_id(1, "req_place", "stove", 1, 0, 19, 0)
	w.rpc_id(1, "req_place", "bed", 3, 0, 21, 0)
	w.rpc_id(1, "req_place", "lowwall", 1, 0, 21, 0)
	var fire: Piece = w.pieces.get("o:3:0:19:0")
	ok(fire and w.pieces.size() >= 4, "campfire, stove, bed and low wall stand")
	ok(fire.num == Data.FIRE.start, "a new campfire is lit")
	w.rpc_id(1, "req_stoke", fire.pid)
	ok(is_equal_approx(fire.num, Data.FIRE.start + Data.FIRE.wood), "wood keeps it going")
	await stand(fire.global_position + Vector3(1.4, 0.1, 0))
	ok(w.nearby(p.global_position).campfire, "you can cook at it")
	p.add("dirty_water", 1)
	var dirty := p.count("dirty_water")          # a smashed bin may have held some already
	var clean := p.count("water")
	ok(p.craft(recipe("water")) and p.count("water") == clean + 1 and p.count("dirty_water") == dirty - 1, "dirty water boils clean")
	w.clock = 1.0
	p.warm = 20.0
	await wait(4.0)
	ok(p.warm > 30.0, "a fire warms you at night: %d" % p.warm)
	_out(fire)
	_out(w.pieces["o:1:0:19:0"])
	ok(not w.nearby(p.global_position).campfire, "no cooking on a dead fire")
	p.warm = 60.0
	p.wet = 1.0
	await wait(6.0)
	ok(p.warm < 56.0, "wet at night you get cold: %d" % p.warm)
	p.warm = 0.0
	p.hp = 90.0
	await wait(2.0)
	ok(p.hp < 89.9, "and freezing hurts")
	p.warm = 90.0
	p.wet = 0.0
	w.clock = 10.0

	# --- bleeding, sickness, armour
	p.hp = 90.0
	p.bleed = 20.0
	await wait(1.0)
	ok(p.hp < 89.9, "bleeding drains you")
	p.add("bandage", 1)
	p.use("bandage")
	ok(p.bleed == 0.0, "a bandage stops it")
	p.sick = 30.0
	p.add("tea", 1)
	p.use("tea")
	ok(p.sick == 0.0, "berry tea settles your stomach")
	p.invulnerable = 0.0
	p.hp = 100.0
	p.hurt(20.0, Vector3(0, 0, 0))
	var bare := 100.0 - p.hp
	p.add("vest", 1)
	p.use("vest")
	p.hp = 100.0
	p.hurt(20.0, Vector3(0, 0, 0))
	ok(100.0 - p.hp < bare * 0.7 and p.armour < 100.0, "a padded vest takes a third of it and wears down")
	p.invulnerable = 9999.0
	p.hp = 100.0
	p.bleed = 0.0

	# --- upkeep and upgrades
	w.rpc_id(1, "req_place", "workbench", 3, 0, 17, 0)
	await stand(Vector3(10.5, 0.1, 53.8))
	ok(w.nearby(p.global_position).workbench, "workbench within reach")
	p.equip("pistol")
	p.cond["pistol"] = 20.0
	ok(p.worn() < 1.0 and p.fix("pistol") and p.condition("pistol") == 100.0, "a worn pistol is put right at the workbench")
	ok(p.stats().mag == 12 and p.upgrade("pistol_mag") and p.stats().mag == 18, "a long magazine holds 18")
	ok(not p.upgrade("pistol_mag"), "but only one fits")
	p.add("ammo_9mm", 60)
	p.mags.pistol = 0
	p._finish_reload()
	ok(p.mags.pistol == 18, "and is filled")
	p.cond["pistol"] = 50.0
	p.add("kit", 1)
	ok(p.use("kit") and p.condition("pistol") == 100.0, "a repair kit works anywhere")
	for m in Data.MODS:
		p.add(Data.MODS[m].for, 1 if p.count(Data.MODS[m].for) == 0 else 0)
		for k in Data.MODS[m].cost:
			p.add(k, Data.MODS[m].cost[k])
		if not m in p.mods:
			p.upgrade(m)
	ok(p.mods.size() == Data.MODS.size(), "every upgrade can be made")
	for id in Data.WEAPONS:
		p.equip(id)
		await get_tree().process_frame
	ok(true, "every weapon can be held with its upgrades")
	var made := true
	for r in Data.RECIPES:
		made = made and Data.ITEMS.has(r.out) and r.cost.keys().all(func(k): return Data.ITEMS.has(k))
	for k in Data.PROPS:
		made = made and (Data.PROPS[k].has("loot") and Data.LOOT.has(Data.PROPS[k].loot) or Data.PROPS[k].has("give") and Data.PROPS[k].give.keys().all(func(i): return Data.ITEMS.has(i)))
	for k in Data.LOOT:
		made = made and Data.LOOT[k].all(func(row): return Data.ITEMS.has(row[0]))
	ok(made, "recipes, loot and smash tables only name real things")

	# --- crossbow
	p.equip("crossbow")
	p.add("bolts", 5)
	p.mags.crossbow = 1
	await stand(Vector3(0, 0.1, 70))
	clear_zombies()
	w.spawn_zombie("walker", Vector3(0, 0.1, 62), false)
	var target: int = w.zombies.keys()[-1]
	p.look = Vector2(0, -0.04)
	p.cooldown = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	p.fire()
	await wait(0.2)
	ok(not w.zombies.has(target) and p.mags.crossbow == 0, "one bolt drops a walker")
	clear_zombies()

	# --- dam: berries, water, fish
	var bush := -1
	for i in w.harvest.size():
		if w.harvest[i].spec.kind == "berries":
			bush = i
			break
	w.rpc_id(1, "req_harvest", bush, Vector3.ONE)
	ok(p.count("berries") >= 3 and not w.harvest[bush].mesh.visible, "berries can be picked")
	ok(w.harvest.filter(func(h): return h.spec.kind == "berries").size() >= 18, "and there are plenty of bushes")
	await stand(Nature.DAM + Vector3(-11.4, 0.0, 0))
	await wait(0.3)
	p.look = Vector2(-PI / 2, -0.75)
	var scoop: Dictionary = w.look_ray(p.eye(), p.aim_dir(), p)
	ok(scoop.get("act") == "scoop", "looking at the water near you: fill a bottle (%s)" % [scoop])
	p.add("rod", 1)
	p.look = Vector2(-PI / 2, -0.28)
	var cast: Dictionary = w.look_ray(p.eye(), p.aim_dir(), p)
	ok(cast.get("act") == "fish", "further out with a rod: fish (%s)" % [cast])
	for i in 30:
		w.interact({"act": "fish", "at": Nature.DAM})
	ok(p.count("fish") > 8 and p.count("fish") < 28, "fish bite more often than not: %d of 30" % p.count("fish"))

	# --- sleep
	var bed: Piece = w.pieces["o:3:0:21:0"]
	await stand(bed.global_position + Vector3(1.6, 0.1, 0))
	w.rpc_id(1, "req_sleep", true)
	ok(not p.sleeping, "no sleeping in the day")
	w.day = 2
	w.clock = 21.0
	w._horde_left = 0
	p.hp = 50.0
	w.rpc_id(1, "req_sleep", true)
	ok(p.sleeping and w.fast, "in bed after dark, alone: the night flies by")
	var day := w.day
	await wait(9.0)
	ok(not p.sleeping and w.day == day + 1 and w.clock >= 6.0 and w.clock < 7.5, "up again at dawn: day %d, %.1f" % [w.day, w.clock])
	ok(p.hp >= 75.0, "and rested: %d hp" % p.hp)
	w._horde_left = 0
	clear_zombies()

	# --- saving
	var s := w.state()
	s.players = {"Tester": p.pack()}
	s = bytes_to_var(var_to_bytes(s))
	ok(s.props.has(sofa.id) and s.props[sofa.id] == 0.0, "smashed things are in the save")
	var mine: Dictionary = s.players.Tester
	var mods := p.mods.duplicate()
	p.mods = []
	p.cond = {}
	p.unpack(mine)
	ok(p.mods == mods and p.warm == mine.warm, "upgrades and warmth come back")
	var old := mine.duplicate()
	for k in ["warm", "wet", "bleed", "sick", "armour", "cond", "mods"]:
		old.erase(k)
	p.unpack(old)
	ok(p.mods.is_empty() and p.warm == 100.0, "a player saved by 0.4 still loads")
	# a world saved by 0.4 has no props and its fires have no fuel
	s.erase("props")
	s.erase("v")
	w.rpc_id(1, "req_dismantle", fire.pid)
	for row in s.pieces:
		if row[0] == "campfire":
			row[8] = 0.0
	for pid in w.pieces.keys():
		w.remove_piece(pid)
	w.load_state(s)
	ok(w.pieces.values().filter(func(q): return q.kind == "campfire" and q.num > 5.0).size() == 1, "a campfire saved by 0.4 is lit when it loads")
	print("RESULT: %s (%d failed)" % ["OK" if fails == 0 else "BROKEN", fails])
	get_tree().quit(fails)

func _out(f: Piece) -> void:
	w._all("piece_num", [f.pid, 0.0])
