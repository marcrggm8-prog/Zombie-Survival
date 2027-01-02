extends "res://tests/test_v05.gd"
## Rules added in version 0.8: the country, generated towns, things to drive and the animals.
## Run: godot --headless --fixed-fps 60 --path game res://tests/test_v08.tscn

func _ready() -> void:
	SaveGame.folder = "user://test8_"
	SaveGame.erase(1)
	main = load("res://scenes/main.tscn").instantiate()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	await get_tree().process_frame
	lay_of_the_land()
	Game.options = {"death": "respawn", "needs": "light"}
	await start(1)
	await towns()
	await rides()
	await animals()
	await saving()
	print("RESULT: %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails else 0)

func quiet() -> void:
	clear_zombies()
	w._spawn_t = 9999.0
	w._haunt_t = 9999.0
	w._event_on = 1
	w.wild.off = true
	w.me.invulnerable = 9999.0
	w.me.warm = 100.0

func start(number: int) -> void:
	Game.start_solo()
	Game.land_seed = number
	Game.save_slot = 1
	main._start_world()
	await wait(0.6)
	w = main.world
	quiet()
	w.clock = 11.0

func go(p: Vector3) -> void:
	w.me.velocity = Vector3.ZERO
	w.me.global_position = Vector3(p.x, Land.height(p.x, p.z) + 0.15, p.z)

## The sums behind the country, for a handful of countries.
func lay_of_the_land() -> void:
	var few := []
	var lost := []
	var twice := []
	var steep := []
	for number in [1, 2, 77, 4242, 812345]:
		Land.make(number)
		var n := Land.towns.filter(func(t): return t.kind == "town").size()
		if n < 5 or Land.towns.size() < 11 or Land.ponds.size() < 6:
			few.append(number)
		for t in Land.towns:
			if Land.road_dist(t.at) > 40.0:
				lost.append([number, t.name])
			if absf(Land.height(t.at.x, t.at.y)) > 0.01:
				steep.append(t.name)
		var again := [Land.towns.duplicate(true), Land.ponds.duplicate(true), Land.height(700, -633), Land.rides()]
		Land.make(number)
		if again != [Land.towns, Land.ponds, Land.height(700, -633), Land.rides()]:
			twice.append(number)
		# no road runs up a cliff
		for r in Land.roads:
			for i in range(0, r.pts.size(), 7):
				var q: Vector2 = r.pts[i]
				if absf(Land.height(q.x, q.y)) > 0.01 and Land.inside(Vector3(q.x, 0, q.y), 200.0):
					steep.append([number, q])
	ok(few.is_empty(), "every country has enough towns and waterholes %s" % [few])
	ok(lost.is_empty(), "every town has a road to it %s" % [lost])
	ok(steep.is_empty(), "towns and roads lie on flat ground %s" % [steep.slice(0, 4)])
	ok(twice.is_empty(), "the same number makes the same country every time %s" % [twice])
	Land.make(5)
	var other := Land.towns.duplicate(true)
	Land.make(6)
	ok(other != Land.towns, "a different number makes a different one")
	for k in Data.BEASTS:
		for g in Data.BEASTS[k].gives:
			if not Data.ITEMS.has(g):
				ok(false, "%s gives %s, which isn't a thing" % [k, g])
	for t in [Data.BUSH, Data.STREETS]:
		for k in t:
			ok_quiet(Data.BEASTS.has(k), k + " is an animal")

func ok_quiet(good: bool, what: String) -> void:
	if not good:
		ok(false, what)

func towns() -> void:
	var t: Dictionary = Land.towns[2]
	ok(not w.outback.sites.has(2), "a far-off town isn't there until you come near")
	go(Vector3(t.at.x, 0, t.at.y))
	for i in 200:
		await wait(0.1)
		if w.outback.sites.has(2) and w.outback.sites[2].up:
			break
	ok(w.outback.sites.has(2) and w.outback.sites[2].up, "%s comes up when you get there" % t.name)
	ok(w.me.global_position.y > -0.5, "and the ground holds you")
	await wait(0.3)
	ok(w.done_goals.has("travel") and w.done_goals.has("town2"), "and you are told where you are")
	var s = w.outback.sites[2].s
	ok(s.houses.size() >= 6, "it has %d buildings" % s.houses.size())
	var near := w.outback.boxes.keys().filter(func(i): return w.outback.site_of(i) == s)
	ok(near.size() > 12, "and %d things to search" % near.size())
	# search one, walk off so the town goes, come back: still searched
	var id: int = near[0]
	w.rpc_id(1, "req_loot", id)
	await wait(0.2)
	ok(w.away.open.has(id) or w.outback.boxes[id].open, "something in it gets searched")
	# walk off for long enough and come back
	go(Vector3(900, 0, 900) if t.at.distance_to(Vector2(900, 900)) > 700 else Vector3(-900, 0, -900))
	for i in 100:
		await wait(0.1)
		if not w.outback.sites.has(2):
			break
	ok(not w.outback.sites.has(2), "a town you leave behind is put away")
	go(Vector3(t.at.x, 0, t.at.y))
	for i in 200:
		await wait(0.1)
		if w.outback.sites.has(2) and w.outback.sites[2].up:
			break
	ok(w.outback.boxes.has(id) and w.outback.boxes[id].open, "and it comes back the way you left it")
	# back again while it is still being packed up
	w.outback._take_down(2)
	for i in 3:
		w.outback.sites[2].queue.pop_back().call()
	w.outback.raise_now(2)
	await wait(0.3)
	ok(w.outback.sites[2].up and is_instance_valid(w.outback.sites[2].s) and w.outback.boxes[id].open, "turning round at the last moment is fine too")

func rides() -> void:
	var kinds := {}
	for v in w.rides:
		kinds[v.kind] = true
	ok(kinds.size() == Data.RIDES.size(), "%d things to drive, of %d kinds" % [w.rides.size(), kinds.size()])
	ok(w.rides[0] == w.ute, "the old ute is still the first")
	for k in ["dirtbike", "fourby", "pushbike"]:
		var v: Ute = w.rides.filter(func(q): return q.kind == k)[0]
		go(Vector3(0, 0, 330))
		v.fixed = true
		v.fuel = 50.0
		v.place(Vector3(3.0, 0.1, 336), PI)
		await wait(0.5)
		w.rpc_id(1, "req_seat", 0, v.num)
		await wait(0.3)
		ok(w.me.seat == 0 and w.me.vehicle() == v, "you can get on the %s" % k)
		var from := v.global_position
		Input.action_press("forward")
		await wait(3.0)
		Input.action_release("forward")
		var far := v.global_position.distance_to(from)
		ok(far > 9.0, "and it goes: %d m in 3 s" % far)
		if k == "pushbike":
			ok(v.fuel == 50.0, "without any fuel")
		else:
			ok(v.fuel < 50.0, "burning fuel")
		v.speed = 0.0
		w.rpc_id(1, "req_seat", -1, v.num)
		await wait(0.3)
		ok(w.me.seat < 0, "and get off again")

func beast(k: String, off: Vector3) -> Beast:
	for id in w.wild.beasts.keys():
		w.wild.b_gone(id)
	var at := w.me.global_position + off
	at.y = Land.height(at.x, at.z) + 0.1
	return w.wild.add(k, at)

func animals() -> void:
	var p := w.me
	go(Vector3(330, 0, 240))
	await wait(1.0)
	w.clock = 10.0
	var b := beast("roo", Vector3(0, 0.1, -7))
	await wait(3.0)
	ok(b.global_position.distance_to(p.global_position) > 14.0, "kangaroos bolt when you get close")
	# hunting
	b = beast("roo", Vector3(0, 0, -3))
	var id := b.zid
	w.rpc_id(1, "req_hit", id, 90.0, b.global_position, "rifle", false)
	await wait(0.3)
	ok(b.dead and w.wild.bodies.has(id), "one good shot drops one")
	var meat: int = p.count("raw_meat")
	w.interact({"act": "carve", "id": id})
	await wait(0.2)
	ok(p.count("raw_meat") > meat and p.count("hide") > 0 and not w.wild.bodies.has(id), "and it gives meat and hide, once")
	var steak: Dictionary = Data.RECIPES.filter(func(r): return r.out == "steak")[0]
	ok(steak.cost.has("raw_meat"), "the meat cooks into a steak")
	# the ones that fight back
	for k in ["boomer", "cassowary", "boar"]:
		go(Vector3(330, 0, 240))
		await wait(0.3)
		p.hp = 100.0
		p.invulnerable = 0.0
		b = beast(k, Vector3(0, 0.1, -5))
		for i in 80:
			await wait(0.1)
			if p.hp < 95.0:
				break
		ok(p.hp < 95.0, "a %s left standing too close goes for you" % Data.BEASTS[k].name.to_lower())
	p.bleed = 0.0
	w.clock = 22.0
	p.hp = 100.0
	p.invulnerable = 0.0
	b = beast("dingo", Vector3(0, 0.1, -9))
	w.wild.add("dingo", p.global_position + Vector3(2, 0.1, -9), b.zid)
	for i in 120:
		await wait(0.1)
		if p.hp < 95.0:
			break
	ok(p.hp < 95.0, "dingoes hunt at night")
	w.clock = 10.0
	# venom
	p.hp = 100.0
	p.invulnerable = 0.0
	p.items.erase("gaiters")
	p.venom = 0.0
	b = beast("snake", Vector3(0, 0.1, -1.2))
	for i in 60:
		await wait(0.1)
		if p.venom > 0.0:
			break
	ok(p.venom > 30.0, "a brown snake you stand next to bites, with venom")
	ok(p.ailments().any(func(a): return a[0].begins_with("Venom")), "and the screen says so")
	beast("huntsman", Vector3(0, 0.1, -30))
	var was := p.hp
	await wait(3.0)
	ok(p.hp < was, "venom eats at you")
	p.items.antivenom = 1
	p.use("antivenom")
	ok(p.venom <= 0.0 and p.count("antivenom") == 0, "antivenom stops it")
	p.items.gaiters = 1
	p.envenom(40.0, "snake")
	ok(p.venom > 1.0 and p.venom < 15.0, "gaiters stop most of a bite")
	p.venom = 0.0
	p.items.erase("gaiters")
	# the billabong
	var pond: Array = Land.ponds[0]
	p.invulnerable = 9999.0
	go(Vector3(pond[0].x + pond[1] * 0.8, 0, pond[0].y))
	await wait(1.0)
	for i in w.wild.beasts.keys():
		w.wild.b_gone(i)
	w.wild._crocs(p.global_position + Vector3(60, 0, 0))
	var crocs := w.wild.beasts.values().filter(func(q): return q.kind == "croc")
	ok(crocs.size() == 1, "a billabong has one crocodile")
	p.invulnerable = 0.0
	p.hp = 100.0
	for i in 200:
		await wait(0.1)
		if p.hp < 90.0:
			break
	ok(p.hp < 90.0, "and wading in is a bad idea")
	p.hp = 100.0
	p.bleed = 0.0
	p.downed = false
	p.invulnerable = 9999.0
	go(Vector3(330, 0, 240))
	await wait(0.5)
	b = beast("emu", Vector3(0, 0.1, -9))
	b.fright = -1.0
	w.wild.hit(b, 500.0, b.global_position, "bomb", p.global_position, 1)
	ok(b.dead, "explosions count too")
	# the stock takes care of itself
	w.wild.off = false
	for i in 40:
		w.wild._tidy()
		w.wild._stock()
		await get_tree().physics_frame
	var n := w.wild.beasts.size()
	ok(n > 2 and n < 40, "%d animals about in the bush" % n)
	w.wild.off = true
	go(Vector3(-900, 0, -900))
	await wait(0.5)
	w.wild._tidy()
	await wait(0.2)
	ok(w.wild.beasts.values().filter(func(q): return q.global_position.distance_to(p.global_position) > 400.0).is_empty(), "the ones far behind are let go")

func saving() -> void:
	var p := w.me
	var v: Ute = w.rides[5]
	v.place(Vector3(40, 0.1, 340), 1.0)
	v.fuel = 33.0
	v.fixed = true
	var t: Dictionary = Land.towns[2]
	go(Vector3(t.at.x + 4, 0, t.at.y))
	await wait(0.4)
	var open: Array = w.away.open.keys()
	ok(w.save_now(), "a game out there saves")
	var d := SaveGame.read(1)
	main.to_menu("")
	await wait(0.6)
	main._resume(1, true)
	for i in 300:
		await wait(0.1)
		if main.world and main.world.me:
			break
	await wait(0.5)
	w = main.world
	quiet()
	p = w.me
	ok(w.land_seed == 1 and Land.towns[2] == t, "it comes back in the same country")
	ok(Vector2(p.global_position.x, p.global_position.z).distance_to(t.at) < 12.0 and p.global_position.y > -0.6, "where you were, on solid ground")
	ok(w.outback.sites.has(2) and w.outback.sites[2].up, "with the town around you")
	ok(w.rides[5].global_position.distance_to(Vector3(40, 0.1, 340)) < 2.0 and w.rides[5].fuel == 33.0 and w.rides[5].fixed, "and the car where you parked it")
	ok(open.all(func(i): return w.away.open.has(i)), "and what you searched still searched")
	# a game saved by version 0.7 knows nothing of any of this
	d.erase("seed")
	d.erase("away")
	d.ute = d.rides[0]
	d.erase("rides")
	d.me.pos = Vector3(3, 0.1, 5)
	main.to_menu("")
	await wait(0.6)
	SaveGame.write(1, d)
	main._resume(1, true)
	for i in 300:
		await wait(0.1)
		if main.world and main.world.me:
			break
	w = main.world
	ok(w.me.global_position.distance_to(Vector3(3, 0.1, 5)) < 3.0 and w.rides.size() > 20, "a save from before 0.8 still loads, with the new country around it")
	SaveGame.erase(1)
