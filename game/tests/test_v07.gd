extends "res://tests/test_v05.gd"
## Rules added in version 0.7: digging, cellars, the new pieces, power, smelting and odd zombies.
## Run: godot --headless --fixed-fps 60 --path game res://tests/test_v07.tscn

var dig: Dig
var spot := Vector3.ZERO         # a clear 12 x 12 m field to dig in

## Somewhere open: nothing hard, no trees, no props.
func field() -> Vector3:
	for x in range(-180, 190, 12):
		for z in range(-140, 140, 12):
			if absf(x) < 70 and absf(z) < 70 or dig.tiles.has(Dig.tile_of(x, z)):
				continue
			var q := PackedFloat32Array([x, -3, z, x + 6, 0, z + 6])
			if dig.why_not(false, Dig.BOX, q) == "" and w._dig_block(AABB(Vector3(x - 3, -3, z - 3), Vector3(14, 6, 14))) == "" and not Nature.in_dam(Vector3(x, 0, z)):
				return Vector3(x, 0, z)
	return Vector3.INF

func box(a: Vector3, b: Vector3, fill := false) -> void:
	w._all("ground", [fill, Dig.BOX, PackedFloat32Array([a.x, a.y, a.z, b.x, b.y, b.z])])

func place(kind: String, x: int, l: int, z: int, r := 0) -> Piece:
	w.me.items.merge({"wood": 99, "scrap": 99, "stone": 99, "clay": 99, "iron": 9, "parts": 9, "rope": 9, "cloth": 9, "brick": 20}, true)
	var why := w.why_not(kind, x, l, z, r)
	if why != "":
		print("   can't place ", kind, ": ", why)
	w.rpc_id(1, "req_place", kind, x, l, z, r)
	return w.pieces.get(Piece.slot_id(kind, x, l, z, r))

