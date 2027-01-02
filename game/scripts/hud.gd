class_name Hud
extends CanvasLayer
## Everything drawn over the game view, plus the crafting and pause panels.

const GOALS := [
	["wood", "Collect 16 wood: hit trees with the hatchet (1)"],
	["loot", "Search a house: hold E on a cupboard or crate"],
	["craft", "Craft something: press Tab"],
	["build", "Build a shelter: press B, place 5 pieces"],
	["ride", "Find something to ride. There's a pushbike by your block"],
	["bench", "Build a workbench for the shotgun and Zapper"],
	["smash", "Smash something for parts: hit a sofa or a bin"],
	["dig", "Dig a hole: shovel (8). T changes the shape"],
	["boil", "Keep warm: light a campfire and boil dirty water"],
	["night", "Survive the first night"],
	["travel", "Travel to another town: press M twice for the map"],
	["mod", "Upgrade a weapon at a workbench (Tab)"],
	["skill", "Level up and pick a skill: press Tab"],
	["hunt", "Hunt a kangaroo or emu and grill a steak"],
	["cellar", "Build something down in the ground"],
	["furnace", "Build a furnace from stone and clay"],
	["smelt", "Smelt iron: ore is deep down, or in the quarry"],
	["power", "Put fuel in a generator for lights and fences"],
	["concrete", "Upgrade a wall twice: metal, then concrete"],
	["ute", "Get the ute by the servo going again"],
	["drop", "Reach a supply drop: every second morning"],
	["fish", "Catch a fish at the dam: make a rod first"],
	["fire", "Throw a fire bottle: Q (made from cloth and fuel)"],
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
var build_row: HFlowContainer
var tab_row: HBoxContainer
var _tab := -1
var rec_kind := 0
var rec_tabs: HFlowContainer
var craft_panel: PanelContainer
var inv_box: VBoxContainer
var rec_box: VBoxContainer
var skill_box: VBoxContainer
var chest_panel: PanelContainer
var chest_box: VBoxContainer
var bag_box: VBoxContainer
var chest_id := ""
var compass: Control
var map: Control
var level_l: Label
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
var _drive_t := 0.0
var ail_box: HBoxContainer
var bed_dark: ColorRect
var bed_l: Label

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

	compass = Control.new()
	compass.set_anchors_preset(Control.PRESET_CENTER_TOP)
	compass.position.y = 16
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass.draw.connect(_draw_compass)
	root.add_child(compass)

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
	ail_box = HBoxContainer.new()
	ail_box.add_theme_constant_override("separation", 14)
	bl.add_child(ail_box)
	level_l = UiKit.label("", 17, UiKit.ACCENT, true)
	bl.add_child(level_l)
	for b in [["hp", "Health", Color("c4513f")], ["stamina", "Stamina", Color("c9b458")], ["hunger", "Food", Color("c98142")], ["thirst", "Water", Color("5a9fc4")], ["warm", "Warmth", Color("d2784a")]]:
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
	build_row = HFlowContainer.new()
	build_row.add_theme_constant_override("h_separation", 18)
	build_row.custom_minimum_size.x = 820
	build_row.alignment = FlowContainer.ALIGNMENT_CENTER
	bv.add_child(build_row)
	tab_row = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 26)
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bv.add_child(tab_row)
	bv.move_child(tab_row, 0)
	for t in Data.TABS:
		tab_row.add_child(UiKit.label(t, 15))
	build_l = UiKit.label("", 19, UiKit.ACCENT)
	build_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(build_l)

	map = Control.new()
	map.set_anchors_preset(Control.PRESET_CENTER)
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.visible = false
	map.draw.connect(_draw_map)
	root.add_child(map)
	_make_craft()
	_make_chest()
	_make_pause()
	bed_dark = ColorRect.new()
	bed_dark.color = Color(0.01, 0.01, 0.03, 1.0)
	bed_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	bed_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bed_dark.modulate.a = 0.0
	root.add_child(bed_dark)
	bed_l = UiKit.label("", 26, UiKit.TEXT)
	bed_l.set_anchors_preset(Control.PRESET_CENTER)
	bed_l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bed_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bed_dark.add_child(bed_l)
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
	if p.scoped() and p.cam.fov < 45.0:
		_draw_scope()
		return
	if p.seat == 0:
		return
	var gap := 4.0 + p.shown_speed * 1.1 + p.kick * 9.0
	if p.weapon == "shotgun":
		gap += 10.0
	if p.sleeping:
		return
	if Input.is_action_pressed("aim") or Data.WEAPON[p.weapon].has("melee") or p.build_mode:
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

