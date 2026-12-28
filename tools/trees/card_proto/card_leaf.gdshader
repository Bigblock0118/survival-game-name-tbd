// Painted leaf cards of the card-tree trial (card_tree.gd). The mesh's normals
// already round the crown; the sun comes through from behind.
shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/entities/tree_wind.gdshaderinc"
#include "res://scripts/world/world_origin.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float up = wp.y - MODEL_MATRIX[3].y;
	vec3 push = tree_sway(MODEL_MATRIX[3].xz + world_origin.xz, up) + leaf_flutter(wp + world_origin, up);
	VERTEX += transpose(mat3(MODEL_MATRIX)) * push;
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	// Coverage thins out in the small mip levels: keep it up with distance.
	float lod = textureQueryLod(albedo_tex, UV).y;
	ALPHA = c.a * (1.0 + max(lod, 0.0) * 0.3);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALBEDO = c.rgb * COLOR.r * 1.8;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;   // the rounded crown lights both sides alike
	}
	BACKLIGHT = ALBEDO * vec3(0.45, 0.55, 0.22) * 1.1;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
