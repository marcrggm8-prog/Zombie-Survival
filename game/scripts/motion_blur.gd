class_name MotionBlur
extends CompositorEffect
## Smears each pixel along the way it moved since the last frame. Runs on the
## graphics card after the scene is drawn and before bloom and colour grading.

const CODE := "#version 450
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D src;
layout(set = 0, binding = 1) uniform sampler2D motion;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst;
layout(push_constant) uniform P { vec2 size; float amount; float mode; } p;
void main() {
	ivec2 at = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(at, ivec2(p.size)))) return;
	vec2 uv = (vec2(at) + 0.5) / p.size;
	vec4 c = textureLod(src, uv, 0.0);
	if (p.mode < 0.5) {
		vec2 v = textureLod(motion, uv, 0.0).xy * p.amount;
		float px = length(v * p.size);
		float most = p.size.y * 0.055;
		if (px > most) v *= most / px;
		if (px > 0.75) {
			float j = fract(52.9829189 * fract(dot(vec2(at), vec2(0.06711056, 0.00583715)))) - 0.5;
			int n = int(clamp(px * 0.5, 4.0, 12.0));
			vec4 sum = c; float w = 1.0;
			for (int i = 0; i < n; i++) {
				vec2 q = uv + v * ((float(i) + 0.5 + j) / float(n) - 0.5);
				if (any(lessThan(q, vec2(0.0))) || any(greaterThan(q, vec2(1.0)))) continue;
				// things that are standing still, like your own hands, don't smear outwards
				float k = clamp(length(textureLod(motion, q, 0.0).xy * p.amount * p.size) / px, 0.0, 1.0);
				sum += textureLod(src, q, 0.0) * k; w += k;
			}
			c = sum / w;
		}
	}
	imageStore(dst, at, c);
}"

var strength := 0.35
var _rd: RenderingDevice
var _shader: RID
var _pipe: RID
var _sampler: RID

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	needs_motion_vectors = true
	RenderingServer.call_on_render_thread(_setup)

func _setup() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	var src := RDShaderSource.new()
	src.source_compute = CODE
	var spirv := _rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "":
		push_error(spirv.compile_error_compute)
		return
	_shader = _rd.shader_create_from_spirv(spirv)
	_pipe = _rd.compute_pipeline_create(_shader)
	var ss := RDSamplerState.new()
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_sampler = _rd.sampler_create(ss)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd:
		for r in [_shader, _sampler]:      # the pipeline goes with its shader
			if r.is_valid():
				_rd.free_rid(r)

func _render_callback(_type: int, data: RenderData) -> void:
	if _rd == null or not _pipe.is_valid():
		return
	var bufs := data.get_render_scene_buffers() as RenderSceneBuffersRD
	if bufs == null or not bufs.has_texture("render_buffers", "velocity"):
		return
	var size := bufs.get_internal_size()
	if size.x == 0 or size.y == 0:
		return
	var bits := RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
	var tmp := bufs.create_texture("motion_blur", "tmp", RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, bits, RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
	# the same smear at any frame rate: as if the shutter were open for a set time
	var amount := strength * clampf((1.0 / 60.0) * Engine.get_frames_per_second(), 0.4, 3.0)
	var groups := (size + Vector2i(7, 7)) / 8
	for view in bufs.get_view_count():
		var col := bufs.get_color_layer(view)
		var vel := bufs.get_velocity_layer(view)
		for step in 2:
			var from := col if step == 0 else tmp
			var to := tmp if step == 0 else col
			var pc := PackedFloat32Array([size.x, size.y, amount, step]).to_byte_array()
			var u := []
			for t in [[from, 0], [vel, 1]]:
				var a := RDUniform.new()
				a.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
				a.binding = t[1]
				a.add_id(_sampler)
				a.add_id(t[0])
				u.append(a)
			var o := RDUniform.new()
			o.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
			o.binding = 2
			o.add_id(to)
			u.append(o)
			var set0 := UniformSetCacheRD.get_cache(_shader, 0, u)
			var l := _rd.compute_list_begin()
			_rd.compute_list_bind_compute_pipeline(l, _pipe)
			_rd.compute_list_bind_uniform_set(l, set0, 0)
			_rd.compute_list_set_push_constant(l, pc, pc.size())
			_rd.compute_list_dispatch(l, groups.x, groups.y, 1)
			_rd.compute_list_end()
