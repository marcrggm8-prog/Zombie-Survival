class_name Hud
extends CanvasLayer
## Everything drawn over the game view, plus the crafting and pause panels.

const GOALS := [
	["wood", "Collect 16 wood: hit trees with the hatchet (1)"],
	["loot", "Search a house: hold E on a cupboard or crate"],
	["craft", "Craft something: press Tab"],
	["build", "Build a shelter: press B, place 5 pieces"],
	["bench", "Build a workbench for the shotgun and Zapper"],
	["night", "Survive the first night"],
]

var world: World
var root: Control
var bars := {}
var clock_l: Label
var sub_l: Label
var ammo_l: Label
var gun_l: Label
var quick_l: Label
var goals_box: VBoxContainer
var mates_box: VBoxContainer
var prompt_l: Label
var hold_bar: ProgressBar
var cross: Control
var toast_box: VBoxContainer
var banner_t: Label
var banner_s: Label
var flash: TextureRect
var build_bar: PanelContainer
var build_l: Label
var build_row: HBoxContainer
var craft_panel: PanelContainer
var inv_box: VBoxContainer
var rec_box: VBoxContainer
var pause_panel: PanelContainer
var gfx_panel: PanelContainer
var death: ColorRect
var death_l: Label
var death_s: Label
var death_t := 0.0
var _marker := 0.0
var _marker_head := false
var _t := 0.0
var _craft_key := ""

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiKit.theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# damage flash: red at the edges only
	flash = TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 0.5)
	gt.gradient = Gradient.new()
	gt.gradient.set_color(0, Color(0.6, 0.05, 0.03, 0.0))
	gt.gradient.set_color(1, Color(0.6, 0.05, 0.03, 0.85))
	gt.gradient.set_offset(0, 0.55)
	flash.texture = gt
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.modulate.a = 0.0
	root.add_child(flash)
	cross = Control.new()
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.draw.connect(_draw_cross)
	root.add_child(cross)

	var tl := _corner(Control.PRESET_TOP_LEFT, Vector2(28, 22))
	clock_l = UiKit.label("", 30, UiKit.TEXT, true)
	sub_l = UiKit.label("", 18, UiKit.ACCENT, true)
	tl.add_child(clock_l)
	tl.add_child(sub_l)
	mates_box = VBoxContainer.new()
	tl.add_child(mates_box)

	var tr := _corner(Control.PRESET_TOP_RIGHT, Vector2(-28, 22))
	goals_box = tr
	refresh_goals()

	var bl := _corner(Control.PRESET_BOTTOM_LEFT, Vector2(28, -24))
	for b in [["hp", "Health", Color("c4513f")], ["stamina", "Stamina", Color("c9b458")], ["hunger", "Food", Color("c98142")], ["thirst", "Water", Color("5a9fc4")]]:
		var h := HBoxContainer.new()
		var l := UiKit.label(b[1], 17, UiKit.TEXT, true)
		l.custom_minimum_size.x = 74
		h.add_child(l)
		var p := ProgressBar.new()
		p.show_percentage = false
		p.custom_minimum_size = Vector2(210, 15)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p.add_theme_stylebox_override("background", UiKit.box(Color(0, 0, 0, 0.55), 4))
		p.add_theme_stylebox_override("fill", UiKit.box(b[2], 4))
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(p)
		bl.add_child(h)
		bars[b[0]] = p

	var br := _corner(Control.PRESET_BOTTOM_RIGHT, Vector2(-28, -24))
	gun_l = UiKit.label("", 20, UiKit.DIM, true)
	ammo_l = UiKit.label("", 38, UiKit.TEXT, true)
	quick_l = UiKit.label("", 17, UiKit.TEXT, true)
	for l in [gun_l, ammo_l, quick_l]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		br.add_child(l)

	var mid := VBoxContainer.new()
	mid.set_anchors_preset(Control.PRESET_CENTER)
	mid.grow_horizontal = Control.GROW_DIRECTION_BOTH
	mid.position.y = 60
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mid)
	prompt_l = UiKit.label("", 21, UiKit.TEXT, true)
	prompt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(prompt_l)
	hold_bar = ProgressBar.new()
	hold_bar.show_percentage = false
	hold_bar.max_value = 1.0
	hold_bar.custom_minimum_size = Vector2(180, 8)
	hold_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hold_bar.add_theme_stylebox_override("background", UiKit.box(Color(0, 0, 0, 0.55), 4))
	hold_bar.add_theme_stylebox_override("fill", UiKit.box(UiKit.ACCENT, 4))
	hold_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(hold_bar)

	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.position.y = 120
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	banner_t = UiKit.label("", 46, UiKit.ACCENT, true)
	banner_s = UiKit.label("", 22, UiKit.TEXT, true)
	for l in [banner_t, banner_s]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.modulate.a = 0.0
		top.add_child(l)

	toast_box = VBoxContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast_box.position.y = -150
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_box)

	build_bar = PanelContainer.new()
	build_bar.add_theme_stylebox_override("panel", UiKit.box(Color(0.05, 0.06, 0.06, 0.8), 8, 12))
	build_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	build_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	build_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	build_bar.position.y = -24
	build_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(build_bar)
	var bv := VBoxContainer.new()
	build_bar.add_child(bv)
	build_row = HBoxContainer.new()
	build_row.add_theme_constant_override("separation", 16)
	build_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bv.add_child(build_row)
	for k in Data.PIECE_ORDER:
		build_row.add_child(UiKit.label(String(Data.PIECES[k].name).split(" (")[0].split(" /")[0], 16))
	build_l = UiKit.label("", 19, UiKit.ACCENT)
	build_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(build_l)

	_make_craft()
	_make_pause()
	death = ColorRect.new()
	death.color = Color(0.03, 0.0, 0.0, 0.82)
	death.set_anchors_preset(Control.PRESET_FULL_RECT)
	death.visible = false
	root.add_child(death)
	var dv := VBoxContainer.new()
	dv.set_anchors_preset(Control.PRESET_CENTER)
	dv.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dv.grow_vertical = Control.GROW_DIRECTION_BOTH
	death.add_child(dv)
	death_l = UiKit.label("They got you", 54, UiKit.ACCENT)
	death_s = UiKit.label("", 24)
	for l in [death_l, death_s]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dv.add_child(l)

