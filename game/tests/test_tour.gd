extends Node
## Runs the "Test my PC" tour at high speed and checks that it ends with an answer.
## godot --headless --fixed-fps 60 --path game res://tests/test_tour.tscn
## With a window and an output folder after --, it saves a picture of every scene.

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var bad := 0
	var ok := func(c: bool, what: String) -> int:
		print("PASS  " if c else "FAIL  ", what)
		return 0 if c else 1
	bad += ok.call(Tour.suggest("high", 90.0) == "high" and Tour.suggest("high", 200.0) == "ultra" and Tour.suggest("high", 40.0) == "medium" and Tour.suggest("high", 15.0) == "low" and Tour.suggest("ultra", 300.0) == "ultra" and Tour.suggest("low", 5.0) == "low", "the advice makes sense")
	bad += ok.call(Tour.SHOTS.size() == Tour.TITLES.size() and Tour.TEXT.size() == Tour.TITLES.size(), "every scene has a name")
	if a and OS.has_environment("GFX"):
		Gfx.v = Gfx.PRESETS[OS.get_environment("GFX")].duplicate()
		Gfx.apply()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	for i in 3:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = a.is_empty()
	main._test_page()
	await main._run_test(0.3 if a.is_empty() else 1.0)
	var t: Tour = main.tour
	bad += ok.call(t != null and main.world != null and Game.save_slot == 0, "the tour is running, and nothing will be saved")
	var seen := -1
	while is_instance_valid(t) and main.tour == t:
		if a and t._at < Tour.SHOTS.size():
			# draw only the frames around each picture
			var k: float = t._t / Tour.SHOTS[t._at][6]
			if a.size() > 1 and not str(t._at) in a.slice(1):
				t._t = 99.0
			elif k < 0.16 and seen != t._at and not t._at in [1, 5]:
				t._t = Tour.SHOTS[t._at][6] * 0.44       # no need to wait for it
			RenderingServer.render_loop_enabled = k > (0.235 if t._at == 5 else 0.49) and seen != t._at
			if k > (0.245 if t._at == 5 else 0.5) and seen != t._at:
				seen = t._at
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/tour_%d.png" % [a[0], t._at])
				print("saved ", t._at, " at ", Time.get_ticks_msec() / 1000)
				RenderingServer.render_loop_enabled = false
				t._t = 99.0
		await get_tree().process_frame
	bad += ok.call(main.world == null and main.page != null, "back in the menu with the results")
	var texts := main.find_children("*", "Label", true, false).map(func(l): return l.text)
	bad += ok.call("How your PC did" in texts and Tour.TITLES[7] in texts, "results are on the page")
	bad += ok.call(FileAccess.file_exists("user://speed_test.txt"), "and written to a file")
	print(FileAccess.get_file_as_string("user://speed_test.txt"))
	if a:
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a[0] + "/tour_end.png")
	print("RESULT: %s (%d failed)" % ["OK" if bad == 0 else "BROKEN", bad])
	get_tree().quit(bad)
