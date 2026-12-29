// Bark on the card trees' trunks (card_tree.gd): the species' own bark picture
// pulled to a muted colour, darker and cooler at the foot.
shader_type spatial;
#include "res://scripts/entities/tree_wind.gdshaderinc"
#include "res://scripts/world/world_origin.gdshaderinc"
#include "res://scripts/world/dreary.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(1.0);   // sRGB ratios

varying float above;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	above = wp.y - MODEL_MATRIX[3].y;
	VERTEX += transpose(mat3(MODEL_MATRIX)) * tree_sway(MODEL_MATRIX[3].xz + world_origin.xz, above);
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb * pow(tint, vec3(2.2));
	ALBEDO = dreary_look(c * mix(vec3(0.5, 0.54, 0.56), vec3(1.0), smoothstep(0.0, 1.2, above)));
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
}
