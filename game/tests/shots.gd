extends Node
## Takes screenshots of set scenes. Run with a screen (or xvfb-run):
## godot --path game res://tests/shots.tscn -- <output folder> [shot names]

var w: World
var main: Node
var out := ""
var only := []

func frames(n: int, drawn := 3) -> void:
	# drawing is slow without a graphics card: only draw the last few
	for i in n:
		RenderingServer.render_loop_enabled = i >= n - drawn
		var t0 := Time.get_ticks_msec()
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 4000:
			print("slow frame ", Time.get_ticks_msec() - t0, " ms")

func snap(shot: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, shot])
	print("saved ", shot, " at ", Time.get_ticks_msec() / 1000, " s")

func want(s: String) -> bool:
	return only.is_empty() or s in only

func look(pos: Vector3, at: Vector3) -> void:
	w.me.global_position = pos
	w.me.velocity = Vector3.ZERO
	var d := at - (pos + Vector3.UP * 1.62)
	w.me.look = Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))

## Go somewhere far off and wait until the land and any town there are up.
func out_to(pos: Vector3, at: Vector3, hour: float) -> void:
	w.clock = hour
	if pos.y < 50.0:
		pos.y = Land.height(pos.x, pos.z) + 0.1
		at.y += Land.height(at.x, at.z)
	else:
		w.me.set_physics_process(false)
	look(pos, at)
	# a frame takes seconds here even undrawn, so don't wait for it to come bit by bit
	w.outback.hurry()
	clear()
	await frames(4, 2)

func pose(type: String, pos: Vector3, id: int, state := 2) -> Zombie:
	w.z_spawn(900 + id, type, pos, false)
	var z: Zombie = w.zombies[900 + id]
	z.set_physics_process(false)
	var d := w.me.global_position - pos
	z.rotation.y = atan2(-d.x, -d.z)
	for i in 20:
		z.body.animate(0.05, z.stats.speed, state >= 2)
	return z

