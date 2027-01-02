class_name UiKit
## Shared look for menus and the in-game display.

const ACCENT := Color("e08a3c")
const TEXT := Color("ece7da")
const DIM := Color("c4c2b4")
const PANEL := Color(0.07, 0.085, 0.08, 0.93)

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 20
	for c in ["Label", "Button", "CheckBox", "CheckButton", "OptionButton", "LineEdit"]:
		t.set_color("font_color", c, TEXT)
	for s in [["normal", Color("28302d")], ["hover", Color("3a4541")], ["pressed", Color("8a5426")], ["disabled", Color("1b201e")], ["focus", Color(0, 0, 0, 0)]]:
		var b := box(s[1], 6, 10)
		if s[0] == "focus":
			b.draw_center = false
			b.set_border_width_all(2)
			b.border_color = ACCENT
		t.set_stylebox(s[0], "Button", b)
	t.set_stylebox("hover_pressed", "Button", box(Color("9b6230"), 6, 10))
	t.set_color("font_disabled_color", "Button", Color("6c6f68"))
	t.set_stylebox("normal", "LineEdit", box(Color("151a18"), 6, 10))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 10, 24))
	return t

static func box(col: Color, radius := 6, pad := 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = col
	b.set_corner_radius_all(radius)
	b.set_content_margin_all(pad)
	return b

static func label(text: String, size := 20, col := TEXT, outline := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if outline:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("shadow_outline_size", 5)
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func button(text: String, cb: Callable, big := false) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(func(): Game.play("click", -8.0))
	b.pressed.connect(cb)
	if big:
		b.custom_minimum_size = Vector2(340, 56)
		b.add_theme_font_size_override("font_size", 24)
	return b

## A row of buttons where one is picked. choices: [[value, text], ...]
static func choice(choices: Array, current: String, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var g := ButtonGroup.new()
	for c in choices:
		var b := Button.new()
		b.text = c[1]
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = c[0] == current
		b.custom_minimum_size = Vector2(200, 46)
		b.pressed.connect(func():
			Game.play("click", -8.0)
			cb.call(c[0]))
		h.add_child(b)
	return h

static func slider(text: String, lo: float, hi: float, val: float, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := label(text)
	l.custom_minimum_size.x = 190
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = (hi - lo) / 40.0
	s.value = val
	s.custom_minimum_size = Vector2(240, 30)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(cb)
	h.add_child(s)
	return h

static func tick(text: String, val: bool, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = val
	c.toggled.connect(cb)
	return c

static func settings_box() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.add_child(slider("Mouse speed", 0.05, 0.8, Game.mouse_sens, func(x): Game.mouse_sens = x; Game.save_settings()))
	v.add_child(slider("Volume", 0.0, 1.0, Game.volume, func(x): Game.volume = x; Game.apply_settings(); Game.save_settings()))
	v.add_child(tick("Full screen", Game.fullscreen, func(x): Game.fullscreen = x; Game.apply_settings(); Game.save_settings()))
	v.add_child(tick("Show blood (light)", Game.show_blood, func(x): Game.show_blood = x; Game.save_settings()))
	return v

## Every graphics option. `tall` is how much room the list may take.
static func graphics_box(tall := 380.0) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_fill_graphics(v, tall, 0)
	return v

static func _fill_graphics(v: VBoxContainer, tall: float, scroll_to: int) -> void:
	for c in v.get_children():
		v.remove_child(c)
		c.queue_free()
	var redo := func(): _fill_graphics.call_deferred(v, tall, v.get_node("list").scroll_vertical)
	var row := choice(Gfx.PRESET_NAMES, Gfx.preset(), func(p):
		Gfx.use_preset(p)
		redo.call())
	for b in row.get_children():
		b.custom_minimum_size = Vector2(130, 44)
	v.add_child(row)
	v.add_child(label("Start with a preset. If it runs slowly, step down one, or lower Render size.", 17, DIM))
	v.add_child(slider("Motion blur", 0.0, 1.0, Gfx.motion_blur, func(x): Gfx.motion_blur = x; Gfx.save()))
	v.add_child(slider("Render size", 0.5, 1.0, Gfx.v.scale, func(x): Gfx.put("scale", x)))
	var ticks := HBoxContainer.new()
	ticks.add_theme_constant_override("separation", 30)
	ticks.add_child(tick("Show frame rate", Gfx.show_fps, func(x): Gfx.show_fps = x; Gfx.save()))
	ticks.add_child(tick("Match screen refresh (V-sync)", Gfx.vsync, func(x): Gfx.vsync = x; Gfx.apply(); Gfx.save()))
	v.add_child(ticks)
	var s := ScrollContainer.new()
	s.name = "list"
	s.custom_minimum_size = Vector2(620, tall)
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(s)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 5)
	s.add_child(list)
	for o in Gfx.OPTIONS:
		if o[0] == "":
			list.add_child(label(o[1], 19, ACCENT))
			continue
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 5)
		var l := label(o[1], 18)
		l.custom_minimum_size.x = 220
		h.add_child(l)
		var group := ButtonGroup.new()
		for i in o[2].size():
			var b := Button.new()
			b.text = o[2][i]
			b.toggle_mode = true
			b.button_group = group
			b.button_pressed = Gfx.v[o[0]] == i
			b.custom_minimum_size = Vector2(88, 34)
			b.add_theme_font_size_override("font_size", 16)
			for st in ["normal", "hover", "pressed", "hover_pressed"]:
				b.add_theme_stylebox_override(st, box({"normal": Color("28302d"), "hover": Color("3a4541"), "pressed": Color("8a5426"), "hover_pressed": Color("9b6230")}[st], 5, 5))
			b.pressed.connect(func():
				Game.play("click", -8.0)
				Gfx.put(o[0], i)
				redo.call())
			h.add_child(b)
		list.add_child(h)
	if scroll_to > 0:
		(func(): if is_instance_valid(s): s.scroll_vertical = scroll_to).call_deferred()

const HELP := [
	["W A S D", "Move"], ["Mouse", "Look"], ["Shift / Ctrl / Space", "Sprint / crouch (harder to spot) / jump"],
	["Left / right click", "Attack or shoot / aim"], ["1 2 3 4 or wheel", "Hand weapons / pistol or nail gun / shotgun or rifle / Zapper or crossbow"], ["8", "Shovel or pickaxe. Click digs, right click piles up, T changes the shape"], ["R", "Reload"],
	["E", "Use. Hold it to search or to help a friend up"], ["5  6  7", "Bandage (stops bleeding), eat, drink"], ["Q / C", "Throw a fire bottle / a ticking bomb"], ["Tab", "Bag, crafting and skills"], ["M", "Map"],
	["B", "Build mode. Wheel picks a piece, T the next tab, R turns it, click places it"], ["G / X in build mode", "Repair or upgrade (metal, then concrete) / take apart"],
	["F", "Torch, or the lights of the ute"], ["In the ute", "W A S D drive, Space brakes, click for the horn, E gets out"], ["Esc", "Menu"],
]

static func help_grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 6)
	for r in HELP:
		g.add_child(label(r[0], 19, ACCENT))
		g.add_child(label(r[1], 19))
	return g
