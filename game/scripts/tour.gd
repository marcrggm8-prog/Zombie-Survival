class_name Tour
extends Node
## "Test my PC": two minutes through everything the game has, in one go.
## It times every frame on the way, then says which graphics setting suits this PC.

signal done

const TITLES := ["Morning in town", "Houses and yards", "The farm dam", "The helicopter crash", "Main street, late light", "Things that blow up", "A storm rolls in", "The quarry", "Horde night", "Stars over the outback", "Flat out on the open road", "A mob in the scrub", "The next town over"]
const TEXT := [
	"Sunlight scattered through the air, clouds with depth, soft shadows and haze",
	"Nearly everything can be smashed: fences, furniture, walls and windows",
	"Water that mirrors the land, and hills of layered red rock",
	"A real-size wreck that comes apart piece by piece",
	"Light shafts, sun glare and long shadows",
	"Red drums and gas bottles set each other off",
	"Rain you can see coming, puddles, and drops on your eyes",
	"Ground you can dig into: layers of dirt, clay, stone and ore",
	"The hardest part for your PC: fires, lights and a crowd of them",
	"The real night sky, as seen from inland Australia",
	"The country builds itself ahead of you as you drive",
	"Kangaroos and emus, and the ranges behind them",
	"Every town on the map is put together when you get near it"]
## clock, rain, camera from, camera to, looking from, looking to, seconds
const SHOTS := [
	[8.4, 0.0, Vector3(6, 1.7, 5.5), Vector3(-9, 2.3, 4.6), Vector3(-30, 2.4, -6), Vector3(-44, 3.0, -4), 9.0],
	[9.3, 0.0, Vector3(-15, 1.7, 3.6), Vector3(-27, 1.9, 3.2), Vector3(-23, 2.0, 14), Vector3(-38, 2.0, 15), 9.0],
	[17.6, 0.0, Vector3(66, 1.9, 82), Vector3(74, 1.5, 90), Vector3(90, 2.0, 66), Vector3(92, 3.0, 62), 9.0],
	[10.0, 0.0, Vector3(108.6, 1.8, -119.5), Vector3(109.6, 1.6, -110.5), Vector3(116, 1.5, -116), Vector3(117, 1.5, -114), 9.0],
	[18.4, 0.0, Vector3(4, 1.7, 3.5), Vector3(-5, 1.8, 1.0), Vector3(20, 2.0, -13), Vector3(-40, 5.0, -2), 9.0],
	[17.9, 0.0, Vector3(66.0, 1.9, -3.2), Vector3(64.2, 1.8, -2.0), Vector3(60.7, 1.6, 6.2), Vector3(60.0, 2.0, 5.0), 8.0],
	[14.5, 1.0, Vector3(5, 1.7, 5.5), Vector3(-4, 1.7, 3.5), Vector3(-30, 3.5, -8), Vector3(-34, 4.5, -4), 11.0],
	[10.5, 0.0, Vector3(170, 2.2, -160), Vector3(176, -3.0, -174), Vector3(182, -4.0, -186), Vector3(184, -4.5, -196), 9.0],
	[21.5, 0.0, Vector3(3, 1.8, 3.4), Vector3(0.5, 2.0, 2.2), Vector3(-10, 1.3, -1), Vector3(-10, 1.3, 0.5), 14.0],
	[23.5, 0.0, Vector3(0, 1.7, 40), Vector3(1.5, 1.7, 41), Vector3(-5, 18, 75), Vector3(10, 34, 66), 8.0],
	# out in the country: these are measured from the ground, or from the middle of the town
	[9.0, 0.0, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 14.0],
	[8.0, 0.0, Vector3(-30, 1.6, 330), Vector3(-34, 1.5, 331.5), Vector3(-60, 2.2, 345), Vector3(-60, 2.4, 348), 9.0],
	[16.5, 0.0, Vector3(-22, 1.7, 1.5), Vector3(-10, 1.7, 0.5), Vector3(12, 3, -9), Vector3(20, 2.5, -6), 9.0],
]
const DRIVE := 10
const MOB := 11
const TOWN := 12
const SPEED := 17.0
const WARM_UP := 1.0              # seconds at the start of each scene that don't count

var world: World
var quick := 1.0                  # tests run it faster
var results := []                 # one per scene: [frames a second, slowest 1%]
var advice := ""                  # the preset we suggest
var _cam: Camera3D
var _at := -1
var _t := 0.0
var _times := PackedFloat32Array()
var _last := 0
var _cap: Label
var _sub: Label
var _bar: ColorRect
var _layer: CanvasLayer
var _did := false
var _road := PackedVector2Array()
var _car: Ute

