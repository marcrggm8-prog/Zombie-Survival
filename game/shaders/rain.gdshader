shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// One falling drop, or one droplet of splash.
global uniform float gfx_day;
global uniform float gfx_flash;
uniform float alpha = 0.3;
uniform bool face_camera = false;

void vertex() {
	if (face_camera) {
		float s = length(MODEL_MATRIX[0].xyz);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	}
}

void fragment() {
	float side = 1.0 - abs(UV.x * 2.0 - 1.0);
	float ends = smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.6, UV.y);
	// right in front of your eyes a drop would be a giant smear
	float near = smoothstep(0.5, 1.8, -VERTEX.z);
	ALBEDO = mix(vec3(0.16, 0.20, 0.28), vec3(0.80, 0.86, 0.92), gfx_day) + gfx_flash * 0.5;
	// clamped: 4x smoothing samples just outside the thin quad, where this would go negative and print black
	ALPHA = clamp(alpha * max(side, 0.0) * ends * near, 0.0, 1.0);
}