func _draw_scope() -> void:
	var r := 360.0
	cross.draw_arc(Vector2.ZERO, r + 1000.0, 0, TAU, 96, Color(0.01, 0.01, 0.012), 2000.0)
	for i in 6:
		cross.draw_arc(Vector2.ZERO, r - 3.0 - i * 5.0, 0, TAU, 96, Color(0, 0, 0, 0.5 - i * 0.08), 6.0, true)
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		cross.draw_line(d * 4.0, d * r, Color(0, 0, 0, 0.85), 1.5)
		if d != Vector2.UP:
			cross.draw_line(d * 130.0, d * r, Color(0, 0, 0, 0.95), 5.0)
	for i in range(1, 4):
		cross.draw_circle(Vector2(0, i * 30.0), 2.2, Color(0, 0, 0, 0.9))
	if _marker > 0.0:
		cross.draw_circle(Vector2.ZERO, 5.0, Color("ffb14a") if _marker_head else Color.WHITE)

# --- compass and map ----------------------------------------------------

## What is worth walking to: [position, colour, letter]
func _marks() -> Array:
	var out := []
	for id in world.drops:
		out.append([world.drops[id].node.land, Color("ff9a35"), "Drop"])
	for v in world.rides:
		if v.fixed and v.driver() == 0 and (v.num == 0 or v.global_position.distance_to(world.me.global_position) < 260.0 or v.global_position.distance_to(v.home) > 3.0):
			out.append([v.global_position, Color("9fc6e0"), String(v.spec.name).trim_prefix("The ").capitalize()])
	if world.pieces.has(world.me.bed):
		out.append([world.pieces[world.me.bed].global_position, Color("9fd68a"), "Bed"])
	for id in world.players:
		if id != world.me.peer and not world.players[id].dead:
			out.append([world.players[id].global_position, Color("ff7a5a") if world.players[id].downed else Color("ffe08a"), world.players[id].pname])
	return out

func _draw_compass() -> void:
	if world.me == null:
		return
	var font := root.theme.default_font if root.theme.default_font else ThemeDB.fallback_font
	var half := 230.0
	var see := deg_to_rad(75.0)
	compass.draw_rect(Rect2(-half - 10, 0, half * 2 + 20, 30), Color(0, 0, 0, 0.35))
	var face := -world.me.look.x                  # clockwise from north
	for i in 24:
		var a := wrapf(i * TAU / 24.0 - face, -PI, PI)
		if absf(a) > see:
			continue
		var x := a / see * half
		var fade := 1.0 - absf(a) / see * 0.75
		if i % 6 == 0:
			var t: String = ["N", "E", "S", "W"][i / 6]
			compass.draw_string(font, Vector2(x - 20, 23), t, HORIZONTAL_ALIGNMENT_CENTER, 40, 20, Color(UiKit.ACCENT if i == 0 else UiKit.TEXT, fade))
		else:
			compass.draw_line(Vector2(x, 10), Vector2(x, 20 if i % 3 else 24), Color(1, 1, 1, 0.55 * fade), 1.5)
	compass.draw_colored_polygon([Vector2(-5, -2), Vector2(5, -2), Vector2(0, 5)], UiKit.ACCENT)
	var used := []
	for m in _marks():
		var to: Vector3 = m[0] - world.me.global_position
		var a := wrapf(atan2(to.x, -to.z) - face, -PI, PI)
		var x := clampf(a / see, -1.0, 1.0) * half
		compass.draw_circle(Vector2(x, 34), 5.5, Color(0, 0, 0, 0.6))
		compass.draw_circle(Vector2(x, 34), 4.0, m[1])
		var row := used.filter(func(u): return absf(u - x) < 95.0).size()       # labels that would touch go underneath
		used.append(x)
		compass.draw_string_outline(font, Vector2(x - 60, 56 + row * 17), "%s %dm" % [m[2], int(Vector2(to.x, to.z).length())], HORIZONTAL_ALIGNMENT_CENTER, 120, 14, 5, Color(0, 0, 0, 0.7))
		compass.draw_string(font, Vector2(x - 60, 56 + row * 17), "%s %dm" % [m[2], int(Vector2(to.x, to.z).length())], HORIZONTAL_ALIGNMENT_CENTER, 120, 14, m[1])

const MAP_SIZE := 390.0        # half the sheet, pixels
const RELIEF := 136            # the country map's hills, dots across
var map_far := false           # the sheet with the whole country on it, not only Pinebrook
var _hills: ImageTexture
var _hills_job := -1
var _hills_data := PackedByteArray()

func _on_map(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z) * (MAP_SIZE - 14.0) / (Land.HALF if map_far else Data.MAP_HALF)

## M: the map that makes sense where you stand, then the other one, then away.
func _turn_map() -> void:
	var here: Vector3 = world.me.global_position
	var natural := not Land.in_core(here.x, here.z)
	if not map.visible:
		map_far = natural
		map.visible = true
	elif map_far == natural:
		map_far = not natural
	else:
		map.visible = false

