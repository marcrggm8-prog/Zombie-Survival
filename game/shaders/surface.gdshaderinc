// One material for everything solid. Each triangle says what it is made of
// (LP.PAINT, LP.WOOD, ...) in its colour's alpha.

global uniform float gfx_time;
global uniform float gfx_wet;
global uniform float gfx_rain;
global uniform vec2 gfx_wind;
global uniform float gfx_detail;

uniform sampler2DArray surfaces : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

// in order: paint, wood, metal, car, road, cloth, dirt, bark, glass, skin, rubber, leaf, concrete, tin, rust, lamp, brick, tiles, paper, carpet, hair, gore, eye, leather, checks, stripes, denim, roadpaint, enamel, plastic, spare, spare
const float ROUGH[32] = { 0.82, 0.78, 0.38, 0.32, 0.90, 0.95, 0.96, 0.95, 0.07, 0.58, 0.80, 0.72, 0.88, 0.46, 0.85, 0.15, 0.90, 0.35, 0.90, 0.98, 0.60, 0.22, 0.08, 0.55, 0.95, 0.95, 0.92, 0.75, 0.16, 0.42, 0.80, 0.80 };
const float METALNESS[32] = { 0.00, 0.00, 0.72, 0.25, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.55, 0.25, 0.10, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00 };
const float SHINE[32] = { 0.35, 0.30, 0.50, 0.60, 0.40, 0.10, 0.20, 0.15, 0.90, 0.35, 0.30, 0.30, 0.35, 0.50, 0.30, 0.60, 0.30, 0.50, 0.20, 0.10, 0.40, 0.60, 0.80, 0.40, 0.10, 0.10, 0.15, 0.40, 0.60, 0.45, 0.30, 0.30 };
const int LAYER[32] = { 0, 1, 2, 2, 4, 5, 6, 7, 0, 10, 0, 0, 12, 14, 3, 0, 8, 9, 11, 13, 15, 10, 0, 10, 5, 5, 5, 4, 0, 0, 0, 0 };
const float SCALE[32] = { 0.50, 0.90, 1.60, 0.60, 0.55, 3.40, 0.50, 0.70, 0.30, 3.20, 2.00, 2.00, 0.50, 0.50, 1.40, 1.00, 1.00, 0.42, 0.70, 0.80, 5.00, 5.00, 1.00, 4.00, 2.20, 2.20, 4.00, 0.55, 0.70, 1.20, 1.00, 1.00 };
const float BUMP[32] = { 0.70, 0.90, 0.35, 0.06, 0.48, 0.45, 1.00, 1.20, 0.00, 0.60, 0.30, 0.20, 0.60, 0.50, 1.00, 0.00, 1.00, 0.60, 0.50, 1.00, 0.90, 0.90, 0.00, 0.50, 0.70, 0.70, 0.80, 0.60, 0.10, 0.15, 0.50, 0.50 };
const float SOAK[32] = { 0.30, 0.50, 0.10, 0.10, 1.00, 0.10, 1.00, 0.60, 0.00, 0.00, 0.20, 0.40, 0.90, 0.30, 0.40, 0.00, 0.50, 0.30, 0.00, 0.10, 0.10, 0.00, 0.00, 0.10, 0.10, 0.10, 0.10, 1.00, 0.00, 0.10, 0.20, 0.20 };

varying flat int kind;
varying vec3 world;
varying float up;

#include "rings.gdshaderinc"

