// Block faces: one Texture2DArray layer per block texture (BlockTextures).
// UV.x carries the layer from the mesher; texture coordinates come from the
// world position, 1 texture per 1 m block face, so a 0.5 m cell shows the
// matching quarter and cells line up with whole blocks. The vertex colour
// carries face shade and per-block tint (and the flat material colour on
// untextured faces, which sample layer 0, plain white). UV.y shifts side
// textures up (0.5 on a half-height ground block's sides, so its top edge
// shows the top of the side texture, such as the grass fringe). The vertex
// colour's alpha is the daylight share underground (caves), used as AO; its
// red, green and blue also carry the corner shading (ChunkMesher._quad).
// UV.x's part after the point is the face's look in 32nds: 1 natural ground
// (the slow change of tone), 2 stone, 4 times one of eight turns
// (ChunkMesher._layer, data/block_looks.json); under that, in 128ths, how near
// a water's edge the vertex lies (ShoreDamp). A picture's alpha is the height
// of its surface, 1 at the block's face (BlockTextures), for relief, shine and
// puddles (Block, 2026-12-28).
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
global uniform float rain_rate;
#include "res://scripts/world/season.gdshaderinc"
#include "res://scripts/world/dreary.gdshaderinc"
#include "res://scripts/world/world_origin.gdshaderinc"
#include "res://scripts/world/ground_tone.gdshaderinc"
// How deep (m) a height of 0 lies under the block's face, and the steepest
// slope the relief shows.
uniform float relief_m = 0.03;
const float RELIEF_MAX = 0.7;
const float PUDDLE_WET = 0.15;   // SnowView.PUDDLE_WET: no puddles on drier ground
// Lying snow (Snow, SnowView; question 200): its depth in cm (snow_any: the
// most at any height), and a cover map around the camera (R = height of the
// highest thing covering each 1 m column, from cover_origin over cover_size
// metres). A top face at or above its column's cover height is open to the
// sky and gets the snow; outside the shown map every top face counts as open,
// so far mountain tops show their snow (cover_centre and cover_far are kept
// for SnowView, which sets them; the layer shader fades by them).
uniform float snow_any = 0.0;
uniform sampler2D cover : filter_nearest, repeat_disable;
uniform vec2 cover_origin = vec2(0.0);
uniform float cover_size = 96.0;
uniform vec2 cover_centre = vec2(0.0);
uniform float cover_far = 40.0;
// The tide (VoxelWorld.tide_m, 0 or less): the cover map's G is the share of
// it the column's cover takes (sea water), so the flats the tide leaves are
// open to the sky near the camera too.
uniform float tide_m = 0.0;
// Colder up high (Climate.cool_c; question 3225): the lying snow and ice
// at each height level, LEVEL_C degrees of cooling apart (Snow.levels), and
// the cooling with height, so the snow line follows the ground's height.
uniform float snow_levels[8];
uniform float ice_levels[8];
uniform float cool_from_m = 50.0;
uniform float cool_per_m = 0.075;
uniform float cool_max_c = 14.0;
uniform float level_c = 2.0;

float by_height(float lv0, float lv1, float lv2, float lv3, float lv4, float lv5, float lv6, float lv7, float y) {
	float lv = clamp(clamp((y - cool_from_m) * cool_per_m, 0.0, cool_max_c) / level_c, 0.0, 7.0);
	float a = lv0; float b = lv1; float f = lv;
	if (lv >= 6.0) { a = lv6; b = lv7; f = lv - 6.0; }
	else if (lv >= 5.0) { a = lv5; b = lv6; f = lv - 5.0; }
	else if (lv >= 4.0) { a = lv4; b = lv5; f = lv - 4.0; }
	else if (lv >= 3.0) { a = lv3; b = lv4; f = lv - 3.0; }
	else if (lv >= 2.0) { a = lv2; b = lv3; f = lv - 2.0; }
	else if (lv >= 1.0) { a = lv1; b = lv2; f = lv - 1.0; }
	return mix(a, b, f);
}

