// Painted leaf cards of the card-tree trial (card_tree.gd): the blocks' hard
// pixels, the dreary day's drained colour, a crown rounded by its normals.
shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/entities/tree_wind.gdshaderinc"
#include "res://scripts/world/world_origin.gdshaderinc"
#include "res://scripts/world/dreary.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap, repeat_disable;
// A card seen nearly edge on is a bright sliver: it thins away.
uniform vec2 edge_fade = vec2(0.08, 0.32);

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
	ALPHA = c.a * (1.0 + max(lod, 0.0) * 0.35);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	ALPHA *= smoothstep(edge_fade.x, edge_fade.y, abs(dot(flat_n, VIEW)));
	vec3 warmth = mix(vec3(0.88, 0.96, 1.05), vec3(1.14, 1.06, 0.9), COLOR.g);
	ALBEDO = dreary_look(c.rgb * COLOR.r * 2.3 * warmth);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;   // the rounded crown lights both sides alike
	}
	BACKLIGHT = ALBEDO * 0.35;
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
}