func start(w: World) -> void:
	world = w
	w.set_meta("testing", true)
	w.wild.off = true
	w.hud.visible = false
	w.hud.process_mode = Node.PROCESS_MODE_DISABLED
	w.me.process_mode = Node.PROCESS_MODE_DISABLED
	w.me.invulnerable = 1e9
	w.me.view.visible = false
	w._dropped_on = w.day
	for i in Outskirts.HAUNTS.size() + Frontier.HAUNTS.size():
		w._visited[i] = true
	_cam = Camera3D.new()
	_cam.fov = 70.0
	_cam.near = 0.05
	_cam.far = 1900.0
	add_child(_cam)
	_cam.current = true
	_layer = CanvasLayer.new()
	_layer.layer = 20
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiKit.theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)
	_cap = UiKit.label("", 40, UiKit.ACCENT, true)
	_sub = UiKit.label("", 21, UiKit.TEXT, true)
	var hint := UiKit.label("Esc to stop", 17, UiKit.DIM, true)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.position = Vector2(64, -60)
	box.offset_left = 64
	box.offset_bottom = -52
	for l in [_cap, _sub, hint]:
		box.add_child(l)
	root.add_child(box)
	_bar = ColorRect.new()
	_bar.color = UiKit.ACCENT
	_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bar.offset_top = -5
	_bar.anchor_right = 0.0
	root.add_child(_bar)
	if Gfx.screen:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)      # let it run as fast as it can
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_next()

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		_finish(false)

func _next() -> void:
	if _at >= 0:
		_times.sort()
		var sum := 0.0
		for s in _times:
			sum += s
		var n := _times.size()
		var worst := maxi(1, n / 100)
		var slow := 0.0
		for i in worst:
			slow += _times[n - 1 - i] if n else 1.0
		results.append([n / maxf(sum, 0.0001), worst / maxf(slow, 0.0001)])
	_at += 1
	_t = 0.0
	_did = false
	_times.clear()
	if _at >= SHOTS.size():
		_finish(true)
		return
	_cap.text = TITLES[_at]
	_sub.text = TEXT[_at]
	world.weather.forced_rain = SHOTS[_at][1]
	world.weather.wet = SHOTS[_at][1]
	_hold()
	world.weather._slow = 99.0
	for id in world.zombies.keys():
		world.z_gone(id)
	if _at >= DRIVE:
		_go_out()
	match _at:
		0, 1, 4, 6:
			for i in 5:
				world.spawn_zombie(["walker", "walker", "runner", "walker", "screamer"][i], SHOTS[_at][3] + Vector3(-22 - i * 5.0, -1.7, [-3, 1, 4, -1, 2][i]), false)
		5:
			for i in 5:
				world.spawn_zombie("walker", Vector3(56.5 + i * 2.2, 0.1, [2.5, 8.0, 3.5, 1.0, 9.0][i]), false)
		8:
			world.hazard("fire", Vector3(-7, 0.03, 0.4), 2.7, 60.0, 0)
			world.hazard("fire", Vector3(-15, 0.03, -2.4), 2.4, 60.0, 0)
			world.hazard("goo", Vector3(-3.6, 0.03, 3.6), 1.3, 60.0, 0)
			var kinds := ["walker", "walker", "bloater", "runner", "riot", "walker", "spitter", "brute", "crawler", "screamer"]
			for i in 24:
				var q := Vector3(-13.0 - (i % 8) * 2.4, 0.1, -4.0 + (i / 8) * 3.6 + (i % 3) * 0.7)
				world.spawn_zombie(kinds[i % kinds.size()], q, true)

## Scenes away from Pinebrook: put the player there, and have the country ready.
func _go_out() -> void:
	match _at:
		DRIVE:
			# the sealed road that leaves town to the south
			var from := Vector2(0, Data.MAP_HALF)
			for r in Land.roads:
				if r.has("street") or not r.sealed:
					continue
				var pts: PackedVector2Array = r.pts
				if pts[0].distance_to(from) > 40.0:
					pts = pts.duplicate()
					pts.reverse()
				if pts[0].distance_to(from) <= 40.0:
					_road = pts
			_car = world.rides.filter(func(v): return v.kind == "fourby")[0]
			_car.fixed = true
	_place(0.0)
	world.outback.hurry()
	if _at == MOB:
		for i in 9:
			var way := Vector3(-0.894, 0, 0.447)
			var q := Vector3(-30, 0, 330) + way * (12.0 + (i % 3) * 3.0 + (i / 3) * 1.3) + way.cross(Vector3.UP) * ((i / 3) * 4.0 - 4.5 + (i % 3) * 1.4)
			q.y = Land.height(q.x, q.z) + 0.1
			world.wild.add("emu" if i in [4, 7] else "roo", q).calm = 60.0
	_last = 0

## So far along the road, in metres.
func _along(d: float) -> Vector3:
	for i in _road.size() - 1:
		var step := _road[i].distance_to(_road[i + 1])
		if d <= step:
			var q := _road[i].lerp(_road[i + 1], d / maxf(step, 0.01))
			return Vector3(q.x, 0, q.y)
		d -= step
	return Vector3(_road[-1].x, 0, _road[-1].y) if _road else Vector3(0, 0, 400)

