// Bastion voxel models (units, structures, props) — shared code; included by
// voxel_model.gdshader and, with BUILD defined, voxel_model_build.gdshader.
// Vertex colour = voxel colour (sRGB) with baked AO in alpha (VoxelMesher),
// UV.x = material id (VoxelMat), UV.y = per-voxel random, UV2 = face corner.
// Bevel and per-voxel highlight adapted from VoxelRacing's voxel_model shader.
uniform float bevel = 0.3;
instance uniform vec4 paint_a : source_color = vec4(0.76, 0.66, 0.46, 1.0);
instance uniform vec4 paint_b : source_color = vec4(0.55, 0.47, 0.33, 1.0);
instance uniform vec4 team : source_color = vec4(0.25, 0.45, 0.85, 1.0);
instance uniform float damage = 0.0;      // 0 intact .. 1 burnt out
instance uniform float ghost = 0.0;       // remembered, not currently seen
instance uniform float build_h = 1000.0;  // construction: model-space height built so far
instance uniform float glow = 1.0;        // lights on (power)
instance uniform float highlight = 0.0;   // selection / hover rim
instance uniform vec4 hl_color : source_color = vec4(0.4, 0.9, 0.4, 1.0);

varying vec3 v_model;
#ifdef BUILD
// Progressive construction (Operation 002 #012). Revealed where
// dot(world - build_origin, build_axis) <= build_h: from the ground up for
// structures, front to back for vehicles. Rows near the edge glow light blue
// and cool with depth; the cut face glows like hot metal.
instance uniform vec4 build_origin = vec4(0.0);   // world point where the reveal starts
instance uniform vec4 build_axis = vec4(0.0, 1.0, 0.0, 0.0);
instance uniform float build_cool = 0.6;          // depth of the glowing band
instance uniform float work_heat = 1.0;           // 1 while work goes on, low when paused
varying vec3 v_world;
#endif

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	v_model = VERTEX;
#ifdef BUILD
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#endif
}

void fragment() {
#ifdef BUILD
	float bs = dot(v_world - build_origin.xyz, build_axis.xyz);
	if (bs > build_h) {
		discard;
	}
	float bdepth = build_h - bs;
#else
	if (v_model.y > build_h) {
		discard;
	}
#endif
	int m = int(UV.x + 0.5);
	float rnd = UV.y;
	vec3 c = to_linear(COLOR.rgb);
	float rough = 0.85;
	float metal = 0.0;
	vec3 emit = vec3(0.0);
	if (m == 2) {
		c *= to_linear(paint_a.rgb);
	} else if (m == 3) {
		c *= to_linear(paint_b.rgb);
	} else if (m == 4) {
		c *= to_linear(team.rgb);
		rough = 0.6;
	} else if (m == 5) {
		rough = 0.12;
		metal = 0.2;
	} else if (m == 6) {
		rough = 0.35;
		metal = 0.6;
	} else if (m == 7) {
		emit = vec3(1.0, 0.72, 0.38) * 2.2 * glow;
	} else if (m == 8) {
		emit = vec3(1.0, 0.12, 0.05) * 2.5 * glow * (0.55 + 0.45 * sin(TIME * 3.0 + rnd * 6.0));
	} else if (m == 9) {
		rough = 0.95;
	} else if (m == 10) {
		emit = vec3(0.3, 0.85, 1.0) * 1.4 * glow;
	}
	// Wear and damage: darken, scorch, expose metal.
	if (damage > 0.0) {
		float scorch = smoothstep(1.0 - damage, 1.0 - damage + 0.3, rnd);
		c = mix(c, vec3(0.03, 0.028, 0.025) * (0.6 + rnd), scorch * 0.9);
		emit *= 1.0 - damage;
	}
	// Bevel: each voxel reads as a small block; fades when voxels get tiny on screen.
	vec2 e2 = min(UV2, 1.0 - UV2);
	float edge = min(e2.x, e2.y);
	float px = length(fwidth(UV2));
	float show = 1.0 - smoothstep(0.35, 0.7, px);
	c *= 1.0 - bevel * show * (1.0 - smoothstep(0.0, 0.16, edge));
	c *= 1.0 + 0.07 * show * smoothstep(0.1, 0.18, edge) * (1.0 - smoothstep(0.22, 0.34, edge));
	if (ghost > 0.0) {
		float g = dot(c, vec3(0.3, 0.5, 0.2));
		c = mix(c, vec3(g) * 0.55, ghost);
		emit *= 1.0 - ghost;
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	emit += highlight * (0.25 + rim) * hl_color.rgb;
#ifdef BUILD
	vec3 hot = vec3(0.45, 0.85, 1.0);
	float heat = (1.0 - smoothstep(0.0, build_cool, bdepth)) * work_heat;
	c = mix(c, hot * 0.5, heat * 0.6);
	emit += hot * heat * heat * 2.2;
	if (!FRONT_FACING) {
		// Inside of the shell seen through the cut: a glowing cross-section.
		c = vec3(0.05, 0.1, 0.13);
		emit = hot * (0.35 + 0.9 * work_heat);
	}
#endif
	ALBEDO = c;
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.6;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = emit;
}
