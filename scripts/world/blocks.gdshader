// Block faces: one Texture2DArray layer per block texture (BlockTextures).
// UV.x carries the layer from the mesher; texture coordinates come from the
// world position, 1 texture per 1 m block face, so a 0.5 m cell shows the
// matching quarter and cells line up with whole blocks. The vertex colour
// carries face shade and per-block tint (and the flat material colour on
// untextured faces, which sample layer 0, plain white). UV.y shifts side
// textures up (0.5 on a half-height ground block's sides, so its top edge
// shows the top of the side texture, such as the grass fringe). The vertex
// colour's alpha is the daylight share underground (caves), used as AO.
// On a top face UV.y instead carries a path edge (trails, ChunkMesher's
// _edge_code; Block, 2026-12-20): the wear of this top and of its 8
// neighbours' tops (grass, trodden grass, trail earth, packed earth), so
// their textures meet along a ragged border instead of a block's edge, and
// whether the path runs along z (its textures then turn a quarter).
shader_type spatial;

uniform sampler2DArray blocks : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// Ground wetness 0..1 after rain (WeatherView from Weather.ground_wet):
// upward faces darken and turn glossier, sides a little.
global uniform float rain_wet;
#include "res://scripts/world/season.gdshaderinc"
// Lying snow (Snow, SnowView; question 200): its depth in cm, and a cover map
// around the camera (R = height of the highest thing covering each 1 m
// column, from cover_origin over cover_size metres). A top face at or above
// its column's cover height is open to the sky and gets the snow.
uniform float snow_cm = 0.0;
uniform sampler2D cover : filter_nearest, repeat_disable;
uniform vec2 cover_origin = vec2(0.0);
uniform float cover_size = 96.0;

varying vec3 world_pos;
varying vec3 world_normal;
varying flat float layer;
varying flat float voff;

