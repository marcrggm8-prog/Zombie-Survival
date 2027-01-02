extends Node
## Autoload. Every graphics option, the presets, and what they do to the window.
## The sky, town and players read `v` and redo themselves when `changed` fires.

signal changed

## [key, name on the settings page, choices]
const OPTIONS := [
	["", "Sky and weather", []],
	["sky", "Realistic sky", ["Off", "On"]],
	["stars", "Real stars", ["Off", "On"]],
	["clouds", "Clouds", ["Off", "Flat", "Medium", "High"]],
	["rain_far", "Rain in the distance", ["Off", "On"]],
	["rain_near", "Rain around you", ["Off", "Light", "Heavy"]],
	["lens", "Raindrops on your eyes", ["Off", "On"]],
	["lightning", "Lightning flashes", ["Off", "On"]],
	["fog", "Haze matched to sky", ["Off", "On"]],
	["", "Light", []],
	["shadows", "Shadows", ["Off", "Low", "Soft", "Softest"]],
	["shafts", "Light shafts", ["Off", "Medium", "High"]],
	["ao", "Corner shading", ["Off", "Medium", "High"]],
	["bounce", "Bounced light", ["Off", "On"]],
	["", "Picture", []],
	["tone", "Film-like contrast", ["Off", "Filmic", "AgX"]],
	["bloom", "Bloom", ["Off", "On"]],
	["grade", "Colour style", ["Off", "Natural", "Spooky"]],
	["aa", "Smooth edges", ["Off", "2x", "4x", "TAA"]],
	["glare", "Sun glare", ["Off", "On"]],
	["eyes", "Eyes adjust to the light", ["Off", "On"]],
	["", "World", []],
	["surfaces", "Surface detail", ["Off", "On"]],
	["bumps", "Bumpy ground", ["Off", "On"]],
	["water", "Water", ["Plain", "Reflections", "Sharp"]],
	["wet", "Shiny wet ground", ["Off", "On"]],
	["plants", "Grass and plants", ["Low", "Medium", "High"]],
	["marks", "Bullet marks and shells", ["Off", "Some", "Lots"]],
	["debris", "Flying debris", ["Low", "Medium", "High"]],
	["film", "Film look", ["Off", "Soft edges", "Soft edges and grain"]],
	["air", "Smoke, fire and dust", ["Off", "On"]],
]
const PRESETS := {
	"low": {"glare": 0, "eyes": 1, "sky": 1, "stars": 1, "clouds": 1, "rain_far": 1, "rain_near": 1, "lens": 0, "marks": 1, "lightning": 1, "fog": 1, "shadows": 1, "shafts": 0, "ao": 0, "bounce": 0,
		"tone": 1, "bloom": 1, "grade": 1, "aa": 0, "surfaces": 1, "bumps": 0, "water": 0, "wet": 0, "plants": 0, "debris": 0, "air": 1, "film": 1, "scale": 0.75},
	"medium": {"glare": 1, "eyes": 1, "sky": 1, "stars": 1, "clouds": 2, "rain_far": 1, "rain_near": 1, "lens": 1, "marks": 1, "lightning": 1, "fog": 1, "shadows": 2, "shafts": 0, "ao": 1, "bounce": 0,
		"tone": 1, "bloom": 1, "grade": 1, "aa": 1, "surfaces": 1, "bumps": 1, "water": 1, "wet": 0, "plants": 1, "debris": 1, "air": 1, "film": 1, "scale": 1.0},
	"high": {"glare": 1, "eyes": 1, "sky": 1, "stars": 1, "clouds": 2, "rain_far": 1, "rain_near": 2, "lens": 1, "marks": 2, "lightning": 1, "fog": 1, "shadows": 2, "shafts": 1, "ao": 1, "bounce": 0,
		"tone": 1, "bloom": 1, "grade": 1, "aa": 1, "surfaces": 1, "bumps": 1, "water": 1, "wet": 1, "plants": 2, "debris": 2, "air": 1, "film": 1, "scale": 1.0},
	"ultra": {"glare": 1, "eyes": 1, "sky": 1, "stars": 1, "clouds": 3, "rain_far": 1, "rain_near": 2, "lens": 1, "marks": 2, "lightning": 1, "fog": 1, "shadows": 3, "shafts": 2, "ao": 2, "bounce": 1,
		"tone": 1, "bloom": 1, "grade": 1, "aa": 2, "surfaces": 1, "bumps": 1, "water": 2, "wet": 1, "plants": 2, "debris": 2, "air": 1, "film": 1, "scale": 1.0},
}
const PRESET_NAMES := [["low", "Low"], ["medium", "Medium"], ["high", "High"], ["ultra", "Ultra"]]

