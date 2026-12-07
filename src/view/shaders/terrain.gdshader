// Bastion voxel terrain. Faces are greedy-merged; the per-voxel look
// (colour jitter, bevel, sandstone strata on cliff faces) is reconstructed
// from world coordinates. Fog of war and map overlays are sampled from
// textures covering the whole map.
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform sampler2D fog_tex : filter_linear, repeat_disable;      // R visible, G explored
uniform sampler2D overlay_tex : filter_linear, repeat_disable;  // RGBA overlay
uniform float overlay_alpha = 0.0;
uniform vec2 map_size = vec2(256.0, 256.0);
uniform float voxel_h = 0.5;   // horizontal voxel size
uniform float voxel_v = 0.25;  // vertical voxel size
uniform float fog_enabled = 1.0;
uniform float grid_alpha = 0.0; // construction grid (tile lines)

varying vec3 wpos;
varying vec3 wnrm;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

float hash2(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash2(i);
	float b = hash2(i + vec2(1.0, 0.0));
	float c = hash2(i + vec2(0.0, 1.0));
	float d = hash2(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = NORMAL;
}

void fragment() {
	vec3 base = to_linear(COLOR.rgb);
	vec3 n = wnrm;
	vec2 cell;
	vec2 f;
	float shade = 1.0;
	float bev = 0.22;
	vec3 c;
	if (n.y > 0.5) {
		vec2 q = wpos.xz / voxel_h;
		cell = floor(q);
		f = fract(q);
		float rnd = hash2(cell);
		float big = vnoise(wpos.xz * 0.03) * 0.55 + vnoise(wpos.xz * 0.11) * 0.3 + vnoise(wpos.xz * 0.6) * 0.15;
		c = base * (0.95 + 0.1 * rnd);
		c *= mix(vec3(1.1, 0.97, 0.88), vec3(0.88, 0.9, 0.96), big);
		c *= 0.92 + 0.12 * vnoise(wpos.xz * 1.7);
		bev = 0.07;
		// pebbles and darker grains
		c *= 1.0 - step(0.975, rnd) * 0.12;
		// subtle wind ripples
		c *= 1.0 - 0.04 * smoothstep(0.6, 1.0, sin(wpos.x * 2.1 + wpos.z * 0.9 + big * 6.0));
	} else {
		float horiz = abs(n.x) > 0.5 ? wpos.z : wpos.x;
		vec2 q = vec2(horiz / voxel_h, wpos.y / voxel_v);
		cell = floor(q);
		f = fract(q);
		float rnd = hash2(cell + vec2(n.x * 17.0, n.z * 31.0));
		// sandstone strata: bands by height with slow lateral drift
		float band = floor((wpos.y + vnoise(vec2(horiz * 0.08, 3.0)) * 0.6) / voxel_v);
		float bh = hash2(vec2(band, 7.0));
		vec3 s1 = vec3(0.62, 0.38, 0.25);
		vec3 s2 = vec3(0.76, 0.56, 0.37);
		vec3 s3 = vec3(0.85, 0.72, 0.53);
		vec3 s4 = vec3(0.5, 0.33, 0.23);
		vec3 sc = bh < 0.3 ? s1 : (bh < 0.6 ? s2 : (bh < 0.85 ? s3 : s4));
		c = mix(base, to_linear(sc), 0.75) * (0.86 + 0.22 * rnd);
		shade = n.y < -0.5 ? 0.5 : 0.92;
	}
	// voxel bevel, fading with distance
	vec2 e2 = min(f, 1.0 - f);
	float edge = min(e2.x, e2.y);
	float px = length(fwidth(f));
	float show = 1.0 - smoothstep(0.3, 0.65, px);
	c *= 1.0 - bev * show * (1.0 - smoothstep(0.0, 0.12, edge));
	c *= shade;
	// construction grid
	if (grid_alpha > 0.0 && n.y > 0.5) {
		vec2 g = fract(wpos.xz);
		float gl = 1.0 - smoothstep(0.0, 0.04, min(min(g.x, 1.0 - g.x), min(g.y, 1.0 - g.y)));
		c = mix(c, vec3(0.05, 0.25, 0.1), gl * grid_alpha * 0.6);
	}
	// overlay
	vec2 muv = wpos.xz / map_size;
	if (overlay_alpha > 0.0) {
		vec4 ov = texture(overlay_tex, muv);
		c = mix(c, ov.rgb, ov.a * overlay_alpha);
	}
	// fog of war
	if (fog_enabled > 0.5) {
		vec4 fg = texture(fog_tex, muv);
		float vis = fg.r;
		float expl = fg.g;
		float grey = dot(c, vec3(0.3, 0.55, 0.15));
		vec3 remembered = mix(vec3(grey), c, 0.35) * 0.55;
		vec3 unknown = mix(vec3(grey), c, 0.2) * 0.28;
		c = mix(mix(unknown, remembered, expl), c, vis);
	}
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
