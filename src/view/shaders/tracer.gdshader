// Glowing projectiles and tracers (instance colour, emissive).
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
varying vec4 v_col;
void vertex() {
	v_col = COLOR;
}
void fragment() {
	ALBEDO = v_col.rgb;
	EMISSION = v_col.rgb * 2.5;
}