float snow_at(float y) {
	return by_height(snow_levels[0], snow_levels[1], snow_levels[2], snow_levels[3],
		snow_levels[4], snow_levels[5], snow_levels[6], snow_levels[7], y);
}

float ice_at(float y) {
	return by_height(ice_levels[0], ice_levels[1], ice_levels[2], ice_levels[3],
		ice_levels[4], ice_levels[5], ice_levels[6], ice_levels[7], y);
}


varying vec3 world_pos;   // drawn (shifted by the floating origin): textures repeat every metre, so they read it as it is
varying vec3 world_normal;
varying flat float layer;
varying flat float voff;
varying flat float stone;
varying flat vec4 lie;     // the picture's turn: its u is dot(uv, lie.xy), its v dot(uv, lie.zw)
varying vec3 tone;
varying float shore;       // 1 at a water's edge, down to 0 a metre from it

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
// How far (m, from the corner along its diagonal) a path cuts across the
// inside corner of a bend or a staircase (question 2061).
const float BEND_CUT = 0.55;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
	layer = floor(UV.x + 0.01);
	float look = floor((UV.x - layer) * 32.0 + 0.1);
	shore = floor(((UV.x - layer) * 32.0 - look) * 4.0 + 0.5) * 0.5;
	float turns = floor(look / 4.0 + 0.01);
	look -= turns * 4.0;
	stone = look > 1.5 ? 1.0 : 0.0;
	tone = mod(look, 2.0) > 0.5 ? ground_tone(world_pos + world_origin) : vec3(1.0);
	float flip = turns > 3.5 ? -1.0 : 1.0;
	turns -= turns > 3.5 ? 4.0 : 0.0;
	float along = turns < 0.5 ? 1.0 : (abs(turns - 2.0) < 0.5 ? -1.0 : 0.0);
	float across = abs(turns - 1.0) < 0.5 ? 1.0 : (turns > 2.5 ? -1.0 : 0.0);
	lie = vec4(along * flip, across, -across * flip, along);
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
vec4 layer_sample(int k, vec2 uv, vec2 gx, vec2 gy, vec3 turn) {
	bool worn = k >= 1;
	bool turned = worn && turn.x > 0.5;
	bool mirror = worn && turn.z > 0.5;
	vec4 pick = vec4(k == 0 ? 1.0 : 0.0, k == 1 ? 1.0 : 0.0, k == 2 ? 1.0 : 0.0, k == 3 ? 1.0 : 0.0);
	float lay = dot(worn_layers, pick) + (worn ? turn.y * dot(worn_diag_shift, pick) : 0.0);
	vec2 s = vec2(1.0, mirror ? -1.0 : 1.0);
	vec2 u = turned ? vec2(uv.y, -uv.x) : uv * s;
	vec2 dx = turned ? vec2(gx.y, -gx.x) : gx * s;
	vec2 dy = turned ? vec2(gy.y, -gy.x) : gy * s;
	return textureGrad(blocks, vec3(u, lay), dx, dy);
}

// The next base-5 digit of an edge code (a wear 0..4), taken off `c`.
float code_digit(inout float c) {
	float q = floor(c / 5.0 + 0.01);
	float d = c - q * 5.0;
	c = q;
	return floor(d + 0.5);
}

// 1.0 in the slot of wear w (1 grass, 2 trodden, 3 trail, 4 packed), else 0.
vec4 wear_pick(float w) {
	return vec4(abs(w - 1.0) < 0.5 ? 1.0 : 0.0, abs(w - 2.0) < 0.5 ? 1.0 : 0.0,
		abs(w - 3.0) < 0.5 ? 1.0 : 0.0, abs(w - 4.0) < 0.5 ? 1.0 : 0.0);
}

