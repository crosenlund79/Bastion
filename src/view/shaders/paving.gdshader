// Bastion paving (Operation 002 #010): poured concrete slabs that follow the
// voxel terrain. One instance per terrain voxel; slab seams are drawn on the
// tile grid in world space, so four voxels read as one 1 x 1 slab. Freshly
// laid slabs glow light blue and cool to concrete (INSTANCE_CUSTOM.r holds the
// simulation time the slab was laid; `now` is the simulation time, so the
// cooling pauses with the game). Fog of war matches the terrain.
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform vec2 map_size = vec2(256.0, 256.0);
uniform float now = 0.0;
uniform float cool_time = 4.0;
uniform vec3 hot_colour : source_color = vec3(0.45, 0.85, 1.0);

varying vec3 wpos;
varying float laid;

float hash2(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	laid = INSTANCE_CUSTOM.r;
}

void fragment() {
	vec2 tile = floor(wpos.xz);
	vec2 g = fract(wpos.xz);
	float slab = hash2(tile);
	// Concrete: warm grey with per-slab tone, aggregate speckle and desert dust.
	vec3 c = vec3(0.2, 0.195, 0.185) * (0.85 + 0.25 * slab);
	c *= 0.93 + 0.1 * vnoise(wpos.xz * 6.0);
	c *= 1.0 - 0.06 * step(0.93, hash2(floor(wpos.xz * 9.0)));
	c = mix(c, vec3(0.62, 0.5, 0.36), 0.22 * vnoise(wpos.xz * 0.35) + 0.08 * vnoise(wpos.xz * 2.3));
	// Expansion joints on the tile grid, softer at distance.
	float e = min(min(g.x, 1.0 - g.x), min(g.y, 1.0 - g.y));
	float px = length(fwidth(wpos.xz));
	float joint = 1.0 - smoothstep(0.0, 0.035 + px * 0.6, e);
	c *= 1.0 - 0.38 * joint * (1.0 - smoothstep(0.15, 0.5, px));
	// Darker slab sides.
	if (abs(NORMAL.y) < 0.5) {
		c *= 0.62;
	}
	// Cooling glow.
	float age = now - laid;
	float heat = 1.0 - smoothstep(0.0, cool_time, age);
	vec4 fg = texture(fog_tex, wpos.xz / map_size);
	float grey = dot(c, vec3(0.3, 0.55, 0.15));
	c = mix(mix(vec3(grey) * 0.28, mix(vec3(grey), c, 0.35) * 0.55, fg.g), c, fg.r);
	ALBEDO = mix(c, hot_colour * 0.6, heat * 0.55);
	EMISSION = hot_colour * heat * heat * 1.6;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
}