func _place(k: float) -> void:
	var s: Array = SHOTS[_at]
	var bob := Vector3(0, sin(_t * 0.9) * 0.02, 0)
	if _at == DRIVE:
		var d: float = k * (s[6] - 1.0) * SPEED + 12.0
		var car := _along(d)
		var on := _along(d + 3.0) - car
		_car.place(car + Vector3(0, 0.05, 0), atan2(-on.x, -on.z))
		_car.speed = SPEED
		_cam.position = _along(d - 8.0) + Vector3(1.1, 2.5, 0) + bob
		_cam.look_at(_along(d + 14.0) + Vector3(0, 1.0, 0))
	else:
		var add := Vector3.ZERO
		if _at == TOWN:
			add = Vector3(Land.towns[3].at.x, 0, Land.towns[3].at.y)
		_cam.position = (s[2] as Vector3).lerp(s[3], k) + add + bob
		_cam.position.y += Land.height(_cam.position.x, _cam.position.z)
		_cam.look_at((s[4] as Vector3).lerp(s[5], k) + add)
	world.me.global_position = Vector3(_cam.position.x, 0.1 + Land.height(_cam.position.x, _cam.position.z), _cam.position.z)

## Keep the clock still, and everything that comes by itself away.
func _hold() -> void:
	var c: float = SHOTS[_at][0]
	world.clock = c
	world._was_night = Data.is_night(c)
	world._horde_left = 0
	world._spawn_t = 9999.0
	world.me.hp = 100.0

func _process(delta: float) -> void:
	if _at < 0 or _at >= SHOTS.size():
		return
	var now := Time.get_ticks_usec()
	var s: Array = SHOTS[_at]
	var long: float = s[6] * quick
	if _t > WARM_UP * quick and _last:
		_times.append((now - _last) * 1e-6)
	_last = now
	_t += minf(delta, 0.1)
	_hold()
	var k := clampf(_t / long, 0.0, 1.0)
	k = lerpf(k, smoothstep(0.0, 1.0, k), 0.6)
	_place(k if _at != DRIVE else clampf(_t / long, 0.0, 1.0))
	RenderingServer.global_shader_parameter_set("gfx_player", world.me.global_position)
	_cap.modulate.a = smoothstep(0.0, 0.6, _t) * smoothstep(long, long - 0.6, _t)
	_sub.modulate.a = _cap.modulate.a
	_bar.anchor_right = (_at + k) / SHOTS.size()
	if not _did and _t > long * (0.18 if _at != MOB else 0.6):
		_did = true
		_act()
	if _t >= long:
		_next()

func _act() -> void:
	match _at:
		MOB:
			for b in world.wild.beasts.values():
				b.scare(_cam.position, 7.0)
		1:
			for p in world.town.props:
				if p.kind in ["pickets", "bin", "letterbox"] and p.middle().distance_to(_cam.position) < 13.0:
					world.damage_prop(p.id, 999.0, p.middle() - _cam.global_basis.z * -0.6)
		3:
			for p in world.town.props:
				if p.kind in ["heli_door", "heli_blade", "heli_tank"]:
					world.damage_prop(p.id, 60.0, p.middle())
		5:
			for p in world.town.props:
				if p.kind == "fuel_drum" and p.middle().distance_to(Vector3(60.7, 0.6, 6.2)) < 5.0:
					world.damage_prop(p.id, 999.0, p.middle(), 1)
					break

func average() -> float:
	var sum := 0.0
	for r in results:
		sum += r[0]
	return sum / maxf(results.size(), 1)

func hardest() -> Array:
	var low := [0, 1e9]
	for i in results.size():
		if results[i][0] < low[1]:
			low = [i, results[i][0]]
	return low

## 60 in the hardest scene feels smooth. With plenty to spare, go up a step.
static func suggest(preset: String, slowest: float) -> String:
	var order := ["low", "medium", "high", "ultra"]
	var at := order.find(preset)
	if at < 0:
		at = 2 if slowest >= 50.0 else 3      # a mix of switches: start from High, or step down to it
	if slowest >= 120.0:
		at += 1
	elif slowest < 24.0:
		at -= 2
	elif slowest < 50.0:
		at -= 1
	return order[clampi(at, 0, 3)]

func report() -> String:
	var size := get_viewport().get_visible_rect().size
	if Gfx.screen:
		size = Vector2(DisplayServer.window_get_size())
	var out := "Zombie Survival %s speed test\n" % ProjectSettings.get_setting("application/config/version")
	out += "%s, %s, %d x %d, %s graphics, render size %d%%\n" % [RenderingServer.get_video_adapter_name(), OS.get_processor_name(), size.x, size.y, Gfx.preset().capitalize() if Gfx.preset() else "Own", roundi(Gfx.v.scale * 100.0)]
	for i in results.size():
		out += "%s: %d frames a second (slowest moments %d)\n" % [TITLES[i], roundi(results[i][0]), roundi(results[i][1])]
	out += "Average %d, hardest scene %d. Suggested: %s\n" % [roundi(average()), roundi(hardest()[1]), advice.capitalize()]
	return out

func _finish(whole: bool) -> void:
	_at = SHOTS.size()
	if whole:
		advice = suggest(Gfx.preset(), hardest()[1])
		var f := FileAccess.open("user://speed_test.txt", FileAccess.WRITE)
		if f:
			f.store_string(report())
	else:
		results.clear()
	Gfx.apply()               # V-sync back to how it was
	done.emit()
