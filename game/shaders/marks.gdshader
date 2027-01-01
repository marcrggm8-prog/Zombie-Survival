shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Bullet holes, splats and scorches, all in one draw. INSTANCE_CUSTOM: kind, luck, when it was made.
global uniform float gfx_time;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying flat vec4 what;

void vertex() {
	what = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float r = length(p);
	float n = texture(noise_tex, vec2(cos(a), sin(a)) * 0.13 + what.y * 7.0).r;
	float f = texture(noise_tex, UV * 0.5 + what.y * 3.0).r;
	vec3 col = vec3(0.01);
	float al = 0.0;
	float rough = 0.95;
	if (what.x < 0.5) {
		// a hole with a chipped, paler rim
		float hole = smoothstep(0.24, 0.17, r);
		float rim = smoothstep(0.42 + n * 0.45, 0.25, r);
		float cracks = smoothstep(0.90, 0.98, abs(sin(a * 2.5 + what.y * 20.0 + n * 3.0))) * smoothstep(1.0, 0.3, r);
		col = mix(vec3(0.34, 0.31, 0.27) * (0.6 + f * 0.6), vec3(0.008), max(hole, cracks * 0.8));
		al = max(max(hole, rim * 0.75), cracks * 0.45);
	} else if (what.x < 1.5) {
		float edge = 0.38 + n * 0.62;
		float body = smoothstep(edge, edge - 0.10, r);
		vec2 q = fract(UV * 5.0 + what.y * 11.0) - 0.5;
		float luck = fract(sin(dot(floor(UV * 5.0 + what.y * 11.0), vec2(12.9, 78.2))) * 43758.5);
		float spots = smoothstep(0.20 * luck, 0.20 * luck - 0.06, length(q)) * step(0.45, luck) * smoothstep(1.0, 0.7, r);
		al = max(body, spots) * 0.86;
		col = vec3(0.085, 0.010, 0.008) * (0.6 + f * 0.7);
		rough = 0.28;
	} else if (what.x > 2.5) {
		// goo: a wet blob with a thick rim, lumps, and bubbles in it
		float edge = 0.30 + smoothstep(0.25, 0.75, n) * 0.62;
		float lump = smoothstep(edge, edge - 0.34, r);
		float e = 0.02;
		float h = lump + texture(noise_tex, UV * 0.9 + what.y).r * 0.5;
		vec2 g = vec2(h - texture(noise_tex, (UV + vec2(e, 0.0)) * 0.9 + what.y).r * 0.5 - smoothstep(edge, edge - 0.34, length(p + vec2(e * 2.0, 0.0))),
				h - texture(noise_tex, (UV + vec2(0.0, e)) * 0.9 + what.y).r * 0.5 - smoothstep(edge, edge - 0.34, length(p + vec2(0.0, e * 2.0))));
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(g.x, 0.10, g.y)), 0.0)).xyz);
		vec2 cell = UV * 9.0 + what.y * 5.0;
		float pick = fract(sin(dot(floor(cell), vec2(41.3, 17.9))) * 9173.3);
		float ring = length(fract(cell) - 0.5) - 0.28 * fract(pick + gfx_time * (0.2 + pick * 0.3));
		col = mix(vec3(0.045, 0.085, 0.008), vec3(0.20, 0.31, 0.03), lump * (0.4 + f * 0.8));
		col += vec3(0.10, 0.14, 0.02) * smoothstep(0.05, 0.0, abs(ring)) * step(0.6, pick) * lump;
		al = smoothstep(edge, edge - 0.06, r) * 0.94;
		rough = 0.12;
	} else {
		float edge = 0.55 + n * 0.5;
		al = smoothstep(edge, edge * 0.25, r) * (0.55 + f * 0.45) * 0.93;
		col = vec3(0.012, 0.010, 0.009);
	}
	float age = gfx_time - what.z;
	al *= smoothstep(150.0, 120.0, age);
	ALBEDO = col;
	ALPHA = clamp(al, 0.0, 1.0);
	ROUGHNESS = rough;
	SPECULAR = 0.4;
}
