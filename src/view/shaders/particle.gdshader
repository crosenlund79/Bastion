// Billboard particles (smoke, dust, fire, flashes). Instance colour = tint and
// alpha; INSTANCE_CUSTOM.x = age 0..1, .y = random seed. Puffs are slightly
// pixelated to sit with the voxel art.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, unshaded;

uniform float additive = 0.0;
varying vec4 v_col;
varying vec4 v_custom;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	v_col = COLOR;
	v_custom = INSTANCE_CUSTOM;
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = floor(UV * 10.0) / 10.0 + 0.05;
	float d = length(uv - vec2(0.5)) * 2.0;
	float n = hash2(floor(UV * 10.0) + v_custom.y * 37.0);
	float a = (1.0 - smoothstep(0.45, 1.0, d + n * 0.25)) * v_col.a;
	if (a < 0.01) {
		discard;
	}
	vec3 c = v_col.rgb * (0.85 + 0.3 * n);
	if (additive > 0.5) {
		ALBEDO = vec3(0.0);
		EMISSION = c * 3.0 * a;
		ALPHA = a;
	} else {
		ALBEDO = c;
		ALPHA = a;
	}
}
