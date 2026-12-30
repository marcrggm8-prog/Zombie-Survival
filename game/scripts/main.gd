extends Node
## Main menu, and starting or leaving a game.

var world: World
var back: World
var menu: CanvasLayer
var page: VBoxContainer
var cam: Camera3D
var status: Label
var _t := 0.0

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
	_btn("Play solo", func(): _setup(true))
	_btn("Host a game", func(): _setup(false))
	_btn("Join a game", _join)
	_btn("Controls and settings", _settings)
	_btn("Graphics", _graphics)
	_btn("Quit", func(): get_tree().quit())
	_status()

func _setup(solo: bool) -> void:
	_clear()
	_title("New solo game" if solo else "Host a game")
	page.add_child(UiKit.label("When you die", 22))
	page.add_child(UiKit.choice([["respawn", "Respawn, keep items"], ["lose", "Lose items"]], Game.options.death, func(v): Game.options.death = v))
	page.add_child(UiKit.label("With \"Lose items\", your things stay in a bag where you fell.", 17, UiKit.DIM))
	page.add_child(UiKit.label("Hunger and thirst", 22))
	page.add_child(UiKit.choice([["light", "Light"], ["normal", "Normal"]], Game.options.needs, func(v): Game.options.needs = v))
	page.add_child(UiKit.label("Light only slows you down when empty. Normal drains faster and can kill you.", 17, UiKit.DIM))
	if not solo:
		_name_row()
		page.add_child(UiKit.label("Up to 4 players. Friends on your home network will see your game,\nor can type this address: %s" % Game.lan_ip(), 19))
	_btn("Start", func():
		if solo:
			Game.start_solo()
		else:
			var err := Game.start_host()
			if err != OK:
				status.text = "Could not start hosting. Is another copy already hosting on this PC?"
				return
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