func clear() -> void:
	for id in w.zombies.keys():
		w.z_gone(id)

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	only = Array(a.slice(1))
	# which graphics preset to picture: set GFX=low, medium, high or ultra
	Gfx.v = Gfx.PRESETS[OS.get_environment("GFX") if OS.has_environment("GFX") else "high"].duplicate()
	for q in OS.get_environment("SET").split(",", false):      # single switches, such as SET=aa=0,air=1
		Gfx.v[q.get_slice("=", 0)] = int(q.get_slice("=", 1))
	if OS.has_environment("BLUR"):
		Gfx.motion_blur = float(OS.get_environment("BLUR"))
	Gfx.apply()
	main = load("res://scenes/main.tscn").instantiate()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await frames(4, 0)
	if want("menu"):
		await frames(6)
		await snap("menu")
	if want("setup"):
		main._setup(false)
		await frames(4)
		await snap("setup")
	if want("menu_graphics"):
		main._graphics()
		await frames(4)
		await snap("menu_graphics")
	Game.options = {"death": "respawn", "needs": "light"}
	Game.start_solo()
	Game.land_seed = 1                  # the same outback in every picture
	print("menu ready ", Time.get_ticks_msec())
	RenderingServer.render_loop_enabled = false
	main._start_world()
	print("world ready ", Time.get_ticks_msec())
	w = main.world
	w.set_meta("testing", true)
	w._spawn_t = 9999.0
	w.wild.off = true
	clear()
	w.me.invulnerable = 9999.0
	w.hud.get_child(0)
	await frames(4, 0)
	w.clock = 10.0
	if want("start"):
		await frames(6)
		await snap("start")
	# out of town: [where to stand, where to look, hour]
	var d: Dictionary = Land.towns[3]
	var away := {
		"o_edge": [Vector3(70, 0, 1.5), Vector3(200, 4, 0), 10.0],
		"o_back": [Vector3(190, 0, -40), Vector3(0, 6, 0), 16.5],
		"o_bush": [Vector3(330, 0, 240), Vector3(420, 8, 160), 9.0],
		"o_hill": [Vector3(300, 0, 420), Vector3(600, 0, 200), 17.2],
		"o_town": [Vector3(d.at.x, 0, d.at.y) + Vector3(-60, 0, 2), Vector3(d.at.x, 2, d.at.y), 10.0],
		"o_shops": [Vector3(d.at.x, 0, d.at.y) + Vector3(-14, 0, 1), Vector3(d.at.x + 12, 3, d.at.y - 9), 14.0],
		"o_far": [Vector3(d.at.x, 0, d.at.y) + Vector3(-190, 0, -60), Vector3(d.at.x, 2, d.at.y), 15.0],
		"o_station": [Vector3(Land.towns[8].at.x + 34, 0, Land.towns[8].at.y + 20), Vector3(Land.towns[8].at.x, 2, Land.towns[8].at.y), 8.0],
		"o_servo": [Vector3(Land.towns[9].at.x - 24, 0, Land.towns[9].at.y + 2), Vector3(Land.towns[9].at.x, 2, Land.towns[9].at.y - 6), 18.0],
		"o_camp": [Vector3(Land.towns[7].at.x - 20, 0, Land.towns[7].at.y + 12), Vector3(Land.towns[7].at.x, 1, Land.towns[7].at.y), 11.0],
		"o_sky": [Vector3(0, 900, 300), Vector3(0, 0, 0), 11.0],
	}
	for k in away:
		if want(k):
			await out_to(away[k][0], away[k][1], away[k][2])
			await snap(k)
	# the locals, held still for the picture: [kind, from the camera: across, ahead, turned]
	var pond: Array = Land.ponds[3]
	var bank := Vector3(pond[0].x, 0, pond[0].y + pond[1] + 0.5)
	var open := Vector3(330, 0, 240)
	var wild := {
		"w_roos": [Vector3(-30, 0, 330), Vector3(-90, 4, 360), 8.0, [["roo", -2.5, 9, 0.6], ["roo", 0.3, 12, -0.5], ["roo", 2.9, 10, 1.9], ["roo", 5.5, 16, 0.2], ["boomer", -5.0, 13, 2.4]]],
		"w_emus": [open + Vector3(-12, 0, 20), open + Vector3(50, 2, 70), 16.5, [["emu", -1.8, 7, 0.9], ["emu", 1.6, 9, -0.6], ["emu", 4.6, 14, 1.2], ["cassowary", -5.0, 9, 2.6]]],
		"w_dingoes": [open, open + Vector3(90, 2, -80), 21.5, [["dingo", -1.6, 5.5, 3.0], ["dingo", 1.2, 6.5, 3.3], ["dingo", 3.6, 8, 3.6]]],
		"w_croc": [bank, Vector3(pond[0].x, -0.4, pond[0].y + 3), 17.4, [["croc", 0.8, 7.5, 2.7]]],
		"w_snake": [open + Vector3(6, 0, 6), open + Vector3(12, -7, 1), 10.0, [["snake", -0.3, 2.3, 3.0]]],
		"w_bear": [open, open + Vector3(90, 2, -80), 20.3, [["dropbear", 0.2, 2.6, 3.1]]],
	}
	for k in wild:
		if want(k):
			await out_to(wild[k][0], wild[k][1], wild[k][2])
			if k == "w_dingoes" or k == "w_bear":
				w.me.torch.visible = true
			var ahead: Vector3 = ((wild[k][1] - wild[k][0]) * Vector3(1, 0, 1)).normalized()
			for q in wild[k][3]:
				var at: Vector3 = wild[k][0] + ahead * q[2] + ahead.cross(Vector3.UP) * q[1]
				at.y = Land.height(at.x, at.z) if q[0] != "croc" else Nature.WATER_Y - 0.34
				var b: Beast = w.wild.add(q[0], at)
				b.set_physics_process(false)
				b.rotation.y = atan2(-ahead.x, -ahead.z) + q[3]
				b.state = Beast.CROSS if q[0] in ["snake", "dingo", "dropbear", "boomer"] else Beast.IDLE
				b.body.sunk = float(q[0] == "croc")
			await frames(14)
			await snap(k)
			for id in w.wild.beasts.keys():
				w.wild.b_gone(id)
	if want("w_bike") or want("w_drive"):
		for k in ["w_bike", "w_drive"]:
			if not want(k):
				continue
			var v: Ute = w.rides.filter(func(q): return q.kind == ("dirtbike" if k == "w_bike" else "fourby"))[0]
			await out_to(Vector3(0, 0, 330), Vector3(0, 2, 400), 16.8)
			v.place(Vector3(0, 0.3, 334), PI)
			if k == "w_bike":
				look(Vector3(3.0, 0.1, 331.6), Vector3(-0.3, 0.9, 334.6))
			else:
				look(Vector3(4.9, 0.1, 330), Vector3(-0.3, 1.1, 335))
			await frames(30)
			await snap(k)
	if want("street"):
		look(Vector3(5, 0.1, 5.5), Vector3(-30, 2, -8))
		for i in 4:
			pose(["walker", "walker", "runner", "walker"][i], Vector3(-2 - i * 3.0, 0, [2, -1, 4, 0][i]), i)
		await frames(8)
		await snap("street")
		clear()
	if want("zombies"):
		look(Vector3(0, 0.1, 12), Vector3(0, 1.3, 7))
		var t := ["walker", "runner", "brute", "screamer", "walker"]
		for i in 5:
			pose(t[i], Vector3(-2.6 + i * 1.3, 0, 8.4 - (0.6 if i == 2 else 0.0)), i + 3, 2 if i % 2 else 1)
		w.me.equip("pistol")
		await frames(8)
		await snap("zombies")
		clear()
	if want("house"):
		look(Vector3(-22.2, 0.1, 16.5), Vector3(-25, 1.0, 20.4))
		await frames(8)
		await snap("house")
	# a base
	for p in [["floor", 5, 0, 7, 0], ["floor", 6, 0, 7, 0], ["floor", 5, 0, 8, 0], ["floor", 6, 0, 8, 0], ["wall", 5, 0, 7, 0], ["window", 6, 0, 7, 0], ["wall", 5, 0, 7, 1], ["window", 5, 0, 8, 1],
		["wall", 7, 0, 7, 1], ["wall", 7, 0, 8, 1], ["wall", 5, 0, 9, 0], ["door", 6, 0, 9, 0], ["floor", 5, 1, 7, 0], ["floor", 6, 1, 7, 0], ["floor", 5, 1, 8, 0], ["workbench", 5, 0, 7, 0],
		["campfire", 8, 0, 9, 0], ["spikes", 4, 0, 10, 0], ["spikes", 6, 0, 10, 0], ["lantern", 7, 0, 9, 0], ["window", 5, 1, 7, 0], ["wall", 5, 1, 7, 1], ["bedroll", 6, 0, 7, 0], ["stairs", 3, 0, 8, 0]]:
		w.add_piece(p[0], p[1], p[2], p[3], p[4], p[0] in ["door"] or p == ["wall", 5, 0, 9, 0], true)
	if want("base"):
		look(Vector3(25.5, 0.1, 34), Vector3(18, 1.6, 25))
		w.me.equip("shotgun")
		w.me.items.shotgun = 1
		w.me.equip("shotgun")
		await frames(10)
		await snap("base")
	if want("aim"):
		look(Vector3(20, 0.1, 40), Vector3(20, 1.5, 48))
		pose("walker", Vector3(20, 0, 46), 40)
		Input.action_press("aim")
		w.me.equip("shotgun")
		await frames(14)
		await snap("aim")
		Input.action_release("aim")
		clear()
	if want("friend"):
		look(Vector3(20, 0.1, 40), Vector3(20, 1.4, 48))
		w._add_player(55, "Mate")
		w._add_player(56, "Kiddo")
		w.players[55].apply_net(Vector3(19.2, 0, 43.4), Vector2(2.6, 0), 1, 0, 80)
		w.players[56].apply_net(Vector3(21.2, 0, 43.8), Vector2(0.7, 0), 0, 0, 80)
		w.me.equip("hatchet")
		await frames(14)
		await snap("friend")
	if want("store"):
		look(Vector3(12, 0.1, 1), Vector3(16.5, 2.4, -10))
		await frames(12)
		await snap("store")
	if want("build"):
		look(Vector3(21.5, 0.1, 31.5), Vector3(19.7, 3.6, 26.5))
		w.me.items.wood = 60
		w.me.toggle_build()
		w.me.build_i = 0
		await frames(8)
		await snap("build")
		w.me.toggle_build()
	if want("craft"):
		look(Vector3(17, 0.1, 23.6), Vector3(16.5, 1, 21.5))
		w.me.items.merge({"scrap": 20, "parts": 4, "cloth": 6, "wood": 30}, true)
		w.hud.craft_panel.visible = true
		await frames(6)
		await snap("craft")
		w.hud.craft_panel.visible = false
	if want("night"):
		w.clock = 23.0
		look(Vector3(20, 0.1, 31.5), Vector3(14, 1.4, 40))
		w.me.torch_on = true
		w.me.torch.visible = true
		w.me.items.zapper = 1
		w.me.mags.zapper = 10
		w.me.equip("zapper")
		for i in 7:
			pose(["walker", "runner", "walker", "screamer", "brute", "walker", "walker"][i], Vector3(18.5 - i * 1.4, 0, 36 + (i * 37 % 5)), i + 10)
		await frames(12)
		await snap("night")
	if want("nightbase"):
		w.clock = 23.0
		look(Vector3(28.5, 0.1, 35), Vector3(18, 1.6, 26))
		w.me.torch.visible = false
		await frames(12)
		await snap("nightbase")
	if want("dusk"):
		clear()
		w.clock = 19.3
		look(Vector3(10, 0.1, 3), Vector3(-30, 4, -8))
		await frames(10)
		await snap("dusk")
	# things to look at up close: [name, day, clock, look from, look at]
	for k in [["dam", 1, 17.5, Vector3(66, 0.1, 82), Vector3(88, 1.5, 68)], ["dam_edge", 1, 9.0, Vector3(82, 0.1, 59.6), Vector3(82, 0.2, 72)], ["servo", 1, 9.5, Vector3(-28.0, 0.1, -6.0), Vector3(-33.6, 1.1, -10.4)],
		["car", 1, 9.0, Vector3(-8.6, 0.1, -1.6), Vector3(-12, 0.5, 1.8)], ["ute", 1, 9.0, Vector3(25.4, 0.1, 2.4), Vector3(22, 0.5, -1.7)], ["homes", 1, 9.0, Vector3(-18, 0.1, 4), Vector3(-23, 2.6, 14)],
		["grass", 1, 8.0, Vector3(-30, 0.1, 36), Vector3(-60, 0.4, 62)], ["inside", 1, 9.5, Vector3(-16.5, 0.1, 16.5), Vector3(-26, 1.2, 17)], ["wreck_stripped", 1, 9.0, Vector3(-8.6, 0.1, -1.6), Vector3(-12, 0.5, 1.8)],
		["smash", 1, 9.0, Vector3(16, 0.1, -3.0), Vector3(17, 1.6, -14)], ["collapse", 1, 9.0, Vector3(22, 0.1, 1.5), Vector3(16, 2.0, -16)],
		["lounge", 1, 9.5, Vector3(-22.0, 0.1, 17.6), Vector3(-26.0, 0.9, 12.6)], ["kitchen", 1, 9.5, Vector3(-39.8, 0.1, 15.0), Vector3(-42.6, 0.9, 21)], ["yard", 1, 9.0, Vector3(-30.0, 0.1, 5.6), Vector3(-19, 1.2, 14)],
		["yard_back", 1, 15.0, Vector3(-28.5, 0.1, 27.0), Vector3(-18, 1.3, 22)], ["roadblock", 1, 17.5, Vector3(53, 0.1, 2.5), Vector3(66, 1.6, -2.5)], ["shops", 1, 16.5, Vector3(4, 0.1, 3.5), Vector3(20, 1.8, -13)],
		["servo_front", 1, 8.5, Vector3(-19.5, 0.1, -4.5), Vector3(-32, 1.6, -14)], ["store_in", 1, 9.5, Vector3(17.5, 0.1, -13.2), Vector3(16, 0.9, -20)], ["police_in", 1, 9.5, Vector3(41.0, 0.1, -16.0), Vector3(37, 0.9, -22)],
		["class", 1, 9.5, Vector3(-14.2, 0.1, -67.6), Vector3(-7.5, 1.1, -73.5)], ["silos", 1, 17.8, Vector3(55, 0.1, -27), Vector3(84, 9, -46)], ["mast", 1, 9.0, Vector3(-52, 0.1, -36), Vector3(-72, 9, -64)],
		["billboard", 1, 9.0, Vector3(-61, 0.1, -3.6), Vector3(-72, 2.6, -9)], ["help", 1, 18.5, Vector3(12, 0.1, 5.5), Vector3(2, 0.6, -14)], ["night_street", 1, 22.0, Vector3(3.5, 0.1, 5.5), Vector3(-26, 2.5, -8)],
		["clinic", 1, 9.5, Vector3(60, 0.1, -3.5), Vector3(66, 1.8, -16)], ["clinic_in", 1, 9.5, Vector3(63.5, 0.1, -16.6), Vector3(60, 1.0, -25)], ["hardware", 1, 9.0, Vector3(103, 0.1, -4.0), Vector3(118, 1.6, -18)],
		["timber", 1, 9.0, Vector3(120.5, 0.1, -8.5), Vector3(128, 1.2, -21)], ["caravans", 1, 16.8, Vector3(-109, 0.1, 14), Vector3(-130, 1.3, 30)], ["oval", 1, 17.2, Vector3(-86, 0.1, 96), Vector3(-114, 2.0, 118)], ["club", 1, 9.5, Vector3(-101, 0.1, 124), Vector3(-97, 1.8, 134)],
		["corn", 1, 18.2, Vector3(101, 0.1, 94), Vector3(122, 1.2, 118)], ["corn_in", 1, 18.4, Vector3(121, 0.1, 118), Vector3(124, 1.4, 124)], ["heli", 1, 16.0, Vector3(104, 0.1, -107), Vector3(118, 1.6, -118)], ["heli_left", 1, 10.0, Vector3(109.5, 0.1, -117.5), Vector3(116, 1.3, -116)], ["heli_right", 1, 10.0, Vector3(121.5, 0.1, -116.5), Vector3(116, 1.3, -116.4)], ["heli_nose", 1, 10.0, Vector3(114.2, 0.1, -122.2), Vector3(115.3, 1.3, -117)], ["heli_tail", 1, 10.0, Vector3(114, 0.1, -103.5), Vector3(119, 0.9, -107.5)],
		["camp", 1, 17.0, Vector3(-103, 0.1, -103), Vector3(-120, 2.0, -118)], ["tower", 1, 17.0, Vector3(-108, 0.1, -106), Vector3(-126, 4.5, -124)], ["ute_ours", 1, 9.0, Vector3(-11.5, 0.1, -6.8), Vector3(-16.8, 0.5, -11.2)],
		["fire", 1, 22.0, Vector3(6.6, 0.1, -5.6), Vector3(3.0, 1.0, -11)], ["shed", 1, 9.5, Vector3(-57.5, 0.1, -19.6), Vector3(-65, 1.0, -26)]]:
		if not want(k[0]):
			continue
		clear()
		w.day = k[1]
		w.clock = k[2]
		w._was_night = false
		look(k[3], k[4])
		w.hud.visible = false
		w.me.view.visible = k[0] == "smash"
		w.me.torch.visible = false
		await frames(4, 0)
		if k[0] == "wreck_stripped":
			for i in 6:
				w.set_harvest(0, i + 1, Vector3(-10.4, 1.0, 1.0))
				await frames(3)
			await get_tree().create_timer(1.0).timeout
		if k[0] in ["smash", "collapse"]:
			var ws: Array = w.town.walls.filter(func(t): return not t.inner and t.house.global_position.distance_to(Vector3(9, 0, -24)) < 0.1 and t.global_position.z > -12.1)
			for i in (2 if k[0] == "smash" else ws.size()):
				w.damage_wall(ws[1 + i * 2 if k[0] == "smash" else i].wid, 999.0, Vector3(16, 1.4, -10))
			if k[0] == "smash":
				w.damage_wall(ws[4].wid, 150.0, Vector3(22, 1.4, -10))
			else:
				for t in w.town.walls:
					if t.house == ws[0].house and not t.inner and not t.broken() and not t.house.fallen:
						w.damage_wall(t.wid, 999.0, Vector3(16, 1.4, -18))
			await get_tree().create_timer(0.45 if k[0] == "smash" else 1.0).timeout
		await frames(3)
		await snap(k[0])
		if OS.has_environment("MIRROR") and w.town.nature.water._view:
			w.town.nature.water._view.get_texture().get_image().save_png(out + "/mirror.png")
	w.me.view.visible = true
	w.hud.visible = true
	# the new things in use
	w.clock = 10.0
	w._was_night = false
	if want("drive"):
		clear()
		w.ute.fixed = true
		w.ute.place(Vector3(20, 0.05, -1.8), PI / 2)
		w.set_seats([1, 0, 0, 0])
		for i in 3:
			pose("walker", Vector3(6 - i * 3.0, 0, -2.5 + i * 1.5), 60 + i)
		w.ute.speed = 11.0
		w.ute.set_physics_process(false)
		await frames(10)
		await snap("drive")
		w.set_seats([0, 0, 0, 0])
		w.ute.speed = 0.0
	if want("newcomers"):
		clear()
		w.clock = 16.6
		look(Vector3(10, 0.1, 2.4), Vector3(4, 1.0, 1.6))
		var n := [["crawler", Vector3(6.6, 0, 0.9)], ["bloater", Vector3(5.2, 0, 3.6)], ["riot", Vector3(5.0, 0, 1.9)], ["spitter", Vector3(4.4, 0, 0.0)], ["bloater", Vector3(1.0, 0, -0.8)], ["riot", Vector3(0.0, 0, 3.0)]]
		for i in n.size():
			pose(n[i][0], n[i][1], 40 + i)
		w.me.items.bat = 1
		w.me.equip("bat")
		await frames(10)
		await snap("newcomers")
	if want("mate_ute"):
		clear()
		w.clock = 18.3
		w._add_player(57, "Mate")
		w._add_player(58, "Shotgun rider")
		for id in [57, 58]:
			w.players[id].apply_net(Vector3(20, 0, -1.8), Vector2(1.2, 0), 1 if id == 57 else 2, 0, 80)
		w.ute.set_physics_process(false)
		w.ute.place(Vector3(20, 0.02, -1.8), PI / 2 - 0.2)
		w.set_seats([57, 0, 0, 58])
		w.ute.lights = true
		look(Vector3(14.0, 0.1, 2.6), Vector3(19, 1.0, -1.8))
		w.me.equip("bat")
		await frames(12)
		await snap("mate_ute")
		w.set_seats([0, 0, 0, 0])
		w._peer_left(57)
		w._peer_left(58)
	if want("drop"):
		clear()
		w.clock = 10.0
		look(Vector3(30, 0.1, 44), Vector3(24, 3, 54))
		w.drop_in(1, Vector3(24, 0, 54), 99.0)
		w.drop_in(2, Vector3(12, 0, 62), 9.0)
		w.me.equip("rifle")
		await frames(16)
		await snap("drop")
	if want("map"):
		w.ute.fixed = true
		w.hud.map.visible = true
		await frames(5)
		await snap("map")
		w.hud.map_far = true
		while not w.hud._ready_hills():
			await frames(1)
		await frames(3)
		await snap("map2")
		w.hud.map_far = false
		w.hud.map.visible = false
	if want("scope"):
		clear()
		look(Vector3(0, 0.1, 3), Vector3(-40, 1.5, 0))
		pose("riot", Vector3(-28, 0, 1.2), 70)
		pose("walker", Vector3(-31, 0, 2.6), 71)
		w.me.items.rifle = 1
		w.me.mags.rifle = 5
		w.me.equip("rifle")
		Input.action_press("aim")
		await frames(26)
		await snap("scope")
		Input.action_release("aim")
	if want("burn"):
		clear()
		w.clock = 21.5
		w._was_night = true
		look(Vector3(2, 0.1, 3), Vector3(-10, 1.0, -1))
		w.hazard("fire", Vector3(-6, 0.03, 0.4), 2.7, 60.0, 0)
		w.hazard("goo", Vector3(-3, 0.03, 3.2), 1.3, 60.0, 0)
		var kinds := ["walker", "bloater", "spitter", "crawler", "riot"]
		for i in 5:
			pose(kinds[i], [Vector3(-6.5, 0, 0.2), Vector3(-9, 0, -1.8), Vector3(-10, 0, 2.6), Vector3(-2.6, 0, 1.2), Vector3(-8, 0, 3.4)][i], 80 + i)
		w.me.items.molotov = 2
		w.me.items.shotgun = 1
		w.me.equip("shotgun")
		await frames(40, 30)
		await snap("burn")
	if want("yard_new"):
		clear()
		w.clock = 21.0
		w._was_night = true
		var cx := 4
		for k in ["turret", "garden", "tank", "chest", "wire", "wire", "flood"]:
			w.add_piece(k, [4, 6, 8, 9, 3, 4, 7][w.pieces.size() % 7] if false else cx, 0, 11 if k != "wire" else 10, 0 if k != "chest" else 1, false, true)
			cx += 1
		for p in w.pieces.values():
			p.set_num({"garden": 1.0, "turret": 40.0}.get(p.kind, 0.0))
		look(Vector3(16.5, 0.1, 29.0), Vector3(22, 0.8, 35))
		await frames(14)
		await snap("yard_new")
	if want("chest"):
		w.add_piece("chest", 3, 0, 13, 0, false, true)
		look(Vector3(10.5, 0.1, 43), Vector3(10.5, 0.4, 40.5))
		w.pieces["o:3:0:13:0"].store = {"wood": 40, "scrap": 22, "ammo_9mm": 60, "food": 3}
		w.hud.open_chest("o:3:0:13:0")
		await frames(5)
		await snap("chest")
		w.hud.close_panels()
	# --- version 0.5
	if want("boom"):
		clear()
		w.clock = 18.3
		look(Vector3(40, 0.1, 3), Vector3(52, 1.2, -4))
		var drums := w.town.props.filter(func(p): return p.kind == "fuel_drum")
		drums.sort_custom(func(a, b): return a.position.distance_to(Vector3(40, 0, 3)) < b.position.distance_to(Vector3(40, 0, 3)))
		var at: Vector3 = drums[0].position
		print("drum ", at)
		var back := Vector3(4, 0.1, 8) if at.z < 5 else Vector3(4, 0.1, -8)
		look(at + back, at + Vector3.UP * 1.4)
		for i in 3:
			pose("walker", at + Vector3(2.0 + i, 0, [-2.5, 1.5, -0.5][i]), 60 + i)
		await frames(6, 2)
		w._all("prop_state", [drums[0].id, 0.0, at])
		w.boom(at + Vector3.UP * 0.4, 5.2, "fuel_drum")
		await frames(20, 4)
		await snap("boom")
	if want("bullets"):
		clear()
		w.clock = 9.5
		look(Vector3(20.5, 0.1, -8.2), Vector3(18.3, 1.5, -12))
		w.me.items.merge({"pistol": 1, "ammo_9mm": 99}, true)
		w.me.mods = ["pistol_quiet", "pistol_mag"]
		w.me.equip("pistol")
		await frames(4, 0)
		var gap := 0
		for i in 9:
			w.me.cooldown = 0.0
			w.me.look = Vector2(0.52 + 0.06 * sin(i * 2.4), -0.02 + 0.09 * cos(i * 1.7))
			w.me.mags.pistol = 9
			w.me.fire()
			await frames(8, 1)
			gap += 1
		w.marks.splat(Vector3(18.6, 0.5, -10.2), 1.3)
		await frames(3)
		await snap("bullets")
	for q in [["hold_crossbow", "crossbow", ["crossbow_crank"]], ["hold_sledge", "sledge", []]]:
		if want(q[0]):
			clear()
			w.clock = 16.5
			look(Vector3(2, 0.1, 5.2), Vector3(-24, 2.2, -6))
			w.me.items[q[1]] = 1
			w.me.mags[q[1]] = 1
			w.me.mods = q[2]
			w.me.equip(q[1])
			await frames(12, 3)
			await snap(q[0])
	if want("base_night"):
		clear()
		w.clock = 21.5
		w._was_night = true
		for q in [["campfire", 6, 11, 0], ["stove", 8, 12, 0], ["bed", 4, 12, 1], ["mine", 5, 10, 0], ["lowwall", 7, 10, 0], ["lowwall", 8, 10, 0], ["workbench", 7, 13, 0]]:
			w.add_piece(q[0], q[1], 0, q[2], q[3], false, true)
		for p in w.pieces.values():
			p.set_num(9.0)
		look(Vector3(18.0, 0.1, 28.2), Vector3(20.5, 0.5, 35))
		w.me.items.erase("crossbow")
		w.me.equip("hatchet")
		await frames(20, 3)
		await snap("base_night")
	if want("glare"):
		clear()
		w.clock = 17.2
		await frames(2, 0)
		w.me.equip("hatchet")
		look(Vector3(5, 0.1, 5.0), Vector3(5, 1.7, 5.0) + w.weather.sun_dir * 30.0 + Vector3(6, -5, 0))
		await frames(6, 3)
		await snap("glare")
	if want("torch"):
		clear()
		w.clock = 23.0
		w._was_night = true
		look(Vector3(-22.0, 0.1, 17.6), Vector3(-26.0, 1.3, 12.6))
		pose("walker", Vector3(-24.6, 0, 14.2), 50)
		w.me.equip("pistol")
		w.me.torch.visible = true
		await frames(10, 3)
		await snap("torch")
	if want("upgrades"):
		clear()
		w.clock = 9.0
		w.add_piece("workbench", 3, 0, 13, 0, false, true)
		look(Vector3(10.5, 0.1, 43), Vector3(10.5, 0.4, 40.5))
		w.me.items.merge({"scrap": 40, "cloth": 12, "parts": 6, "wood": 20, "shotgun": 1, "bomb": 2, "vest": 1, "fish": 2, "crossbow": 1, "bolts": 8}, true)
		w.me.cond = {"pistol": 24.0, "hatchet": 61.0}
		w.me.armour = 70.0
		w.me.bleed = 20.0
		w.me.wet = 0.8
		w.me.warm = 28.0
		await frames(3, 0)
		w.hud.craft_panel.visible = true
		await frames(8)
		await snap("upgrades")
		w.hud.close_panels()
		w.me.bleed = 0.0
	# version 0.7: the far places, the ground, the new pieces and the odd ones
	w.clock = 10.0
	for k in [["quarry", Vector3(162, 0.1, -156), Vector3(182, -3, -184)], ["quarry_in", Vector3(177, -5.8, -180), Vector3(184, -4.5, -196)], ["diggings", Vector3(-170, 0.1, -169), Vector3(-181, 0, -181)], ["church", Vector3(1, 0.1, -184), Vector3(20, 4, -197)],
		["church_in", Vector3(21, 0.2, -190.2), Vector3(21, 1.2, -202)], ["graves", Vector3(39, 0.1, -184), Vector3(36, 0.5, -200)], ["motel", Vector3(-8, 0.1, 196), Vector3(-24, 1.5, 175)], ["siding", Vector3(-176, 0.1, -50), Vector3(-187, 1.5, -26)],
		["sawmill", Vector3(178, 0.1, -8), Vector3(190, 2, -28)], ["lookout", Vector3(172, 0.1, 196), Vector3(186, 5, 183)], ["bunker", Vector3(-183, 0.1, 205), Vector3(-183, -1.5, 188)], ["bunker_in", Vector3(-183, -5.85, 190.3), Vector3(-184, -5.0, 180)],
		["edge", Vector3(200, 0.1, 100), Vector3(260, 6, 130)]]:
		if want(k[0]):
			clear()
			w.hud.visible = false
			w.me.view.visible = false
			look(k[1], k[2])
			await frames(10)
			await snap(k[0])
			w.hud.visible = true
			w.me.view.visible = true
	var g := Vector3(150, 0, 120)
	if want("dig") or want("pit") or want("cellar") or want("ramp"):
		for q in [[Dig.BOX, [g.x, -3, g.z, g.x + 9, 0, g.z + 6]], [Dig.RAMP, [g.x + 4.5, -3, g.z + 6, 2]], [Dig.BOX, [g.x + 9, -6, g.z + 1.5, g.x + 18, -3.4, g.z + 4.5]], [Dig.BALL, [g.x - 3, -0.3, g.z + 9, 1.3]], [Dig.BALL, [g.x - 1.6, -0.2, g.z + 10, 1.0]]]:
			w.ground(false, q[0], PackedFloat32Array(q[1]))
		w.ground(true, Dig.BALL, PackedFloat32Array([g.x - 5.5, 0.1, g.z + 7.5, 1.25]))
		w.ground(true, Dig.BALL, PackedFloat32Array([g.x - 6.6, 0.1, g.z + 8.8, 1.0]))
		w.me.items.merge({"shovel": 1, "pickaxe": 1, "dirt": 34, "clay": 12, "stone": 9, "coal": 4, "iron_ore": 6}, true)
	if want("dig"):
		w.me.equip("shovel")
		w.me.dig_mode = 0
		look(g + Vector3(-3.5, 0.1, 14.0), g + Vector3(-3, -0.4, 9.0))
		await frames(12)
		await snap("dig")
	if want("pit"):
		w.me.equip("pickaxe")
		look(g + Vector3(1.2, -2.9, 1.2), g + Vector3(8.5, -2.2, 4.5))
		await frames(12)
		await snap("pit")
	if want("ramp"):
		w.hud.visible = false
		w.me.view.visible = false
		look(g + Vector3(-5, 0.1, 13), g + Vector3(5, -2.5, 4.0))
		await frames(12)
		await snap("ramp")
		w.hud.visible = true
		w.me.view.visible = true
	if want("cellar"):
		var cx := 50
		var cz := 40
		for p in [["wall", 0, -1, 0, 0], ["wall", 1, -1, 0, 0], ["wall", 2, -1, 0, 0], ["wall", 0, -1, 0, 1], ["arch", 0, -1, 1, 1], ["pillar", 1, -1, 1, 0], ["floor", 0, 0, 0, 0], ["floor", 1, 0, 0, 0], ["hatch", 2, 0, 0, 1], ["ladder", 2, -1, 0, 1],
			["furnace", 0, -1, 0, 1], ["locker", 1, -1, 0, 0], ["lamp", 2, -1, 1, 0], ["floor", 0, -1, 0, 0], ["floor", 1, -1, 0, 0], ["floor", 2, -1, 0, 0]]:
			w.add_piece(p[0], cx + p[1], p[2], cz + p[3], p[4], 0, true)
		for p in w.pieces.values():
			p.set_power(true)
			if p.kind == "furnace":
				p.set_num(9.0)
		w.hud.visible = false
		w.me.view.visible = false
		look(g + Vector3(8.0, -2.9, 5.2), g + Vector3(2.5, -1.9, 0.5))
		await frames(14)
		await snap("cellar")
		w.hud.visible = true
		w.me.view.visible = true
	if want("base7") or want("buildbar") or want("power"):
		for p in [["fence", 0, 0, 0, 0, 0], ["fence", 1, 0, 0, 0, 0], ["gate", 2, 0, 0, 0, 0], ["fence", 3, 0, 0, 0, 0], ["fence", 4, 0, 0, 0, 1], ["fence", 0, 0, 0, 1, 0],
			["wall", 1, 0, -4, 0, 2], ["bars", 2, 0, -3, 0, 0], ["wall", 1, 0, -3, 0, 2], ["arch", 3, 0, -3, 0, 2], ["floor", 1, 0, -4, 0, 0], ["floor", 2, 0, -4, 0, 0], ["floor", 3, 0, -4, 0, 0], ["wall", 1, 0, -4, 1, 2], ["wall", 4, 0, -4, 1, 1],
			["roof", 1, 1, -4, 0, 0], ["roof", 2, 1, -4, 0, 1], ["roof", 3, 1, -4, 0, 1], ["generator", 4, 0, -2, 1, 0], ["lamp", 0, 0, -2, 0, 0], ["pump", 5, 0, -3, 0, 0], ["bell", 0, 0, -3, 0, 0], ["decoy", 1, 0, 1, 0, 0], ["shotgun_trap", 3, 0, 1, 2, 0], ["punji", 5, 0, 1, 0, 0], ["efence", 4, 0, 1, 0, 0], ["flame_trap", 2, 0, 1, 0, 0], ["rail", 2, 0, 3, 0, 0], ["furnace", 2, 0, -2, 0, 0]]:
			w.add_piece(p[0], 50 + p[1], p[2], 34 + p[3], p[4], p[5], true)
		for p in w.pieces.values():
			if p.kind in ["generator", "furnace"]:
				p.set_num(12.0)
			p.set_power(true)
		w.hud.visible = false
		w.me.view.visible = false
		if want("base7"):
			look(Vector3(165.5, 0.1, 114), Vector3(157, 1.3, 99))
			await frames(14)
			await snap("base7")
		if want("power"):
			look(Vector3(160, 0.1, 99.5), Vector3(158.5, 1.2, 92))
			await frames(14)
			await snap("power")
		w.hud.visible = true
		w.me.view.visible = true
		if want("buildbar"):
			w.me.items.merge({"wood": 40, "rope": 3, "iron": 3}, true)
			look(Vector3(146, 0.1, 108), Vector3(150, 1.0, 102))
			w.me.build_mode = true
			w.me.view.visible = false
			w.me.build_i = Data.PIECE_ORDER.find("gate")
			await frames(14)
			await snap("buildbar")
			w.me.toggle_build()
	if want("odd"):
		clear()
		look(Vector3(-130, 0.1, 150), Vector3(-130, 1.1, 144))
		w.me.view.visible = false
		w.hud.visible = false
		for i in 9:
			w.z_spawn(700 + i, ["walker", "walker", "runner", "walker", "walker", "spitter", "walker", "walker", "runner"][i], Vector3(-134.0 + i * 1.0, 0, 145.4 - (i % 2) * 1.3), false, [0x3A1, 0x77109, 0x52402, 0x9910A, 0x1235505, 0x88206, 0x3331D0D, 0x71717, 0x4204C][i])
			var z: Zombie = w.zombies[700 + i]
			z.set_physics_process(false)
			z.rotation.y = PI + 0.25 * sin(i)
			for q in 14 + i * 3:
				z.body.animate(0.05, z.stats.speed, i % 3 == 0)
		await frames(10)
		await snap("odd")
		clear()
		w.hud.visible = true
		w.me.view.visible = true
	if want("crafts"):
		look(Vector3(146, 0.1, 108), Vector3(150, 1.0, 102))
		w.me.items.merge({"wood": 20, "scrap": 30, "iron": 3, "clay": 9, "iron_ore": 4, "coal": 3, "stone": 8, "rope": 2, "gold": 1}, true)
		w.hud.rec_kind = 1
		w.hud.craft_panel.visible = true
		await frames(8)
		await snap("crafts")
		w.hud.close_panels()
	if want("map7"):
		w.hud.map.visible = true
		await frames(8)
		await snap("map7")
		w.hud.map.visible = false
	for id in ["shovel", "pickaxe", "spear", "machete", "axe", "nailgun"]:
		if want("hold_" + id):
			look(Vector3(-130, 0.1, 150), Vector3(-130, 1.3, 140))
			w.me.add(id, 1)
			w.me.equip(id)
			await frames(12)
			await snap("hold_" + id)
	# sky and weather: [name, day, clock, look from, look at, rain]
	for k in [["sky_morning", 1, 7.2, Vector3(0, 0.1, 20), Vector3(60, 14, 10), -1.0], ["sky_noon", 1, 11.0, Vector3(5, 0.1, 5.5), Vector3(-30, 14, -20), -1.0],
		["sky_sunset", 1, 19.7, Vector3(3, 0.1, 5.5), Vector3(-30, 8, 12), -1.0], ["sky_stars", 1, 23.5, Vector3(0, 0.1, 40), Vector3(-5, 30, 75), -1.0],
		["sky_moon", 1, 23.5, Vector3(0, 0.1, 40), Vector3(8, 16, 0), -1.0], ["sky_far_rain", 1, 16.0, Vector3(-20, 0.1, 30), Vector3(-60, 12, 60), -1.0], ["sky_rain", 1, 15.0, Vector3(5, 0.1, 5.5), Vector3(-30, 5, -8), 1.0]]:
		if not want(k[0]):
			continue
		clear()
		w.me.torch.visible = false
		w.day = k[1]
		w.clock = k[2]
		w._was_night = Data.is_night(k[2])
		w.weather.forced_rain = k[5]
		look(k[3], k[4])
		w.hud.visible = false
		w.me.view.visible = false
		await frames(60 if k[5] > 0.0 else 8)
		await snap(k[0])
		w.hud.visible = true
		w.me.view.visible = true
		w.weather.forced_rain = -1.0
	get_tree().quit()
