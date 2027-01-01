shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// A flame that stands up straight and turns to face you.
global uniform vec2 gfx_wind;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float luck = 0.0;
uniform float power = 1.0;

void vertex() {
	vec3 to = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	vec3 side = normalize(vec3(to.z, 0.0001, -to.x));
	float s = length(MODEL_MATRIX[0].xyz);
	float h = length(MODEL_MATRIX[1].xyz);
	vec3 w = MODEL_MATRIX[3].xyz + side * VERTEX.x * s + vec3(0.0, VERTEX.y * h, 0.0);
	w.xz += gfx_wind * 0.03 * VERTEX.y * VERTEX.y;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	float up = 1.0 - UV.y;
	float t = TIME * 0.75 + luck * 7.0;
	float a = texture(noise_tex, vec2(UV.x * 0.42 + luck, UV.y * 0.30 + t * 0.62)).r;
	float b = texture(noise_tex, vec2(UV.x * 0.90 - luck, UV.y * 0.55 + t * 1.05)).r;
	float c = texture(noise_tex, vec2(UV.x * 1.9 + luck * 3.0, UV.y * 0.80 + t * 1.6)).r;
	float n = a * 0.5 + b * 0.3 + c * 0.2;
	float x = (UV.x - 0.5) * 2.0 + (a - 0.5) * 1.5 * up + (b - 0.5) * 0.5;
	float wide = mix(0.66, 0.10, pow(up, 0.9)) * smoothstep(-0.08, 0.10, up);
	float body = smoothstep(wide + 0.30, wide - 0.22, abs(x));
	// holes open up in it towards the top, so it tears into tongues
	float torn = smoothstep(0.30, 0.62, n + (1.0 - up) * 0.34);
	float fire = clamp(body * torn * (1.25 - up * 0.75) - (1.0 - n) * up * 0.45, 0.0, 1.0);
	vec3 col = mix(vec3(1.0, 0.10, 0.01), vec3(1.0, 0.42, 0.06), smoothstep(0.02, 0.38, fire));
	col = mix(col, vec3(1.0, 0.70, 0.26), smoothstep(0.42, 0.95, fire));
	ALBEDO = col * smoothstep(0.0, 0.22, fire) * 0.95 * power;
	ALPHA = clamp(smoothstep(0.0, 0.10, fire) * smoothstep(0.0, 0.20, up) * smoothstep(1.0, 0.86, up), 0.0, 1.0);
}
