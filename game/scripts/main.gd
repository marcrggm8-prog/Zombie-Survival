extends Node
## Main menu, and starting or leaving a game.

var world: World
var back: World
var menu: CanvasLayer
var page: VBoxContainer
var cam: Camera3D
var status: Label
var _t := 0.0
var tour: Tour

func _ready() -> void:
	Game.joined.connect(_start_world)
	Game.join_failed.connect(to_menu)
	Game.host_lost.connect(func(): to_menu("The host closed the game."))
	Game.hosts_changed.connect(_list_hosts)
	to_menu("")
	if "--smoke" in OS.get_cmdline_user_args():     # used by the automatic build check
		Game.start_solo()
		_start_world()
		print("smoke: town ready, %d zombies" % world.zombies.size())

func to_menu(message: String) -> void:
	get_tree().paused = false
	if tour:
		tour.queue_free()
		tour = null
	if world and world.save_now():
		message = "Game saved." if message == "" else message
	Game.save_slot = 0
	Game.loading = {}
	Game.leave()
	if world:
		world.name = "OldWorld"
		world.process_mode = Node.PROCESS_MODE_DISABLED
		world.queue_free()
		world = null
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if back == null and DisplayServer.get_name() != "headless":
		_make_backdrop()
	if menu:
		menu.queue_free()
	menu = CanvasLayer.new()
	add_child(menu)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiKit.theme()
	menu.add_child(root)
	var shade := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.gradient = Gradient.new()
	gt.gradient.set_color(0, Color(0.02, 0.03, 0.03, 0.92))
	gt.gradient.set_color(1, Color(0.02, 0.03, 0.03, 0.0))
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 1100
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	page = VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	page.offset_left = 90
	page.offset_right = 860
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_theme_constant_override("separation", 14)
	root.add_child(page)
	_home()
	if message != "":
		status.text = message

func _make_backdrop() -> void:
	back = World.new()
	back.backdrop = true
	back.clock = 19.35
	add_child(back)
	var spots := [[Vector3(-8, 0, -3.5), 2.5, "walker"], [Vector3(-12.5, 0, 3.0), 2.0, "brute"], [Vector3(-16, 0, -2), 2.3, "walker"], [Vector3(-5.6, 0, 0.8), 2.4, "runner"], [Vector3(-21, 0, 1), 1.9, "walker"], [Vector3(-10, 0, 6), 2.2, "screamer"], [Vector3(-27, 0, -4), 2.0, "walker"]]
	for i in spots.size():
		var h := Humanoid.create(true, spots[i][2], i + 1)
		h.position = spots[i][0]
		h.rotation.y = -PI / 2 + (spots[i][1] - 2.2)
		h.scale = Vector3.ONE * Data.ZOMBIES[spots[i][2]].scale
		h.set_meta("menu", true)
		back.add_child(h)
	cam = Camera3D.new()
	cam.fov = 58
	back.add_child(cam)
	cam.position = Vector3(1.5, 1.75, 2.6)
	cam.look_at(Vector3(-14, 1.7, -4.2))
	cam.current = true

func _process(delta: float) -> void:
	if back:
		_t += delta
		cam.rotation.z = sin(_t * 0.4) * 0.004
		cam.position.y = 1.75 + sin(_t * 0.6) * 0.03
		for c in back.get_children():
			if c.has_meta("menu"):
				(c as Humanoid).animate(delta, 0.3, false)

func _clear() -> void:
	for c in page.get_children():
		c.queue_free()
	Game.listen_for_hosts(false)

func _title(t: String) -> void:
	page.add_child(UiKit.label(t, 40, UiKit.ACCENT))

func _status() -> void:
	status = UiKit.label("", 19, Color("ffb27a"))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.x = 600
	page.add_child(status)

func _btn(text: String, cb: Callable) -> void:
	var b := UiKit.button(text, cb, true)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	page.add_child(b)

func _home() -> void:
	_clear()
	page.add_child(UiKit.label("ZOMBIE SURVIVAL", 68, UiKit.ACCENT))
	page.add_child(UiKit.label("Concept demo. Scavenge, build, and hold out until morning.", 21, UiKit.DIM))
	if SaveGame.any():
		_btn("Continue", _saves)
	_btn("Play solo", func(): _setup(true))
	_btn("Host a game", func(): _setup(false))
	_btn("Join a game", _join)
	_btn("Test my PC", _test_page)
	_btn("Controls and settings", _settings)
	_btn("Graphics", _graphics)
	_btn("Quit", func(): get_tree().quit())
	_status()

