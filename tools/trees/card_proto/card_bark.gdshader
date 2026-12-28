// Trial bark on the card trees' trunks (card_tree.gd), darker at the foot.
shader_type spatial;
#include "res://scripts/entities/tree_wind.gdshaderinc"
#include "res://scripts/world/world_origin.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

varying float above;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	above = wp.y - MODEL_MATRIX[3].y;
	VERTEX += transpose(mat3(MODEL_MATRIX)) * tree_sway(MODEL_MATRIX[3].xz + world_origin.xz, above);
}

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb * mix(0.55, 1.0, smoothstep(0.0, 1.0, above));
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
