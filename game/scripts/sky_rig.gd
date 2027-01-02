class_name SkyRig
extends Node3D
## Sun, moon, stars, clouds, rain, haze and the final picture settings.
## Everything follows the game clock, so every player sees the same weather
## without anything being sent between PCs.

const LATITUDE := -33.0            # inland Australia: the Southern Cross is up, the sun is in the north
const SUN_TILT := -23.4            # late December
const SUN_RA := 270.0
const NOON := 13.0
const WIND := Vector2(0.86, -0.51) # blowing towards the north-east
const CLOUD_SPEED := 16.0          # m/s
const CELL_EVERY := 95.0           # seconds between rain clouds
var gloom := 0.0                  # 1 when you are under the ground and daylight can't reach
const RAIN_BASE := 1050.0

var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var plain_sky: ProceduralSkyMaterial
var sky := Sky.new()
var fill_rain: GPUParticles3D
var splash: GPUParticles3D
var roof: GPUParticlesCollisionHeightField3D
var blur: CompositorEffect
var rain_sound: AudioStreamPlayer
var day := 1
var clock := 8.0
var rain := 0.0                    # 0 to 1, how hard it is raining on the viewer
var wet := 0.0
var under_roof := false
var sun_dir := Vector3.UP
var moon_dir := Vector3.DOWN
var viewer := Vector3.ZERO
var backdrop := false
var forced_rain := -1.0            # tests and screenshots can ask for rain
var _slow := 99.0
var _flash := 0.0
var _flash_slot := -1
var _time := 0.0
var _luts := []
var _film: ColorRect

# === weather and sky positions: same answer on every PC ===================

## Real seconds since the start of day 0.
static func seconds(p_day: int, p_clock: float) -> float:
	var night: float = (24.0 - Data.DUSK + Data.DAWN) / Data.HOUR_NIGHT
	var light: float = (Data.DUSK - Data.DAWN) / Data.HOUR_DAY
	var s := 0.0
	if p_clock < Data.DAWN:
		s = p_clock / Data.HOUR_NIGHT
	elif p_clock < Data.DUSK:
		s = Data.DAWN / Data.HOUR_NIGHT + (p_clock - Data.DAWN) / Data.HOUR_DAY
	else:
		s = Data.DAWN / Data.HOUR_NIGHT + light + (p_clock - Data.DUSK) / Data.HOUR_NIGHT
	return p_day * (night + light) + s

static func _rand(k: int, salt: int) -> float:
	return fposmod(sin(k * 127.1 + salt * 311.7) * 43758.5453, 1.0)

## Rain clouds near enough to matter: [x, z, size in metres, strength]
static func cells(secs: float) -> Array:
	var out := []
	var side := Vector2(-WIND.y, WIND.x)
	var first := ceili((secs - 6500.0 / CLOUD_SPEED) / CELL_EVERY)
	var last := floori((secs + 6500.0 / CLOUD_SPEED) / CELL_EVERY)
	for k in range(first, last + 1):
		var along := (secs - k * CELL_EVERY) * CLOUD_SPEED
		# every fifth one passes right over the town
		var off := (_rand(k, 1) - 0.5) * 300.0
		if posmod(k, 5) != 3:
			off = (1300.0 + 3200.0 * _rand(k, 1)) * (1.0 if _rand(k, 2) < 0.5 else -1.0)
		var strength := (0.65 + 0.35 * _rand(k, 4)) * smoothstep(6500.0, 5000.0, absf(along))
		var p := WIND * along + side * off
		if strength > 0.02:
			out.append([p.x, p.y, 420.0 + 380.0 * _rand(k, 3), strength])
	out.sort_custom(func(a, b): return a[0] * a[0] + a[1] * a[1] < b[0] * b[0] + b[1] * b[1])
	return out.slice(0, 6)

## How hard it rains at a spot, 0 to 1.
static func rain_at(secs: float, pos: Vector3) -> float:
	var best := 0.0
	for c in cells(secs):
		var d := Vector2(c[0] - pos.x, c[1] - pos.z).length() / float(c[2])
		best = maxf(best, c[3] * smoothstep(1.0, 0.45, d))
	return best