## Pick up a saved game, alone or with friends.
func _saves() -> void:
	_clear()
	_title("Continue")
	for i in range(1, SaveGame.SLOTS + 1):
		var d := SaveGame.read(i)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var l := UiKit.label("%d.  %s" % [i, SaveGame.describe(d)], 21, UiKit.TEXT if d else UiKit.DIM)
		l.custom_minimum_size = Vector2(440, 50)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
		if d:
			h.add_child(UiKit.button("Play solo", func(): _resume(i, true)))
			h.add_child(UiKit.button("Host for friends", func(): _resume(i, false)))
		page.add_child(h)
	page.add_child(UiKit.label("Friends get their things back too, if they join with the same name.", 17, UiKit.DIM))
	_name_row()
	_btn("Back", _home)
	_status()

func _resume(slot: int, solo: bool) -> void:
	var d := SaveGame.read(slot)
	if d.is_empty() or not _open(solo):
		return
	Game.save_slot = slot
	Game.loading = d
	Game.options = d.options.duplicate()
	_loading("Back to day %d..." % d.day)

func _open(solo: bool) -> bool:
	if solo:
		Game.start_solo()
	elif Game.start_host() != OK:
		status.text = "Could not start hosting. Is another copy already hosting on this PC?"
		return false
	return true

func _setup(solo: bool) -> void:
	_clear()
	_title("New solo game" if solo else "Host a game")
	page.add_child(UiKit.label("When you die", 22))
	page.add_child(UiKit.choice([["respawn", "Respawn, keep items"], ["lose", "Lose items"]], Game.options.death, func(v): Game.options.death = v))
	page.add_child(UiKit.label("With \"Lose items\", your things stay in a bag where you fell.", 17, UiKit.DIM))
	page.add_child(UiKit.label("Hunger and thirst", 22))
	page.add_child(UiKit.choice([["light", "Light"], ["normal", "Normal"]], Game.options.needs, func(v): Game.options.needs = v))
	page.add_child(UiKit.label("Light only slows you down when empty. Normal drains faster and can kill you.", 17, UiKit.DIM))
	page.add_child(UiKit.label("Save it in", 22))
	var slot := [maxi(1, SaveGame.free_slot())]
	var used := UiKit.label("", 17, UiKit.DIM)
	var tell := func():
		var d := SaveGame.read(slot[0])
		used.text = "This slot is empty. The game saves by itself every minute." if d.is_empty() else "This replaces the game in that slot:  %s" % SaveGame.describe(d)
		used.add_theme_color_override("font_color", UiKit.DIM if d.is_empty() else Color("ffb27a"))
	page.add_child(UiKit.choice([["1", "Slot 1"], ["2", "Slot 2"], ["3", "Slot 3"]], str(slot[0]), func(v): slot[0] = int(v); tell.call()))
	page.add_child(used)
	tell.call()
	if not solo:
		_name_row()
		page.add_child(UiKit.label("Up to 4 players. Friends on your home network will see your game,\nor can type this address: %s" % Game.lan_ip(), 19))
	_btn("Start", func():
		if not _open(solo):
			return
		Game.save_slot = slot[0]
		Game.loading = {}
		_loading("Building the town..."))
	_btn("Back", _home)
	_status()

func _name_row() -> void:
	var h := HBoxContainer.new()
	var l := UiKit.label("Your name")
	l.custom_minimum_size.x = 130
	h.add_child(l)
	var e := LineEdit.new()
	e.text = Game.player_name
	e.max_length = 16
	e.custom_minimum_size = Vector2(260, 44)
	e.text_changed.connect(func(t): Game.player_name = t; Game.save_settings())
	h.add_child(e)
	page.add_child(h)

var _host_box: VBoxContainer

func _join() -> void:
	_clear()
	_title("Join a game")
	_name_row()
	page.add_child(UiKit.label("Games on your network", 22))
	_host_box = VBoxContainer.new()
	page.add_child(_host_box)
	page.add_child(UiKit.label("Or type the host's address", 22))
	var h := HBoxContainer.new()
	var e := LineEdit.new()
	e.text = Game.last_ip
	e.placeholder_text = "192.168.0.10"
	e.custom_minimum_size = Vector2(260, 48)
	h.add_child(e)
	h.add_child(UiKit.button("Join", func(): _connect(e.text.strip_edges())))
	page.add_child(h)
	_btn("Back", _home)
	_status()
	Game.listen_for_hosts(true)
	_list_hosts()

