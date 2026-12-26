// Block's pack trees near the camera (EntityViews._model_mmi for a
// `tree.<species>` model), and the plant and ground item models whose own
// material is a plain one (ModelFade): the model's own look (albedo texture
// times colour, alpha scissor, roughness), shown only over a band of distances from the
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
#include "res://scripts/world/world_origin.gdshaderinc"
#include "res://scripts/entities/fade_dither.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_tex = true;
// A pixel-art texture (a pack item whose material filters nearest): read
// crisp from `albedo_px` instead (ModelFade).
uniform sampler2D albedo_px : source_color, filter_nearest, repeat_enable;
uniform bool px_tex = false;
// Voxel trees (question 702): each cell's colour is its vertex colour.
uniform bool use_vcol = false;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float scissor = 0.5;
uniform float roughness_v = 0.9;
// fade_in, fade_out and fade_jitter (fade_dither.gdshaderinc): the band of
// distances from the camera a tree model is shown over. Trees use no jitter,
// so the far view's own copy of the ramp matches. A plant or item model
// carries its band per instance instead.
uniform bool leafy = false;
uniform vec3 autumn_col = vec3(0.8, 0.6, 0.2);
uniform vec4 leaf_turn = vec4(0.2, 0.6, 0.45, 0.95);
// Fresh spring leaves (Kyle, 2026-12-19): SeasonLook.model_lift().
uniform vec3 spring_lift = vec3(0.45, 1.22, 1.12);
// Thick and thin trunks (TreeGirth): the model's trunk axis (centre x, z and
// radius) and heights, and each drawing's step. One mesh per model serves
// every step (the video memory pass, 2026-12-21).
uniform vec3 girth_axis = vec3(0.0);
uniform vec2 girth_y = vec2(0.0);
instance uniform float girth_k = 1.0;

varying flat vec2 fade_show;
varying vec3 leaf_pos;
varying flat float tree_seed;

// TreeGirth.push(): the bark moves out by (k - 1) r, points further out
// less, none past 3.5 r, nothing above girth_y.y. Change both together.
vec3 girth_push(vec3 v) {
	float r = girth_axis.z;
	if (girth_k == 1.0 || r <= 0.0 || v.y >= girth_y.y) {
		return v;
	}
	vec2 off = v.xz - girth_axis.xy;
	float d = length(off);
	if (d < 0.0001 || d > r * 3.5) {
		return v;
	}
	float w = (1.0 - smoothstep(girth_y.x, girth_y.y, v.y)) * (1.0 - smoothstep(r * 1.5, r * 3.5, d)) * min(1.0, d / r);
	vec2 p = v.xz + off / d * (girth_k - 1.0) * r * w;
	return vec3(p.x, v.y, p.y);
}

void vertex() {
	VERTEX = girth_push(VERTEX);
	if (INSTANCE_CUSTOM.w >= 1000.0) {   // a plant or item model: its own band
		fade_show = fade_instance_levels(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz, INSTANCE_CUSTOM);
	} else {
		fade_show = fade_levels(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	}
	leaf_pos = VERTEX;
	tree_seed = fract(dot(MODEL_MATRIX[3].xz + world_origin.xz, vec2(0.1371, 0.0713)));
}

void fragment() {
	// Which pixels the dither leaves out is decided here, but they go only at
	// the end: a discard before the texture reads leaves holes in the 2x2
	// pixel groups a graphics card takes mip levels from, and real cards then
	// read the wrong mip on the pixels kept, which showed as a dotted pattern
	// across crowns being handed over (Block, 2026-12-26; fade_dither.gdshaderinc).
	bool dither_out = fade_hidden(fade_show, FRAGCOORD.xy);
	vec4 c = albedo_color;
	if (px_tex) {
		c *= texture(albedo_px, UV);
	} else if (has_tex) {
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
		c.rgb = season_leaf_colour(season_spring_leaf(c.rgb, spring_lift), autumn_col, leaf_turn, fract(n * 7.13 + tree_seed));
	}
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = scissor;
	ROUGHNESS = roughness_v;
	if (dither_out) {
		discard;
	}
}
