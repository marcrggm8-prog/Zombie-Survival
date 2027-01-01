// Rings spreading where raindrops land. Gives the lean of the water surface.
vec2 drop_rings(vec2 at, float time, float rain) {
	vec2 lean = vec2(0.0);
	for (int layer = 0; layer < 2; layer++) {
		vec2 p = at * (layer == 0 ? 3.1 : 4.7) + float(layer) * 7.3;
		vec2 cell = floor(p);
		float h = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
		float clock = time * (0.9 + h * 0.5) + h * 9.0;
		float turn = floor(clock);
		float age = fract(clock);
		float h2 = fract(sin(dot(cell + turn * 1.7, vec2(269.5, 183.3))) * 43758.5453);
		float h3 = fract(h2 * 71.3);
		if (h2 > rain * 1.1) {
			continue;
		}
		vec2 d = fract(p) - (0.3 + 0.4 * vec2(h3, fract(h3 * 37.0)));
		float r = length(d);
		float wave = sin((r - age * 0.42) * 62.0) * smoothstep(0.07, 0.0, abs(r - age * 0.42)) * (1.0 - age) * (1.0 - age);
		lean += d / max(r, 0.01) * wave;
	}
	return lean;
}
