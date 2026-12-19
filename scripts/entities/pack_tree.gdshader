// Block's pack trees near the camera (EntityViews._model_mmi for a
// `tree.<species>` model): the model's own look (albedo texture times colour,
// alpha scissor, roughness), shown only over a band of distances from the
// camera so the full model, its lighter version and the far view
// (tree_impostor.gdshader) hand over by an ordered dither instead of swapping
// (Block: trees shouldn't change as you get closer). Each instance fades as a
// whole, by its own distance; the far view uses the same ramp and dither, so
// the two cover every pixel exactly once.
// Deciduous leaves (`leafy` surfaces: the model's leaf texture) follow the
// season (question 202, season.gdshaderinc): they turn the species'
// `autumn_col` and fall leaf by leaf, leaving the twigs and limbs bare.
shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/world/season.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_tex = true;
// Voxel trees (question 702): each cell's colour is its vertex colour.
uniform bool use_vcol = false;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float scissor = 0.5;
uniform float roughness_v = 0.9;
// Shown from fade_in.x (nothing) to fade_in.y (all), hidden from fade_out.x
// (all) to fade_out.y (nothing). Distances in metres from the camera.
uniform vec2 fade_in = vec2(-2.0, -1.0);
uniform vec2 fade_out = vec2(100000.0, 100001.0);
uniform bool leafy = false;
uniform vec3 autumn_col = vec3(0.8, 0.6, 0.2);
uniform vec4 leaf_turn = vec4(0.2, 0.6, 0.45, 0.95);

varying flat float show_in;
varying flat float show_out;
varying vec3 leaf_pos;
varying flat float tree_seed;

float ramp(vec2 r, float d) {
	return clamp((d - r.x) / max(r.y - r.x, 0.001), 0.0, 1.0);
}

void vertex() {
	float d = distance(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	show_in = ramp(fade_in, d);
	show_out = ramp(fade_out, d);
	leaf_pos = VERTEX;
	tree_seed = fract(dot(MODEL_MATRIX[3].xz, vec2(0.1371, 0.0713)));
}

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}

void fragment() {
	float b = bayer4(FRAGCOORD.xy);
	if (b >= show_in || b < show_out) {
		discard;
	}
	vec4 c = albedo_color;
	if (has_tex) {
		c *= texture(albedo_tex, UV);
	}
	if (use_vcol) {
		c.rgb *= COLOR.rgb;
	}
	if (leafy) {
		// One number per small cell of the crown, so leaves go in clusters.
		float n = season_hash(floor(leaf_pos * 3.0) + tree_seed * 97.0);
		if (n < season_leaf_drop(leaf_turn) * 1.02) {
			discard;
		}
		c.rgb = season_leaf_colour(c.rgb, autumn_col, leaf_turn, fract(n * 7.13 + tree_seed));
	}
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = scissor;
	ROUGHNESS = roughness_v;
}