// A corner joint (question 2060): where two tops of a path meet only at a
// corner, the path runs on across it in a band BRIDGE_HW either side of the
// line between them, so a path one block wide along a diagonal reads as one
// band, not patches touching at points; and where a path bends round a
// corner (the inside corner of an L-bend or a staircase, the top across the
// corner the path too), it cuts across that corner by BEND_CUT (question
// 2061). At corner `cn` (0 or 1 in x and z) of a top of wear `o`, with its
// two sides there worn `a` and `b` and the top across the corner `cv`:
// - a less worn top whose two sides are the path lets the band or the cut in
//   over its corner (`own_d` its distance into it, `band` the path's);
// - a path top beside such a corner keeps the less worn ground out of the
//   band or the cut: across the corner (`dc`) or on a side (`d1`, `d2`).
// Both sides of an edge work out the same. Selects only, as in fragment()
// (question 2070).
void corner_joint(vec2 f, vec2 cn, float o, float a, float b, float cv,
		inout float d1, inout float d2, inout float dc, inout float own_d, inout vec4 band) {
	vec2 d = (cn * 2.0 - 1.0) * 0.70710678;
	bool path_sides = abs(a - b) < 0.5 && a > 1.5 && a > o + 0.5;
	bool bridge = path_sides && abs(cv - o) < 0.5;
	bool notch = path_sides && abs(cv - a) < 0.5;
	bool worn = o > 1.5;
	bool keep_out = worn && abs(cv - o) < 0.5 && abs(a - b) < 0.5 && a > 0.5 && a < o - 0.5;
	bool cut_a = worn && abs(cv - o) < 0.5 && abs(b - o) < 0.5 && a > 0.5 && a < o - 0.5;
	bool cut_b = worn && abs(cv - o) < 0.5 && abs(a - o) < 0.5 && b > 0.5 && b < o - 0.5;
	bool cut_c = worn && abs(a - o) < 0.5 && abs(b - o) < 0.5 && cv > 0.5 && cv < o - 0.5;
	float perp = dot(cn - f, d);
	float inner = (bridge ? BRIDGE_HW : BEND_CUT) - perp;
	bool lets_in = bridge || notch;
	own_d = lets_in ? max(own_d, inner) : own_d;
	band = lets_in ? min(band, mix(vec4(9.0), vec4(max(0.0, -inner)), wear_pick(a))) : band;
	dc = bridge ? max(dc, perp + BRIDGE_HW) : (cut_c ? max(dc, perp + BEND_CUT) : dc);
	float pa = dot(f - cn, vec2(d.x, -d.y));
	float pb = dot(f - cn, vec2(-d.x, d.y));
	d1 = keep_out ? max(d1, BRIDGE_HW - pa) : (cut_a ? max(d1, BEND_CUT - pa) : d1);
	d2 = keep_out ? max(d2, BRIDGE_HW - pb) : (cut_b ? max(d2, BEND_CUT - pb) : d2);
}

