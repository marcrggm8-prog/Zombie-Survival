extends Node
## Presses real keys and moves the mouse, from the main menu into a game.
## Needs a window (or xvfb-run): godot --path game res://tests/test_input.tscn

var fails := 0
var main: Node

func ok(cond: bool, what: String) -> void:
	print("%s  %s" % ["PASS" if cond else "FAIL", what])
	if not cond:
		fails += 1

func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func tap(code: Key) -> void:
	key(code, true)
	await wait(0.15)
	key(code, false)
	await wait(0.15)

func click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
		await wait(0.15)

func find_button(n: Node, text: String) -> Button:
	if n is Button and n.text == text and n.is_visible_in_tree():
		return n
	for c in n.get_children():
		var b := find_button(c, text)
		if b:
			return b
	return null

func press(text: String) -> void:
	var b := find_button(main, text)
	ok(b != null, "button there: " + text)
	if b:
		await click(get_viewport().get_final_transform() * b.get_global_transform_with_canvas() * (b.size / 2))
		await wait(0.2)

func _ready() -> void:
	# only the controls are under test, so skip drawing the 3D view
	get_viewport().disable_3d = true
	main = load("res://scenes/main.tscn").instantiate()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await wait(1.0)
	var kept := [Gfx.v.duplicate(), Gfx.motion_blur]
	await press("Graphics")
	await press("Low")
	ok(Gfx.preset() == "low", "graphics preset picked with the mouse")
	await press("Flat")
	ok(Gfx.v.clouds == 1, "one effect can be switched")
	await press("Back")
	await press("Play solo")
	await press("Lose items")
	ok(Game.options.death == "lose", "death option picked with the mouse")
	await press("Normal")
	await press("Start")
	for i in 60:
		await wait(0.2)
		if main.world and main.world.me:
			break
	var w: World = main.world
	if w == null:
		print("RESULT: FAILED")
		get_tree().quit(1)
		return
	w.set_meta("testing", true)
	w.me.invulnerable = 9999.0
	ok(w.options.death == "lose" and w.options.needs == "normal", "options reach the game")
	await wait(1.0)
	ok(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "mouse is captured")
	var yaw := w.me.look.x
	for i in 5:
		var m := InputEventMouseMotion.new()
		m.relative = Vector2(40, 10)
		m.position = Vector2(get_viewport().size) / 2
		Input.parse_input_event(m)
		await wait(0.05)
	ok(absf(angle_difference(yaw, w.me.look.x)) > 0.2, "mouse turns the view")
	var p0 := w.me.global_position
	key(KEY_W, true)
	await wait(1.0)
	key(KEY_W, false)
	ok(w.me.global_position.distance_to(p0) > 1.5, "W walks forward")
	await tap(KEY_1)
	ok(w.me.weapon == "hatchet", "1 picks the hatchet")
	await tap(KEY_2)
	var ammo: int = w.me.mags.pistol
	await click(Vector2(400, 300))
	ok(w.me.mags.pistol < ammo, "left click fires the pistol")
	await tap(KEY_R)
	await wait(2.0)
	ok(w.me.mags.pistol == 12, "R reloads")
	await tap(KEY_TAB)
	ok(w.hud.craft_panel.visible and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Tab opens crafting")
	w.me.items.cloth = 4
	await wait(0.4)
	var n := w.me.count("bandage")
	await press("Craft")
	ok(w.me.count("bandage") == n + 1, "Craft button works")
	await tap(KEY_TAB)
	ok(not w.hud.craft_panel.visible, "Tab closes crafting")
	await tap(KEY_B)
	ok(w.me.build_mode, "B enters build mode")
	w.me.global_position = Vector3(18, 0.1, 30)
	w.me.look = Vector2(0, -0.35)
	w.me.items.wood = 20
	await wait(0.4)
	await click(Vector2(400, 300))
	ok(w.pieces.size() == 1 and w.me.count("wood") == 17, "click places a wall and spends 3 wood")
	await tap(KEY_B)
	await tap(KEY_ESCAPE)
	ok(get_tree().paused and w.hud.pause_panel.visible, "Esc pauses a solo game")
	await press("Graphics")
	ok(get_tree().paused and w.hud.gfx_panel.visible, "graphics page opens during a game")
	await press("High")
	ok(Gfx.preset() == "high", "preset changes during a game")
	await press("Back")
	Gfx.v = kept[0]
	Gfx.motion_blur = kept[1]
	Gfx.apply()
	Gfx.save()
	await press("Keep playing")
	ok(not get_tree().paused, "game carries on")
	await tap(KEY_ESCAPE)
	await press("Leave to main menu")
	await wait(1.0)
	ok(main.world == null and find_button(main, "Play solo") != null, "back at the main menu")
	print("RESULT: %s" % ["OK" if fails == 0 else "FAILED"])
	get_tree().quit(1 if fails else 0)