## The hills are worked out once, off to the side, and then it is a picture.
func _ready_hills() -> bool:
	if _hills:
		return true
	if _hills_job < 0:
		_hills_data.resize(RELIEF * RELIEF * 4)
		_hills_job = WorkerThreadPool.add_task(_work_hills)
	elif WorkerThreadPool.is_task_completed(_hills_job):
		WorkerThreadPool.wait_for_task_completion(_hills_job)
		_hills = ImageTexture.create_from_image(Image.create_from_data(RELIEF, RELIEF, false, Image.FORMAT_RGBA8, _hills_data))
	return _hills != null

func _exit_tree() -> void:
	if _hills_job >= 0 and _hills == null:
		WorkerThreadPool.wait_for_task_completion(_hills_job)

func _work_hills() -> void:
	var step := Land.HALF * 2.0 / RELIEF
	var h := PackedFloat32Array()
	h.resize(RELIEF * RELIEF)
	for i in h.size():
		h[i] = Land.height((i % RELIEF + 0.5) * step - Land.HALF, (i / RELIEF + 0.5) * step - Land.HALF)
	for i in h.size():
		var x := i % RELIEF
		var left := h[i - 1] if x > 0 else h[i]
		var over := h[i - RELIEF] if i >= RELIEF else h[i]
		var lit := clampf((h[i] - left + h[i] - over) * 0.035, -0.4, 0.4)       # light from the top left
		var c := Color("d9c9a0").lerp(Color("b98352"), clampf(h[i] / 42.0, 0.0, 0.85))
		c = c.lightened(lit) if lit > 0.0 else c.darkened(-lit)
		_hills_data[i * 4] = int(c.r * 255)
		_hills_data[i * 4 + 1] = int(c.g * 255)
		_hills_data[i * 4 + 2] = int(c.b * 255)
		_hills_data[i * 4 + 3] = 255

func _draw_country() -> void:
	var font := ThemeDB.fallback_font
	var ink := Color("3d3226")
	var k := (MAP_SIZE - 14.0) / Land.HALF
	var edge := MAP_SIZE - 14.0
	if _ready_hills():
		map.draw_texture_rect(_hills, Rect2(-edge, -edge, edge * 2, edge * 2), false)
	for w in Land.ponds:
		map.draw_circle(w[0] * k, w[1] * k + 1.5, Color("6f99a3"))
		map.draw_arc(w[0] * k, w[1] * k + 1.5, 0, TAU, 20, ink, 1.0, true)
	for over in 2:
		for r in Land.roads:
			var line := PackedVector2Array()
			for q in r.pts:
				line.append((q as Vector2).clamp(Vector2.ONE * -Land.HALF, Vector2.ONE * Land.HALF) * k)
			if line.size() > 1:
				map.draw_polyline(line, [ink, Color("f3e9c9") if r.sealed else Color("c08a58")][over], ([5.0, 3.0] if r.sealed else [3.5, 2.0])[over], true)
	var c0 := Data.MAP_HALF * k
	map.draw_rect(Rect2(-c0, -c0, c0 * 2, c0 * 2), Color("e9d9a8"))
	map.draw_rect(Rect2(-c0, -c0, c0 * 2, c0 * 2), ink, false, 2.0)
	_map_word(font, Vector2(0, c0 + 17), "Pinebrook", 17, ink)
	for t in Land.towns:
		var at: Vector2 = t.at * k
		if t.kind == "town":
			var half: Vector2 = t.half * k
			map.draw_rect(Rect2(at - half, half * 2), Color("7a4a35"))
			map.draw_rect(Rect2(at - half, half * 2), ink, false, 1.5)
			_map_word(font, at + Vector2(0, half.y + 16), t.name, 15, ink)
		else:
			map.draw_circle(at, 5.0, ink)
			map.draw_circle(at, 3.5, {"station": Color("b7a24a"), "roadhouse": Color("c8553a"), "camp": Color("5c6243")}[t.kind])
			_map_word(font, at + Vector2(0, 17), t.name, 12, ink)