func _corner(preset: int, off: Vector2) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.set_anchors_preset(preset)
	v.position = off
	v.grow_horizontal = Control.GROW_DIRECTION_BEGIN if off.x < 0 else Control.GROW_DIRECTION_END
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN if off.y < 0 else Control.GROW_DIRECTION_END
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(v)
	return v

func _draw_cross() -> void:
	var p := world.me
	if p == null or not p.alive():
		return
	var gap := 4.0 + p.shown_speed * 1.1 + p.kick * 9.0
	if p.weapon == "shotgun":
		gap += 10.0
	if Input.is_action_pressed("aim") or p.weapon == "hatchet" or p.build_mode:
		cross.draw_circle(Vector2.ZERO, 2.5, Color(0, 0, 0, 0.6))
		cross.draw_circle(Vector2.ZERO, 1.6, Color(1, 1, 1, 0.9))
	else:
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			cross.draw_line(d * gap, d * (gap + 8), Color(0, 0, 0, 0.5), 4.0)
			cross.draw_line(d * gap, d * (gap + 8), Color(1, 1, 1, 0.9), 2.0)
	if _marker > 0.0:
		var c := Color("ffb14a") if _marker_head else Color.WHITE
		c.a = _marker * 4.0
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			cross.draw_line(d * 7, d * 14, c, 2.5)

func hit_marker(head: bool) -> void:
	_marker = 0.25
	_marker_head = head

func hit_flash(_from: Vector3) -> void:
	flash.modulate.a = 1.0

