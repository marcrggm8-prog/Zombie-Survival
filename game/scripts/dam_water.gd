class_name DamWater
extends MeshInstance3D
## Still water that mirrors the scene. A second camera, flipped under the
## surface, draws the reflection; it only runs when you are near enough to see.

const LAYER := 4               # drawing layer the mirror camera skips
var radius := Nature.DAM_R
var _view: SubViewport
var _cam: Camera3D
var _mat: ShaderMaterial

func _ready() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * (radius * 2.0 + 1.0)
	mesh = pm
	layers = LAYER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/water.gdshader")
	_mat.set_shader_parameter("ripples", preload("res://art/water_n.png"))
	_mat.set_shader_parameter("noise_tex", preload("res://art/noise.png"))
	material_override = _mat
	Gfx.changed.connect(_apply)
	_apply()

func _apply() -> void:
	var on: bool = Gfx.v.water > 0 and Gfx.screen
	_mat.set_shader_parameter("mirror_on", on)
	if on and _view == null:
		_view = SubViewport.new()
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_view.positional_shadow_atlas_size = 0
		_view.use_hdr_2d = true
		add_child(_view)
		_cam = Camera3D.new()
		_cam.cull_mask = 1
		_view.add_child(_cam)
		_mat.set_shader_parameter("mirror", _view.get_texture())
	elif not on and _view:
		_view.queue_free()
		_view = null

func _process(_d: float) -> void:
	if _view == null:
		return
	var main := get_viewport().get_camera_3d()
	if main == null or main == _cam:
		return
	var near := main.global_position.distance_to(global_position) < 75.0 and main.is_position_in_frustum(global_position) or main.global_position.distance_to(global_position) < radius + 8.0
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if near else SubViewport.UPDATE_DISABLED
	if not near:
		return
	var size := Vector2(get_viewport().get_visible_rect().size) if get_viewport() is Window else Vector2(960, 540)
	var want := Vector2i(size * (0.5 if Gfx.v.water == 1 else 1.0)).max(Vector2i(64, 64))
	if _view.size != want:
		_view.size = want
	if _cam.environment == null:
		# same sky and lights, without the costly extras
		var env: Environment = get_world_3d().environment
		if env:
			_cam.environment = env.duplicate()
			for k in ["ssao_enabled", "ssil_enabled", "ssr_enabled", "glow_enabled", "volumetric_fog_enabled", "adjustment_enabled"]:
				_cam.environment.set(k, false)
			_cam.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
			_cam.environment.tonemap_exposure = 1.0
			_cam.compositor = Compositor.new()
	else:
		var env := get_world_3d().environment
		for k in ["ambient_light_color", "ambient_light_energy", "fog_light_color", "fog_light_energy", "fog_density", "fog_aerial_perspective"]:
			_cam.environment.set(k, env.get(k))
	var t := main.global_transform
	var y := global_position.y
	var flip := func(v: Vector3) -> Vector3: return Vector3(v.x, -v.y, v.z)
	# mirrored left to right would turn the picture inside out, so flip it top to bottom
	# instead and let the shader read it upside down
	_cam.global_transform = Transform3D(Basis(flip.call(t.basis.x), -flip.call(t.basis.y), flip.call(t.basis.z)), Vector3(t.origin.x, 2.0 * y - t.origin.y, t.origin.z))
	_cam.fov = main.fov
	_cam.near = 0.1
	_cam.far = main.far
	_cam.keep_aspect = main.keep_aspect