func _ready() -> void:
	SaveGame.folder = "user://test7_"
	main = load("res://scenes/main.tscn").instantiate()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	await get_tree().process_frame
	Game.options = {"death": "respawn", "needs": "light"}
	Game.start_solo()
	Game.land_seed = 1
	main._start_world()
	await wait(0.6)
	w = main.world
	dig = w.town.dig
	var p := w.me
	clear_zombies()
	w._spawn_t = 9999.0
	w.wild.off = true
	w._haunt_t = 9999.0
	w._event_on = 1
	w.clock = 11.0
	p.invulnerable = 9999.0
	p.warm = 100.0

	# --- lists that have to agree with each other
	var listed := []
	for t in Data.TAB_PIECES:
		listed.append_array(t)
	ok(listed.size() == Data.PIECE_ORDER.size() and Data.PIECES.keys().all(func(k): return k in listed and k in Data.PIECE_ORDER), "every piece is on one tab of the build menu")
	var lost := []
	for r in Data.RECIPES:
		for k in r.cost.keys() + [r.out]:
			if not Data.ITEMS.has(k):
				lost.append(k)
		if not r.kind in Data.KINDS:
			lost.append(r.kind)
	for k in Data.LOOT:
		for l in Data.LOOT[k]:
			if not Data.ITEMS.has(l[0]):
				lost.append(l[0])
	for k in Data.PIECES:
		for c in Data.PIECES[k].cost:
			if not Data.ITEMS.has(c):
				lost.append(c)
	for m in Data.MODS:
		if not Data.WEAPON.has(Data.MODS[m].for):
			lost.append(m)
	ok(lost.is_empty(), "every recipe, piece and loot list names real things %s" % [lost])
	ok(Data.WEAPONS.all(func(x): return Data.WEAPON.has(x) and Data.ITEMS.has(x) and Data.SLOTS.any(func(s): return x in s)), "every weapon has numbers and a key")
	ok(p.count("shovel") == 1, "you start with a shovel")

	# --- digging
	ok(Data.MAP_HALF == 228.0 and dig.tiles.size() > 10, "the bigger map has holes of its own (%d tiles)" % dig.tiles.size())
	spot = field()
	ok(spot.is_finite(), "found a field to dig in: %s" % spot)
	var c := spot + Vector3(2, 0, 2)
	await stand(c + Vector3(0, 0.05, 2.0))
	await wait(0.3)
	ok(p.is_on_floor(), "untouched ground holds you up")
	p.equip("shovel")
	p.look = Vector2(0, -0.95)
	p.items.erase("dirt")
	for i in 6:
		p.cooldown = 0.0
		p.stamina = 100.0
		p._melee_hit()
		await wait(0.1)
	ok(dig.top(c.x, c.z + 0.4) < -0.6 or dig.top(c.x, c.z + 0.8) < -0.6, "six swings of the shovel dig a hole (%.2f m deep)" % -minf(dig.top(c.x, c.z + 0.4), dig.top(c.x, c.z + 0.8)))
	ok(p.count("dirt") >= 3, "and the dirt goes in your bag (%d)" % p.count("dirt"))
	w.rpc_id(1, "req_dig", false, Dig.BALL, PackedFloat32Array([c.x + 40, -0.2, c.z, 0.9]), 0)
	ok(dig.top(c.x + 40, c.z) == 0.0, "nobody digs from 40 m away")
	ok(dig.why_not(false, Dig.BALL, PackedFloat32Array([20.0, 0.0, 0.0, 0.9])) != "", "a road is too hard to dig")
	box(c + Vector3(-2, -3, -2), c + Vector3(2.5, 0, 2.5))
	await wait(0.2)
	await stand(c + Vector3(0, 0.1, 0))
	await wait(1.5)
	ok(p.global_position.y < -2.6 and p.global_position.y > -3.5 and p.is_on_floor(), "a pit three metres deep drops you to its floor (%.2f)" % p.global_position.y)
	ok(dig.soil(c + Vector3(0, -1, 0)) in ["dirt", "clay"] and dig.soil(c + Vector3(0, -6, 0)) in ["stone", "iron_ore", "coal", "gold"], "dirt on top, stone further down")
	# put some back
	p.items.dirt = 20
	p.look = Vector2(0, -0.9)
	await wait(0.1)
	p.fill_in()
	await wait(0.2)
	ok(p.count("dirt") == 17, "filling in costs dirt (%d left)" % p.count("dirt"))
	var t0 := Time.get_ticks_usec()
	for i in 10:
		w._all("ground", [false, Dig.BALL, PackedFloat32Array([c.x + 1.0 + i * 0.1, -1.0, c.z + 1.5, 0.9])])
	print("   one scoop takes %.1f ms" % ((Time.get_ticks_usec() - t0) / 10000.0))
	# a tunnel has a roof
	w._all("ground", [false, Dig.BOX, PackedFloat32Array([c.x - 1.5, -4.5, c.z - 9, c.x + 1.5, -2.25, c.z])])
	await wait(0.1)
	ok(dig.covered(c + Vector3(0, -3.5, -6)) and dig.top(c.x, c.z - 6) == 0.0, "a tunnel leaves the grass on top alone")

	# no cracks anywhere: every edge of the dug ground is shared by two triangles, apart from the rim
	var sides := {}
	for t in dig._nodes:
		var arr: Array = (dig._nodes[t].get_node("Mesh") as MeshInstance3D).mesh.surface_get_arrays(0)
		var at: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size(), 3):
			for k in 3:
				var a := (at[ix[i + k]] * 64.0).round()
				var b := (at[ix[i + (k + 1) % 3]] * 64.0).round()
				var key := [a, b] if a < b else [b, a]
				sides[key] = sides.get(key, 0) + 1
	var cracks := sides.keys().filter(func(q): return sides[q] % 2 == 1 and (q[0].y < -8.0 or q[0].y > 8.0))
	ok(cracks.is_empty(), "no cracks in the dug ground (%d) %s" % [cracks.size(), cracks.slice(0, 6).map(func(q): return q[0] / 64.0)])

	# --- zombies come down after you
	await stand(c + Vector3(0, -2.9, 1.0))
	for z in [-1.0, -2.0, -3.0, -4.0, -5.0, -6.0, -7.0]:
		await stand(c + Vector3(0, -4.3, z))
	await wait(0.5)
	ok(p.trail.size() > 2, "the way in is remembered (%d steps)" % p.trail.size())
	var z := w.spawn_zombie("walker", c + Vector3(0, 0.1, 5.5), false)
	z.target_id = 1
	var nearest := 99.0
	for i in 60:
		z.target_id = 1
		await wait(0.5)
		nearest = minf(nearest, z.global_position.distance_to(p.global_position))
		if nearest < 1.8:
			break
	ok(nearest < 1.8, "a zombie follows you into the tunnel (got to %.1f m)" % nearest)
	clear_zombies()
	# and out of a pit again
	z = w.spawn_zombie("walker", c + Vector3(0.4, -2.9, 1.4), false)
	await stand(c + Vector3(1, 0.1, 8.0))
	var out_y := -9.0
	for i in 800:
		z.target_id = 1          # it can't see out, so it would lose interest between looks
		await wait(0.05)
		out_y = z.global_position.y
		if i % 20 == 0 and OS.has_environment("DBG"):
			print("pit ", z.global_position, z.velocity, " st ", z.state, " tgt ", z.target_id, " head ", z._heading, " sink ", z._sink, " cd ", z.cooldown, " wall ", z.is_on_wall(), " claw ", z.clawed)
		if out_y > -0.6:
			break
	ok(out_y > -0.6, "one in a pit gets itself out (%.1f)" % out_y)
	clear_zombies()

	# --- a cellar: on the 3 m grid, so the pieces fit
	var gx := floori(spot.x / 3.0) + 7
	var gz := floori(spot.z / 3.0)
	var o := Vector3(gx * 3.0, 0, gz * 3.0)
	box(o + Vector3(0, -3, 0), o + Vector3(6, 0, 3))
	await stand(o + Vector3(1.5, -2.9, 1.5))
	await wait(0.2)
	ok(w.why_not("floor", gx, 0, gz, 0) != "", "a floor over a hole needs something to rest on (%s)" % w.why_not("floor", gx, 0, gz, 0))
	ok(w.why_not("wall", gx - 2, -1, gz, 0) == "Dig that out first", "no building inside solid earth")
	var wall := place("wall", gx, -1, gz, 0)
	ok(wall != null and absf(wall.global_position.y + 3.0) < 0.01, "a wall stands in the cellar")
	var ladder := place("ladder", gx, -1, gz, 0)
	var hatch := place("hatch", gx, 0, gz, 0)
	ok(hatch != null, "a trapdoor sits on the cellar wall")
	var post := place("pillar", gx + 1, -1, gz, 0)
	var over := place("floor", gx + 1, 0, gz, 0)
	ok(post != null and over != null, "a support post carries a floor over the hole")
	# climb out
	if ladder and hatch:
		w.rpc_id(1, "req_door", hatch.pid)
		await wait(0.7)
		await stand(ladder.global_transform * Vector3(0, 0.1, -0.95))
		p.look = Vector2(ladder.rotation.y, 0.2)
		Input.action_press("forward")
		var best := -9.0
		for i in 40:
			await wait(0.1)
			best = maxf(best, p.global_position.y)
		Input.action_release("forward")
		ok(hatch.is_open and best > -0.3, "up the ladder and out through the trapdoor (%.2f)" % best)
	# take the earth away from under something and it falls
	var lone := place("lowwall", gx + 4, 0, gz, 0)
	ok(lone != null, "a low wall on the grass")
	box(o + Vector3(11, -3, -2), o + Vector3(16, 0, 2))
	await wait(0.2)
	ok(not w.pieces.values().has(lone) or not is_instance_valid(lone), "undermine it and it comes down")

	# --- base pieces
	var bx := gx + 8
	for t in range(-1, 7):
		for q in range(-2, 5):
			dig._wake([])
	var spotless := field_near(bx, gz)
	bx = spotless.x
	var bz := spotless.y
	await stand(Vector3(bx * 3.0 + 1.5, 0.1, bz * 3.0 + 7.5))
	for k in ["arch", "bars", "fence", "gate", "rail"]:
		var q := place(k, bx, 0, bz, 0)
		ok(q != null, "%s goes up" % k)
		if k == "gate" and q:
			w.rpc_id(1, "req_door", q.pid)
			ok(q.is_open, "the gate opens")
		if k == "bars" and q:
			var m := q.global_transform * Vector3(1.5, 1.55, 0)
			ok(w.clear_line(m + Vector3(0, 0, 1), m - Vector3(0, 0, 1)) and not w.clear_walk(m + Vector3(0, -1.0, 1), m + Vector3(0, -1.0, -1)), "bullets go through bars, bodies don't")
		if k == "fence" and q:
			w.rpc_id(1, "req_upgrade", q.pid, true)
			w.rpc_id(1, "req_upgrade", q.pid, true)
			ok(q.metal == 2 and q.hp > 2000.0 and not q.can_metal(), "metal, then concrete: %d hp" % q.hp)
		if q:
			w._all("remove_piece", [q.pid])
			await get_tree().process_frame
	# power
	var gen := place("generator", bx, 0, bz)
	var lamp := place("lamp", bx + 2, 0, bz)
	var shock := place("efence", bx, 0, bz + 2)
	var bore := place("pump", bx + 2, 0, bz + 1)
	ok(gen and lamp and shock and bore, "generator, lamp, fence and bore stand")
	await wait(0.7)
	ok(not lamp.powered, "no fuel, no light")
	w.rpc_id(1, "req_gen", gen.pid)
	await wait(0.7)
	ok(gen.num > 10.0 and lamp.powered and shock.powered, "a can of fuel runs them all")
	z = w.spawn_zombie("walker", shock.global_position + Vector3(0, 0.1, 1.0), false)
	await wait(1.2)
	ok(z.dead or z.hp < 80.0, "the electric fence bites")
	w.clock = 12.0
	await wait(3.0)
	w._piece_tick(1.0)
	clear_zombies()
	# traps
	var trap := place("shotgun_trap", bx + 4, 0, bz)
	w.rpc_id(1, "req_shells", trap.pid, 4)
	z = w.spawn_zombie("walker", trap.global_transform * Vector3(0, 0.1, -3.0), false)
	await wait(0.6)
	ok(trap.num == 3.0 and (z.dead or z.hp < 80.0), "the shotgun trap goes off (%d shells left)" % trap.num)
	clear_zombies()
	var pit := place("punji", bx + 4, 0, bz + 2)
	z = w.spawn_zombie("walker", pit.global_position + Vector3(0, 0.1, 0), false)
	await wait(0.5)
	ok(z.dead or z.hp < 30.0, "pit spikes do real damage")
	clear_zombies()
	# a scarecrow is more interesting than nothing
	var dummy := place("decoy", bx + 1, 0, bz + 5)
	await stand(Vector3(bx * 3.0 - 30.0, 0.1, bz * 3.0))
	z = w.spawn_zombie("walker", dummy.global_position + Vector3(0, 0.1, 7.0), false)
	await wait(9.0)
	ok(not is_instance_valid(dummy) or dummy.hp < dummy.max_hp, "a scarecrow gets attacked")
	clear_zombies()

	# --- furnace
	await stand(Vector3(bx * 3.0 + 4.5, 0.1, bz * 3.0 - 4.5))
	var oven := place("furnace", bx + 1, 0, bz - 3)
	await wait(0.1)
	p.items.merge({"iron_ore": 2, "coal": 1}, true)
	p.items.erase("iron")
	ok(oven != null and w.nearby(p.global_position).furnace, "a furnace is lit when you build it")
	ok(p.craft(recipe("iron")) and p.count("iron") == 1, "ore and coal make an iron bar")
	p.items.erase("hardhat")
	p.armour = 0.0
	p.hp = 100.0
	p.invulnerable = 0.0
	p.hurt(10.0, p.global_position + Vector3(50, 0, 0))
	var plain := 100.0 - p.hp
	p.items.hardhat = 1
	p.hp = 100.0
	p.hurt(10.0, p.global_position + Vector3(50, 0, 0))
	ok(100.0 - p.hp < plain, "a hard hat takes some of the blow")
	p.invulnerable = 9999.0
	p.bleed = 0.0

	# --- no two zombies alike
	w.day = 6
	w._event_on = 6              # no surprises: a supply plane is noisy enough to wake a sleeper
	w._dropped_on = 6
	var seen := {}
	for i in 400:
		var m := w.roll_mix()
		for k in [m & 15, m >> 4 & 15]:
			if k:
				seen[Data.TRAITS.keys()[k - 1]] = true
	ok(seen.size() == Data.TRAITS.size(), "every oddity turns up by day 6 (%d of %d)" % [seen.size(), Data.TRAITS.size()])
	var looks := {}
	for i in 30:
		z = w.spawn_zombie("walker", p.global_position + Vector3(-20 + i, 0.1, -25), false, w.roll_mix())
		looks[str([z.body.torso.mesh.get_rid(), z.body.head.mesh.get_rid(), z.body.legs[0].mesh.get_rid(), z.body.stretch])] = true
	ok(looks.size() == 30, "thirty zombies, %d different ones" % looks.size())
	var twin := Zombie.new()
	twin.setup(w, 99999, z.type, z.global_position, false, z.mix)
	ok(twin.traits == z.traits and twin.stats.hp == z.stats.hp and twin.body.stretch == z.body.stretch, "every PC makes the same one out of the same number")
	twin.free()
	clear_zombies()
	w._all("piece_num", [gen.pid, 0.0])
	z = w.spawn_zombie("walker", p.global_position + Vector3(-9, 0.1, 0), false, Data.TRAITS.keys().find("sleepy") + 1 | 5 << 8)
	await wait(1.0)
	ok(z.asleep, "some are asleep (%s %s %s %s)" % [z.traits, z.has_goal, z.goal, z.global_position.distance_to(p.global_position)])
	w.req_noise(z.global_position, 20.0)
	await wait(1.0)
	ok(not z.asleep, "a noise wakes them")
	clear_zombies()
	for t in Data.THEMES:
		if t.has("kinds"):
			for i in 20:
				ok_quiet(Data.ZOMBIES.has(w.pick_kind(t)), "horde of %s" % t.name)
	w.come_up(p.global_position + Vector3(-12, 0, -12))
	await wait(0.3)
	ok(w.zombies.values().any(func(o): return Vector2(o.global_position.x - p.global_position.x + 12.0, o.global_position.z - p.global_position.z + 12.0).length() < 4.0), "one climbs out of the ground")
	clear_zombies()

	# --- saving
	var d := w.state()
	var bytes := var_to_bytes(d).size()
	ok(bytes < 400000, "a dug-up world still saves small (%d kB)" % (bytes / 1024))
	var before := dig.top(c.x, c.z)
	var depth := dig.tiles.size()
	dig.tiles.clear()
	dig.unpack(d.dug)
	ok(dig.tiles.size() == depth and absf(dig.top(c.x, c.z) - before) < 0.01, "holes are still there after loading")
	ok(d.pieces.any(func(x): return x[0] == "shotgun_trap" and x[8] == 3.0), "and the shotgun trap keeps its shells")

	print("RESULT: %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails else 0)

func ok_quiet(good: bool, what: String) -> void:
	if not good:
		ok(false, what)

## A clear spot on the building grid, near these cells.
func field_near(x: int, z: int) -> Vector2i:
	for r in range(0, 30):
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				var a := Vector3((x + dx) * 3.0, 0, (z + dz) * 3.0)
				if absf(a.x) > 200 or absf(a.z) > 200:
					continue
				var good := true
				for i in range(-1, 7):
					for k in range(-4, 7):
						var at := a + Vector3(i * 3.0 + 1.5, 0, k * 3.0 + 1.5)
						if dig.is_hard(at.x, at.z) or dig.touched(at.x, at.z):
							good = false
							break
					if not good:
						break
				if good and w._dig_block(AABB(a + Vector3(-3, -1, -12), Vector3(24, 4, 33))) == "":
					return Vector2i(x + dx, z + dz)
	return Vector2i(x, z)
