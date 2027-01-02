shader_type canvas_item;
render_mode blend_add;
// Looking towards the sun: a veil of light, fine rays and faint rings in the eye.
// How much shows is read from the picture itself, so leaves, roofs and clouds all block it.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 sun = vec2(0.5);
uniform float aspect = 1.78;
uniform vec3 tint = vec3(1.0, 0.9, 0.7);
uniform float power = 1.0;
varying flat float seen;

void vertex() {
	float s = 0.0;
	for (int i = 0; i < 9; i++) {
		float a = float(i) * 2.4;
		vec2 p = sun + vec2(cos(a) / aspect, sin(a)) * 0.0035 * sqrt(float(i));
		if (p.x > 0.0 && p.x < 1.0 && p.y > 0.0 && p.y < 1.0) {
			vec3 c = textureLod(screen, p, 0.0).rgb;
			s += smoothstep(0.86, 0.99, max(c.r, c.g));
		}
	}
	seen = s / 9.0;
}

float ring(vec2 uv, vec2 at, float r, float soft) {
	float d = length((uv - at) * vec2(aspect, 1.0));
	return smoothstep(r, r - soft, d) * (0.35 + 0.65 * smoothstep(r - soft * 5.0, r - soft, d));
}

void fragment() {
	if (seen * power < 0.01) {
		discard;
	}
	vec2 d = (UV - sun) * vec2(aspect, 1.0);
	float r = length(d);
	float a = atan(d.y, d.x);
	float rays = pow(abs(sin(a * 3.0 + 0.5)), 28.0) * 0.5 + pow(abs(sin(a * 7.0 + 1.7)), 14.0) * 0.18;
	float veil = 0.16 / (1.0 + r * r * 22.0) + 0.10 * exp(-r * 9.0) + rays * exp(-r * 6.5) * 0.22;
	vec3 col = tint * veil;
	// reflections strung out through the middle of the view
	vec2 mid = vec2(0.5) - sun;
	col += vec3(0.20, 0.55, 0.40) * ring(UV, sun + mid * 1.35, 0.050, 0.012) * 0.035;
	col += vec3(0.60, 0.35, 0.18) * ring(UV, sun + mid * 1.72, 0.095, 0.020) * 0.028;
	col += vec3(0.25, 0.35, 0.65) * ring(UV, sun + mid * 2.25, 0.032, 0.010) * 0.045;
	COLOR = vec4(col * seen * power, 1.0);
}