## Zenith, east and north, in star-map directions.
static func _frame(p_clock: float) -> Array:
	var lst := deg_to_rad(SUN_RA + (p_clock - NOON) * 15.0)
	var la := deg_to_rad(LATITUDE)
	return [Vector3(cos(la) * cos(lst), cos(la) * sin(lst), sin(la)), Vector3(-sin(lst), cos(lst), 0), Vector3(-sin(la) * cos(lst), -sin(la) * sin(lst), cos(la))]

## Where something at this right ascension and declination stands in our sky.
static func in_sky(ra: float, dec: float, p_clock: float) -> Vector3:
	var a := deg_to_rad(ra)
	var d := deg_to_rad(dec)
	var e := Vector3(cos(d) * cos(a), cos(d) * sin(a), sin(d))
	var f := _frame(p_clock)
	return Vector3(e.dot(f[1]), e.dot(f[0]), -e.dot(f[2])).normalized()

static func star_basis(p_clock: float) -> Basis:
	var f := _frame(p_clock)
	return Basis(f[1], f[0], -f[2])

## Colour left in sunlight after crossing the air, matching the sky shader.
static func sunlight(up: float) -> Color:
	var cosz := maxf(up, 0.0)
	var path := func(h: float) -> float:
		var c := sqrt(1.5708 * 6360.0 / h)
		return h * c / (c * cosz + 1.0)
	var r: float = path.call(8.0)
	var m: float = path.call(1.2) * 4.4e-3 * 1.1
	var o: float = path.call(11.0) * 0.9
	return Color(exp(-5.8e-3 * r - m - 0.65e-3 * o), exp(-13.56e-3 * r - m - 1.88e-3 * o), exp(-33.1e-3 * r - m - 0.085e-3 * o))

# === setting up ===========================================================

