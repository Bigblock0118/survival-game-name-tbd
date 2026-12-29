// The voxel trees (Kyle, 2026-12-28; docs/design/voxel-trees.md; VoxelTrees).
// The mesh holds only the outer faces of the tree's cells, joined where they
// lie flat; each cell gets its own tone here, from where it is in the model,
// so a joined face still shows its cells. Shown over the same bands of
// distances as every pack tree (fade_dither.gdshaderinc).
// The card trees (Block, 2026-12-28; docs/design/card-trees.md) share all of
// it but the colour: CARD_WOOD wears the species' bark picture, CARD_LEAF a
// painted picture of leaves on flat cards.
#include "res://scripts/world/season.gdshaderinc"
#include "res://scripts/world/dreary.gdshaderinc"
#include "res://scripts/world/world_origin.gdshaderinc"
#include "res://scripts/entities/fade_dither.gdshaderinc"
#include "res://scripts/entities/tree_girth.gdshaderinc"
#include "res://scripts/entities/tree_wind.gdshaderinc"

// 0-3 lower bark, 4-7 upper bark, 8-11 leaf (data/voxel_trees.json).
uniform vec3 tones[12] : source_color;
uniform int pattern = 0;         // 0 furrowed, 1 birch, 2 smooth
uniform bool leaf = false;       // the leaf surface, else wood
uniform float cell_m = 0.1;      // the side of a cell, model units
uniform float leaf_seen = 1.0;   // 0 leaves the leaves out (the bare far pictures)
// A tree going over: nothing below the cut, and the surfaces that aren't
// this piece (the trunk goes when the log shows) left out.
uniform float cut_y = -1000.0;
uniform bool hidden = false;
uniform bool light_copy = false;   // the model for further off (VoxelTrees)
uniform float shadow_back = 0.15;  // metres
uniform vec3 still_at = vec3(0.0);   // where it stood (x, z) and 1
uniform bool deciduous = false;
uniform bool shoots = false;     // an evergreen with lime new shoots in spring
uniform vec3 autumn_col = vec3(0.8, 0.6, 0.2);
uniform vec4 leaf_turn = vec4(0.2, 0.6, 0.45, 0.95);
uniform vec3 spring_lift = vec3(0.45, 1.22, 1.12);
uniform int bake = 0;            // 0 the game; tools/trees/bake_voxel_trees.gd: 1 plain colour, 2 normals, 3 crown depth
// The crown's middle and half size, for the crown depth.
uniform vec3 crown_c = vec3(0.0, 6.0, 0.0);
uniform vec3 crown_r = vec3(3.0, 4.0, 3.0);
// Lighting on trial for one oak and one spruce (Block's tree audit,
// 2026-12-28). All off in the game until Block has seen the pictures.
uniform float crown_dome = 0.0;   // leaf light: 0 the cube's own face, 1 a rounded crown
uniform float dome_up = 0.6;      // how far the rounded crown's light tips toward the sky
uniform float leaf_back = 0.0;    // sun coming through the leaves
uniform float foot_dark = 0.0;    // wood darker toward the ground, the lowest metre
uniform bool noise_fade = false;  // fine noise for the hand-over dots, not the 4x4 grid

#ifdef CARD_WOOD
uniform sampler2D bark_tex : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
// A second bark where the mesh says (its red): a pine's upper, a birch's foot.
uniform sampler2D bark2_tex : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec3 bark_tint = vec3(1.0);   // linear, pulls the picture to its muted colour
uniform vec3 bark2_tint = vec3(1.0);
varying float bark_blend;
#endif
#ifdef CARD_LEAF
uniform sampler2D leaf_tex : source_color, filter_nearest_mipmap, repeat_disable;
// A card seen nearly edge on is a bright sliver: it thins away.
uniform vec2 edge_fade = vec2(0.08, 0.32);
varying flat vec3 card;   // light (halved), warmth, and when it falls
#endif

varying flat vec2 fade_show;
varying vec3 at;
varying flat vec3 face;
varying flat float upper;
varying flat float tree_seed;
varying float above;

