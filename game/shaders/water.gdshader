shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_always, ambient_light_disabled;
// Muddy farm-dam water: see-through at the edge, mirror-like at a glance.
global uniform float gfx_time;
global uniform float gfx_rain;
global uniform float gfx_day;
global uniform vec2 gfx_wind;
global uniform vec3 gfx_player;
uniform sampler2D ripples : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D mirror : repeat_disable, filter_linear;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform bool mirror_on = false;
varying vec3 world;

vec2 rings(vec2 p, float speed) {
	// one raindrop ring per square, each on its own timer
	vec2 cell = floor(p);
	float rnd = fract(sin(dot(cell, vec2(12.99, 78.23))) * 43758.5);
	float t = fract(gfx_time * speed + rnd);
	vec2 d = fract(p) - 0.5 - (vec2(rnd, fract(rnd * 17.3)) - 0.5) * 0.4;
	float r = length(d);
	float w = sin((r - t * 0.45) * 55.0) * smoothstep(0.09, 0.0, abs(r - t * 0.45)) * (1.0 - t);
	return d / max(r, 0.01) * w;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 w = world.xz;
	vec2 n = texture(ripples, w * 0.21 + gfx_wind * gfx_time * 0.022).rg + texture(ripples, w * 0.47 - gfx_wind.yx * gfx_time * 0.031).rg - 1.0;
	n *= 0.30 + 0.12 * length(gfx_wind);
	if (gfx_rain > 0.01) {
		n += (rings(w * 2.3, 1.7) + rings(w * 3.1 + 7.7, 2.1)) * gfx_rain * 0.7;
	}
	// a wake around anyone wading
	float pd = distance(w, gfx_player.xz);
	n += (w - gfx_player.xz) / max(pd, 0.1) * sin(pd * 9.0 - gfx_time * 7.0) * exp(-pd * 1.1) * 0.35 * step(gfx_player.y, 0.0);
	vec3 up = normalize(vec3(n.x * 0.35, 1.0, n.y * 0.35));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);

	// how far down is the mud?
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float thick = max(0.0, length(v.xyz / v.w) - length(VERTEX));
	vec2 bent = SCREEN_UV + n * 0.03 * clamp(thick, 0.0, 1.0);
	float d2 = texture(depth_tex, bent).r;
	if (d2 > FRAGCOORD.z) {
		bent = SCREEN_UV;          // that was something in front of the water
	}
	vec3 below = texture(screen, bent).rgb;
	float murk = 1.0 - exp(-thick * 1.7);
	vec3 mud = vec3(0.115, 0.088, 0.045) * mix(0.10, 1.0, gfx_day);
	below = mix(below, mud, murk);

	float fres = 0.03 + 0.97 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	vec3 shine = mix(vec3(0.05, 0.07, 0.10), vec3(0.55, 0.66, 0.78), gfx_day);
	if (mirror_on) {
		vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + vec2(n.x * 0.035, -abs(n.y) * 0.05);
		shine = texture(mirror, clamp(uv, 0.001, 0.999)).rgb;
	}
	float edge = smoothstep(0.10, 0.0, thick) * smoothstep(0.35, 0.7, texture(noise_tex, w * 0.8 + n * 0.1).r);
	ALBEDO = vec3(0.0);
	EMISSION = mix(below, shine, clamp(fres * 1.15, 0.0, 0.92)) + edge * vec3(0.30, 0.27, 0.2) * mix(0.1, 0.6, gfx_day);
	ROUGHNESS = 0.08;
	SPECULAR = 0.5;
	METALLIC = 0.0;
	ALPHA = smoothstep(0.0, 0.05, thick);
}