func _list_hosts() -> void:
	if not is_instance_valid(_host_box):
		return
	for c in _host_box.get_children():
		c.queue_free()
	if Game.hosts.is_empty():
		_host_box.add_child(UiKit.label("Looking...", 19, UiKit.DIM))
	for ip in Game.hosts:
		var g: Dictionary = Game.hosts[ip]
		_host_box.add_child(UiKit.button("%s's game   %d/4 players   %s" % [g.name, g.players, ip], func(): _connect(ip)))

func _connect(ip: String) -> void:
	if ip == "":
		status.text = "Type the address shown on the host's screen."
		return
	if Game.start_join(ip) != OK:
		status.text = "That address does not look right."
		return
	Game.listen_for_hosts(false)
	status.text = "Joining %s..." % ip

func _settings() -> void:
	_clear()
	_title("Controls and settings")
	page.add_child(UiKit.help_grid())
	page.add_child(UiKit.settings_box())
	_btn("Back", _home)

func _graphics() -> void:
	_clear()
	_title("Graphics")
	page.add_child(UiKit.graphics_box(420))
	_btn("Back", _home)

func _test_page() -> void:
	_clear()
	_title("Test my PC")
	var l := UiKit.label("Two minutes through the whole game: town, dam, helicopter, explosions, a storm, a horde night and a drive in the outback. Just watch. It measures how fast your PC draws each scene, then suggests the best graphics setting.", 21)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 640
	page.add_child(l)
	page.add_child(UiKit.label("Graphics setting to test", 22))
	page.add_child(UiKit.choice(Gfx.PRESET_NAMES, Gfx.preset(), func(p): Gfx.use_preset(p)))
	_btn("Start the test", func(): _run_test())
	_btn("Back", _home)
	_status()

func _run_test(quick := 1.0) -> void:
	Game.start_solo()
	Game.land_seed = 1                # everybody's PC runs the same course
	Game.save_slot = 0
	Game.loading = {}
	await _loading("Building the town...")
	tour = Tour.new()
	tour.quick = quick
	add_child(tour)
	tour.done.connect(_test_over)
	tour.start(world)

func _test_over() -> void:
	var t := tour
	tour = null
	to_menu("")
	if t.results.is_empty():
		_test_page()
		t.queue_free()
		return
	_clear()
	_title("How your PC did")
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 34)
	g.add_theme_constant_override("v_separation", 4)
	for c in ["Scene", "Frames a second", "Slowest moments"]:
		g.add_child(UiKit.label(c, 18, UiKit.DIM))
	for i in t.results.size():
		g.add_child(UiKit.label(Tour.TITLES[i], 19))
		for k in 2:
			var v: float = t.results[i][k]
			g.add_child(UiKit.label(str(roundi(v)), 19, Color("a8e08a") if v >= 50.0 else Color("ffd27a") if v >= 30.0 else Color("ff8f6a")))
	page.add_child(g)
	var now := Gfx.preset()
	var best := t.advice
	var nice := func(p: String) -> String: return p.capitalize()
	var say := ""
	if best == now:
		say = "%s suits this PC. Keep it." % nice.call(best) if t.hardest()[1] >= 50.0 else "This is the gentlest setting. In Graphics, lower Render size for more speed."
	else:
		say = "Try %s: %s" % [nice.call(best), "there is speed to spare." if t.hardest()[1] >= 120.0 else "it will feel smoother."]
	page.add_child(UiKit.label(say, 24, UiKit.ACCENT))
	page.add_child(UiKit.label("60 or more feels smooth. Hardest: %s." % Tour.TITLES[t.hardest()[0]], 17, UiKit.DIM))
	var text := t.report()
	if best != now:
		_btn("Use %s" % nice.call(best), func():
			Gfx.use_preset(best)
			status.text = "%s is on." % nice.call(best))
	_btn("Copy results", func():
		DisplayServer.clipboard_set(text)
		status.text = "Copied. Paste them anywhere.")
	_btn("Back", _home)
	_status()
	t.queue_free()

func _loading(text: String) -> void:
	_clear()
	page.add_child(UiKit.label(text, 32, UiKit.ACCENT))
	await get_tree().process_frame
	await get_tree().process_frame
	_start_world()

func _start_world() -> void:
	Game.listen_for_hosts(false)
	if back:
		back.free()
		back = null
	if menu:
		menu.free()
		menu = null
	world = World.new()
	world.name = "World"
	add_child(world)
