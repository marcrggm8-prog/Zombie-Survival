shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// A ball of burning fuel: boils outwards, goes from white through orange to soot.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float age = 0.0;      // 0 to 1
uniform float luck = 0.0;
varying vec3 at;

void vertex() {
	at = NORMAL;
	float n = textureLod(noise_tex, at.xy * 0.35 + at.z * 0.21 + luck + age * 0.15, 0.0).r;
	VERTEX *= 0.75 + n * 0.55;
}

void fragment() {
	float n = texture(noise_tex, at.xy * 0.45 + at.z * 0.31 + luck * 2.0 - vec2(0.0, age * 0.5)).r;
	float f = texture(noise_tex, at.yz * 1.1 + at.x * 0.7 + luck + age * 0.3).r;
	float heat = clamp(1.25 - age * 1.9 + (n - 0.5) * 1.5 + (f - 0.5) * 0.7, 0.0, 1.0);
	vec3 soot = vec3(0.035, 0.030, 0.028);
	vec3 col = mix(soot, vec3(1.6, 0.22, 0.02), smoothstep(0.15, 0.45, heat));
	col = mix(col, vec3(4.5, 1.7, 0.35), smoothstep(0.45, 0.75, heat));
	col = mix(col, vec3(9.0, 6.5, 3.2), smoothstep(0.8, 1.0, heat));
	float rim = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = col;
	ALPHA = clamp(smoothstep(0.0, 0.55, rim + n * 0.3) * smoothstep(1.0, 0.45, age + (1.0 - n) * 0.35), 0.0, 1.0);
}