vec4 path_edge(vec4 own, vec2 uv, vec2 gx, vec2 gy, float code, vec3 turn) {
	float c = code - 1.0;
	float own_lv = code_digit(c);
	// The eight neighbours: +x, -x, +z, -z, +x+z, -x+z, +x-z, -x-z.
	float l0 = code_digit(c);
	float l1 = code_digit(c);
	float l2 = code_digit(c);
	float l3 = code_digit(c);
	float l4 = code_digit(c);
	float l5 = code_digit(c);
	float l6 = code_digit(c);
	float l7 = code_digit(c);
	vec2 f = fract(world_pos.xz);
	vec2 g = 1.0 - f;
	float d0 = g.x;
	float d1 = f.x;
	float d2 = g.y;
	float d3 = f.y;
	float d4 = length(g);
	float d5 = length(vec2(f.x, g.y));
	float d6 = length(vec2(g.x, f.y));
	float d7 = length(f);
	float own_d = 0.0;
	vec4 band = vec4(9.0);
	corner_joint(f, vec2(1.0, 1.0), own_lv, l0, l2, l4, d0, d2, d4, own_d, band);
	corner_joint(f, vec2(0.0, 1.0), own_lv, l1, l2, l5, d1, d2, d5, own_d, band);
	corner_joint(f, vec2(1.0, 0.0), own_lv, l0, l3, l6, d0, d3, d6, own_d, band);
	corner_joint(f, vec2(0.0, 0.0), own_lv, l1, l3, l7, d1, d3, d7, own_d, band);
	vec4 dl = min(band, mix(vec4(9.0), vec4(own_d), wear_pick(own_lv)));
	dl = min(dl, mix(vec4(9.0), vec4(d0), wear_pick(l0)));
	dl = min(dl, mix(vec4(9.0), vec4(d1), wear_pick(l1)));
	dl = min(dl, mix(vec4(9.0), vec4(d2), wear_pick(l2)));
	dl = min(dl, mix(vec4(9.0), vec4(d3), wear_pick(l3)));
	dl = min(dl, mix(vec4(9.0), vec4(d4), wear_pick(l4)));
	dl = min(dl, mix(vec4(9.0), vec4(d5), wear_pick(l5)));
	dl = min(dl, mix(vec4(9.0), vec4(d6), wear_pick(l6)));
	dl = min(dl, mix(vec4(9.0), vec4(d7), wear_pick(l7)));
	float nz = edge_noise(world_pos.xz + world_origin.xz) * 2.0 - 1.0;   // world_pos is the drawn (shifted) one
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
	vec4 a = best == own_k ? own : layer_sample(best, uv, gx, gy, turn);
	vec4 b = second == own_k ? own : layer_sample(second, uv, gx, gy, turn);
	vec4 col = mix(b, a, 0.5 + 0.5 * smoothstep(0.0, 0.05, score[second] - score[best]));
	// Grass at a path's edge is a little crushed and paler.
	float up = 9.0;
	for (int k = best + 1; k < 4; k++) {
		up = min(up, dl[k]);
	}
	return best < 2 ? mix(col, col * vec4(1.05, 1.02, 0.84, 1.0), (1.0 - clamp(up / 0.5, 0.0, 1.0)) * 0.22) : col;
}