func toast(text: String, secs := 2.6) -> void:
	if toast_box.get_child_count() > 3:
		toast_box.get_child(0).free()
	var l := UiKit.label(text, 21, UiKit.TEXT, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_box.add_child(l)
	var t := l.create_tween()
	t.tween_interval(secs)
	t.tween_property(l, "modulate:a", 0.0, 0.5)
	t.tween_callback(l.queue_free)

func banner(title: String, sub: String) -> void:
	banner_t.text = title
	banner_s.text = sub
	for l in [banner_t, banner_s]:
		l.modulate.a = 1.0
		var t: Tween = l.create_tween()
		t.tween_interval(4.0)
		t.tween_property(l, "modulate:a", 0.0, 1.0)

func refresh_goals() -> void:
	for c in goals_box.get_children():
		c.queue_free()
	var left := GOALS.filter(func(g): return not world.done_goals.has(g[0]))
	if left.is_empty():
		return
	goals_box.add_child(_right(UiKit.label("TO DO", 17, UiKit.ACCENT, true)))
	for i in mini(3, left.size()):
		goals_box.add_child(_right(UiKit.label(left[i][1], 18, UiKit.TEXT if i == 0 else UiKit.DIM, true)))

func _right(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l

func show_death(lost: bool) -> void:
	death.visible = true
	death_t = 5.0
	death_l.text = "They got you"
	set_meta("lost", lost)

func hide_death() -> void:
	death.visible = false

# --- crafting panel -----------------------------------------------------

func _make_craft() -> void:
	craft_panel = PanelContainer.new()
	craft_panel.set_anchors_preset(Control.PRESET_CENTER)
	craft_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	craft_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	craft_panel.visible = false
	root.add_child(craft_panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 48)
	craft_panel.add_child(h)
	inv_box = VBoxContainer.new()
	inv_box.custom_minimum_size = Vector2(400, 520)
	rec_box = VBoxContainer.new()
	rec_box.custom_minimum_size = Vector2(560, 520)
	h.add_child(inv_box)
	h.add_child(rec_box)

func _fill_craft() -> void:
	var p := world.me
	var near := {"workbench": world.piece_kind_near(p.global_position, "workbench", 4.0), "campfire": world.piece_kind_near(p.global_position, "campfire", 4.0)}
	var key := str(p.items) + str(near)
	if key == _craft_key:
		return
	_craft_key = key
	for b in [inv_box, rec_box]:
		for c in b.get_children():
			c.queue_free()
	inv_box.add_child(UiKit.label("Your bag", 28, UiKit.ACCENT))
	for id in Data.ITEMS:
		var n: int = p.count(id)
		if n <= 0:
			continue
		var it: Dictionary = Data.ITEMS[id]
		var h := HBoxContainer.new()
		var l := UiKit.label(it.name if it.has("weapon") else "%s  x%d" % [it.name, n])
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		if it.has("use"):
			h.add_child(UiKit.button("Use", func(): p.use(id)))
		if id != "hatchet":
			h.add_child(UiKit.button("Drop" if it.drop == 1 else "Drop %d" % mini(n, it.drop), func():
				var k := mini(p.count(id), it.drop)
				if k > 0:
					p.add(id, -k)
					world.rpc_id(1, "req_bag", p.global_position - p.transform.basis.z * 1.2, {id: k})))
		inv_box.add_child(h)
	rec_box.add_child(UiKit.label("Craft", 28, UiKit.ACCENT))
	for r in Data.RECIPES:
		var h := HBoxContainer.new()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UiKit.label(Data.ITEMS[r.out].name + (" x%d" % r.n if r.n > 1 else "")))
		var here: bool = not r.has("near") or near[r.near]
		v.add_child(UiKit.label(Data.cost_text(r.cost) + ("" if here else "   (needs a %s nearby)" % r.near), 16, UiKit.DIM))
		h.add_child(v)
		var b := UiKit.button("Craft", func(): p.craft(r))
		b.disabled = not here or not p.can_pay(r.cost)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
		rec_box.add_child(h)
	rec_box.add_child(UiKit.label("Walls, traps, workbench and campfire are in build mode (B).", 16, UiKit.DIM))

# --- pause panel --------------------------------------------------------

func _make_pause() -> void:
	pause_panel = PanelContainer.new()
	pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	pause_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pause_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	pause_panel.visible = false
	root.add_child(pause_panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 50)
	pause_panel.add_child(h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	h.add_child(v)
	v.add_child(UiKit.label("Zombie Survival", 30, UiKit.ACCENT))
	if not Game.solo and multiplayer.is_server():
		v.add_child(UiKit.label("Friends join at  %s" % Game.lan_ip(), 20))
	v.add_child(UiKit.button("Keep playing", func(): _toggle_pause(), true))
	v.add_child(UiKit.settings_box())
	v.add_child(UiKit.button("Graphics", _show_graphics, true))
	v.add_child(UiKit.button("Leave to main menu", func(): world.get_parent().call("to_menu", ""), true))
	h.add_child(UiKit.help_grid())

func _show_graphics() -> void:
	pause_panel.visible = false
	if gfx_panel == null:
		gfx_panel = PanelContainer.new()
		gfx_panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)      # off to the side, so the game shows the change
		gfx_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		gfx_panel.offset_left = 30
		root.add_child(gfx_panel)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 12)
		gfx_panel.add_child(v)
		v.add_child(UiKit.label("Graphics", 30, UiKit.ACCENT))
		v.add_child(UiKit.graphics_box(360))
		v.add_child(UiKit.button("Back", _toggle_pause, true))
	gfx_panel.visible = true
	_mouse()

func _hide_graphics() -> void:
	if gfx_panel:
		gfx_panel.visible = false

func _toggle_pause() -> void:
	pause_panel.visible = not pause_panel.visible
	_hide_graphics()
	craft_panel.visible = false
	_mouse()

func panel_open() -> bool:
	return pause_panel.visible or craft_panel.visible or gfx_panel != null and gfx_panel.visible