float tone_noise(vec3 q) {
	vec3 i = floor(q);
	vec3 f = q - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(season_hash(i), season_hash(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(season_hash(i + vec3(0.0, 1.0, 0.0)), season_hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(season_hash(i + vec3(0.0, 0.0, 1.0)), season_hash(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(season_hash(i + vec3(0.0, 1.0, 1.0)), season_hash(i + vec3(1.0)), f.x), f.y), f.z);
}

void vertex() {
	at = VERTEX;   // before the push, so a cell keeps its tone on a thick trunk
	face = NORMAL;
	upper = COLOR.r;
#ifdef CARD_WOOD
	bark_blend = COLOR.r;
#endif
#ifdef CARD_LEAF
	card = COLOR.rgb;
#endif
	if (!leaf) {
		VERTEX = girth_push(VERTEX);
	}
	if (hidden) {
		VERTEX = vec3(0.0);
	}
	fade_show = fade_levels(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	if (light_copy) {
		// The lighter copy throws the shadow of the full model too, from right
		// by the camera on. Its 20 cm leaf cells stand proud of the 10 cm ones,
		// so there it moves away from the light, or the crown would be blotched.
		if (distance(CAMERA_POSITION_WORLD, MAIN_CAM_INV_VIEW_MATRIX[3].xyz) > 0.01) {
			fade_show.x = 1.0;
			if (leaf) {
				VERTEX -= normalize((inverse(MODEL_MATRIX) * vec4(CAMERA_DIRECTION_WORLD, 0.0)).xyz) * shadow_back;
			}
		} else if (fade_show.x <= 0.0) {
			VERTEX = vec3(0.0);   // nothing of it to see here
		}
	}
	// In steps, so a tree going over (its own place given) keeps its leaves.
	vec2 spot = still_at.z > 0.5 ? still_at.xy : MODEL_MATRIX[3].xz + world_origin.xz;
	tree_seed = floor(fract(dot(spot, vec2(0.1371, 0.0713))) * 64.0) / 64.0;
	if (bake == 0 && !hidden) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float up = wp.y - MODEL_MATRIX[3].y;
		above = up;
		vec3 push = tree_sway(spot, up);
		if (leaf) {
			push += leaf_flutter(wp + world_origin, up);
		}
		mat3 m = mat3(MODEL_MATRIX);
		VERTEX += vec3(dot(m[0], push) / dot(m[0], m[0]), dot(m[1], push) / dot(m[1], m[1]), dot(m[2], push) / dot(m[2], m[2]));
	}
}

vec3 bark_colour(vec3 cell) {
	int row = upper > 0.5 ? 4 : 0;
	if (pattern == 1 && row == 0) {   // white bark, dark dashes and a dark foot
		if ((cell.y + 0.5) * cell_m < 0.3 + 1.2 * season_hash(vec3(cell.x, 1.0, cell.z))) {
			return tones[1];
		}
		if (season_hash(vec3(floor(cell.x * 0.34), cell.y, floor(cell.z * 0.34))) > 0.86) {
			return tones[0];
		}
		return tones[2 + int(season_hash(cell) * 1.99)];
	}
	float t = pattern == 2 ? 0.3 + 0.4 * season_hash(cell)
		: season_hash(vec3(cell.x, floor(cell.y * 0.25 + season_hash(vec3(cell.x, 3.0, cell.z)) * 3.0), cell.z));
	return tones[row + int(t * 3.99)];
}

void fragment() {
	bool dither_out = noise_fade ? fade_hidden_noise(fade_show, FRAGCOORD.xy) : fade_hidden(fade_show, FRAGCOORD.xy);
	vec3 n = normalize(face);
	// The cell this face belongs to (a hair over the edge, or a face lying
	// exactly between two cells would flicker between them).
	vec3 cell = floor((at - n * cell_m * 0.5) / cell_m + 0.002);
	vec3 col;
#if defined(CARD_LEAF)
	if (leaf_seen < 0.5) {
		discard;
	}
	vec4 pic = texture(leaf_tex, UV);
	// Coverage thins out in the small mip levels: keep it up with distance.
	float cover = pic.a * (1.0 + max(textureQueryLod(leaf_tex, UV).y, 0.0) * 0.35);
	vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	cover *= smoothstep(edge_fade.x, edge_fade.y, abs(dot(flat_n, VIEW)));
	ALPHA = cover;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	vec3 warmth = mix(vec3(0.88, 0.96, 1.05), vec3(1.14, 1.06, 0.9), card.g);
	col = pic.rgb * card.r * 2.3 * warmth;
	if (bake == 0) {
		if (deciduous) {
			// Leaves go a card at a time.
			if (fract(card.b + tree_seed * 7.31) < season_leaf_drop(leaf_turn) * 1.02) {
				discard;
			}
			col = season_leaf_colour(season_spring_leaf(col, spring_lift), autumn_col, leaf_turn, fract(card.b * 7.13 + tree_seed));
		} else if (shoots && season_look.w > 0.0 && fract(card.b * 3.7) < SPRING_SPECK_SHARE) {
			col = season_spring_shoot(col, SPRING_SPECK_STRENGTH);
		}
	}
#elif defined(CARD_WOOD)
	col = mix(texture(bark_tex, UV).rgb * bark_tint, texture(bark2_tex, UV).rgb * bark2_tint, bark_blend);
	// Darker and cooler into the ground.
	col *= mix(vec3(0.5, 0.54, 0.56), vec3(1.0), smoothstep(0.0, 1.2, at.y));
#else
	if (leaf) {
		if (leaf_seen < 0.5) {
			discard;
		}
		// Light and dark masses a hand or two across, darker underneath.
		vec3 mid = (cell + 0.5) * cell_m;
		float mass = clamp((tone_noise(mid / 0.45) - 0.5) * 1.7 + 0.5, 0.0, 1.0);
		float t = season_hash(cell);
		col = tones[8 + int(t * 3.99)] * (0.62 + 0.48 * mass) * (0.92 + 0.08 * n.y);
		if (bake == 0) {
			if (deciduous) {
				// Leaves go in clumps of cells, whole cells at a time; both
				// copies of a tree cut on the same 20 cm lines.
				vec3 q = floor(mid / 0.2 + 0.002);
				float fall = 0.6 * season_hash(floor(q * 0.5) + tree_seed * 97.0) + 0.4 * season_hash(q + tree_seed * 61.0);
				fall = clamp((fall - 0.5) * 1.25 + 0.5, 0.0, 1.0);
				if (fall < season_leaf_drop(leaf_turn) * 1.02) {
					discard;
				}
				col = season_leaf_colour(season_spring_leaf(col, spring_lift), autumn_col, leaf_turn, fract(t * 7.13 + tree_seed));
			} else if (shoots && season_look.w > 0.0 && season_hash(cell + 31.0) < SPRING_SPECK_SHARE + 0.3 * n.y * n.y) {
				col = season_spring_shoot(col, SPRING_SPECK_STRENGTH);
			}
		}
	} else {
		col = bark_colour(cell);
	}
#endif
	if (at.y < cut_y || dither_out) {
		discard;
	}
	ROUGHNESS = 0.95;
#if defined(CARD_LEAF) || defined(CARD_WOOD)
	SPECULAR = 0.05;
#else
	SPECULAR = 0.1;
#endif
#ifdef CARD_LEAF
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;   // the rounded crown lights both sides alike
	}
#endif
	if (bake == 0) {
		if (leaf) {
			if (crown_dome > 0.0) {
				vec3 dome = normalize((at - crown_c) / crown_r + vec3(0.0, dome_up, 0.0));
				NORMAL = normalize(mix(NORMAL, normalize(mat3(VIEW_MATRIX) * (mat3(MODEL_MATRIX) * dome)), crown_dome));
			}
#ifdef CARD_LEAF
			BACKLIGHT = dreary_look(col) * 0.35;
#else
			BACKLIGHT = dreary_look(col * vec3(0.45, 0.55, 0.22) * leaf_back);
#endif
		} else {
			col *= 1.0 - foot_dark * (1.0 - smoothstep(0.0, 1.0, above));
		}
		ALBEDO = dreary_look(col);
	} else {
		ALBEDO = vec3(0.0);
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
		// A far crown is lit as a rounded mass: the cells' own six directions
		// come out as stripes when two pictures of it are blended.
		if (leaf) {
			n = normalize(n * 0.35 + normalize((at - crown_c) / crown_r) + vec3(0.0001));
		}
		vec3 out_c = n * 0.5 + 0.5;
		if (bake == 3) {
			out_c = vec3(clamp(length((at - crown_c) / crown_r), 0.05, 1.0));
		}
		EMISSION = bake == 1 ? col : season_to_linear(out_c);
	}
}
