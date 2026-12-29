// The far view of a pack tree (EntityViews tiles, one quad per tree): the
// frame of the baked atlas (tools/trees/bake_impostors.gd) that faces the
// camera, the two nearest frames blended, lit by the baked model-space
// normals. The quad turns about the tree's own up axis toward the camera
// (toward the light in a shadow pass, so the shadow keeps the crown's shape).
// It fades in over fade_in by the same ramp and dither as pack_tree.gdshader,
// so the pack model and this view hand over without a swap.
// Deciduous species follow the season (question 202): the green of the
// baked leaves turns `autumn_col`, and as they fall the crown goes over, cell
// by cell, to `bare_tex`: the same frames baked without the leaves, so a far
// bare tree is its own limbs and twigs (Kyle, 2026-12-23; it used to keep one
// crown pixel in five as "twigs", which read as a see-through speckle).
shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/world/season.gdshaderinc"
#include "res://scripts/world/dreary.gdshaderinc"
#include "res://scripts/world/world_origin.gdshaderinc"
#include "res://scripts/entities/tree_wind.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// The bare tree in the same frames (the bake tools' `_bare.png`); a species
// without one keeps a thinned crown.
uniform sampler2D bare_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool has_bare = false;
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float frames = 16.0;
uniform float cols = 4.0;
uniform float half_w = 4.0;
uniform float y0 = 0.0;
uniform float y1 = 12.0;
uniform float roughness_v = 0.9;
// The model's own shine; a voxel tree's cells are matt (voxel_tree.gdshaderinc).
uniform float specular_v = 0.5;
// Pixels with less cover than this are cut out (textures.json impostor
// "scissor"; the built trees' fine sprays want less than the pack trees).
uniform float scissor = 0.5;
// Inside the crown the model shades itself; the far view darkens by the
// baked crown depth (normal alpha: 0 middle, 1 edge) toward inner_shade.
uniform float inner_shade = 0.6;
uniform float normal_flat = 0.5;
// Per species (textures.json impostor "shade"): evens the far view's overall
// brightness with the model's, measured side by side in the same light.
uniform float shade = 1.0;
uniform vec2 fade_in = vec2(21.0, 25.0);
uniform bool deciduous = false;
uniform vec3 autumn_col = vec3(0.8, 0.6, 0.2);
uniform vec4 leaf_turn = vec4(0.2, 0.6, 0.45, 0.95);
uniform vec3 twig_col = vec3(0.24, 0.21, 0.19);
// 1 where the near model bends in the wind (the voxel trees), else 0.
uniform float sway = 0.0;
// As on the voxel models: fine noise in place of the grid (on trial).
uniform bool noise_fade = false;
// Fresh spring leaves (Kyle, 2026-12-19): SeasonLook.model_lift().
uniform vec3 spring_lift = vec3(0.45, 1.22, 1.12);

varying flat float show_in;
varying flat float frame_a;
varying flat float frame_b;
varying flat float frame_t;
varying flat float tree_seed;

// The smallest a small clump of falling leaves is drawn, in pixels.
const float LEAF_CLUMP_PX = 5.0;

// Far trees stop swaying between these distances: a pixel of it only shimmers.
const vec2 SWAY_FAR_M = vec2(60.0, 100.0);

// Smooth noise, 0..1, one value a metre of `p`.
float clump_noise(vec2 p, float seed) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	float a = season_hash(vec3(i, seed));
	float b = season_hash(vec3(i + vec2(1.0, 0.0), seed));
	float c = season_hash(vec3(i + vec2(0.0, 1.0), seed));
	float d = season_hash(vec3(i + vec2(1.0, 1.0), seed));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float ramp(vec2 r, float d) {
	return clamp((d - r.x) / max(r.y - r.x, 0.001), 0.0, 1.0);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	tree_seed = fract(dot(origin.xz + world_origin.xz, vec2(0.1371, 0.0713)));
	show_in = ramp(fade_in, distance(origin, MAIN_CAM_INV_VIEW_MATRIX[3].xyz));
	// The camera of this pass (the light's in a shadow pass) in model space.
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec2 d = cam.xz;
	float len = length(d);
	d = len > 0.0001 ? d / len : vec2(0.0, 1.0);
	// Frame i was drawn from angle i * TAU / frames (sin = x, cos = z).
	float f = atan(d.x, d.y) / 6.28318530718 * frames;
	f = mod(f, frames);
	frame_a = floor(f);
	frame_t = f - frame_a;
	frame_b = mod(frame_a + 1.0, frames);
	vec3 right = vec3(d.y, 0.0, -d.x);
	VERTEX = right * mix(-half_w, half_w, UV.x) + vec3(0.0, mix(y1, y0, UV.y), 0.0);
	// The quad drawn into the shadow map stands on the same axis but faces the
	// light, so half the crown lay in its shadow, with a straight line down the
	// middle, plain to see now that far views start at 25 m (Kyle's voxel
	// trees, 2026-12-28). In that pass it leans away from the light, which
	// leaves the shadow it throws where it was and the crown in front of it.
	if (distance(CAMERA_POSITION_WORLD, MAIN_CAM_INV_VIEW_MATRIX[3].xyz) > 0.01) {
		VERTEX -= normalize((inverse(MODEL_MATRIX) * vec4(CAMERA_DIRECTION_WORLD, 0.0)).xyz) * half_w * (0.4 + 1.3 * (1.0 - UV.y));
	}
	// The top of the quad leans with the wind as the model's crown does
	// (0.8: a straight lean meets the model's curved bend mid-crown).
	float lean = sway * (1.0 - smoothstep(SWAY_FAR_M.x, SWAY_FAR_M.y, distance(origin, MAIN_CAM_INV_VIEW_MATRIX[3].xyz)));
	if (lean > 0.0) {
		vec3 push = tree_sway(origin.xz + world_origin.xz, y1 * length(MODEL_MATRIX[1].xyz)) * (0.8 * lean * (1.0 - UV.y));
		mat3 m = mat3(MODEL_MATRIX);
		VERTEX += vec3(dot(m[0], push) / dot(m[0], m[0]), dot(m[1], push) / dot(m[1], m[1]), dot(m[2], push) / dot(m[2], m[2]));
	}
	NORMAL = vec3(d.x, 0.0, d.y);
	TANGENT = right;
	BINORMAL = vec3(0.0, 1.0, 0.0);
}

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}

