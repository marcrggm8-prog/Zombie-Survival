shader_type canvas_item;
// Darker, slightly warm corners, and optional moving grain.
uniform float grain = 0.0;

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float edge = smoothstep(0.55, 1.65, length(q * vec2(1.0, 0.92)));
	float a = edge * 0.52;
	vec3 col = vec3(0.020, 0.012, 0.010);
	float g = fract(sin(dot(floor(FRAGCOORD.xy / 1.5) + floor(TIME * 24.0) * 7.13, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	float ga = abs(g) * 0.075 * grain;
	COLOR = vec4(mix(col, vec3(step(0.0, g)), ga / max(a + ga, 0.0001)), a + ga);
}
