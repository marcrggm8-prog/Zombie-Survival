extends Node3D
## Close-up pictures of models on a plain stage, much quicker than the full town.
## godot --path game res://tests/viewer.tscn -- <output folder> [people|faces|friends|guns|...]

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Gfx.v = Gfx.PRESETS.high.duplicate()
	RenderingServer.global_shader_parameter_set("gfx_detail", 1.0)
	RenderingServer.global_shader_parameter_set("gfx_day", 1.0)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("6f7d86")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bccbdc")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.9
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, 2.6, 0)
	sun.light_energy = 1.7
	sun.light_color = Color("fff0dc")
	sun.shadow_enabled = true
	add_child(sun)
	var cam := Camera3D.new()
	add_child(cam)
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("8a7a66")
	floor_.material_override = fm
	add_child(floor_)
	for shot in a.slice(1):
		var stage := Node3D.new()
		add_child(stage)
		var t0 := Time.get_ticks_msec()
		_stage(shot, stage, cam)
		print(shot, " built in ", Time.get_ticks_msec() - t0, " ms")
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [a[0], shot])
		stage.queue_free()
		await get_tree().process_frame
	get_tree().quit()

func _aim(cam: Camera3D, from: Vector3, at: Vector3, fov: float) -> void:
	cam.position = from
	cam.look_at(at)
	cam.fov = fov

