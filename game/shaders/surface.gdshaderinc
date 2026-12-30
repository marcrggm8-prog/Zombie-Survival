// One material for everything solid. Each triangle says what it is made of
// (LP.PAINT, LP.WOOD, ...) in its colour's alpha.

global uniform float gfx_time;
global uniform float gfx_wet;
global uniform float gfx_rain;
global uniform vec2 gfx_wind;
global uniform float gfx_detail;

uniform sampler2DArray surfaces : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

//                          paint wood  metal car   road  cloth dirt  bark  glass skin  rubbr leaf  concr tin   rust  lamp
const float ROUGH[16] = {   0.82, 0.78, 0.38, 0.32, 0.90, 0.95, 0.96, 0.95, 0.07, 0.62, 0.80, 0.72, 0.88, 0.46, 0.85, 0.15 };
const float METALNESS[16] = {0.0,  0.0,  0.92, 0.25, 0.0,  0.0,  0.0,  0.0,  0.0,  0.0,  0.0,  0.0,  0.0,  0.55, 0.25, 0.1 };
const float SHINE[16] = {   0.35, 0.3,  0.5,  0.6,  0.4,  0.1,  0.2,  0.15, 0.9,  0.35, 0.3,  0.3,  0.35, 0.5,  0.3,  0.6 };
const int LAYER[16] = {     0,    1,    2,    2,    4,    5,    6,    7,    0,    0,    0,    0,    0,    2,    3,    0 };
const float SCALE[16] = {   0.5,  0.9,  1.6,  0.6,  0.8,  3.5,  0.5,  0.7,  0.3,  4.0,  2.0,  2.0,  0.7,  0.8,  1.4,  1.0 };
const float BUMP[16] = {    0.7,  0.9,  0.35, 0.06, 0.55, 0.5,  1.0,  1.2,  0.0,  0.25, 0.3,  0.2,  1.0,  0.5,  1.0,  0.0 };
const float SOAK[16] = {    0.3,  0.5,  0.1,  0.1,  1.0,  0.1,  1.0,  0.6,  0.0,  0.0,  0.2,  0.4,  0.9,  0.3,  0.4,  0.0 };

varying flat int kind;
varying vec3 world;
varying float up;

void vertex() {
	kind = int(COLOR.a * 15.0 + 0.5);
	COLOR.rgb = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	if (kind == 11) {
		float gust = textureLod(noise_tex, world.xz * 0.008 - gfx_wind * gfx_time * 0.03, 0.0).r;
		float s = sin(gfx_time * 1.9 + world.x * 0.7 + world.z * 0.5) * 0.5 + sin(gfx_time * 4.1 + world.x * 3.1 + world.y * 2.0) * 0.18;
		vec3 push = vec3(gfx_wind.x, 0.12 * s, gfx_wind.y) * (gust * 0.16 + s * 0.055) * length(gfx_wind);
		VERTEX += (inverse(MODEL_MATRIX) * vec4(push, 0.0)).xyz;
	}
#ifdef IN_HAND
	// squeeze the held item right up against the lens, so walls can't cut into it
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = mix(POSITION.z, POSITION.w, 0.85);
#endif
}

void fragment() {
	vec3 col = COLOR.rgb;
	float rough = ROUGH[kind];
	float metal = METALNESS[kind];
	float shine = SHINE[kind];
	vec3 n = NORMAL;
	float dist = length(VERTEX);
	if (gfx_detail > 0.5) {
		float s = SCALE[kind];
		vec4 t = texture(surfaces, vec3(UV * s, float(LAYER[kind])));
		float fade = smoothstep(70.0, 25.0, dist);
		col *= 1.0 + (t.b - 0.5) * 0.95 * mix(0.35, 1.0, fade);
		rough = clamp(rough + (t.a - 0.5) * 0.45, 0.04, 1.0);
		if (kind == 3 || kind == 13) {
			// paint gives way to rust, worst down low
			float r = texture(surfaces, vec3(UV * 0.45 + 0.3, 3.0)).b;
			float worn = smoothstep(0.66, 0.78, r + (kind == 3 ? 0.10 * (1.0 - clamp(world.y, 0.0, 1.0)) : -0.03));
			col = mix(col, vec3(0.17, 0.065, 0.028) * (0.6 + r), worn);
			rough = mix(rough, 0.93, worn);
			metal = mix(metal, 0.1, worn);
		}
		if (kind == 0 || kind == 12) {
			// rain streaks and grime down painted walls
			float g = texture(noise_tex, vec2(UV.x * 0.55, UV.y * 0.06)).r;
			col *= mix(1.0, 0.74, smoothstep(0.5, 0.8, g) * (1.0 - abs(up)));
			col *= mix(0.72, 1.0, smoothstep(0.0, 0.7, world.y + g * 0.4));
		}
		vec2 bump = (t.rg * 2.0 - 1.0) * BUMP[kind] * fade;
		if (dot(bump, bump) > 0.0001) {
			// tangent directions worked out from how the texture lies on screen
			vec3 px = dFdx(VERTEX);
			vec3 py = dFdy(VERTEX);
			vec2 ux = dFdx(UV);
			vec2 uy = dFdy(UV);
			vec3 a = cross(py, n);
			vec3 b = cross(n, px);
			vec3 tx = a * ux.x + b * uy.x;
			vec3 ty = a * ux.y + b * uy.y;
			float k = inversesqrt(max(max(dot(tx, tx), dot(ty, ty)), 1e-12));
			n = normalize(n - (tx * bump.x + ty * bump.y) * k * -1.0);
		}
	}
	float wet = gfx_wet * SOAK[kind] * smoothstep(-0.3, 0.5, up);
#ifdef IN_HAND
	wet = 0.0;
#endif
	if (wet > 0.0) {
		float pool = kind == 4 ? smoothstep(0.46, 0.60, texture(noise_tex, world.xz * 0.045).r + (gfx_wet - 1.0) * 0.25) * smoothstep(0.95, 0.99, up) : 0.0;
		col *= mix(1.0, 0.55, wet);
		rough = mix(rough, 0.34, wet * 0.85);
		shine = mix(shine, 0.5, wet);
		if (pool > 0.0) {
			vec2 r = texture(noise_tex, world.xz * 0.9 + gfx_time * 0.11).rg - texture(noise_tex, world.xz * 0.9 - gfx_time * 0.13).rg;
			vec3 flat_n = (VIEW_MATRIX * vec4(normalize(vec3(r.x * 0.05 * gfx_rain, 1.0, r.y * 0.05 * gfx_rain)), 0.0)).xyz;
			n = normalize(mix(n, flat_n, pool));
			rough = mix(rough, 0.03, pool);
			col *= mix(1.0, 0.6, pool);
		}
	}
	if (kind == 11) {
		// sunlight glows through leaves
		BACKLIGHT = col * 0.55;
	}
	NORMAL = n;
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = shine;
}