func close_panels() -> void:
	_hide_graphics()
	pause_panel.visible = false
	craft_panel.visible = false
	_mouse()

func _mouse() -> void:
	# only a solo game can really stop the clock
	get_tree().paused = Game.solo and (pause_panel.visible or gfx_panel != null and gfx_panel.visible)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if panel_open() else Input.MOUSE_MODE_CAPTURED

func _input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo() or world.me == null:
		return
	if e.is_action("menu") or e.is_action("help"):
		if craft_panel.visible:
			close_panels()
		else:
			_toggle_pause()
		get_viewport().set_input_as_handled()
	elif e.is_action("craft") and not pause_panel.visible and not (gfx_panel and gfx_panel.visible) and world.me.alive():
		craft_panel.visible = not craft_panel.visible
		_craft_key = ""
		_mouse()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	# alt-tabbed away: bring up the menu so the mouse is free
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and pause_panel and not panel_open() and DisplayServer.get_name() != "headless" and not world.has_meta("testing"):
		_toggle_pause()

# --- every frame --------------------------------------------------------

func _process(delta: float) -> void:
	var p := world.me
	if p == null:
		clock_l.text = "Joining..."
		build_bar.visible = false
		return
	flash.modulate.a = maxf(0.35 * clampf(1.0 - p.hp / 35.0, 0.0, 1.0), flash.modulate.a - delta * 2.0)
	_marker = maxf(0.0, _marker - delta)
	cross.queue_redraw()
	var info: Dictionary = p.look_at_info
	prompt_l.text = info.get("text", "") if not panel_open() else ""
	var need: float = info.get("hold", 0.0)
	hold_bar.visible = need > 0.0 and p.hold_t > 0.0 and not panel_open()
	if need > 0.0:
		hold_bar.value = p.hold_t / need
	if death.visible:
		death_t = maxf(0.0, death_t - delta)
		death_s.text = "%sBack in %d" % ["Your things are in a bag where you fell.\n" if get_meta("lost", false) else "", ceili(death_t)]
	elif p.downed:
		prompt_l.text = "You're down! A friend can hold E to help you up. %d" % ceili(p.down_time)
	if craft_panel.visible:
		_fill_craft()
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.1
	var mins := int(world.clock * 60)
	clock_l.text = "Day %d   %02d:%02d" % [world.day, mins / 60, mins % 60]
	var night := Data.is_night(world.clock)
	sub_l.text = ("Horde night" if Data.is_horde_night(world.day if world.clock > 12 else world.day) else "Night") if night else ("Horde tonight at 20:00" if Data.is_horde_night(world.day) else "Quiet night ahead")
	bars.hp.value = p.hp
	bars.stamina.value = p.stamina
	bars.hunger.value = p.hunger
	bars.thirst.value = p.thirst
	var w: Dictionary = Data.WEAPON[p.weapon]
	gun_l.text = Data.ITEMS[p.weapon].name + ("  reloading" if p.reload_t > 0.0 else "")
	ammo_l.text = "" if w.has("melee") else "%d / %d" % [p.mags[p.weapon], p.count(w.ammo)]
	ammo_l.visible = not w.has("melee")
	quick_l.text = "Wood %d   Scrap %d   Cloth %d   Electronics %d\n5 Bandage %d   6 Food %d   7 Water %d" % [p.count("wood"), p.count("scrap"), p.count("cloth"), p.count("parts"), p.count("bandage"), p.count("food") + p.count("stew"), p.count("water")]
	build_bar.visible = p.build_mode
	if p.build_mode:
		for i in build_row.get_child_count():
			(build_row.get_child(i) as Label).add_theme_color_override("font_color", UiKit.ACCENT if i == p.build_i else UiKit.DIM)
		var k: String = Data.PIECE_ORDER[p.build_i]
		var why: String = p.ghost_spec.get("why", "")
		build_l.text = "%s: %s     %s" % [Data.PIECES[k].name, Data.cost_text(Data.PIECES[k].cost), why if why != "" else "Click to place, R to turn"]
	var ids := world.players.keys().filter(func(i): return i != p.peer)
	while mates_box.get_child_count() < ids.size():
		mates_box.add_child(UiKit.label("", 18, UiKit.TEXT, true))
	for i in mates_box.get_child_count():
		var l := mates_box.get_child(i) as Label
		l.visible = i < ids.size()
		if l.visible:
			var m: Player = world.players[ids[i]]
			l.text = "%s   %s" % [m.pname, "DOWN" if m.downed else ("respawning" if m.dead else "%d hp" % ceili(m.hp))]