void vertex() {
	kind = int(COLOR.a * 31.0 + 0.5);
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
		if (kind == 24) {
			// flannel checks
			vec2 q = fract(UV * 9.0);
			vec2 band = step(vec2(0.5), q);
			vec2 pin = step(vec2(0.70), q) * step(q, vec2(0.78));
			col *= mix(1.0, 0.34, (band.x + band.y) * 0.5);
			col = mix(col, vec3(0.42, 0.37, 0.27), clamp(pin.x + pin.y, 0.0, 1.0) * 0.55);
		} else if (kind == 25) {
			col = mix(col, vec3(0.55, 0.51, 0.42), step(0.5, fract(UV.y * 7.0)));
		} else if (kind == 26) {
			col *= 0.86 + 0.28 * step(0.5, fract((UV.x + UV.y) * 220.0)) * smoothstep(4.0, 1.0, dist);
		}
		if (kind == 16) {
			float mortar = smoothstep(0.76, 0.82, t.b);
			col = mix(col * (0.42 + t.b * 1.15), vec3(0.34, 0.31, 0.27), mortar * 0.8);
		} else if (kind == 9) {
			// blood under the skin shows where it is thin
			col *= mix(vec3(0.80, 0.62, 0.66), vec3(1.16, 1.16, 1.10), smoothstep(0.25, 0.7, t.b));
		} else {
			col *= 1.0 + (t.b - 0.5) * 0.95 * mix(0.35, 1.0, fade);
		}
		if (kind == 4 || kind == 27) {
			// the road: patched, oil-stained and polished by tyres, with dust creeping in from the sides
			bool main_road = abs(world.z) < 4.05;
			float across = main_road ? abs(world.z) : abs(world.x);
			float edge = (main_road ? 4.0 : 3.5) - across;
			vec4 big = texture(noise_tex, world.xz * 0.031);
			vec4 near = texture(noise_tex, world.xz * 0.17);
			float fix = smoothstep(0.60, 0.61, texture(noise_tex, floor(world.xz * vec2(0.31, 0.45)) * 0.137).r);
			float track = exp(-pow((abs(across - 2.0) - 0.75) * 3.2, 2.0));
			if (kind == 27) {
				col = mix(col, vec3(0.055), smoothstep(0.42, 0.62, near.r + (t.b - 0.5) * 0.5));
			} else {
				col *= mix(1.0, 0.62, fix * 0.8);
				col *= mix(1.0, 0.74, track * (0.5 + big.r));
				rough = mix(rough, 0.62, track * 0.7);
				float oil = smoothstep(0.70, 0.80, near.r) * smoothstep(2.6, 1.6, across);
				col *= 1.0 - oil * 0.55;
				rough = mix(rough, 0.35, oil);
			}
			float dust = smoothstep(0.62, 0.35, edge * 0.55 + near.r * 0.75 - big.r * 0.35 + 0.16);
			col = mix(col, vec3(0.265, 0.128, 0.066) * (0.7 + t.b * 0.6), dust * 0.85 * (1.0 - gfx_wet * 0.4));
		}
		rough = clamp(rough + (t.a - 0.5) * 0.45, 0.04, 1.0);
		if (kind == 3 || kind == 13) {
			// paint gives way to rust, worst down low
			float r = texture(surfaces, vec3(UV * 0.45 + 0.3, 3.0)).b;
			float worn = smoothstep(0.66, 0.78, r + (kind == 3 ? 0.10 * (1.0 - clamp(world.y, 0.0, 1.0)) : -0.03));
			col = mix(col, vec3(0.17, 0.065, 0.028) * (0.6 + r), worn);
			rough = mix(rough, 0.93, worn);
			metal = mix(metal, 0.1, worn);
		}
		if (kind == 0 || kind == 12 || kind == 16) {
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
		float pool = kind == 4 || kind == 27 ? smoothstep(0.46, 0.60, texture(noise_tex, world.xz * 0.045).r + (gfx_wet - 1.0) * 0.25) * smoothstep(0.95, 0.99, up) : 0.0;
		col *= mix(1.0, 0.55, wet);
		rough = mix(rough, 0.34, wet * 0.85);
		shine = mix(shine, 0.5, wet);
		if (pool > 0.0) {
			vec2 r = texture(noise_tex, world.xz * 0.9 + gfx_time * 0.11).rg - texture(noise_tex, world.xz * 0.9 - gfx_time * 0.13).rg;
			float off = length(VERTEX);
			if (off < 24.0 && gfx_rain > 0.02) {
				r += drop_rings(world.xz, gfx_time, gfx_rain) * 6.0 * smoothstep(24.0, 12.0, off);
			}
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
