shader_type spatial;
render_mode cull_disabled;
// Grass, bushes, reeds and flowers: bend with the wind, lean away from you,
// and shrink into the ground at the edge of sight instead of popping.
global uniform float gfx_time;
global uniform float gfx_wet;
global uniform vec2 gfx_wind;
global uniform vec3 gfx_player;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float sway = 1.0;
uniform float reach = 70.0;
uniform bool far_only = false;
global uniform vec4 gfx_hole;
uniform sampler2D dug_tex : repeat_disable, filter_nearest;      // white where somebody has dug
const float MAP = 456.0;

void vertex() {
	COLOR.rgb = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	vec3 root = MODEL_MATRIX[3].xyz;
	float h = UV.y;
	float patch_tone = textureLod(noise_tex, root.xz * 0.021, 0.0).r;
	COLOR.rgb *= mix(vec3(0.72, 0.86, 0.66), vec3(1.22, 1.08, 0.92), smoothstep(0.3, 0.7, patch_tone));
	COLOR.rgb *= mix(0.55, 1.0, smoothstep(0.0, 0.22, h));      // dark down at the roots
	float gust = textureLod(noise_tex, root.xz * 0.013 - gfx_wind * gfx_time * 0.045, 0.0).r;
	float flutter = sin(gfx_time * 3.3 + root.x * 1.7 + root.z * 1.3) * 0.5 + sin(gfx_time * 7.1 + root.x * 5.0) * 0.2;
	vec2 bend = gfx_wind * (smoothstep(0.35, 0.75, gust) * 0.55 + flutter * 0.10) * sway;
	vec2 off = root.xz - gfx_player.xz;
	float pd = length(off);
	bend += off / max(pd, 0.05) * smoothstep(0.95, 0.15, pd) * 0.9 * min(sway * 1.5, 1.0) * step(abs(root.y - gfx_player.y), 1.6);
	float k = h * h / (h + 0.25);
	vec3 push = vec3(bend.x, -0.35 * dot(bend, bend), bend.y) * k * 1.6;
	float shrink = smoothstep(reach, reach * 0.72, distance(root, CAMERA_POSITION_WORLD));
	if (max(abs(root.x), abs(root.z)) < MAP * 0.5) {      // further out the plants are simply taken away
		shrink *= step(textureLod(dug_tex, root.xz / MAP + 0.5, 0.0).r, 0.5);
	}
	if (far_only && root.x > gfx_hole.x && root.z > gfx_hole.y && root.x < gfx_hole.z && root.z < gfx_hole.w) {
		shrink = 0.0;
	}
	VERTEX *= shrink;
	VERTEX += (transpose(mat3(MODEL_MATRIX)) * push) / max(dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), 0.01) * shrink;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;     // light both sides of a blade the same
	}
	ALBEDO = COLOR.rgb * mix(1.0, 0.65, gfx_wet);
	ROUGHNESS = mix(0.85, 0.45, gfx_wet);
	SPECULAR = 0.2;
	BACKLIGHT = COLOR.rgb * 0.5;
}
