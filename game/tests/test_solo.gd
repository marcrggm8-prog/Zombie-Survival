extends Node
## Plays through the solo rules without a window.
## Run: godot --headless --fixed-fps 60 --path game res://tests/test_solo.tscn

var w: World
var fails := 0
var main: Node

func ok(cond: bool, what: String) -> void:
	print("%s  %s" % ["PASS" if cond else "FAIL", what])
	if not cond:
		fails += 1

func wait(s: float) -> void:
	await get_tree().create_timer(s, false, true).timeout

func clear_zombies() -> void:
	for id in w.zombies.keys():
		w.z_gone(id)

func recipe(id: String) -> Dictionary:
	return Data.RECIPES.filter(func(r): return r.out == id)[0]

func _ready() -> void:
	SaveGame.folder = "user://test_"
	main = load("res://scenes/main.tscn").instantiate()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	await get_tree().process_frame
	Game.options = {"death": "lose", "needs": "normal"}
	Game.start_solo()
	Game.land_seed = 1
	main._start_world()
	await wait(0.6)
	w = main.world
	var p := w.me
	ok(p != null and p.is_on_floor(), "player spawns standing on the ground")
	ok(w.zombies.size() >= 7, "roaming zombies at start: %d" % w.zombies.size())
	clear_zombies()
	w._spawn_t = 9999.0
	w.wild.off = true

	# every house can be walked into, every container can be reached
	var bad := 0
	for c in w.containers:
		var path := w.find_path(w.town.spawn_point, c.node.global_position)
		var end: Vector2 = path[-1] if path else Vector2(999, 999)
		if end.distance_to(Vector2(c.node.global_position.x, c.node.global_position.z)) > 2.6:
			bad += 1
			print("   unreachable: ", c.spec, " path ends ", end)
	ok(bad == 0, "all %d containers can be reached on foot" % w.containers.size())
	var buried := 0
	var space := w.get_world_3d().direct_space_state
	for c in w.containers:
		var q := PhysicsPointQueryParameters3D.new()
		q.position = c.node.global_transform * Vector3(0, 0.6, 0.62)
		q.collision_mask = 1
		if not space.intersect_point(q).is_empty():
			buried += 1
			print("   front blocked: ", c.spec)
	ok(buried == 0, "every container has its front clear")

	# loot
	var before: int = p.items.values().reduce(func(a, b): return a + b, 0)
	w.rpc_id(1, "req_loot", 0)
	var after: int = p.items.values().reduce(func(a, b): return a + b, 0)
	ok(after > before and w.containers[0].open, "searching a container gives items")
	w.rpc_id(1, "req_loot", 0)
	ok(p.items.values().reduce(func(a, b): return a + b, 0) == after, "a container can't be emptied twice")

	# wood
	var wood := p.count("wood")
	var tree := -1
	for i in w.harvest.size():
		if w.harvest[i].spec.kind == "tree":
			tree = i
	for i in 8:
		w.rpc_id(1, "req_harvest", tree, w.harvest[tree].node.global_position + Vector3.UP)
	ok(p.count("wood") == wood + 18, "a tree gives 18 wood then falls")

	# crafting
	p.items = {"cloth": 10, "scrap": 60, "wood": 200, "parts": 10, "hatchet": 1, "pistol": 1, "food": 1, "water": 2}
	ok(p.craft(recipe("bandage")) and p.count("bandage") == 1, "craft a bandage")
	ok(not p.craft(recipe("shotgun")), "shotgun needs a workbench")
	w.rpc_id(1, "req_place", "workbench", 4, 0, 6, 0)
	p.global_position = Vector3(13.5, 0.1, 21.5)
	ok(p.craft(recipe("shotgun")) and p.count("shotgun") == 1, "craft the shotgun at a workbench")
	ok(p.craft(recipe("zapper")) and p.craft(recipe("cells")), "craft the Zapper and cells")

	# building rules
	for e in [[5, 8, 0], [5, 9, 0], [5, 8, 1], [6, 8, 1]]:
		w.rpc_id(1, "req_place", "door" if e == [5, 9, 0] else "wall", e[0], 0, e[1], e[2])
	ok(w.pieces.size() == 5, "four walls placed")
	ok(w.why_not("wall", 5, 0, 8, 0) != "", "can't build in a taken spot")
	ok(w.why_not("floor", 5, 1, 8, 0) == "", "ceiling allowed on walls")
	ok(w.why_not("floor", 9, 1, 8, 0) != "", "no floating floors")
	ok(w.why_not("wall", -9, 0, 4, 0) != "", "can't build through a house")
	w.rpc_id(1, "req_place", "floor", 5, 1, 8, 0)
	w.rpc_id(1, "req_place", "wall", 5, 1, 8, 0)
	w.rpc_id(1, "req_place", "stairs", 7, 0, 9, 0)
	ok(w.pieces.size() == 8, "ceiling, second storey wall and stairs placed")
	w.rpc_id(1, "req_upgrade", "w:5:0:8:0", true)
	ok(w.pieces["w:5:0:8:0"].metal and w.pieces["w:5:0:8:0"].hp > 700, "metal upgrade")

	# stairs can be climbed
	await wait(0.2)
	p.global_position = Vector3(22.5, 0.1, 30.6)
	p.look = Vector2(0, 0)
	Input.action_press("forward")
	var top := 0.0
	for i in 40:
		await wait(0.05)
		top = maxf(top, p.global_position.y)
	Input.action_release("forward")
	ok(top > 2.3, "player can walk up stairs (reached %.1f m)" % top)

	# a zombie walks round to the door side and breaks in
	p.hp = 100
	p.global_position = Vector3(16.5, 0.1, 25.5)
	var z := w.spawn_zombie("runner", Vector3(16.5, 0.1, 14), false)
	z.target_id = 1
	var hurt_piece := false
	var t := 0.0
	while t < 60.0 and p.hp > 60.0:
		await wait(0.25)
		t += 0.25
		p.global_position = Vector3(16.5, p.global_position.y, 25.5)
		for id in w.pieces:
			if w.pieces[id].hp < w.pieces[id].max_hp:
				hurt_piece = true
	ok(hurt_piece, "zombie attacks the shelter")
	ok(p.hp <= 60.0, "zombie gets in and hurts the player after %.0f s" % t)
	for id in w.pieces:
		print("   %s %s %d/%d" % [id, w.pieces[id].kind, w.pieces[id].hp, w.pieces[id].max_hp])
	print("   zombie at ", z.global_position, " state ", z.state)
	clear_zombies()

	# collapse
	for id in ["w:5:0:8:0", "w:5:0:9:0", "w:5:0:8:1", "w:6:0:8:1"]:
		if w.pieces.has(id):
			w._break_piece(id)
	ok(not w.pieces.has("f:5:1:8:0") and not w.pieces.has("w:5:1:8:0"), "upper floor falls when nothing holds it")

	# shooting
	p.hp = 100
	p.global_position = Vector3(16, 0.1, 20)
	p.look = Vector2(0, 0)
	z = w.spawn_zombie("walker", Vector3(16, 0.1, 14), false)
	z.speed_mul = 0.0
	await wait(0.1)
	p.equip("pistol")
	p.mags.pistol = 12
	p.look.y = -atan2(1.62 - 1.0, z.global_position.distance_to(p.global_position))
	var shots := 0
	while w.zombies.has(z.zid) and shots < 6:
		p.fire()
		shots += 1
		p.look.y = -atan2(1.62 - 1.0, 6.0)
		await get_tree().physics_frame
	ok(shots == 3, "walker dies to 3 body shots (took %d)" % shots)
	z = w.spawn_zombie("walker", Vector3(16, 0.1, 14), false)
	await wait(0.05)
	p.look = Vector2(0, atan2(1.68 - 1.62, 6.0))
	Input.action_press("aim")
	p.fire()
	Input.action_release("aim")
	ok(not w.zombies.has(z.zid), "one pistol headshot drops a walker")
	var group := []
	for i in 3:
		group.append(w.spawn_zombie("walker", Vector3(15 + i, 0.1, 14), false))
	await wait(0.05)
	p.equip("zapper")
	p.mags.zapper = 10
	p.look = Vector2(0, -0.1)
	p.fire()
	ok(group.all(func(g): return g.hp < 80.0), "Zapper lightning jumps between zombies")
	clear_zombies()
	# spikes
	w.rpc_id(1, "req_place", "spikes", 5, 0, 5, 0)
	z = w.spawn_zombie("walker", Vector3(16.5, 0.1, 13.2), false)
	z.target_id = 1
	p.invulnerable = 999.0
	await wait(5.0)
	ok(z.hp < 80.0 or z.dead, "spike trap hurts zombies")
	clear_zombies()

	await _breakables(p)
	await _outdoors(p)
	await _new_zombies(p)
	await _new_builds(p)
	await _ute_and_drops(p)

	# hunger
	p.hunger = 50.0
	p.use("food")
	ok(p.hunger > 80.0, "food fills you up")
	p.hunger = 0.0
	p.hp = 50.0
	await wait(1.0)
	ok(p.hp < 50.0, "normal hunger hurts at zero")
	w.options.needs = "light"
	var h0 := p.hp
	await wait(1.0)
	ok(p.hp >= h0, "light hunger never hurts")
	w.options.needs = "normal"

	# dying with "lose items"
	p.hunger = 100.0
	p.invulnerable = 0.0
	p.items = {"wood": 40, "shotgun": 1, "hatchet": 1, "pistol": 1}
	w.take_hit(500.0, Vector3.ZERO)
	ok(p.dead and w.bags.size() == 1 and p.count("wood") == 0, "dying drops everything in a bag")
	await wait(5.6)
	ok(p.alive() and p.hp == p.max_hp() and p.count("pistol") == 1, "player respawns with basics")
	w.rpc_id(1, "req_take_bag", w.bags.keys()[0])
	ok(p.count("wood") == 40 and p.count("shotgun") == 1, "bag can be picked up again")
	w.options.death = "respawn"
	p.invulnerable = 0.0
	w.take_hit(500.0, Vector3.ZERO)
	ok(p.dead and p.count("wood") == 40 and w.bags.is_empty(), "respawn mode keeps items")
	await wait(5.6)

	# horde night, then morning
	p.invulnerable = 9999.0
	w.clock = 19.99
	await wait(45.0)
	var hordes := w.zombies.values().filter(func(q): return q.horde).size()
	ok(hordes > 5, "horde arrives on night 1 (%d zombies)" % hordes)
	var close := w.zombies.values().filter(func(q): return q.global_position.distance_to(p.global_position) < 14.0).size()
	ok(close >= 3, "horde finds the player (%d close by)" % close)
	w.clock = 5.99
	await wait(1.5)
	ok(w.day == 2 and not w.containers[0].open, "morning: day 2 and houses restocked")
	var noon := w.clock
	w.clock = 23.0
	await wait(0.6)
	var lit: int = w.town.dressing._lamps.filter(func(l): return l.light.visible and l.light is SpotLight3D).size()
	w.clock = 12.0
	await wait(0.6)
	ok(lit > 3 and w.town.dressing._lamps.all(func(l): return not l.light.visible or l.faulty == 4 or l.has("always")), "street lamps come on after dark (%d) and go off by day" % lit)
	w.clock = noon

	await _save_and_load(p)
	main.to_menu("")
	await wait(0.3)
	ok(main.world == null and main.page != null, "back to the menu")
	print("RESULT: %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails else 0)

## Crawler, spitter, bloater, riot armour, and the weapons for them.
func _new_zombies(p: Player) -> void:
	p.invulnerable = 9999.0
	p.global_position = Vector3(16, 0.1, 20)
	p.look = Vector2.ZERO
	p.points = 0
	p.items.merge({"bat": 1, "rifle": 1, "rifle_ammo": 10, "molotov": 3, "ammo_9mm": 60}, true)
	p.mags.rifle = 5
	var kinds := {}
	var was := w.clock
	w.clock = 22.0
	for i in 3000:
		w.day = 1 + (i / 2) % 6
		kinds[w._roll_type(i % 2 == 0)] = true
	w.day = 1
	w.clock = was
	ok(kinds.size() == Data.ZOMBIES.size(), "every kind of zombie turns up: %s" % [kinds.keys()])
	# riot: body shots mostly bounce, the helmet comes off, then a headshot drops it
	var z := w.spawn_zombie("riot", Vector3(16, 0.1, 14), false)
	w._hit_zombie(z, 30.0, z.global_position, "pistol", p.global_position, 1, false)
	ok(z.hp > 115.0, "the riot vest stops most of a bullet")
	w._hit_zombie(z, 90.0, z.global_position, "pistol", p.global_position, 1, true)
	ok(z.hp > 115.0 and z.helmet <= 0.0 and z.body.hat == null, "the first headshot knocks the helmet off")
	var had := p.xp + p.level * 1000
	w._hit_zombie(z, 200.0, z.global_position, "pistol", p.global_position, 1, true)
	ok(not w.zombies.has(z.zid) and p.xp + p.level * 1000 > had, "the next one drops it, and gives XP")
	# bloater takes its friends along
	z = w.spawn_zombie("bloater", Vector3(16, 0.1, 6), false)
	var z2 := w.spawn_zombie("walker", Vector3(17.5, 0.1, 6), false)
	w._hit_zombie(z, 999.0, z.global_position, "rifle", p.global_position, 1)
	ok(z2.hp < 40.0, "a bloater bursts over the ones near it")
	clear_zombies()
	# spitter keeps its distance and its goo stings
	z = w.spawn_zombie("spitter", Vector3(16, 0.1, 9), false)
	z.target_id = 1
	z.spit_cd = 0.0
	p.invulnerable = 0.0
	p.hp = 100.0
	await wait(3.0)
	ok(p.hp < 100.0 and z.global_position.distance_to(p.global_position) > 5.0, "a spitter hits from range (%d hp left, %.1f m away)" % [p.hp, z.global_position.distance_to(p.global_position)])
	clear_zombies()
	await wait(6.0)
	p.hp = 100.0
	p.invulnerable = 9999.0
	# a crawler is low, and can still bite
	z = w.spawn_zombie("crawler", Vector3(16, 0.1, 16), false)
	z.speed_mul = 0.0
	await wait(0.2)
	var hit := w.shoot_ray(p.eye(), (z.global_position + Vector3.UP * 0.3 - p.eye()).normalized(), 20.0, p)
	ok(hit.get("zid", -1) == z.zid, "a crawler can be shot")
	hit = w.shoot_ray(p.eye(), (z.global_position + Vector3.UP * 1.2 - p.eye()).normalized(), 20.0, p)
	ok(not hit.has("zid"), "but only if you aim low")
	z.speed_mul = 1.0
	z.target_id = 1
	p.invulnerable = 0.0
	await wait(5.0)
	ok(p.hp < 100.0, "and it bites")
	p.invulnerable = 9999.0
	clear_zombies()
	# the rifle goes through a line of them
	p.global_position = Vector3(16, 0.1, 20)
	p.look = Vector2(0, -0.05)
	p.equip("rifle")
	await wait(0.2)
	var row := []
	for i in 3:
		row.append(w.spawn_zombie("walker", Vector3(16, 0.1, 15 - i * 1.5), false))
		row[i].speed_mul = 0.0
	await wait(0.1)
	Input.action_press("aim")
	p.fire()
	Input.action_release("aim")
	ok(row.filter(func(q): return w.zombies.has(q.zid)).size() <= 1, "one rifle round goes through a line")
	clear_zombies()
	# the number key swaps hatchet and bat
	p._pick_slot(0)
	var one := p.weapon
	p._pick_slot(0)
	ok(one != p.weapon and p.weapon in ["bat", "hatchet"], "1 swaps between hatchet and bat")
	p.equip("bat")
	z = w.spawn_zombie("walker", Vector3(16, 0.1, 18.4), false)
	z.speed_mul = 0.0
	p.look = Vector2(0, -0.25)
	await wait(0.1)
	p.cooldown = 0.0
	p.fire()
	await wait(0.4)
	ok(z.hp < 30.0, "the bat hits hard (%d hp left)" % z.hp)
	clear_zombies()
	# fire bottle
	z = w.spawn_zombie("walker", Vector3(16, 0.1, 10), false)
	z.speed_mul = 0.0
	p.look = Vector2(0, -0.08)
	p.cooldown = 0.0
	p.throw_bottle()
	await wait(5.0)
	ok(p.count("molotov") == 2 and not w.zombies.has(z.zid), "a fire bottle burns what it lands on")
	clear_zombies()
	await wait(4.5)

## Chest, turret, wire, rain tank, garden and floodlight.
func _new_builds(p: Player) -> void:
	p.global_position = Vector3(16, 0.1, 40)
	var spot := {}
	var cx := 3
	for k in ["chest", "turret", "wire", "tank", "garden", "flood"]:
		for tries in 12:
			cx += 1
			if w.why_not(k, cx, 0, 12, 0) == "":
				w.rpc_id(1, "req_place", k, cx, 0, 12, 0)
				spot[k] = Piece.slot_id(k, cx, 0, 12, 0)
				break
	ok(spot.size() == 6 and spot.values().all(func(id): return w.pieces.has(id)), "all six new pieces can be built")
	p.items = {"hatchet": 1, "pistol": 1, "ammo_9mm": 60, "wood": 30, "water": 0}
	w.hud.chest_id = spot.chest
	w.hud._move("wood", 20)
	ok(p.count("wood") == 10 and w.pieces[spot.chest].store == {"wood": 20}, "things go into the chest")
	w.hud._move("wood", -5)
	ok(p.count("wood") == 15 and w.pieces[spot.chest].store.wood == 15, "and come out again")
	w.interact({"act": "turret", "id": spot.turret})
	ok(p.count("ammo_9mm") == 45 and w.pieces[spot.turret].num == 15.0, "the turret takes pistol rounds")
	var tp: Vector3 = w.pieces[spot.turret].global_position
	var z := w.spawn_zombie("walker", tp + Vector3(0, 0.1, 8), false)
	z.speed_mul = 0.0
	await wait(3.0)
	ok(not w.zombies.has(z.zid) and w.pieces[spot.turret].num < 15.0, "and shoots zombies by itself (%d rounds left)" % w.pieces[spot.turret].num)
	clear_zombies()
	z = w.spawn_zombie("walker", w.pieces[spot.wire].global_position + Vector3(0, 0.1, 0), false)
	w.pieces[spot.turret].num = 0.0
	z.speed_mul = 0.0
	await wait(2.0)
	ok(z.hp < 80.0, "barbed wire hurts")
	clear_zombies()
	w.pieces[spot.tank].num = 2.6
	w.pieces[spot.garden].num = 0.99
	w._piece_t = 0.0
	w.clock = 12.0
	await wait(22.0)
	ok(w.pieces[spot.garden].num >= 1.0, "the garden grows")
	w.interact({"act": "garden", "id": spot.garden})
	w.interact({"act": "tank", "id": spot.tank})
	ok(p.count("veg") >= 3 and p.count("water") == 1 and w.pieces[spot.garden].num == 0.0, "pick the veggies, fill a bottle")
	var bags := w.bags.size()
	w._break_piece(spot.chest)
	ok(w.bags.size() == bags + 1, "a broken chest leaves its things in a bag")
	w.take_bag_away(w.bags.keys()[-1]) if w.has_method("take_bag_away") else w.rpc_id(1, "req_take_bag", w.bags.keys()[-1])
	# skills
	p.points = 2
	p.learn("tough")
	p.learn("fit")
	p.learn("scav")
	ok(p.max_hp() == 120.0 and p.points == 0 and p.skill("scav") == 0.0, "skill points buy skills, and run out")

func _ute_and_drops(p: Player) -> void:
	for i in Outskirts.PLACES.size():
		var pl: Array = Outskirts.PLACES[i]
		ok(absf(pl[1]) < Data.MAP_HALF and absf(pl[2]) < Data.MAP_HALF, "%s is on the map" % pl[0]) if i == 0 else null
	p.items = {"hatchet": 1, "pistol": 1, "parts": 2, "scrap": 6, "fuel": 1}
	p.global_position = Ute.PARKED + Vector3(0, 0.1, 2.6)
	var info := w.look_ray(Ute.PARKED + Vector3(0, 1.0, 2.6), Vector3(0, -0.08, -1), p)
	ok(info.get("act", "") == "fix", "the ute can be fixed: %s" % [info.get("text", "")])
	w.rpc_id(1, "req_seat", 0)
	ok(w.ute.seats[0] == 0, "but not driven before that")
	w.interact({"act": "fix"})
	w.interact({"act": "fuel"})
	ok(w.ute.fixed and w.ute.fuel > 70.0 and p.count("parts") == 0 and p.count("fuel") == 0, "fixed and filled up")
	w.interact({"act": "seat", "id": 0})
	ok(p.seat == 0, "in the driver's seat")
	w.ute.place(Vector3(-20, 0.1, -1.8), -PI / 2)      # on the road, facing east
	var z := w.spawn_zombie("walker", Vector3(-2, 0.1, -1.8), false)
	z.speed_mul = 0.0
	Input.action_press("forward")
	await wait(3.5)
	Input.action_release("forward")
	ok(w.ute.global_position.x > 5.0 and p.global_position.distance_to(w.ute.global_position) < 2.0, "it drives, with the driver in it (to x %.0f)" % w.ute.global_position.x)
	ok(not w.zombies.has(z.zid), "and runs over zombies")
	Input.action_press("jump")
	await wait(2.0)
	Input.action_release("jump")
	ok(absf(w.ute.speed) < 0.5, "Space stops it")
	w.rpc_id(1, "req_seat", -1)
	await wait(0.5)
	ok(p.seat == -1 and p.is_on_floor() and p.global_position.distance_to(w.ute.global_position) > 1.2, "out again, standing beside it")
	clear_zombies()
	# supply drop
	var at := w._drop_spot()
	w.call_drop(at)
	p.global_position = at + Vector3(2, 0.1, 0)
	var id: int = w.drops.keys()[0]
	w.rpc_id(1, "req_drop", id)
	var early := p.count("shells")
	await wait(15.5)
	w.rpc_id(1, "req_drop", id)
	ok(early == 0 and p.count("shells") > 0 and w.drops.is_empty(), "a supply drop floats down and can be opened once")
	# company at the far places
	w._visited.clear()
	p.global_position = Vector3(-60, 0.1, 100)
	w._wake_haunts()
	ok(w.zombies.size() >= 4, "someone is waiting at the footy oval (%d)" % w.zombies.size())
	clear_zombies()
	p.items = {"hatchet": 1, "pistol": 1, "food": 2, "water": 1}

## Save, go to the menu, come back: everything is where it was.
func _save_and_load(p: Player) -> void:
	SaveGame.erase(2)
	Game.save_slot = 2
	var chest := ""
	for x in range(-2, 20):
		if w.why_not("chest", x, 0, 14, 0) == "":
			w.rpc_id(1, "req_place", "chest", x, 0, 14, 0)
			chest = "o:%d:0:14:0" % x
			break
	w.pieces[chest].store = {"parts": 7}
	p.items = {"hatchet": 1, "pistol": 1, "wood": 33}
	p.global_position = Vector3(20, 0.1, 40)
	var was := [w.day, w.pieces.size(), p.level, p.skills.duplicate(), w.ute.global_position, w.town.walls.map(func(x): return x.hp), w.town.houses.map(func(x): return x.fallen)]
	w.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	ok(not SaveGame.read(2).is_empty(), "closing the window saves the game")
	SaveGame.erase(2)
	main.to_menu("")
	await wait(0.3)
	ok(not SaveGame.read(2).is_empty(), "leaving saves the game: %s" % SaveGame.describe(SaveGame.read(2)))
	main._resume(2, true)
	for i in 20:
		await wait(0.2)
		if main.world and main.world.me:
			break
	w = main.world
	p = w.me
	ok([w.day, w.pieces.size(), p.level, p.skills] == [was[0], was[1], was[2], was[3]], "day, buildings, level and skills are back")
	ok(p.count("wood") == 33 and p.global_position.distance_to(Vector3(20, 0.1, 40)) < 1.0, "so are your things and place")
	ok(w.pieces[chest].store.get("parts", 0) == 7, "and what the chest held")
	ok(w.ute.fixed and w.ute.global_position.distance_to(was[4]) < 0.5, "the ute is where you left it")
	ok(w.town.walls.map(func(x): return x.hp) == was[5] and w.town.houses.map(func(x): return x.fallen) == was[6], "broken walls and roofs stay broken")
	SaveGame.erase(2)
	Game.save_slot = 0

## Town walls, windows and roofs break; wrecks lose their parts.
func _breakables(p: Player) -> void:
	var win: TownWall = w.town.walls.filter(func(x): return x.type == "window" and x.glass and not x.inner)[0]
	w.rpc_id(1, "req_glass", win.wid, win.centre())
	ok(not win.glass and win.hp == TownWall.HP, "a window's glass breaks without hurting the wall")
	var h: House = win.house
	var solid: TownWall = h.walls.filter(func(x): return x.type == "wall" and not x.inner)[0]
	var mid := solid.centre()
	var side := solid.global_basis.z.normalized() * 1.2
	ok(w.town_wall_between(mid - side, mid + side) == solid.wid, "a wall blocks the way")
	var hits := 0
	while not solid.broken() and hits < 50:
		w.rpc_id(1, "req_wall", solid.wid, Data.WEAPON.hatchet.wall, mid)
		hits += 1
	await wait(0.1)
	ok(solid.broken() and hits > 3, "the hatchet gets through a wall (%d hits)" % hits)
	ok(w.town_wall_between(mid - side, mid + side) == -1, "you can walk through the hole")
	var cell := Vector2i((Vector2(mid.x, mid.z) / Data.NAV).round())
	ok(not w.nav.is_point_solid(cell), "zombies can use the hole too")
	ok(not h.fallen, "one missing wall does not drop the roof")
	for x in h.walls:
		if not x.inner:
			w.damage_wall(x.wid, 999.0, x.centre())
	ok(h.fallen, "the roof comes down when the walls are gone")

	ok(w.town.houses.filter(func(x): return x.boards).size() == 9, "each shop sign hangs on its own building (%s)" % [w.town.houses.filter(func(x): return x.boards).map(func(x): return [x.position, x.boards.size()])])

	# a brute goes through a wall to get to you
	var target: TownWall = w.town.walls.filter(func(x): return x.type == "wall" and not x.inner and not x.house.fallen)[0]
	var out := target.global_basis.z.normalized()
	var z := w.spawn_zombie("brute", target.centre() * Vector3(1, 0, 1) + out * 1.2 + Vector3(0, 0.1, 0), false)
	z.target_id = 1
	p.global_position = target.centre() * Vector3(1, 0, 1) - out * 1.6 + Vector3(0, 0.1, 0)
	var smashed := func() -> bool: return target.hp < TownWall.HP
	var t := 0.0
	while t < 20.0 and not smashed.call():
		await wait(0.25)
		t += 0.25
	print("   brute at %s, wall at %s, player at %s" % [z.global_position, target.centre(), p.global_position])
	ok(smashed.call(), "a brute smashes a town wall (after %.1f s)" % t)
	clear_zombies()

	var car := -1
	for i in w.harvest.size():
		if w.harvest[i].spec.kind != "tree" and not w.harvest[i].get("gone", false):
			car = i
			break
	var art: CarArt = w.harvest[car].node.find_children("*", "CarArt", true, false)[0]
	var before := art.parts.values().filter(func(m): return m.visible).size()
	w.rpc_id(1, "req_harvest", car, w.harvest[car].node.global_position + Vector3.UP)
	w.rpc_id(1, "req_harvest", car, w.harvest[car].node.global_position + Vector3.UP)
	ok(art.parts.values().filter(func(m): return m.visible).size() < before, "hitting a wreck knocks parts off")
	await wait(0.3)

## The dam, the weather and the graphics settings.
func _outdoors(p: Player) -> void:
	p.global_position = Nature.DAM + Vector3(0, 0.3, 0)
	await wait(1.5)
	ok(p.global_position.y < Nature.WATER_Y - 0.2 and w.water_depth(p.global_position) > 0.2, "you can wade into the dam (feet at %.2f m)" % p.global_position.y)
	p.look = Vector2(0, 0)
	Input.action_press("forward")
	await wait(9.0)
	Input.action_release("forward")
	ok(p.global_position.y > -0.05 and not Nature.in_dam(p.global_position), "and walk out again")

	var a := []
	var b := []
	for i in 200:
		a.append(w.weather.rain_at(i * 40.0, Vector3.ZERO))
		b.append(w.weather.rain_at(i * 40.0, Vector3.ZERO))
	var wet := a.filter(func(x): return x > 0.1).size()
	ok(a == b, "every PC works out the same weather")
	ok(wet > 4 and wet < 130, "it rains some of the time (%d%%)" % (wet / 2))

	var mine: Dictionary = Gfx.v.duplicate()
	var fine := true
	for name_ in Gfx.PRESETS:
		Gfx.v = Gfx.PRESETS[name_].duplicate()
		Gfx.apply()
		fine = fine and Gfx.preset() == name_
		await wait(0.1)
	for o in Gfx.OPTIONS:
		if o[0] == "":
			continue
		fine = fine and Gfx.v.has(o[0])
		for i in o[2].size():
			Gfx.v[o[0]] = i
			Gfx.apply()
	await wait(0.2)
	ok(fine, "every graphics preset and switch can be applied mid-game")
	fine = true
	for k in Humanoid.LOOKS:
		for i in Humanoid.LOOKS[k]:
			fine = fine and Humanoid.cache.has("%s%s%d" % [k != "human", k, i])
	ok(fine, "every zombie and friend is sculpted before play starts")
	Gfx.v = mine
	Gfx.apply()
	p.global_position = Vector3(16, 0.1, 20)
