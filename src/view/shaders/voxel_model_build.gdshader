// Bastion voxel models under construction (Operation 002 #012): progressive
// reveal with a glowing edge. Back faces are drawn so the cut reads as solid.
shader_type spatial;
render_mode depth_draw_opaque, cull_disabled, specular_schlick_ggx;

#define BUILD
#include "res://src/view/shaders/voxel_model_core.gdshaderinc"