void fragment() {
	// With anti-aliasing on, a pixel at the rim of a face seen edge-on takes its
	// values from beyond the face, where shading that changes over it can run
	// below 0: a colour made from that isn't a number, and bloom spreads it.
	vec4 shade = clamp(COLOR, vec4(0.0), vec4(1.0));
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
	// The own wear (the code's last base-5 digit, 1 grass .. 4 packed). Grass
	// carries a diagonal only for a band of path across its corner (question
	// 2060) and keeps its own texture as drawn.
	float own_c = edge_code - 1.0;
	float own_wear = own_c - floor(own_c / 5.0 + 0.01) * 5.0;
	vec2 flip = vec2(1.0, (mirror && own_wear > 1.5) ? -1.0 : 1.0);
	vec2 lain = vec2(dot(uv, lie.xy), dot(uv, lie.zw));   // the block's own turn (never on a path's worn tops)
	vec2 tuv = turned ? vec2(uv.y, -uv.x) : lain * flip;
	// Gradients taken outside the branch: a 2x2 pixel block can straddle faces.
	vec2 uv_dx = dFdx(uv);
	vec2 uv_dy = dFdy(uv);
	vec2 tuv_dx = turned ? vec2(uv_dx.y, -uv_dx.x) : vec2(dot(uv_dx, lie.xy), dot(uv_dx, lie.zw)) * flip;
	vec2 tuv_dy = turned ? vec2(uv_dy.y, -uv_dy.x) : vec2(dot(uv_dy, lie.xy), dot(uv_dy, lie.zw)) * flip;
	// The own wear's diagonal layer: the shift of the wear this top is.
	float own_shift = own_wear > 3.5 ? worn_diag_shift.w : (own_wear > 2.5 ? worn_diag_shift.z : (own_wear > 1.5 ? worn_diag_shift.y : 0.0));
	vec4 texel = textureGrad(blocks, vec3(tuv, layer + (diag ? own_shift : 0.0)), tuv_dx, tuv_dy);
	if (n.y > 0.5 && voff >= 1.0) {
		texel = path_edge(texel, uv, uv_dx, uv_dy, edge_code, turn);
	}
	vec3 tex = season_dry(season_spring_grass(texel.rgb));   // fresh in early spring (question 910), straw in autumn and winter (question 202)
	float wet = rain_wet * (n.y > 0.5 ? 1.0 : 0.35);
	// Under a roof stays dry: the cover map says what stands over the column a
	// face looks into (a wall's face looks into the one beside it).
	float open = 1.0;
	if (rain_wet > PUDDLE_WET || frost_look > 0.01) {
		vec2 cuv = (world_pos.xz + n.xz * 0.05 - (cover_origin - world_origin.xz)) / cover_size;
		bool in_map = cuv.x >= 0.0 && cuv.y >= 0.0 && cuv.x < 1.0 && cuv.y < 1.0;
		vec2 cv = textureLod(cover, cuv, 0.0).rg;
		open = !in_map || world_pos.y >= cv.r + cv.g * tide_m - 0.02 ? 1.0 : 0.0;
		wet *= mix(0.2, 1.0, open);
	}
	// Puddles: on wet ground open to the sky, water stands in the low parts of
	// the surface, deeper in some spots than others; what stands clear of it is
	// only damp.
	float pool = 0.0;
	if (rain_wet > PUDDLE_WET && n.y > 0.5) {
		vec2 at = world_pos.xz + world_origin.xz;
		float level = rain_wet * 1.05 - 0.22 + (snow_noise(at * 0.45) - 0.5) * 0.9 + (snow_noise(at * 1.7) - 0.5) * 0.25;
		pool = smoothstep(-0.04, 0.05, level - texel.a) * open * shade.a * smoothstep(PUDDLE_WET, 0.4, rain_wet);
	}
	// Relief: the face's normal leans down the slope of the height, worked out
	// from the next pixels' heights, and fades as the picture's pixels get
	// smaller than the screen's.
	float shown = 1.0 - smoothstep(0.6, 2.2, max(length(uv_dx), length(uv_dy)) * 64.0);
	// Where the next pixel lies on another block's picture its height says
	// nothing about the slope here.
	vec2 block = floor(uv + 0.0001);
	shown *= dot(abs(dFdx(block)) + abs(dFdy(block)), vec2(1.0)) > 0.5 ? 0.0 : 1.0;
	vec3 flat_normal = NORMAL;
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 rx = cross(py, NORMAL);
	vec3 ry = cross(NORMAL, px);
	float area = dot(px, rx);
	vec3 slope = (rx * dFdx(texel.a) + ry * dFdy(texel.a)) * (relief_m * shown * (1.0 - pool) * sign(area) / max(abs(area), 1e-9));
	slope *= min(1.0, RELIEF_MAX / max(length(slope), 1e-4));
	NORMAL = normalize(NORMAL - slope);
	// The damp band beside water, about 0.35 m wide with a ragged edge.
	float damp = shore > 0.3 ? smoothstep(0.0, 0.22, shore - 0.7 + (snow_noise((world_pos.xz + world_origin.xz + world_pos.y) * 2.3) - 0.5) * 0.3) : 0.0;
	ALBEDO = tex * clamp(tone, vec3(0.5), vec3(1.5)) * srgb_to_linear(shade.rgb) * (1.0 - max(0.45 * wet, 0.62 * damp)) * (1.0 - 0.35 * pool);
	ALBEDO = dreary_look(ALBEDO);   // before the snow, which stays white
	// Frost on tops open to the sky, thickest on what stands proud of the
	// picture, in patches, with a few bright crystals near by.
	if (frost_look > 0.01 && n.y > 0.5 && open > 0.5) {
		vec2 at = world_pos.xz + world_origin.xz;
		float patches = snow_noise(at * 1.7) * 0.6 + snow_noise(at * 6.3) * 0.4;
		float rime = smoothstep(0.3, 0.9, texel.a * 0.6 + patches * 0.5) * 0.34 + step(0.8, snow_noise(at * 31.0)) * 0.2 * shown;
		ALBEDO = mix(ALBEDO, FROST_COLOUR, frost_look * rime * shade.a);
	}
	wet = max(wet, damp);
	ROUGHNESS = mix(mix(0.96, 0.72, stone * smoothstep(0.45, 0.9, texel.a)) - 0.5 * wet - 0.12 * damp, 0.05, pool);
	SPECULAR = mix(mix(0.3, 0.55, wet), 0.7, pool);
	// Where drops land while it rains: rings across the puddles, and a brief
	// pale spatter on wet ground open to the sky (too fine to see far off).
	if (rain_rate > 0.0 && n.y > 0.5 && open > 0.5) {
		vec2 slope2 = vec2(0.0);
		float spatter = 0.0;
		for (int i = 0; i < 2; i++) {
			vec2 g = (world_pos.xz + world_origin.xz) * (i == 0 ? 2.2 : 3.1) + float(i) * 7.3;
			vec2 cell = floor(g);
			vec2 h = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
			float tt = fract(TIME * 0.9 + h.x);
			if (h.y < rain_rate) {
				vec2 d = fract(g) - (0.25 + 0.5 * h);
				float dist = length(d);
				float ring = sin((dist - tt * 0.45) * 60.0) * smoothstep(0.08, 0.0, abs(dist - tt * 0.45)) * (1.0 - tt);
				slope2 += (dist > 0.001 ? d / dist : vec2(0.0)) * ring * 0.5;
				spatter += tt < 0.16 ? smoothstep(0.035, 0.0, abs(dist - 0.02 - tt * 0.7)) : 0.0;
			}
		}
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(-slope2.x, 0.0, -slope2.y, 0.0)).xyz * pool);
		ALBEDO += vec3(0.11, 0.12, 0.13) * min(spatter, 1.0) * shown * (1.0 - pool * 0.5);
	}
	// Daylight reaching this face underground (caves, question 661; the
	// mesher's Caves.shade_vertices): sky light only, so a torch or fire
	// still lights the rock fully.
	AO = shade.a;
	AO_LIGHT_AFFECT = 0.0;
	float snow_cm = snow_any > 0.05 && n.y > 0.5 ? snow_at(world_pos.y) : 0.0;
	if (snow_cm > 0.05) {
		// The cover map's corner and centre are world positions: shifted
		// first (whole numbers, so exactly), then compared.
		vec2 cuv = (world_pos.xz - (cover_origin - world_origin.xz)) / cover_size;
		bool in_map = cuv.x >= 0.0 && cuv.y >= 0.0 && cuv.x < 1.0 && cuv.y < 1.0;
		vec2 at = world_pos.xz + world_origin.xz;
		vec2 cv = texture(cover, cuv).rg;
		// Outside the shown map every top counts as open, near the camera too:
		// the map is made a few rows a frame and only while snow lies, so just
		// after a jump, or when snow has just begun, it still lies elsewhere
		// (or nowhere), and the ground round the player was left bare while
		// the far ground was white (Block's look build stills, 2026-12-26).
		if (!in_map || world_pos.y >= cv.r + cv.g * tide_m - 0.02) {
			// Patchy at first, whole once it is a few cm deep.
			float patch = snow_noise(at * 1.3) * 0.6 + snow_noise(at * 4.1) * 0.4;
			float cover_share = smoothstep(0.0, 1.0, snow_cm / 6.0 - patch * 0.9 + 0.2);
			vec3 snow = vec3(0.86, 0.89, 0.93) * (0.94 + 0.06 * snow_noise(at * 9.0));
			ALBEDO = mix(ALBEDO, snow, clamp(cover_share, 0.0, 1.0));
			ROUGHNESS = mix(ROUGHNESS, 0.8, cover_share);
			NORMAL = normalize(mix(NORMAL, flat_normal, clamp(cover_share, 0.0, 1.0)));   // snow lies smooth
		}
	}
}