var v := {}
var motion_blur := 0.35       # 0 = off
var show_fps := false
var vsync := true
var screen := true            # false when running without a window
var _fps: Label

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	screen = DisplayServer.get_name() != "headless"
	v = PRESETS[best_guess()].duplicate()
	var f := ConfigFile.new()
	if f.load("user://graphics.cfg") == OK:
		for k in v:
			var was = f.get_value("g", k, v[k])
			v[k] = clampf(was, 0.5, 1.0) if k == "scale" else clampi(int(was), 0, choices(k).size() - 1)
		if f.get_value("g", "version", 2) < 3:
			v.surfaces = 1            # the detailed surfaces are cheap now: on for everyone after the update
		motion_blur = clampf(f.get_value("g", "motion_blur", motion_blur), 0.0, 1.0)
		show_fps = f.get_value("g", "show_fps", show_fps)
		vsync = f.get_value("g", "vsync", vsync)
	apply()

static func choices(key: String) -> Array:
	for o in OPTIONS:
		if o[0] == key:
			return o[2]
	return []

## First run: start gentle on graphics built into the processor.
func best_guess() -> String:
	return "low" if RenderingServer.get_video_adapter_type() in [RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_CPU] else "high"

func preset() -> String:
	for p in PRESETS:
		if PRESETS[p] == v:
			return p
	return ""

func use_preset(p: String) -> void:
	v = PRESETS[p].duplicate()
	apply()
	save()

func put(key: String, val: Variant) -> void:
	v[key] = val
	apply()
	save()

func save() -> void:
	var f := ConfigFile.new()
	f.set_value("g", "version", 3)
	for k in v:
		f.set_value("g", k, v[k])
	for k in ["motion_blur", "show_fps", "vsync"]:
		f.set_value("g", k, get(k))
	f.save("user://graphics.cfg")

func apply() -> void:
	RenderingServer.global_shader_parameter_set("gfx_detail", float(v.surfaces))
	RenderingServer.global_shader_parameter_set("gfx_bumps", float(v.bumps))
	if screen:
		var vp := get_viewport()
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_DISABLED][v.aa]
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if v.aa else Viewport.SCREEN_SPACE_AA_FXAA
		vp.use_taa = v.aa == 3
		vp.scaling_3d_scale = v.scale
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if v.scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
		var q: int = v.shadows
		RenderingServer.directional_shadow_atlas_set_size([2048, 2048, 4096, 4096][q], true)
		var filt: int = [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q]
		RenderingServer.directional_soft_shadow_filter_set_quality(filt)
		RenderingServer.positional_soft_shadow_filter_set_quality(filt)
		RenderingServer.environment_set_ssao_quality([RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM, RenderingServer.ENV_SSAO_QUALITY_HIGH][v.ao], v.ao < 2, 0.5, 2, 50, 300)
		RenderingServer.environment_set_volumetric_fog_volume_size([64, 80, 128][v.shafts], [32, 64, 96][v.shafts])
		RenderingServer.environment_glow_set_use_bicubic_upscale(true)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	changed.emit()

func _process(_d: float) -> void:
	if show_fps and _fps == null:
		var layer := CanvasLayer.new()
		layer.layer = 50
		add_child(layer)
		_fps = UiKit.label("", 18, Color("a8e08a"), true)
		_fps.position = Vector2(28, 100)
		layer.add_child(_fps)
	if _fps:
		_fps.visible = show_fps
		if show_fps:
			_fps.text = "%d frames a second" % Engine.get_frames_per_second()