vec2 cell_uv(float fr, vec2 uv) {
	float rows = ceil(frames / cols);
	vec2 cell = vec2(mod(fr, cols), floor(fr / cols));
	return (cell + clamp(uv, vec2(0.002), vec2(0.998))) / vec2(cols, rows);
}

void fragment() {
	// Which pixels the dither leaves out is decided here, but they go only at
	// the end: a discard before the texture reads leaves holes in the 2x2
	// pixel groups a graphics card takes mip levels from, and real cards then
	// read the wrong mip on the pixels kept, which showed as a dotted pattern
	// across crowns being handed over (Block, 2026-12-26; pack_tree.gdshader).
	float grid = noise_fade ? fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) : bayer4(FRAGCOORD.xy);
	bool dither_out = grid >= show_in;
	vec2 ua = cell_uv(frame_a, UV);
	vec2 ub = cell_uv(frame_b, UV);
	vec4 ca = texture(albedo_tex, ua);
	vec4 cb = texture(albedo_tex, ub);
	// Colour weighted by coverage, coverage the union of the two frames so
	// the crown doesn't thin out between them.
	float wa = ca.a * (1.0 - frame_t);
	float wb = cb.a * frame_t;
	float wsum = max(wa + wb, 0.0001);
	vec4 na4 = texture(normal_tex, ua);
	vec4 nb4 = texture(normal_tex, ub);
	float depth = (na4.a * wa + nb4.a * wb) / wsum;
	vec3 col = (ca.rgb * wa + cb.rgb * wb) / wsum;
	float alpha = max(ca.a, cb.a);
	// Read here, not inside the per-pixel choice below: a texture read in a
	// branch that differs between neighbouring pixels has no defined mip
	// level, and real graphics cards drew black specks along the edges of
	// the leaf clumps (Kyle's card, 2026-12-24; lavapipe drew them right).
	vec4 ba = vec4(0.0);
	vec4 bb = vec4(0.0);
	if (has_bare) {
		ba = texture(bare_tex, ua);
		bb = texture(bare_tex, ub);
	}
	if (deciduous) {
		float leaf = season_green(col);
		// Colour varies leaf cell by leaf cell; the leaves fall (and come
		// out) in soft-edged clumps about a metre across with smaller ones
		// inside, not in square cells: a part-leafed far crown thinned in
		// single dark pixels (Kyle, 2026-12-23: dark spots on far trees in
		// early spring). The small clumps fade out where they would be
		// under a few pixels.
		float hue_n = season_hash(vec3(floor(UV * 110.0), tree_seed * 61.0));
		vec2 m = UV * vec2(2.0 * half_w, y1 - y0);
		float fine_px = 0.3 / max(max(fwidth(m.x), fwidth(m.y)), 0.0001);
		float fine = clamp(fine_px / LEAF_CLUMP_PX, 0.0, 1.0) * 0.4;
		float n = mix(clump_noise(m, tree_seed * 61.0), clump_noise(m / 0.3, tree_seed * 17.0), fine);
		// Value noise bunches round 0.5: spread it so the fall runs evenly.
		n = clamp((n - 0.5) * 2.2 + 0.5, 0.0005, 0.9995);
		float drop = season_leaf_drop(leaf_turn);
		// Leaf pixels go as the leaves fall; what isn't green in the leafy
		// picture (limbs, shaded leaves) goes over at the end, so a bare
		// tree is the bare picture alone.
		if (has_bare && n < (leaf > 0.15 ? drop : smoothstep(0.7, 1.0, drop))) {
			float bwa = ba.a * (1.0 - frame_t);
			float bwb = bb.a * frame_t;
			col = (ba.rgb * bwa + bb.rgb * bwb) / max(bwa + bwb, 0.0001);
			// The nearer frame alone: the union of two frames' twigs would
			// double every branch between them.
			alpha = frame_t < 0.5 ? ba.a : bb.a;
			depth = 1.0;
		} else if (leaf > 0.15 && n < drop) {
			// No bare picture: the crown keeps about one in five pixels as dark twigs.
			if (fract(hue_n * 13.7) > 0.2 * smoothstep(0.0, 0.3, depth + 0.1)) {
				alpha = 0.0;
			}
			col = twig_col * mix(0.7, 1.1, fract(hue_n * 5.3));
		} else {
			col = mix(col, season_leaf_colour(season_spring_leaf(col, spring_lift), autumn_col, leaf_turn, fract(hue_n * 7.13)), leaf);
		}
	}
	ALBEDO = dreary_look(col * mix(inner_shade, 1.0, depth) * shade);
	ALPHA = alpha;
	ALPHA_SCISSOR_THRESHOLD = scissor;
	vec3 n = normalize((na4.rgb * wa + nb4.rgb * wb) / wsum * 2.0 - 1.0 + vec3(0.0001));
	// The baked leaf normals, part way back toward the quad's own so the
	// crown takes the light as evenly as the many-layered model does.
	NORMAL = normalize(mix(normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * n, 0.0)).xyz), NORMAL, normal_flat));
	ROUGHNESS = roughness_v;
	SPECULAR = specular_v;
	if (dither_out) {
		discard;
	}
}