func _ready() -> void:
	sun = DirectionalLight3D.new()
	sun.directional_shadow_max_distance = 85.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	plain_sky = ProceduralSkyMaterial.new()
	plain_sky.sky_curve = 0.12
	plain_sky.ground_curve = 0.05
	plain_sky.sun_angle_max = 12.0
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = preload("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("cloud_noise", preload("res://art/cloud_noise.png"))
	sky_mat.set_shader_parameter("noise_tex", preload("res://art/noise.png"))
	sky_mat.set_shader_parameter("stars_tex", preload("res://art/stars.png"))
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.2
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	env.glow_intensity = 0.55
	env.glow_strength = 1.0
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.15
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.volumetric_fog_albedo = Color(0.95, 0.95, 0.95)
	env.volumetric_fog_anisotropy = 0.65
	env.volumetric_fog_length = 70.0
	env.volumetric_fog_detail_spread = 1.8
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_ambient_inject = 0.35
	var we := WorldEnvironment.new()
	we.environment = env
	if Gfx.screen and RenderingServer.get_rendering_device():
		var comp := Compositor.new()
		blur = MotionBlur.new()
		comp.compositor_effects = [blur]
		we.compositor = comp
	add_child(we)
	if not backdrop:
		_make_rain()
		rain_sound = AudioStreamPlayer.new()
		var st := (Game.stream("rain") as AudioStreamWAV).duplicate() as AudioStreamWAV
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_end = int(st.get_length() * st.mix_rate)
		rain_sound.stream = st
		rain_sound.volume_db = -80.0
		add_child(rain_sound)
		rain_sound.play()
	_make_film()
	if not backdrop:
		_make_lens()
		_make_glare()
	Gfx.changed.connect(_apply)
	_apply()

func _make_rain() -> void:
	fill_rain = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(17, 1.5, 17)
	pm.direction = Vector3(WIND.x * 0.16, -1, WIND.y * 0.16)
	pm.spread = 1.5
	pm.initial_velocity_min = 13.0
	pm.initial_velocity_max = 16.0
	pm.gravity = Vector3.ZERO
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	pm.sub_emitter_mode = ParticleProcessMaterial.SUB_EMITTER_AT_COLLISION
	pm.sub_emitter_amount_at_collision = 1
	pm.scale_min = 0.7
	pm.scale_max = 1.3
	fill_rain.process_material = pm
	fill_rain.lifetime = 1.15
	fill_rain.preprocess = 1.0
	fill_rain.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	fill_rain.collision_base_size = 0.02
	fill_rain.visibility_aabb = AABB(Vector3(-24, -20, -24), Vector3(48, 24, 48))
	fill_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2(0.011, 0.5)
	q.material = _drop_material(0.34)
	fill_rain.draw_pass_1 = q
	fill_rain.emitting = false
	splash = GPUParticles3D.new()
	var sm := ParticleProcessMaterial.new()
	sm.direction = Vector3.UP
	sm.spread = 50.0
	sm.initial_velocity_min = 0.6
	sm.initial_velocity_max = 1.5
	sm.gravity = Vector3(0, -9, 0)
	sm.scale_min = 0.5
	splash.process_material = sm
	splash.lifetime = 0.22
	splash.emitting = false
	splash.visibility_aabb = fill_rain.visibility_aabb
	splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sq := QuadMesh.new()
	sq.size = Vector2(0.026, 0.026)
	var smat := _drop_material(0.5)
	smat.set_shader_parameter("face_camera", true)
	sq.material = smat
	splash.draw_pass_1 = sq
	add_child(splash)
	add_child(fill_rain)
	fill_rain.sub_emitter = fill_rain.get_path_to(splash)
	# looks down from above so rain stops at roofs and stays out of houses
	roof = GPUParticlesCollisionHeightField3D.new()
	roof.size = Vector3(40, 24, 40)
	roof.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_512
	roof.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	roof.heightfield_mask = 1
	roof.visible = false
	add_child(roof)

func _drop_material(alpha: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/rain.gdshader")
	m.set_shader_parameter("alpha", alpha)
	return m

## Darker corners and a little grain, drawn over the world and under the menus.
func _make_film() -> void:
	var cl := CanvasLayer.new()
	cl.layer = -1
	_film = ColorRect.new()
	_film.set_anchors_preset(Control.PRESET_FULL_RECT)
	_film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/film.gdshader")
	_film.material = m
	cl.add_child(_film)
	add_child(cl)

var _lens: ColorRect
var _drops := 0.0
func _make_lens() -> void:
	var cl := CanvasLayer.new()
	cl.layer = -2
	_lens = ColorRect.new()
	_lens.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/lens.gdshader")
	_lens.material = m
	_lens.visible = false
	cl.add_child(_lens)
	add_child(cl)

var _glare: ColorRect
func _make_glare() -> void:
	var cl := CanvasLayer.new()
	cl.layer = -3
	_glare = ColorRect.new()
	_glare.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glare.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/glare.gdshader")
	_glare.material = m
	_glare.visible = false
	cl.add_child(_glare)
	add_child(cl)

func _sun_glare(cam: Camera3D) -> void:
	var far := cam.global_position + sun_dir * 400.0
	_glare.visible = Gfx.v.glare == 1 and sun_dir.y > 0.01 and -cam.global_basis.z.dot(sun_dir) > 0.35
	if not _glare.visible:
		return
	var s := cam.get_viewport().get_visible_rect().size
	var m := _glare.material as ShaderMaterial
	m.set_shader_parameter("sun", cam.unproject_position(far) / s)
	m.set_shader_parameter("aspect", s.x / maxf(s.y, 1.0))
	var c := sunlight(sun_dir.y)
	m.set_shader_parameter("tint", Vector3(c.r, c.g, c.b) / maxf(c.r, 0.01))
	m.set_shader_parameter("power", clampf(1.0 - rain * 1.2, 0.0, 1.0))

## Eyes take a moment to get used to the light: dim rooms brighten once you are
## in, and the street is dazzling for a second when you come out.
var _dark := 0.0
func _eyes(delta: float) -> void:
	var q := PhysicsRayQueryParameters3D.create(viewer, viewer + Vector3.UP * 12.0, 1 | 8)
	under_roof = not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	_dark = move_toward(_dark, 1.0 if under_roof and sun_dir.y > 0.02 else 0.0, delta * (0.7 if under_roof else 1.1))
	env.tonemap_exposure = (1.0 if Gfx.v.tone < 2 else 1.25) * (1.0 + 0.55 * smoothstep(0.0, 1.0, _dark) * Gfx.v.eyes)

## Out in the rain the drops gather on your eyes; under a roof they dry off.
func _wet_lens(delta: float) -> void:
	_drops = move_toward(_drops, 0.0 if under_roof or Gfx.v.rain_near == 0 else clampf(rain, 0.0, 1.0), delta * 0.22)
	_lens.visible = Gfx.v.lens == 1 and _drops > 0.02
	if _lens.visible:
		var m := _lens.material as ShaderMaterial
		m.set_shader_parameter("amount", _drops)
		m.set_shader_parameter("time", _time)
		var s := _lens.size
		m.set_shader_parameter("aspect", s.x / maxf(s.y, 1.0))

func _apply() -> void:
	_film.visible = Gfx.v.film > 0
	_film.material.set_shader_parameter("grain", 1.0 if Gfx.v.film > 1 else 0.0)
	var v: Dictionary = Gfx.v
	var full: bool = v.sky == 1
	sky.sky_material = sky_mat if full else plain_sky
	sky.radiance_size = Sky.RADIANCE_SIZE_256 if full else Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_REALTIME if full else Sky.PROCESS_MODE_AUTOMATIC
	sky_mat.set_shader_parameter("stars_on", v.stars == 1)
	sky_mat.set_shader_parameter("cloud_steps", [0, 1, 30, 56][v.clouds])
	sky_mat.set_shader_parameter("rain_on", v.rain_far == 1)
	sun.shadow_enabled = v.shadows > 0
	sun.shadow_blur = [1.0, 1.0, 1.5, 1.6][v.shadows]
	sun.light_angular_distance = 0.6 if v.shadows == 3 else 0.0
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_aerial_perspective = 0.9 if v.fog and full else 0.0
	env.fog_sky_affect = 0.0 if full else 0.25
	env.volumetric_fog_enabled = v.shafts > 0
	env.ssao_enabled = v.ao > 0
	env.ssil_enabled = v.bounce == 1
	env.tonemap_mode = [Environment.TONE_MAPPER_LINEAR, Environment.TONE_MAPPER_FILMIC, Environment.TONE_MAPPER_AGX][v.tone]
	env.tonemap_white = 1.9 if v.tone == 1 else 6.0
	env.tonemap_exposure = 1.0 if v.tone < 2 else 1.25
	env.glow_enabled = v.bloom == 1
	env.adjustment_enabled = v.grade > 0
	env.adjustment_color_correction = _lut(v.grade) if v.grade > 0 else null
	if fill_rain:
		fill_rain.amount = [100, 2600, 6500][v.rain_near]
		splash.amount = [100, 700, 2200][v.rain_near]
	if blur:
		blur.strength = Gfx.motion_blur
		blur.enabled = Gfx.motion_blur > 0.01
	_slow = 99.0
	refresh()

## Colour grading table. 1: gentle warm lights and cool shadows. 2: cold, green and drained.
func _lut(style: int) -> ImageTexture3D:
	if _luts.is_empty():
		_luts = [null, null, null]
	if _luts[style]:
		return _luts[style]
	const N := 17
	var slices: Array[Image] = []
	for b in N:
		var im := Image.create(N, N, false, Image.FORMAT_RGB8)
		for g in N:
			for r in N:
				var c := Vector3(r, g, b) / float(N - 1)
				var l := c.dot(Vector3(0.3, 0.59, 0.11))
				var dark := pow(1.0 - l, 2.0)
				if style == 1:
					c = Vector3(l, l, l).lerp(c, 1.10)
					c += Vector3(-0.016, 0.002, 0.026) * dark * smoothstep(0.0, 0.12, l) + Vector3(0.024, 0.008, -0.022) * l * l
				else:
					c = Vector3(l, l, l).lerp(c, 0.62)
					c += Vector3(-0.030, 0.008, 0.012) * dark * smoothstep(0.0, 0.12, l) + Vector3(-0.012, 0.018, -0.030) * l
					c = c.lerp(c * c * (Vector3(3, 3, 3) - 2.0 * c), 0.35)
				im.set_pixel(r, g, Color(clampf(c.x, 0, 1), clampf(c.y, 0, 1), clampf(c.z, 0, 1)))
		slices.append(im)
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGB8, N, N, N, false, slices)
	_luts[style] = t
	return t

# === every frame ==========================================================

func _process(delta: float) -> void:
	_time += delta
	var cam := get_viewport().get_camera_3d()
	if cam:
		viewer = cam.global_position
	RenderingServer.global_shader_parameter_set("gfx_time", _time)
	_flash = maxf(0.0, _flash - delta * 3.5)
	RenderingServer.global_shader_parameter_set("gfx_flash", _flash)
	_slow += delta
	if _slow > 0.5:
		_slow = 0.0
		_weather(0.5)
		_sky_numbers()
	if fill_rain:
		_follow(delta)
		_eyes(delta)
		if cam:
			_sun_glare(cam)

func set_clock(p_day: int, p_clock: float) -> void:
	# a jump in time should show straight away, not half a second later
	if absf(p_clock - clock) > 0.2:
		_slow = 99.0
	day = p_day
	clock = p_clock
	refresh()

func _follow(delta: float) -> void:
	if _lens:
		_wet_lens(delta)
	var on: bool = rain > 0.02 and Gfx.v.rain_near > 0
	fill_rain.emitting = on
	roof.visible = on
	if on:
		fill_rain.amount_ratio = clampf(rain, 0.05, 1.0)
		fill_rain.global_position = Vector3(viewer.x, maxf(viewer.y, 0.0) + 11.0, viewer.z) - Vector3(WIND.x, 0, WIND.y) * 1.2
		var at := Vector3(snappedf(viewer.x, 4.0), 7.0, snappedf(viewer.z, 4.0))
		if roof.global_position.distance_to(at) > 1.0:
			roof.global_position = at
	var loud := linear_to_db(maxf(rain * (0.28 if under_roof else 0.55), 0.0001))
	rain_sound.volume_db = lerpf(rain_sound.volume_db, loud, minf(1.0, delta * 2.0))

## Something was built or knocked down: check the roofs again.
func roofs_changed() -> void:
	if roof:
		roof.global_position += Vector3(0, 0.01, 0)

func _weather(step: float) -> void:
	var secs := seconds(day, clock)
	rain = rain_at(secs, viewer) if forced_rain < 0.0 else forced_rain
	wet = move_toward(wet, 1.0 if rain > 0.1 else 0.0, step * (0.06 if rain > 0.1 else 0.012))
	if forced_rain > 0.0:
		wet = 1.0
	RenderingServer.global_shader_parameter_set("gfx_wet", wet)
	RenderingServer.global_shader_parameter_set("gfx_rain", rain)
	RenderingServer.global_shader_parameter_set("gfx_wind", WIND * (1.0 + rain * 0.9))
	# lightning: worked out from the clock, so everyone sees and hears the same bolt
	var slot := floori(secs / 9.0)
	if slot != _flash_slot and not backdrop:
		if _flash_slot >= 0 and _rand(slot, 7) < 0.4:
			for c in cells(secs):
				var far := Vector2(c[0], c[1]).length()
				if c[3] > 0.7 and far < 3000.0:
					if Gfx.v.lightning:
						_flash = 1.0
					get_tree().create_timer(0.4 + far / 700.0).timeout.connect(func(): Game.play("thunder", lerpf(-7.0, -20.0, far / 3000.0)))
					break
		_flash_slot = slot

func _sky_numbers() -> void:
	var secs := seconds(day, clock)
	var list := PackedVector4Array()
	for c in cells(secs):
		list.append(Vector4(c[0], c[1], c[2], c[3] * 1000.0) * 0.001)
	if forced_rain > 0.0:
		list = [Vector4(viewer.x * 0.001 + 0.05, viewer.z * 0.001, 0.7, forced_rain)]
	sky_mat.set_shader_parameter("cell_count", list.size())
	while list.size() < 6:
		list.append(Vector4.ZERO)
	sky_mat.set_shader_parameter("cells", list)
	sky_mat.set_shader_parameter("wind", WIND * CLOUD_SPEED * 0.001)
	sky_mat.set_shader_parameter("cloud_shift", WIND * CLOUD_SPEED * 0.001 * secs)
	sky_mat.set_shader_parameter("cloud_cover", lerpf(0.24, 0.36, smoothstep(-0.2, 0.1, sun_dir.y)) + 0.13 * sin(secs * 0.0061) + rain * 0.25)
	sky_mat.set_shader_parameter("shot_time", _time)
	sky_mat.set_shader_parameter("viewer", Vector2(viewer.x, viewer.z) * 0.001)

## Lights and haze for the current time of day.
func refresh() -> void:
	if sun == null:
		return
	sun_dir = in_sky(SUN_RA, SUN_TILT, clock)
	moon_dir = in_sky(SUN_RA - 180.0, -SUN_TILT, clock)      # full moon: always opposite the sun
	RenderingServer.global_shader_parameter_set("gfx_sun_dir", sun_dir)
	RenderingServer.global_shader_parameter_set("gfx_moon_dir", moon_dir)
	sky_mat.set_shader_parameter("to_stars", star_basis(clock))
	var up := sun_dir.y
	var night := up < 0.0
	var light := smoothstep(-0.12, 0.22, up)                  # 0 = full night, 1 = full day
	RenderingServer.global_shader_parameter_set("gfx_day", light)
	var dir := moon_dir if night else sun_dir
	var grey := rain * 0.72
	dir.y = maxf(dir.y, 0.05)
	sun.look_at_from_position(Vector3.ZERO, -dir.normalized(), Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	var glow := sunlight(up)
	var col := Color("9db8ec")
	var power := 0.34 * smoothstep(0.02, 0.22, moon_dir.y)
	if not night:
		var most := maxf(glow.r, 0.001)
		col = Color(1.0, glow.g / most, glow.b / most).lerp(Color("fff0dc"), 0.25)
		power = 1.75 * pow(glow.r, 0.6) * smoothstep(0.0, 0.06, up)
	sun.light_color = col
	sun.light_energy = power * (1.0 - grey) + _flash * 0.5
	sun.light_volumetric_fog_energy = 1.0 if not night else 1.6
	sky_mat.set_shader_parameter("light_dir", dir.normalized())
	var lc := Vector3(col.r, col.g, col.b) * (power * 0.62)
	# clouds high up still catch the sun just after it sets
	if up < 0.03 and up > -0.12:
		lc += Vector3(1.0, 0.36, 0.22) * smoothstep(-0.12, -0.01, up) * smoothstep(0.03, 0.0, up) * 0.45
	sky_mat.set_shader_parameter("light_col", lc)
	var warm := smoothstep(0.30, 0.05, up) * smoothstep(-0.10, 0.02, up)
	var hor := Color("16202e").lerp(Color("bccbd4"), light).lerp(Color("d98a55"), warm * 0.6).lerp(Color("4a5258") * (0.25 + 0.75 * light), grey * 0.8)
	var amb := Color("5a72a0").lerp(Color("bccbdc"), light).lerp(Color("cda590"), warm * 0.45)
	env.ambient_light_color = amb
	env.ambient_light_energy = lerpf(0.25, 0.50, light) * (1.0 - grey * 0.35) * (1.0 - 0.82 * gloom)
	sky_mat.set_shader_parameter("ambient_col", Vector3(amb.r, amb.g, amb.b) * lerpf(0.055, 0.74, pow(light, 1.4)) * (1.0 - grey * 0.45))
	sky_mat.set_shader_parameter("gloom", Vector3(hor.r, hor.g, hor.b) * lerpf(0.35, 0.8, light))
	sky_mat.set_shader_parameter("gloom_amount", rain * 0.55)
	env.fog_light_color = hor
	env.fog_light_energy = lerpf(0.45, 1.0, light)
	env.fog_sun_scatter = 0.12 * light
	# mist pools near the ground around dawn
	var dawn := exp(-pow((clock - 6.3) / 0.9, 2.0))
	env.fog_density = (lerpf(0.0085, 0.0021, light) + rain * 0.0075 + dawn * 0.006) if Gfx.v.fog else lerpf(0.004, 0.0005, light)
	env.volumetric_fog_density = lerpf(0.016, 0.008, light) + dawn * 0.012 + warm * 0.002 + rain * 0.004
	env.volumetric_fog_emission = Color.BLACK
	env.adjustment_saturation = lerpf(0.88, 1.0, light)
	env.adjustment_contrast = 1.10
	env.ssr_enabled = Gfx.v.wet == 1 and wet > 0.05
	plain_sky.sky_top_color = Color("0a1120").lerp(Color("3f78b5"), light)
	plain_sky.sky_horizon_color = hor
	plain_sky.ground_horizon_color = hor
	plain_sky.ground_bottom_color = hor.darkened(0.4)
