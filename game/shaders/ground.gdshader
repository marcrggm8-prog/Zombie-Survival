shader_type spatial;
// Red dirt with dry grass, sand and stones. Colour: r = may be lumpy,
// g = out in the hills, b = near the dam.
global uniform float gfx_time;
global uniform float gfx_wet;
global uniform float gfx_rain;
global uniform float gfx_detail;
global uniform float gfx_bumps;
uniform sampler2DArray surfaces : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 world;
varying vec3 mask;

#include "rings.gdshaderinc"

void vertex() {
	mask = COLOR.rgb;
	world = VERTEX;
	float lump = textureLod(noise_tex, VERTEX.xz * 0.031, 0.0).r + textureLod(noise_tex, VERTEX.xz * 0.11, 0.0).r * 0.5 - 0.75;
	VERTEX.y += clamp(lump * 0.18, -0.07, 0.03) * mask.r * gfx_bumps * (1.0 - mask.b);
	VERTEX.y += lump * 2.2 * mask.g * gfx_bumps;
}

void fragment() {
	vec3 face = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	vec3 up = (vec4(face, 0.0) * VIEW_MATRIX).xyz;
	float big = texture(noise_tex, world.xz * 0.0047).r;
	float mid = texture(noise_tex, world.xz * 0.028 + 0.3).r;
	float fine = texture(noise_tex, world.xz * 0.21).b;
	float dist = length(VERTEX);
	float fade = smoothstep(75.0, 15.0, dist);

	vec3 red = vec3(0.235, 0.100, 0.052);
	vec3 sand = vec3(0.42, 0.245, 0.115);
	vec3 straw = vec3(0.335, 0.262, 0.105);
	vec3 scrub = vec3(0.155, 0.150, 0.062);
	float g = smoothstep(0.40, 0.62, mid * 0.65 + big * 0.35 + (fine - 0.5) * 0.35);
	vec3 col = mix(red, sand, smoothstep(0.42, 0.68, big + (mid - 0.5) * 0.4));
	col = mix(col, straw, g * 0.85);
	// hills: scrub on the flats, bare rock where it is steep
	vec3 hill = mix(scrub, straw * 0.8, smoothstep(0.4, 0.7, mid));
	hill = mix(vec3(0.24, 0.125, 0.07), hill, smoothstep(0.78, 0.93, up.y + (mid - 0.5) * 0.15));
	col = mix(col, hill, mask.g * 0.85);
	// trampled, stained mud at the water's edge
	float damp = mask.b * smoothstep(1.2, 0.0, abs(min(world.y, 0.0)) * 0.2 + (mid - 0.5) * 0.7);
	col = mix(col, vec3(0.105, 0.066, 0.036), damp * 0.85);

	vec3 n = face;
	float rough = 0.96;
	if (gfx_detail > 0.5) {
		vec4 a = texture(surfaces, vec3(world.xz * 0.72, 6.0));
		vec4 b = texture(surfaces, vec3(world.zx * 0.093 + 0.37, 6.0));
		vec4 f = texture(surfaces, vec3(world.xz * 2.1 + 0.13, 6.0));
		float close = smoothstep(14.0, 2.0, dist);
		float tone = (a.b - 0.5) * fade * 0.7 + (b.b - 0.5) * 0.7 + (f.b - 0.5) * close * 0.6;
		col *= 1.0 + tone * 0.75;
		vec2 bump = ((a.rg * 2.0 - 1.0) * 0.6 * fade + (f.rg * 2.0 - 1.0) * 0.5 * close + (b.rg * 2.0 - 1.0).yx * 0.45) * mix(0.9, 0.35, mask.g);
		vec3 wn = normalize(up + vec3(bump.x, 0.0, bump.y));
		n = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
		rough = clamp(0.9 + (a.a - 0.5) * 0.3, 0.0, 1.0);
	}
	float wet = max(gfx_wet, damp * 0.75);
	col *= mix(1.0, 0.52, wet);
	rough = mix(rough, 0.55, wet);
	float pool = smoothstep(0.55, 0.64, texture(noise_tex, world.xz * 0.03 + 0.61).r + (gfx_wet - 1.0) * 0.3) * step(0.5, gfx_wet) * smoothstep(0.97, 0.995, up.y) * (1.0 - mask.g);
	if (pool > 0.0) {
		vec2 r = texture(noise_tex, world.xz * 0.9 + gfx_time * 0.11).rg - texture(noise_tex, world.xz * 0.9 - gfx_time * 0.13).rg;
		if (dist < 24.0 && gfx_rain > 0.02) {
			r += drop_rings(world.xz, gfx_time, gfx_rain) * 6.0 * smoothstep(24.0, 12.0, dist);
		}
		n = normalize(mix(n, (VIEW_MATRIX * vec4(normalize(vec3(r.x * 0.05 * gfx_rain, 1.0, r.y * 0.05 * gfx_rain)), 0.0)).xyz, pool));
		rough = mix(rough, 0.04, pool);
		col = mix(col, vec3(0.06, 0.036, 0.02), pool * 0.7);
	}
	NORMAL = n;
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.2, 0.5, wet);
}