func _map_word(font: Font, at: Vector2, text: String, size: int, ink: Color) -> void:
	at.x = clampf(at.x, -MAP_SIZE + 90, MAP_SIZE - 90)
	map.draw_string_outline(font, at - Vector2(90, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 180, size, 5, Color(0.87, 0.8, 0.64, 0.9))
	map.draw_string(font, at - Vector2(90, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 180, size, ink)

func _draw_map() -> void:
	var font := ThemeDB.fallback_font
	var ink := Color("3d3226")
	var k := (MAP_SIZE - 14.0) / Data.MAP_HALF
	map.draw_rect(Rect2(-MAP_SIZE - 6, -MAP_SIZE - 2, MAP_SIZE * 2 + 16, MAP_SIZE * 2 + 16), Color(0, 0, 0, 0.45))
	map.draw_rect(Rect2(-MAP_SIZE, -MAP_SIZE, MAP_SIZE * 2, MAP_SIZE * 2), Color("d9c9a0"))
	# folds and stains of a map that has been in a glovebox for years
	for i in 14:
		var c := Vector2(sin(i * 12.99) * 0.8, cos(i * 78.2) * 0.8) * MAP_SIZE
		map.draw_circle(c, 40.0 + 22.0 * (i % 4), Color(0.45, 0.32, 0.15, 0.045))
	for i in [-1, 1]:
		map.draw_line(Vector2(i * MAP_SIZE / 3, -MAP_SIZE), Vector2(i * MAP_SIZE / 3, MAP_SIZE), Color(0.35, 0.25, 0.12, 0.25), 2.0)
	map.draw_line(Vector2(-MAP_SIZE, 0), Vector2(MAP_SIZE, 0), Color(0.35, 0.25, 0.12, 0.25), 2.0)
	map.draw_rect(Rect2(-MAP_SIZE + 14, -MAP_SIZE + 14, MAP_SIZE * 2 - 28, MAP_SIZE * 2 - 28), ink, false, 2.0)
	if map_far:
		_draw_country()
	else:
		_draw_pinebrook(font, ink, k)
	for i in 4:                                    # compass rose
		var d: Vector2 = [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT][i]
		var c := Vector2(110, -MAP_SIZE + 66)
		map.draw_colored_polygon([c + d * 24, c + d.orthogonal() * 5, c - d.orthogonal() * 5], ink if i == 0 else Color("8a7a5c"))
	map.draw_string(font, Vector2(90, -MAP_SIZE + 38), "N", HORIZONTAL_ALIGNMENT_CENTER, 40, 16, ink)
	var edge := MAP_SIZE - 10.0
	for m in _marks():
		var c := _on_map(m[0])
		if c != c.clamp(Vector2.ONE * -edge, Vector2.ONE * edge):
			continue                               # off this sheet
		map.draw_circle(c, 7.0, ink)
		map.draw_circle(c, 5.0, m[1])
		map.draw_string_outline(font, c + Vector2(-60, -10), m[2], HORIZONTAL_ALIGNMENT_CENTER, 120, 14, 4, Color(0.87, 0.8, 0.64, 0.8))
		map.draw_string(font, c + Vector2(-60, -10), m[2], HORIZONTAL_ALIGNMENT_CENTER, 120, 14, Color("8c2f1c"))
	var me := _on_map(world.me.global_position).clamp(Vector2.ONE * -edge, Vector2.ONE * edge)
	var f := Vector2(-sin(world.me.look.x), -cos(world.me.look.x))
	map.draw_colored_polygon([me + f * 13, me - f * 8 + f.orthogonal() * 8, me - f * 4, me - f * 8 - f.orthogonal() * 8], Color("b8321f"))
	var here: Vector3 = world.me.global_position
	var more: bool = map_far != Land.in_core(here.x, here.z)
	var say := ("M for the whole country" if not map_far else "M for the Pinebrook map") if more else "M puts the map away"
	_map_word(font, Vector2(-MAP_SIZE + 125, MAP_SIZE - 26), say, 14, Color("6b5a42"))
	if map_far:
		var long := 500.0 * (MAP_SIZE - 14.0) / Land.HALF
		var a := Vector2(MAP_SIZE - 40 - long, MAP_SIZE - 28)
		map.draw_line(a, a + Vector2(long, 0), ink, 3.0)
		_map_word(font, a + Vector2(long / 2, -8), "500 m", 13, ink)

func _draw_pinebrook(font: Font, ink: Color, k: float) -> void:
	# land: corn, oval, dam, then roads and buildings
	map.draw_rect(Rect2(Outskirts.CORN.position * k, Outskirts.CORN.size * k), Color("b7a24a"))
	for i in 10:
		var x: float = (Outskirts.CORN.position.x + 2.5 + i * 4.5) * k
		map.draw_line(Vector2(x, Outskirts.CORN.position.y * k), Vector2(x, Outskirts.CORN.end.y * k), Color("8f7d35"), 1.0)
	map.draw_set_transform(_on_map(Outskirts.OVAL), 0.0, Vector2(1.0, 0.8))
	map.draw_circle(Vector2.ZERO, 24.0 * k, Color("a9b678"))
	map.draw_arc(Vector2.ZERO, 24.0 * k, 0, TAU, 48, ink, 1.5, true)
	map.draw_set_transform(Vector2.ZERO)
	map.draw_circle(_on_map(Nature.DAM), Nature.DAM_R * k, Color("7fa3a8"))
	map.draw_arc(_on_map(Nature.DAM), Nature.DAM_R * k, 0, TAU, 32, ink, 1.0, true)
	var edge := MAP_SIZE - 15.0
	for w in [[9.0, ink], [6.5, Color("efe5c4")]]:
		map.draw_line(Vector2(-edge, 0), Vector2(edge, 0), w[1], w[0])
		map.draw_line(Vector2(0, -edge), Vector2(0, edge), w[1], w[0] * 0.8)
	for h in world.town.houses:
		var q := Rect2(_on_map(h.position), Vector2(h.W, h.D) * k)
		if h.fallen:
			map.draw_rect(q, ink, false, 1.5)
		else:
			map.draw_rect(q, Color("7a4a35") if h.home else Color("5b5346"))
			map.draw_rect(q, ink, false, 1.0)
	for p in world.pieces.values():
		if p.kind == "floor" or p.pid.begins_with("w"):
			map.draw_circle(_on_map(p.global_position), 2.0, Color("4d7a3a"))
	var crash := _on_map(Outskirts.HELI)
	for d in [Vector2(1, 1), Vector2(1, -1)]:
		map.draw_line(crash - d * 8, crash + d * 8, Color("8c2f1c"), 3.0, true)
	for c in [Vector2(-8, 3), Vector2(8, 3), Vector2(0, -7)]:
		var t: Vector2 = _on_map(Outskirts.CAMP) + c
		map.draw_colored_polygon([t + Vector2(0, -7), t + Vector2(8, 5), t + Vector2(-8, 5)], Color("5c6243"))
	for i in 3:
		map.draw_circle(Vector2(76 + i * 6, -46) * k, 7.0, ink)
		map.draw_circle(Vector2(76 + i * 6, -46) * k, 5.5, Color("c9bfa8"))
	for i in 4:
		map.draw_rect(Rect2(_on_map(Vector3(-128 + i * 7.0, 0, 20.0 + 7.0 * (i % 2))), Vector2(12, 6)), Color("f1ead2"))
		map.draw_rect(Rect2(_on_map(Vector3(-128 + i * 7.0, 0, 20.0 + 7.0 * (i % 2))), Vector2(12, 6)), ink, false, 1.0)
	for pl in Outskirts.PLACES + Frontier.PLACES:
		map.draw_string_outline(font, Vector2(pl[1], pl[2]) * k + Vector2(-80, 5), pl[0], HORIZONTAL_ALIGNMENT_CENTER, 160, 14, 5, Color("d9c9a0"))
		map.draw_string(font, Vector2(pl[1], pl[2]) * k + Vector2(-80, 5), pl[0], HORIZONTAL_ALIGNMENT_CENTER, 160, 14, ink)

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

var _in_town := -2

## A town says its name the first time you come in.
func _arrive() -> void:
	var t := Land.town_at(world.me.global_position, 6.0)
	var i: int = t.i if t else -1
	if i == _in_town:
		return
	_in_town = i
	if i < 0 or world.done_goals.has("town%d" % i):
		return
	world.done_goals["town%d" % i] = true
	var far: float = (t.at as Vector2).length() / 1000.0
	banner(t.name, {"town": "%.1f km from Pinebrook. Houses and shops nobody has searched yet", "station": "%.1f km from Pinebrook. A farm on its own", "roadhouse": "%.1f km from Pinebrook. Fuel, if you're lucky", "camp": "%.1f km from Pinebrook. Somebody was here not long ago"}[t.kind] % far)
	world.me.gain(25)
	if t.kind == "town":
		world.progress("travel")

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
	h.add_theme_constant_override("separation", 36)
	craft_panel.add_child(h)
	inv_box = _column(h, 350)
	rec_box = _column(h, 470)
	skill_box = _column(h, 340)

## A list that scrolls when it gets long.
func _column(into: Control, wide: float) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(wide, 600)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	into.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	return v

func _fill_skills() -> void:
	var p := world.me
	skill_box.add_child(UiKit.label("Skills", 28, UiKit.ACCENT))
	skill_box.add_child(UiKit.label("Level %d   %d of %d XP" % [p.level + 1, p.xp, Data.xp_for(p.level)], 18))
	skill_box.add_child(UiKit.label("%d point%s to spend" % [p.points, "" if p.points == 1 else "s"] if p.points else "Zombies, searching and building give XP", 16, UiKit.ACCENT if p.points else UiKit.DIM))
	for id in Data.SKILLS:
		var h := HBoxContainer.new()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var n: int = p.skills.get(id, 0)
		v.add_child(UiKit.label("%s   %d/3" % [Data.SKILLS[id].name, n], 20, UiKit.ACCENT if n else UiKit.TEXT))
		var t := UiKit.label(Data.SKILLS[id].text, 15, UiKit.DIM)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = 230
		v.add_child(t)
		h.add_child(v)
		var b := UiKit.button("Learn", func(): p.learn(id))
		b.disabled = p.points <= 0 or n >= 3
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
		skill_box.add_child(h)
	skill_box.add_child(UiKit.label("%d zombies down" % p.kills, 16, UiKit.DIM))

# --- storage chest ------------------------------------------------------

func _make_chest() -> void:
	chest_panel = PanelContainer.new()
	chest_panel.set_anchors_preset(Control.PRESET_CENTER)
	chest_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	chest_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	chest_panel.visible = false
	root.add_child(chest_panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 48)
	chest_panel.add_child(h)
	chest_box = _column(h, 430)
	bag_box = _column(h, 430)

func open_chest(pid: String) -> void:
	chest_id = pid
	_craft_key = ""
	chest_panel.visible = true
	_fill_chest()
	_mouse()

func _fill_chest() -> void:
	var c: Piece = world.pieces.get(chest_id)
	if c == null or c.global_position.distance_to(world.me.global_position) > 5.0:
		close_panels()
		return
	var p := world.me
	var key := str(c.store) + str(p.items)
	if key == _craft_key:
		return
	_craft_key = key
	for side in [[chest_box, c.store, "In the locker" if c.kind == "locker" else "In the chest", "Take", -1], [bag_box, p.items, "Your bag", "Put", 1]]:
		var box: VBoxContainer = side[0]
		for n in box.get_children():
			n.queue_free()
		box.add_child(UiKit.label(side[2], 28, UiKit.ACCENT))
		if side[1].is_empty():
			box.add_child(UiKit.label("Empty", 18, UiKit.DIM))
		for id in Data.ITEMS:
			var n: int = side[1].get(id, 0)
			if n <= 0 or (side[4] == 1 and id in ["hatchet", "shovel"]):
				continue
			var h := HBoxContainer.new()
			var l := UiKit.label("%s  x%d" % [Data.ITEMS[id].name, n])
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(l)
			var some := mini(n, Data.ITEMS[id].drop)
			if some < n:
				h.add_child(UiKit.button("%s %d" % [side[3], some], func(): _move(id, some * side[4])))
			h.add_child(UiKit.button("%s all" % side[3] if n > 1 else side[3], func(): _move(id, n * side[4])))
			box.add_child(h)

func _move(id: String, n: int) -> void:
	if n > 0:
		n = mini(n, world.me.count(id))
		if n == 0:
			return
		world.me.add(id, -n)
	elif Data.single(id):
		n = -1
		if world.me.count(id) > 0:
			toast("You already have one")
			return
	world.rpc_id(1, "req_chest", chest_id, id, n)

## Fixing and improving the weapons you carry.
func _fill_upgrades(here: bool) -> void:
	var p := world.me
	var rows := []
	for id in Data.WEAPONS:
		if p.count(id) == 0:
			continue
		if p.condition(id) <= 98.0:
			rows.append(["Fix the %s  (%d%%)" % [String(Data.ITEMS[id].name).to_lower(), ceili(p.condition(id))], Data.cost_text(Data.FIX_COST), "Fix", p.can_pay(Data.FIX_COST), func(): p.fix(id)])
		for m in Data.MODS:
			var d: Dictionary = Data.MODS[m]
			if d.for == id and not m in p.mods:
				rows.append(["%s: %s" % [Data.ITEMS[id].name, String(d.name).to_lower()], "%s\n%s" % [d.text, Data.cost_text(d.cost)], "Make", p.can_pay(d.cost), func(): p.upgrade(m)])
	if rows.is_empty():
		return
	rec_box.add_child(UiKit.label("Your weapons", 28, UiKit.ACCENT))
	if not here:
		rec_box.add_child(UiKit.label("Stand at a workbench to fix and improve them.\nA repair kit fixes the one you hold anywhere.", 16, UiKit.DIM))
		return
	for r in rows:
		var h := HBoxContainer.new()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UiKit.label(r[0]))
		v.add_child(UiKit.label(r[1], 16, UiKit.DIM))
		h.add_child(v)
		var b := UiKit.button(r[2], r[4])
		b.disabled = not r[3]
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
		rec_box.add_child(h)

func _fill_craft() -> void:
	var p := world.me
	var near := world.nearby(p.global_position)
	var key := str(p.items) + str(near) + str([p.level, p.xp, p.points, p.skills, p.mods, int(p.armour), p.weapon, rec_kind]) + str(p.cond.values().map(func(v): return int(v / 5.0)))
	if key == _craft_key:
		return
	_craft_key = key
	for b in [inv_box, rec_box, skill_box]:
		for c in b.get_children():
			c.queue_free()
	_fill_skills()
	inv_box.add_child(UiKit.label("Your bag", 28, UiKit.ACCENT))
	for id in Data.ITEMS:
		var n: int = p.count(id)
		if n <= 0:
			continue
		var it: Dictionary = Data.ITEMS[id]
		var h := HBoxContainer.new()
		var l := UiKit.label(("%s  %d%%" % [it.name, ceili(p.condition(id))]) if it.has("weapon") else (it.name if it.has("one") else "%s  x%d" % [it.name, n]))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		if it.has("use"):
			h.add_child(UiKit.button("Use", func(): p.use(id)))
		if not id in ["hatchet", "shovel"]:
			h.add_child(UiKit.button("Drop" if it.drop == 1 else "Drop %d" % mini(n, it.drop), func():
				var k := mini(p.count(id), it.drop)
				if k > 0:
					p.add(id, -k)
					world.rpc_id(1, "req_bag", p.global_position - p.transform.basis.z * 1.2, {id: k})))
		inv_box.add_child(h)
	_fill_upgrades(near.workbench)
	rec_box.add_child(UiKit.label("Craft", 28, UiKit.ACCENT))
	rec_tabs = HFlowContainer.new()
	rec_tabs.add_theme_constant_override("h_separation", 6)
	rec_box.add_child(rec_tabs)
	for i in Data.KINDS.size():
		var t := UiKit.button(Data.KINDS[i], func(): rec_kind = i)
		t.add_theme_font_size_override("font_size", 17)
		if i == rec_kind:
			t.add_theme_color_override("font_color", UiKit.ACCENT)
		rec_tabs.add_child(t)
	for r in Data.RECIPES:
		if r.kind != Data.KINDS[rec_kind]:
			continue
		var h := HBoxContainer.new()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UiKit.label(Data.ITEMS[r.out].name + (" x%d" % r.n if r.n > 1 else "")))
		var here: bool = not r.has("near") or near[r.near]
		v.add_child(UiKit.label(Data.cost_text(r.cost) + ("" if here else "   (needs %s nearby)" % Data.STATIONS[r.near]), 16, UiKit.DIM))
		h.add_child(v)
		var b := UiKit.button("Craft", func(): p.craft(r))
		b.disabled = not here or not p.can_pay(r.cost)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
		rec_box.add_child(h)
	rec_box.add_child(UiKit.label("Walls, traps, turrets, chests and the rest\nare in build mode (B).", 16, UiKit.DIM))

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
	if Game.save_slot:
		v.add_child(UiKit.label("Saves by itself every minute\nand when you leave (slot %d)" % Game.save_slot, 16, UiKit.DIM))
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
	chest_panel.visible = false
	map.visible = false
	_mouse()

