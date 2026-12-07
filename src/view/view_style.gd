class_name ViewStyle
extends RefCounted
## Shared look of the battlefield: late-afternoon desert light, dusty haze,
## army paint schemes (coherent military colours) and identification colours.

## Per army: main paint, camouflage tone, identification markings.
const PAINT_A := [Color(0.83, 0.73, 0.53), Color(0.6, 0.62, 0.48)]
const PAINT_B := [Color(0.64, 0.55, 0.39), Color(0.45, 0.47, 0.37)]
const TEAM := [Color(0.22, 0.47, 0.92), Color(0.86, 0.2, 0.13)]
const SKY_TOP := Color(0.36, 0.52, 0.72)
const SKY_HORIZON := Color(0.86, 0.74, 0.58)
const HAZE := Color(0.82, 0.7, 0.55)


static func paint_a(army: int) -> Color:
	return PAINT_A[army % 2] if army < 2 else PAINT_A[0].lerp(Color.from_hsv(army * 0.13, 0.4, 0.6), 0.5)


static func paint_b(army: int) -> Color:
	return PAINT_B[army % 2]


static func team(army: int) -> Color:
	if army < 2:
		return TEAM[army]
	return Color.from_hsv(fmod(army * 0.17 + 0.3, 1.0), 0.8, 0.9)


static func make_environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = SKY_TOP
	mat.sky_horizon_color = SKY_HORIZON
	mat.ground_horizon_color = SKY_HORIZON
	mat.ground_bottom_color = Color(0.45, 0.37, 0.28)
	mat.sun_angle_max = 20.0
	mat.sun_curve = 0.12
	sky.sky_material = mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.ambient_light_sky_contribution = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.3
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = HAZE
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.25
	env.fog_depth_begin = 60.0
	env.fog_depth_end = 520.0
	env.fog_depth_curve = 1.4
	env.fog_density = 0.35
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.06
	return env


static func make_sun() -> DirectionalLight3D:
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.88, 0.72)
	sun.light_energy = 1.35
	sun.rotation_degrees = Vector3(-38, -128, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 140.0
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.2
	return sun