func _stage(shot: String, s: Node3D, cam: Camera3D) -> void:
	match shot:
		"beasts", "beasts2", "small", "fierce", "moving":
			var kinds: Array = {"beasts": ["boomer", "roo", "emu", "cassowary"], "beasts2": ["dingo", "boar", "dropbear"], "small": ["redback", "huntsman", "magpie", "snake"], "fierce": ["croc", "snake", "dropbear"], "moving": ["roo", "emu", "dingo", "boar", "magpie"]}[shot]
			var x := 0.0
			var gap: float = {"beasts": 1.25, "beasts2": 1.3, "small": 0.55, "fierce": 1.6, "moving": 1.6}[shot]
			for i in kinds.size():
				var b := BeastArt.create(kinds[i], 7 + i)
				b.position = Vector3((i - (kinds.size() - 1) / 2.0) * gap, 1.2 if kinds[i] == "magpie" and shot == "moving" else (0.13 if kinds[i] == "magpie" else 0.0), 0)
				b.rotation.y = PI - 0.9
				s.add_child(b)
				if shot == "moving":
					b.air = 1.0
				if shot == "fierce":
					b.alarm = 1.0
					b.attack_t = 0.6
				for k in 24 + i * 3:
					if shot == "fierce":
						b.attack_t = 0.6
					b.animate(0.05, Data.BEASTS[kinds[i]].speed if shot == "moving" else 0.0)
			var far: float = {"beasts": 4.6, "beasts2": 3.2, "small": 1.5, "fierce": 4.0, "moving": 5.5}[shot]
			_aim(cam, Vector3(0, far * 0.3, far), Vector3(0, {"beasts": 0.9, "beasts2": 0.35, "small": 0.05, "fierce": 0.3, "moving": 0.8}[shot], 0), 52)
		"rides", "bikes", "rides_back":
			var kinds: Array = {"rides": ["ute", "wagon", "fourby", "tractor"], "rides_back": ["fourby", "tractor", "quad", "dirtbike"], "bikes": ["dirtbike", "pushbike", "quad"]}[shot]
			for i in kinds.size():
				var art := RideArt.create(kinds[i])
				art.position = Vector3((i - (kinds.size() - 1) / 2.0) * (2.9 if shot != "bikes" else 1.7), 0, 0)
				art.rotation.y = PI - 0.7 if shot != "rides_back" else 0.6
				art.turn(0.0, 0.5)
				s.add_child(art)
				if shot == "bikes":
					var h := Humanoid.create(false, "", i)
					h.sitting = true
					h.position = Data.RIDES[kinds[i]].seats[0]
					art.add_child(h)
					h.animate(0.1, 0.0, false)
			_aim(cam, Vector3(0, 2.3, 8.6) if shot != "bikes" else Vector3(0, 1.5, 4.0), Vector3(0, 0.85, 0), 52)
		"portrait":
			for i in 4:
				var h := Humanoid.create(true, ["walker", "walker", "screamer", "walker"][i], [0, 3, 0, 6][i]) if i < 4 else null
				h.position = Vector3((i - 1.5) * 0.36, 0, 0)
				h.rotation.y = PI + (i - 1.5) * 0.15
				s.add_child(h)
			_aim(cam, Vector3(0, 1.66, 1.45), Vector3(0, 1.62, 0), 45)
		"people", "faces", "backs":
			for i in 12:
				var h := Humanoid.create(true, "walker", i)
				h.position = Vector3((i % 6 - 2.5) * 0.85, 0, (i / 6) * -1.5) if shot != "faces" else Vector3((i % 6 - 2.5) * 0.42, -(i / 6) * 0.48, 0)
				h.rotation.y = 0.0 if shot == "backs" else PI
				s.add_child(h)
				if shot != "faces":
					h.animate(0.1 + i, 1.5, i % 2)
			_aim(cam, Vector3(0, 1.5, 4.8) if shot != "faces" else Vector3(0, 1.45, 2.4), Vector3(0, 0.95, 0) if shot != "faces" else Vector3(0, 1.40, 0), 50 if shot != "faces" else 40)
		"others":
			var i := 0
			for k in [["runner", 0], ["runner", 1], ["runner", 2], ["brute", 0], ["brute", 1], ["screamer", 0]]:
				var h := Humanoid.create(true, k[0], k[1])
				h.position = Vector3((i - 2.5) * 1.0, 0, 0)
				h.rotation.y = PI
				h.scale = Vector3.ONE * Data.ZOMBIES[k[0]].scale
				s.add_child(h)
				h.animate(0.3 + i, 2.0, true)
				i += 1
			_aim(cam, Vector3(0, 1.5, 4.8), Vector3(0, 1.05, 0), 50)
		"specials":
			var i := 0
			for k in [["crawler", 0], ["spitter", 0], ["bloater", 0], ["riot", 0], ["bloater", 1], ["spitter", 1], ["crawler", 1]]:
				var h := Humanoid.create(true, k[0], k[1])
				h.position = Vector3((i - 3) * 1.05, 0, 0.9 if k[0] == "crawler" else 0.0)
				h.rotation.y = PI + (0.5 if k[0] == "crawler" else 0.0) * (1 if i < 3 else -1)
				h.scale = Vector3.ONE * Data.ZOMBIES[k[0]].scale
				s.add_child(h)
				h.animate(0.3 + i, 2.0, true)
				i += 1
			_aim(cam, Vector3(0, 1.6, 5.4), Vector3(0, 0.95, 0), 48)
		"special_faces":
			for i in 4:
				var k: Array = [["spitter", 0], ["bloater", 0], ["riot", 0], ["bloater", 1]][i]
				var h := Humanoid.create(true, k[0], k[1])
				h.position = Vector3((i - 1.5) * 0.85, 0, 0)
				h.rotation.y = PI + (i - 1.5) * 0.2
				s.add_child(h)
				h.animate(0.3, 0.0, false)
			_aim(cam, Vector3(0, 1.5, 2.6), Vector3(0, 1.3, 0), 48)
		"pieces":
			var i := 0
			for k in ["chest", "wire", "turret", "tank", "garden", "flood"]:
				var p := Piece.new()
				p.setup(k, 0, 0, 0, 0, false)
				s.add_child(p)
				p.set_num({"garden": 1.0, "turret": 5.0}.get(k, 0.0))
				p.position = Vector3((i % 3 - 1) * 3.0, 0, 0.6 - (i / 3) * 3.0)
				i += 1
			_aim(cam, Vector3(0, 3.4, 6.8), Vector3(0, 0.75, -0.9), 50)
		"fire":
			cam.get_parent().get_child(0).environment.ambient_light_energy = 0.12
			cam.get_parent().get_child(1).light_energy = 0.12
			for q in [["fire", -1.9], ["goo", 1.9]]:
				var h := Hazard.new()
				s.add_child(h)
				h.setup(null, q[0], Vector3(q[1], 0, -0.5), 1.8, 1e6, 0)
				h.set_physics_process(false)
			var c := Piece.new()
			c.setup("campfire", 0, 0, 0, 0, false)
			s.add_child(c)
			c.set_num(9.0)
			c.position = Vector3(0, 0, 1.6)
			_aim(cam, Vector3(0, 1.7, 5.6), Vector3(0, 0.35, 0), 50)
		"sky", "sky_low", "sky_late", "sun":
			for c in cam.get_parent().get_children():
				if c is WorldEnvironment or c is DirectionalLight3D:
					c.queue_free()
			var r := SkyRig.new()
			r.backdrop = true
			s.add_child(r)
			r.set_clock(1, 18.9 if shot == "sky_late" else 10.0)
			if shot == "sun":
				r.set_clock(1, 9.0)
				r._make_glare()
				_aim(cam, Vector3(0, 1.7, 0), Vector3(0, 1.7, 0) + r.sun_dir * 30.0 + Vector3(7, -6, 7), 74)
				r._sun_glare(cam)
				return
			_aim(cam, Vector3(0, 1.7, 0), Vector3(-30, 14 if shot != "sky_low" else 6, -20), 74)
		"arms":
			var i := 0
			for id in ["bat", "rifle", "molotov"]:
				var g := WeaponArt.make(id)
				g.position = [Vector3(-0.42, 1.0, 0), Vector3(0.10, 1.32, 0), Vector3(0.2, 1.05, 0)][i]
				g.rotation.y = -PI / 2 + 0.35 if id == "rifle" else 0.5
				s.add_child(g)
				i += 1
			_aim(cam, Vector3(0.0, 1.3, 1.25), Vector3(0.05, 1.2, 0), 46)
		"friends":
			for i in 4:
				var h := Humanoid.create(false, "human", i)
				h.position = Vector3((i - 1.5) * 0.95, 0, 0)
				h.rotation.y = PI if i % 2 == 0 else 0.5
				s.add_child(h)
				h.animate(0.3, 0.0)
				h.hold(WeaponArt.make(["pistol", "shotgun", "zapper", "hatchet"][i]))
			_aim(cam, Vector3(0, 1.5, 3.6), Vector3(0, 1.0, 0), 50)
		"trees":
			for i in 5:
				for far in 2:
					var m := MeshInstance3D.new()
					m.mesh = TownMap.tree_mesh(i, far == 1)
					m.position = Vector3((i - 2) * 6.0, 0, -far * 9.0)
					s.add_child(m)
					print("tree ", i, " far " if far else " near ", m.mesh.get_faces().size() / 3, " triangles")
			var t1 := Time.get_ticks_msec()
			Humanoid.prepare()
			print("all looks ", Time.get_ticks_msec() - t1, " ms")
			for t in ["walker", "brute"]:
				var h := Humanoid.create(true, t, 0)
				var n := 0
				for m in h.find_children("*", "MeshInstance3D", true, false):
					n += m.mesh.get_faces().size() / 3
				print(t, " ", n, " triangles")
			_aim(cam, Vector3(0, 3.4, 17), Vector3(0, 3.6, 0), 55)
		"guns":
			var i := 0
			for id in ["hatchet", "pistol", "shotgun", "zapper"]:
				var g := WeaponArt.make(id)
				g.position = Vector3(-0.25 + (i % 2) * 0.75, 1.35 - (i / 2) * 0.32, 0)
				g.rotation.y = -PI / 2 + 0.35
				s.add_child(g)
				i += 1
				var h := WeaponArt.hand(Color("d9a583"), Color("c8662e"))
				h.position = Vector3(0, -0.02, 0.02)
				g.add_child(h)
			_aim(cam, Vector3(0.0, 1.3, 1.1), Vector3(0.05, 1.18, 0), 42)
