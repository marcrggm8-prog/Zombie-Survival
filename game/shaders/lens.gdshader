shader_type canvas_item;
// Raindrops on the glass: beads that sit there and shrink, and a few that run down.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float amount = 0.0;
uniform float time = 0.0;
uniform float aspect = 1.78;

vec3 luck(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

vec3 beads(vec2 uv, float size) {
	vec2 p = uv * size;
	vec2 cell = floor(p);
	vec3 h = luck(cell);
	float age = fract(time * 0.11 * (0.6 + h.z) + h.x);
	vec2 d = fract(p) - (0.25 + 0.5 * h.yz);
	d.y *= 0.86;
	float r = 0.19 * h.x * smoothstep(0.0, 0.05, age) * (1.0 - age * 0.7) * step(h.y, amount * 0.55);
	if (r < 0.004) {
		return vec3(0.0);      // no bead here (and no dividing by nothing)
	}
	float in_ = 1.0 - smoothstep(r * 0.55, r, length(d));
	return vec3(d / max(r, 0.001) * in_, in_);
}

vec3 runners(vec2 uv) {
	vec2 p = uv * vec2(11.0, 1.35);
	float column = floor(p.x);
	vec3 h = luck(vec2(column, 3.0));
	p.y += h.y * 5.0;
	float turn = time * (0.10 + 0.10 * h.z) + h.x * 7.0;
	float row = floor(p.y - turn);
	vec3 k = luck(vec2(column, row));
	float y = fract(p.y - turn);
	float wobble = sin(uv.y * 23.0 + k.x * 9.0) * 0.07 + sin(uv.y * 51.0 + k.y * 7.0) * 0.03;
	float x = fract(p.x) - 0.5 - (k.z - 0.5) * 0.45 - wobble;
	float on = step(k.x, amount * 0.45);
	vec2 d = vec2(x, (y - 0.85) * 6.0);
	float head = 1.0 - smoothstep(0.09, 0.17, length(d));
	float tail = (1.0 - smoothstep(0.02, 0.07, abs(x))) * smoothstep(0.2, 0.84, y) * step(y, 0.85);
	return vec3(vec2(x * 7.0, d.y * 4.0) * head + vec2(x * 9.0, 0.0) * tail * 0.6, max(head, tail * 0.55)) * on;
}

void fragment() {
	vec2 uv = vec2(UV.x * aspect, UV.y);
	vec3 a = beads(uv, 15.0);
	vec3 b = beads(uv + 3.7, 27.0);
	vec3 c = runners(uv);
	vec2 bend = a.xy + b.xy * 0.7 + c.xy;
	float drop = clamp(a.z + b.z + c.z, 0.0, 1.0);
	if (drop < 0.01) {
		discard;
	}
	vec3 col = textureLod(screen, SCREEN_UV - bend * vec2(0.055 / aspect, 0.055) , 1.2).rgb;
	col *= 1.0 + 0.16 * clamp(-bend.y, -1.0, 1.0);
	COLOR = vec4(col, drop * 0.92);
}