// Path edges (trails): the top texture layer of each wear, x grass,
// y trodden grass, z trail earth, w packed earth (ChunkMesher.worn_layers).
uniform vec4 worn_layers = vec4(0.0);
// How far (m) a path edge frays per step of wear between the two tops.
const float EDGE_FRAY = 0.3;
// Added to a path top's code on a path that runs along z: its trodden, trail
// and packed textures turn a quarter (they are drawn with the prints and
// blades along x; ChunkMesher.TURN_CODE, Block, question 1223).
const float TURN_CODE = 3906250.0;
// A diagonal path adds 2 * TURN_CODE (south-east) or 3 * TURN_CODE (north-east)
// instead: its tops read the diagonal drawings, `worn_diag_shift` layers on from
// each wear's layer, mirrored for north-east (question 1404).
uniform vec4 worn_diag_shift = vec4(0.0);
// Half the width (m) of the band a path runs on in across a corner where two
// of its tops meet only at that corner (question 2060).
const float BRIDGE_HW = 0.42;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
	layer = UV.x;
	voff = UV.y;
}

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float snow_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float snow_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(snow_hash(i), snow_hash(i + vec2(1.0, 0.0)), f.x),
		mix(snow_hash(i + vec2(0.0, 1.0)), snow_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Ragged edge noise, 0..1 around 0.5: soft lobes and small tufts.
float edge_noise(vec2 p) {
	float n = snow_noise(p * 2.3) * 0.55 + snow_noise(p * 6.7 + 17.0) * 0.3 + snow_noise(p * 17.0 + 41.0) * 0.15;
	return clamp(0.5 + (n - 0.5) * 1.7, 0.06, 0.94);
}

// A top face at a path edge: at each point the wear whose ground is nearest,
// pushed by a noise that lets the more worn ground reach into the less worn
// here and the other way there, so the border frays. Every face works it out
// from the same world position and the same neighbouring tops, so the frayed
// border runs on across blocks. Code: base-5 digits, own wear then the 8
// neighbours (ChunkMesher._edge_code). `turned`: the path runs along z, so the
// trodden, trail and packed layers are read a quarter turn round.
// `turn`: x 1 on a path along z (a quarter turn), y 1 on a diagonal path (the
// diagonal layers), z 1 on a north-east one (mirrored). Written with selects
// only, as the quarter turn always was: the same choices as branches on a
// whole number reset the AMD RX 5600 XT's driver (Kyle's PC, 2026-12-21).
vec3 layer_sample(int k, vec2 uv, vec2 gx, vec2 gy, vec3 turn) {
	bool worn = k >= 1;
	bool turned = worn && turn.x > 0.5;
	bool mirror = worn && turn.z > 0.5;
	vec4 pick = vec4(k == 0 ? 1.0 : 0.0, k == 1 ? 1.0 : 0.0, k == 2 ? 1.0 : 0.0, k == 3 ? 1.0 : 0.0);
	float lay = dot(worn_layers, pick) + (worn ? turn.y * dot(worn_diag_shift, pick) : 0.0);
	vec2 s = vec2(1.0, mirror ? -1.0 : 1.0);
	vec2 u = turned ? vec2(uv.y, -uv.x) : uv * s;
	vec2 dx = turned ? vec2(gx.y, -gx.x) : gx * s;
	vec2 dy = turned ? vec2(gy.y, -gy.x) : gy * s;
	return textureGrad(blocks, vec3(u, lay), dx, dy).rgb;
}

vec3 path_edge(vec3 own, vec2 uv, vec2 gx, vec2 gy, float code, vec3 turn) {
	float c = code - 1.0;
	float q = floor(c / 5.0 + 0.01);
	int own_w = int(c - q * 5.0 + 0.5);
	c = q;
	int lv[8];
	for (int i = 0; i < 8; i++) {
		q = floor(c / 5.0 + 0.01);
		lv[i] = int(c - q * 5.0 + 0.5);
		c = q;
	}
	vec2 f = fract(world_pos.xz);
	vec2 g = 1.0 - f;
	float dist[8] = float[8](g.x, f.x, g.y, f.y, length(g), length(vec2(f.x, g.y)), length(vec2(g.x, f.y)), length(f));
	// Corner joints (question 2060): where two tops of a path meet only at a
	// corner, the path runs on across the corner in a band BRIDGE_HW either
	// side of the line between them, so a path one block wide along a
	// diagonal reads as one band, not patches touching at points. A less worn
	// top whose two sides at a corner are the path (and the top across the
	// corner is its own ground) lets the band in; a path top whose corner
	// neighbour is the path and two sides there the other ground keeps that
	// ground out of the band. Both sides of a block's edge work out the same.
	float own_d = 0.0;
	vec4 band = vec4(9.0);
	for (int ci = 0; ci < 4; ci++) {
		int i = 4 + ci;
		int s1 = (ci == 0 || ci == 2) ? 0 : 1;
		int s2 = ci < 2 ? 2 : 3;
		int k = lv[s1];
		if (lv[i] != own_w || lv[s2] != k || k == 0) {
			continue;
		}
		vec2 cn = vec2(s1 == 0 ? 1.0 : 0.0, s2 == 2 ? 1.0 : 0.0);
		vec2 d = (cn * 2.0 - 1.0) * 0.70710678;
		if (k > own_w && k >= 2) {
			float b = BRIDGE_HW - dot(cn - f, d);
			own_d = max(own_d, b);
			band[k - 1] = min(band[k - 1], max(0.0, -b));
			dist[i] = max(dist[i], dot(cn - f, d) + BRIDGE_HW);
		} else if (k < own_w && own_w >= 2) {
			dist[s1] = max(dist[s1], BRIDGE_HW - dot(f - cn, vec2(d.x, -d.y)));
			dist[s2] = max(dist[s2], BRIDGE_HW - dot(f - cn, vec2(-d.x, d.y)));
		}
	}
	vec4 dl = band;
	dl[own_w - 1] = min(dl[own_w - 1], own_d);
	for (int i = 0; i < 8; i++) {
		if (lv[i] > 0) {
			int k = lv[i] - 1;
			dl[k] = min(dl[k], dist[i]);
		}
	}
	float own_lv = float(own_w);
	float nz = edge_noise(world_pos.xz) * 2.0 - 1.0;
	vec4 score = dl - EDGE_FRAY * nz * vec4(1.0, 2.0, 3.0, 4.0);
	int best = 0;
	for (int k = 1; k < 4; k++) {
		if (score[k] < score[best]) best = k;
	}
	int second = best == 0 ? 1 : 0;
	for (int k = 0; k < 4; k++) {
		if (k != best && score[k] < score[second]) second = k;
	}
	int own_k = int(own_lv + 0.5) - 1;
	vec3 a = best == own_k ? own : layer_sample(best, uv, gx, gy, turn);
	vec3 b = second == own_k ? own : layer_sample(second, uv, gx, gy, turn);
	vec3 col = mix(b, a, 0.5 + 0.5 * smoothstep(0.0, 0.05, score[second] - score[best]));
	// Grass at a path's edge is a little crushed and paler.
	float up = 9.0;
	for (int k = best + 1; k < 4; k++) {
		up = min(up, dl[k]);
	}
	return best < 2 ? mix(col, col * vec3(1.05, 1.02, 0.84), (1.0 - clamp(up / 0.5, 0.0, 1.0)) * 0.22) : col;
}

void fragment() {
	vec2 uv;
	vec3 n = world_normal;
	if (abs(n.y) > 0.5) {
		uv = vec2(world_pos.x, world_pos.z);
	} else if (abs(n.x) > 0.5) {
		uv = vec2(n.x > 0.0 ? -world_pos.z : world_pos.z, -(world_pos.y + voff));
	} else {
		uv = vec2(n.z > 0.0 ? world_pos.x : -world_pos.x, -(world_pos.y + voff));
	}
	// A path top that runs along z reads its own texture a quarter turn round;
	// one along a diagonal reads the diagonal drawing (mirrored for north-east).
	bool top = n.y > 0.5;
	bool mirror = top && voff >= TURN_CODE * 3.0;
	bool diag = top && voff >= TURN_CODE * 2.0;
	bool turned = top && voff >= TURN_CODE && !diag;
	float edge_code = mirror ? voff - TURN_CODE * 3.0 : (diag ? voff - TURN_CODE * 2.0 : (turned ? voff - TURN_CODE : voff));
	vec3 turn = vec3(turned ? 1.0 : 0.0, diag ? 1.0 : 0.0, mirror ? 1.0 : 0.0);
	vec2 flip = vec2(1.0, mirror ? -1.0 : 1.0);
	vec2 tuv = turned ? vec2(uv.y, -uv.x) : uv * flip;
	// Gradients taken outside the branch: a 2x2 pixel block can straddle faces.
	vec2 uv_dx = dFdx(uv);
	vec2 uv_dy = dFdy(uv);
<<<<<<< HEAD
	vec2 tuv_dx = uv_dx;
	vec2 tuv_dy = uv_dy;
	float tlayer = layer;
	if (mode == 1) {
		tuv = vec2(uv.y, -uv.x);
		tuv_dx = vec2(uv_dx.y, -uv_dx.x);
		tuv_dy = vec2(uv_dy.y, -uv_dy.x);
	} else if (mode >= 2) {
		// The own wear's diagonal layer: the shift of the wear this top is.
		// Grass has none, and keeps its texture as drawn: a grass top only
		// carries a diagonal for the band of path across its corner.
		float own_wear = floor(mod(edge_code - 1.0, 5.0) + 0.5);
		tlayer = layer + worn_diag_shift[int(own_wear) - 1];
		if (mode == 3 && own_wear > 1.5) {
			tuv.y = -uv.y;
			tuv_dx.y = -uv_dx.y;
			tuv_dy.y = -uv_dy.y;
		}
	}
	vec3 tex = textureGrad(blocks, vec3(tuv, tlayer), tuv_dx, tuv_dy).rgb;
=======
	vec2 tuv_dx = turned ? vec2(uv_dx.y, -uv_dx.x) : uv_dx * flip;
	vec2 tuv_dy = turned ? vec2(uv_dy.y, -uv_dy.x) : uv_dy * flip;
	// The own wear's diagonal layer: the shift of the wear this top is (the
	// code's last base-5 digit, 2 trodden, 3 trail, 4 packed).
	float own_c = edge_code - 1.0;
	float own_wear = own_c - floor(own_c / 5.0 + 0.01) * 5.0;
	float own_shift = own_wear > 3.5 ? worn_diag_shift.w : (own_wear > 2.5 ? worn_diag_shift.z : (own_wear > 1.5 ? worn_diag_shift.y : 0.0));
	vec3 tex = textureGrad(blocks, vec3(tuv, layer + (diag ? own_shift : 0.0)), tuv_dx, tuv_dy).rgb;
>>>>>>> origin/main
	if (n.y > 0.5 && voff >= 1.0) {
		tex = path_edge(tex, uv, uv_dx, uv_dy, edge_code, turn);
	}
	tex = season_dry(season_spring_grass(tex));   // fresh in early spring (question 910), straw in autumn and winter (question 202)
	float wet = rain_wet * (n.y > 0.5 ? 1.0 : 0.35);
	ALBEDO = tex * srgb_to_linear(COLOR.rgb) * (1.0 - 0.32 * wet);
	ROUGHNESS = mix(0.95, 0.45, wet);
	SPECULAR = mix(0.3, 0.45, wet);
	// Daylight reaching this face underground (caves, question 661; the
	// mesher's Caves.shade_vertices): sky light only, so a torch or fire
	// still lights the rock fully.
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.0;
	if (snow_cm > 0.05 && n.y > 0.5) {
		vec2 cuv = (world_pos.xz - cover_origin) / cover_size;
		if (cuv.x >= 0.0 && cuv.y >= 0.0 && cuv.x < 1.0 && cuv.y < 1.0
				&& world_pos.y >= texture(cover, cuv).r - 0.02) {
			// Patchy at first, whole once it is a few cm deep.
			float patch = snow_noise(world_pos.xz * 1.3) * 0.6 + snow_noise(world_pos.xz * 4.1) * 0.4;
			float cover_share = smoothstep(0.0, 1.0, snow_cm / 6.0 - patch * 0.9 + 0.2);
			vec3 snow = vec3(0.86, 0.89, 0.93) * (0.94 + 0.06 * snow_noise(world_pos.xz * 9.0));
			ALBEDO = mix(ALBEDO, snow, clamp(cover_share, 0.0, 1.0));
			ROUGHNESS = mix(ROUGHNESS, 0.8, cover_share);
		}
	}
}