func panel_open() -> bool:
	return pause_panel.visible or craft_panel.visible or chest_panel.visible or gfx_panel != null and gfx_panel.visible

func close_panels() -> void:
	_hide_graphics()
	pause_panel.visible = false
	craft_panel.visible = false
	chest_panel.visible = false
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
		if craft_panel.visible or chest_panel.visible:
			close_panels()
		elif map.visible:
			map.visible = false
		else:
			_toggle_pause()
		get_viewport().set_input_as_handled()
	elif chest_panel.visible and (e.is_action("craft") or e.is_action("interact")):
		close_panels()
		get_viewport().set_input_as_handled()
	elif e.is_action("map") and not panel_open():
		_turn_map()
		Game.play("cloth", -10.0)
		get_viewport().set_input_as_handled()
	elif e.is_action("craft") and not pause_panel.visible and not (gfx_panel and gfx_panel.visible) and world.me.alive():
		craft_panel.visible = not craft_panel.visible
		map.visible = false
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
	if chest_panel.visible:
		_fill_chest()
	if map.visible:
		map.queue_redraw()
	compass.queue_redraw()
	if p.seat == 0 and not panel_open():
		prompt_l.text = "" if _drive_t > 8.0 else "W S drive    A D steer    Space brake\nF lights    Click horn    E get out"
		_drive_t += delta
	elif p.seat < 0:
		_drive_t = 0.0
	banner_t.get_parent().visible = not map.visible
	bed_dark.modulate.a = move_toward(bed_dark.modulate.a, (0.96 if world.fast else 0.72) if p.sleeping else 0.0, delta * 0.9)
	bed_dark.visible = bed_dark.modulate.a > 0.01
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.1
	_arrive()
	if p.seat == 0:
		world.progress("ride")
	var mins := int(world.clock * 60)
	clock_l.text = "Day %d   %02d:%02d" % [world.day, mins / 60, mins % 60]
	var night := Data.is_night(world.clock)
	sub_l.text = ("Horde night" if Data.is_horde_night(world.day if world.clock > 12 else world.day) else "Night") if night else ("Horde tonight at 20:00" if Data.is_horde_night(world.day) else "Quiet night ahead")
	bars.hp.max_value = p.max_hp()
	bars.hp.value = p.hp
	level_l.text = "Level %d%s" % [p.level + 1, "   Tab: skill point to spend" if p.points else ""]
	bars.stamina.value = p.stamina
	bars.hunger.value = p.hunger
	bars.thirst.value = p.thirst
	bars.warm.value = p.warm
	bed_l.text = "Sleeping   %02d:%02d" % [mins / 60, mins % 60] if world.fast else "In bed. Waiting for the others to sleep\n(move to get up)"
	for c in ail_box.get_children():
		c.queue_free()
	for a in p.ailments():
		ail_box.add_child(UiKit.label(a[0], 18, a[1], true))
	if p.armour > 0.0:
		ail_box.add_child(UiKit.label("Vest %d%%" % ceili(p.armour), 18, UiKit.DIM, true))
	var w := p.stats()
	gun_l.text = Data.ITEMS[p.weapon].name + ("  worn out" if p.condition() < 30.0 else "") + ("  reloading" if p.reload_t > 0.0 else "")
	ammo_l.text = "" if w.has("melee") else "%d / %d" % [p.mags[p.weapon], p.count(w.ammo)]
	ammo_l.visible = not w.has("melee")
	quick_l.text = "Wood %d   Scrap %d   Cloth %d   Electronics %d\n5 Bandage %d   6 Food %d   7 Water %d" % [p.count("wood"), p.count("scrap"), p.count("cloth"), p.count("parts"), p.count("bandage"), p.count("food") + p.count("stew") + p.count("veg") + p.count("grilled_fish") + p.count("berries") + p.count("soup") + p.count("jam") + p.count("damper"), p.count("water") + p.count("tea")]
	if p.count("molotov") > 0:
		quick_l.text += "   Q Fire bottle %d" % p.count("molotov")
	if p.count("bomb") > 0:
		quick_l.text += "   C Bomb %d" % p.count("bomb")
	if w.has("dig"):
		quick_l.text = "Dirt %d   Clay %d   Stone %d\nCoal %d   Iron ore %d   Gold %d" % [p.count("dirt"), p.count("clay"), p.count("stone"), p.count("coal"), p.count("iron_ore"), p.count("gold")]
	if p.seat == 0:
		var v := p.vehicle()
		gun_l.text = v.spec.name
		ammo_l.text = "%d km/h" % int(absf(v.speed) * 3.6)
		ammo_l.visible = true
		quick_l.text = "Hold Shift to pedal hard   Click to ring the bell" if v.kind == "pushbike" else "Fuel %d%%%s" % [ceili(v.fuel), "   Out of fuel! Hop out and pour a can in" if v.fuel <= 0.0 else ""]
	build_bar.visible = p.build_mode
	if p.build_mode:
		var k: String = Data.PIECE_ORDER[p.build_i]
		var tab := p.tab_of()
		if tab != _tab:
			_tab = tab
			for c in build_row.get_children():
				c.free()
			for id in Data.TAB_PIECES[tab]:
				build_row.add_child(UiKit.label(String(Data.PIECES[id].name).split(" (")[0].split(" /")[0], 17))
			for i in tab_row.get_child_count():
				(tab_row.get_child(i) as Label).add_theme_color_override("font_color", UiKit.TEXT if i == tab else Color("7d7c72"))
		for i in build_row.get_child_count():
			(build_row.get_child(i) as Label).add_theme_color_override("font_color", UiKit.ACCENT if Data.TAB_PIECES[tab][i] == k else UiKit.DIM)
		var why: String = p.ghost_spec.get("why", "")
		build_l.text = "%s: %s     %s" % [Data.PIECES[k].name, Data.cost_text(Data.PIECES[k].cost), why if why != "" else "Click to place, R to turn, T for the next tab"]
	var ids := world.players.keys().filter(func(i): return i != p.peer)
	while mates_box.get_child_count() < ids.size():
		mates_box.add_child(UiKit.label("", 18, UiKit.TEXT, true))
	for i in mates_box.get_child_count():
		var l := mates_box.get_child(i) as Label
		l.visible = i < ids.size()
		if l.visible:
			var m: Player = world.players[ids[i]]
			l.text = "%s   %s" % [m.pname, "DOWN" if m.downed else ("respawning" if m.dead else "%d hp" % ceili(m.hp))]
