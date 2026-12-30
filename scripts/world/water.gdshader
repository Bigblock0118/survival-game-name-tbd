// Water surface (moving water, asked for by Block; look reworked with Block's
// water textures pass). Colour and alpha come from the depth tint below
// (`shallow_colour`, `deep_colour`), not the vertex colour. On top faces the mesher writes UV.x = depth to the bed in blocks
// (mean of the four columns meeting at a corner, banks 0) and UV.y = how much
// of the bank meets that corner, so the surface is clear and brownish-green in
// the shallows, deep blue-green and darker further out, and shows a thin foam
// line where it laps the bank. Ripples are gradient noise drifting downstream
// with the current, read from a flow map of the area around the player
// (`flow`, from `flow_origin` over `world_size` metres: RG = current x, z,
// stored as 0.5 + v / (2 * flow_max); B = extra white water from 0 to 1 where
// the world marks it, 0 elsewhere). Two offset phases are blended so the
// pattern never stretches (the usual flow-map trick). Fast water gets foam
// streaks along the current; water pouring down a step (side faces) gets
// falling white streaks, faint from behind. Ponds stay still apart from a slow shimmer.
shader_type spatial;
render_mode blend_mix, cull_disabled;

const float side_edge_lo = 0.05;   // a side face seen at under this (cosine) is not drawn
const float side_edge_hi = 0.35;   // and fully drawn from this up
uniform sampler2D flow : filter_linear, repeat_disable;
uniform vec2 world_size = vec2(512.0, 512.0);
uniform vec2 flow_origin = vec2(0.0, 0.0);
uniform float flow_max = 2.0;
// Wind ruffles the surface into waves running downwind (more on wide still
// water than it looks on streams); rain_rate (a global, 0..1) adds
// expanding rings where drops land.
global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform float rain_rate;
#include "res://scripts/world/world_origin.gdshaderinc"
#include "res://scripts/world/dreary.gdshaderinc"
// Ice (Ice, SnowView; question 200): the ice on still water at the camera's
// latitude (cm), by height (ice_at); running water freezes thinner in
// proportion to its current and stays open from ice_open_mps. From
// ice_walk_cm it is solid ice; snow lies on it like on the ground.
uniform float ice_shallow_m = 2.0;   // fresh ice goes from ice_levels to deep_ice_levels by depth
uniform float ice_deep_m = 5.0;
uniform float tide_m = 0.0;       // the sea's surface off its blocks' top (Sea.tide_m, 0 or less)
uniform float sea_top = 14.88;    // where the mesher draws the sea's surface with the tide in (ChunkRenderer sets it)
// A storm surge (StormSurge): how far it lifts the drawn sea over the tide
// round the player now (surge_m at surge_at, whole out to surge_fade.x
// metres and none from surge_fade.y). Its water is laid in whole cells, so
// the surface is drawn at the surge's own smooth height whatever the cells'
// top, and never ends in a wall where they do.
uniform vec2 surge_at = vec2(0.0);
uniform float surge_m = 0.0;
uniform float surge_on = 0.0;   // 1 while a surge is up or draining (StormSurge.up): else that water is someone's own pool
uniform vec2 surge_fade = vec2(24.0, 64.0);
uniform float river_keeps_m = 0.3;   // water a river's tidal reach keeps at low tide
uniform float thin_fade_m = 0.14;    // sea water thinner than this over the flats fades out (only the last film: at 0.3 the half-metre shallows went clear on a small ebb)
uniform float sea_ice_cm = 0.0;   // ice on still sea water (Ice.sea_cm)
// Waves on the deep sea (SeaWaves; Kyle, 2026-12-23): 8 trains, each
// wave_amp high with wave number (wave_kx, wave_kz) and phase wave_phase
// now, all from SeaWaves.to_shader so game code reads the same surface.
// They stand full over water wave_deep.y blocks deep and not at all at
// wave_deep.x; wave_total is the trains' sum, wave_caps the white caps.
uniform float wave_kx[8];
uniform float wave_kz[8];
uniform float wave_amp[8];
uniform float wave_phase[8];
uniform float wave_total = 0.0;
uniform float wave_caps = 0.0;
uniform vec2 wave_deep = vec2(2.0, 6.0);
// How much of the waves the shallows round a place leave (SeaWaves.open_share),
// over the flow map's area: they die down before a steep beach or bank.
uniform sampler2D wave_open : filter_linear, repeat_disable, hint_default_black;
uniform float ice_walk_cm = 6.0;
uniform float ice_open_mps = 0.5;
uniform vec3 ice_holes[48];   // broken ice (ThinIce): a column's middle x, z and the share of its ice frozen back
uniform int ice_hole_n = 0;
// Colder up high (Climate.cool_c; question 3225): the lying snow and ice
// at each height level, LEVEL_C degrees of cooling apart (Snow.levels), and
// the cooling with height, so the snow line follows the ground's height.
uniform float snow_levels[8];
uniform float ice_levels[8];
uniform float deep_ice_levels[8];   // ice on deep water (a lake's middle): shallow water freezes first
// The most fresh-water ice at any height (SnowView): 0 skips the sums. 1
// until told, so a material nobody updates still reads the levels.
uniform float ice_any = 1.0;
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

float deep_ice_at(float y) {
	return by_height(deep_ice_levels[0], deep_ice_levels[1], deep_ice_levels[2], deep_ice_levels[3],
		deep_ice_levels[4], deep_ice_levels[5], deep_ice_levels[6], deep_ice_levels[7], y);
}

uniform vec3 shallow_colour : source_color = vec3(0.36, 0.42, 0.30);
uniform vec3 deep_colour : source_color = vec3(0.04, 0.13, 0.16);
uniform vec3 foam_colour : source_color = vec3(0.86, 0.89, 0.88);
uniform float depth_falloff = 0.55;   // per block of depth
// The sea is murkier than fresh water (Kyle, 2026-12-24: "way too clean
// looking and easy to see through"): grey-green over the shallows, the bed
// gone within a few metres, dark over deep water.
uniform vec3 sea_shallow_colour : source_color = vec3(0.27, 0.36, 0.31);
uniform vec3 sea_deep_colour : source_color = vec3(0.025, 0.075, 0.085);
uniform float sea_depth_falloff = 0.95;
uniform float sea_calm = 0.3;   // the wind the sea's surface moves as if it had, at least: a gentle swell on a windless hour (Kyle, 2026-12-24)
// How solid the sea looks: over a film of water, over wading depth, and over
// deep water, with how fast (per metre) it goes from each to the next. It
// clouds over in the first half metre: every step of the bed throws a hard
// shadow, and through clearer shallows those stood out as dark squares beside
// bright sand (Kyle, 2026-12-26: "it goes from dark to way too clear").
uniform vec3 sea_alpha = vec3(0.70, 0.93, 0.99);
uniform vec2 sea_cloud = vec2(5.0, 0.5);
uniform float graze_cos = 0.2;          // water seen at less than this cosine to its surface gets rougher (the far sea)
uniform float graze_roughness = 0.3;   // the roughness it reaches seen exactly edge-on (keeps half-float lighting in range)
uniform float graze_min_cos = 0.03;   // water is never lit as if seen at less than this cosine (about 2 degrees); its shine fades out below it

uniform float far_hole_m = 140.0;   // FarSea's sheet is cut away within this of the eye, where the chunks' own water is drawn
// Seen from under water (UnderwaterView; Kyle, 2026-12-28): the sky shows only
// in a round window overhead, since light can't leave the water at a flatter
// angle than about 49 degrees; outside it the surface mirrors the dark water.
uniform float eye_under = 0.0;   // 1 while the eye is under the drawn surface
uniform vec3 under_sky : source_color = vec3(0.6, 0.75, 0.8);
uniform vec3 under_deep : source_color = vec3(0.05, 0.15, 0.15);
uniform vec3 under_sun_dir = vec3(0.0, 1.0, 0.0);
uniform float under_sun = 0.0;
uniform float own_m = 8.0;   // a top face's colour red is its own column's depth over this (ChunkMesher.WATER_OWN)

varying vec3 world_pos;
varying vec3 world_normal;
varying vec2 water;   // depth, bank share
varying float salt;   // 1 on the sea, 0 on fresh water
varying vec3 wave;    // the sea's waves here: height (m), slope along x and z
varying float tide_left;   // the sea's water left over the bed with the tide out (1 elsewhere)
varying float far_sheet;   // 1 on FarSea's flat sheet out past the drawn chunks (its UV.y is 2), else 0

// 1 where the flow map covers this place, 0 past its edge.
float in_flow_map(vec2 uv) {
	return step(0.0, min(min(uv.x, uv.y), min(1.0 - uv.x, 1.0 - uv.y)));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + world_origin;   // in the world, as SeaWaves and the flow map read it
	far_sheet = step(1.5, UV.y);
	// The tide: the sea (the flow map's alpha under 0.75) stands tide_m
	// lower, and a river's last reach at the sea's level a share of it
	// (alpha 0.75 for all of it up to 1 for none; Sea.tide_alpha).
	vec2 map_uv = (world_pos.xz - flow_origin) / world_size;
	float tide_a = textureLod(flow, map_uv, 0.0).a;
	// Past the map's edge (it follows the player, but a fast trip can get
	// there before the next one is built) its last row would be drawn out for
	// ever: the shore line there became a straight wall of high water beside
	// low (Kyle, 2026-12-26). All water at the sea's height is the sea there:
	// every lake and river stands higher but for a river's last few metres.
	if (in_flow_map(map_uv) < 0.5) {
		tide_a = abs(world_pos.y - sea_top) < 0.3 ? 0.0 : 1.0;
	}
	// A tide pool (the mesher marks it in the colour's blue,
	// ChunkMesher._mark_pools) keeps its water whatever the map says here.
	// (FarSea's sheet is plain white and no pool.)
	if (COLOR.b > 0.5 && far_sheet < 0.5) {
		tide_a = 1.0;
	}
	// Water standing above the sea's own height is never the sea, whatever
	// the map says there. The map is made a little behind the player and
	// read smoothed, so beside a shore, or over land that wasn't made yet
	// when it was built, a river a block or more up could read as sea: with
	// the tide out its surface sank, it took the sea's colour and waves, and
	// the sheet of a waterfall there wasn't drawn at all until the next map
	// came a few seconds later (Kyle, 2026-12-25: "it fixed it self").
	// (a surge's water, marked in the colour's green, does stand higher)
	if (world_pos.y > sea_top + 0.3 && COLOR.g <= 0.5) {
		tide_a = 1.0;
	}
	float sea = clamp((1.0 - tide_a) / 0.247, 0.0, 1.0);
	float level = tide_m + surge_m * (1.0 - smoothstep(surge_fade.x, surge_fade.y, distance(world_pos.xz, surge_at)));
	float drop = level * sea;
	salt = 1.0 - smoothstep(0.5, 0.75, tide_a);
	// Water a surge laid over the sea's top or the shore (the mesher marks it
	// in the colour's green, ChunkMesher._mark_surge) is drawn at the one
	// level the sea round it has. Its cells ended in dead straight walls out
	// in the sea, with the bed showing through the side (Kyle, 2026-12-26:
	// "broken water").
	bool surged = COLOR.g > 0.5 && surge_on > 0.5;
	float over = 0.0;   // how far its cells stand over the sea's own
	if (surged) {
		over = world_pos.y - sea_top;
		drop = level - over;
		salt = 1.0;
	}
	// A river keeps running down its channel with the tide out: its last
	// reach (fresh water, alpha from 0.75) is never drawn down past
	// river_keeps_m of water, or a narrow stream ended in a cut above a dry
	// bed (Kyle, 2026-12-23: "broken when the tide goes out").
	if (tide_a > 0.74 && NORMAL.y > 0.5 && !surged) {
		drop = max(drop, min(0.0, river_keeps_m - UV.x));
	}
	VERTEX.y += drop;
	world_pos.y += drop;
	world_normal = NORMAL;
	// With the tide out less water lies over the bed: the depth tint goes by
	// what is left, so a film over the flats is clear, not deep water's
	// colour laid on the sand (Kyle, 2026-12-23: "weird water texture").
	water = vec2(max(UV.x + drop, 0.0), UV.y * (1.0 - far_sheet));
	// What is left over the bed is counted for this block's own column, which
	// the mesher writes in the colour's red (ChunkMesher._mark_own), the same
	// water the game itself counts there. UV.x can't say it: it is a mean with
	// the columns beside it, so a wet block next to a shallower one faded to
	// nothing while you could still wade in it and aim at it (Kyle,
	// 2026-12-26: "why is the water see through here?"), and before that the
	// shore's half-block ring did (2026-12-24).
	tide_left = drop < -0.001 || surged ? (NORMAL.y > 0.5 ? COLOR.r * own_m : 0.0) + drop : 1.0;
	if (surged && NORMAL.y <= 0.5) {
		tide_left = 0.0;   // no sides: the surface runs on over the edge of its cells
	}
	// Waves: the sea's top faces over deep water rise and fall.
	wave = vec3(0.0);
	// (the open sea only, not a river's tidal reach: alpha under 0.75)
	// (and not on FarSea's sheet: its corners lie 64 m apart, too far to carry a wave)
	float deep_sea = step(tide_a, 0.745) * smoothstep(wave_deep.x, wave_deep.y, UV.x - over) * step(0.5, NORMAL.y) * (1.0 - far_sheet);
	if (deep_sea > 0.0) {
		// None past the map's edge, dying down over the last 64 m to it.
		vec2 rim = min(map_uv, 1.0 - map_uv) * world_size;
		deep_sea *= textureLod(wave_open, map_uv, 0.0).r * smoothstep(0.0, 64.0, min(rim.x, rim.y));
	}
	if (wave_total > 0.0 && deep_sea > 0.0) {
		for (int i = 0; i < 8; i++) {
			float a = wave_kx[i] * world_pos.x + wave_kz[i] * world_pos.z - wave_phase[i];
			wave.x += wave_amp[i] * sin(a);
			wave.yz += wave_amp[i] * cos(a) * vec2(wave_kx[i], wave_kz[i]);
		}
		wave *= deep_sea;
		VERTEX.y += wave.x;
		world_pos.y += wave.x;
	}
}

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453);
}

// Gradient noise with its derivative: (value, d/dx, d/dy).
vec3 gnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	vec2 ga = hash2(i);
	vec2 gb = hash2(i + vec2(1.0, 0.0));
	vec2 gc = hash2(i + vec2(0.0, 1.0));
	vec2 gd = hash2(i + vec2(1.0, 1.0));
	float va = dot(ga, f);
	float vb = dot(gb, f - vec2(1.0, 0.0));
	float vc = dot(gc, f - vec2(0.0, 1.0));
	float vd = dot(gd, f - vec2(1.0, 1.0));
	float v = va + u.x * (vb - va) + u.y * (vc - va) + u.x * u.y * (va - vb - vc + vd);
	vec2 d = ga + u.x * (gb - ga) + u.y * (gc - ga) + u.x * u.y * (ga - gb - gc + gd)
		+ du * (u.yx * (va - vb - vc + vd) + vec2(vb, vc) - va);
	return vec3(v, d);
}

// Ripple height and slope: two octaves of noise.
vec3 ripples(vec2 p) {
	return gnoise(p) * 0.65 + gnoise(p * 2.3 + vec2(5.2, 1.3)) * vec3(0.35, 0.35 * 2.3, 0.35 * 2.3);
}

void fragment() {
	// The values handed down from the corners, held to the range they can
	// really have. Far off the sea's triangles are thinner than a pixel, and
	// with anti-aliasing (MSAA, on from Medium up) a pixel can be shaded at a
	// point outside its triangle, where these are read far past their
	// corners' values: an extrapolated depth sent the depth tint's exp() to
	// infinity, drawn as a black dot in a bloom halo on the horizon (Kyle,
	// 2026-12-26: "black spots out to sea again").
	float f_salt = clamp(salt, 0.0, 1.0);
	vec2 f_water = clamp(water, vec2(0.0), vec2(512.0, 1.0));
	vec3 f_wave = clamp(wave, vec3(-32.0), vec3(32.0));
	float f_tide_left = clamp(tide_left, 0.0, 512.0);
	// The tide out: where the sea is shallower than its fall, its lowered
	// surface would lie on the bed or under it (a film of water over the dry
	// flats; Kyle, 2026-12-23), so none is drawn there.
	if (f_tide_left < 0.04) {
		discard;
	}
	// FarSea's sheet only shows past the chunks' own water (Kyle's picture
	// tour, 2026-12-26: from 40 m up the drawn sea ended in a stepped edge
	// with a grey band of sky under the horizon beyond it).
	if (far_sheet > 0.5 && length(world_pos.xz - (CAMERA_POSITION_WORLD.xz + world_origin.xz)) < far_hole_m) {
		discard;
	}
	// Daylight share underground (cave pools, Caves.shade_vertices), as AO.
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.0;
	ROUGHNESS = 0.12;
	SPECULAR = 0.3;
	vec2 flow_uv = (world_pos.xz - flow_origin) / world_size;
	vec4 fm = texture(flow, flow_uv);
	// Outside the flow map (a new one is still being made after a long
	// jump) nothing is known of the water: no ice is drawn there.
	float in_map = in_flow_map(flow_uv);
	fm.rgb = mix(vec3(0.5, 0.5, 0.0), fm.rgb, in_map);   // nor any current or white water
	vec2 f = (fm.rg - 0.5) * 2.0 * flow_max;
	float speed = length(f);
	float from_below = 0.0;
	vec3 below = vec3(0.0);   // the surface's colour seen from under it
	if (world_normal.y > 0.5) {
		float t = TIME * 0.5;
		float ph0 = fract(t);
		float ph1 = fract(t + 0.5);
		float w = abs(ph0 - 0.5) * 2.0;
		vec2 p = world_pos.xz * 1.4 + vec2(TIME * 0.04, TIME * 0.03) * (1.0 + 3.0 * f_salt);
		vec3 r0 = ripples(p - f * ph0 * 1.4);
		vec3 r1 = ripples(p + vec2(3.7, 1.3) - f * ph1 * 1.4);
		vec3 r = mix(r0, r1, w);
		float strength = (0.10 + clamp(speed, 0.0, 1.0) * 0.18) * clamp(1.4 - length(fwidth(world_pos.xz)) * 3.0, 0.3, 1.0);
		vec2 slope = r.yz * strength;
		// Wind waves: two trains along the wind, scrolling downwind.
		vec2 wd = normalize(wind_dir + vec2(0.0001, 0.0));
		vec2 wp = vec2(dot(world_pos.xz, wd), dot(world_pos.xz, vec2(-wd.y, wd.x)));
		float k1 = wp.x * 2.4 - TIME * 3.0 + sin(wp.y * 0.7) * 0.8;
		float k2 = wp.x * 4.1 + wp.y * 1.3 - TIME * 4.6;
		float wa = max(wind_strength, sea_calm * f_salt) * 0.22;
		slope += wd * (cos(k1) * 2.4 * wa + cos(k2) * 4.1 * wa * 0.4);
		// Rain rings: a grid of cells, each with a drop at its own time.
		if (rain_rate > 0.0) {
			for (int i = 0; i < 2; i++) {
				vec2 g = world_pos.xz * (i == 0 ? 2.2 : 3.1) + float(i) * 7.3;
				vec2 cell = floor(g);
				vec2 h = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
				float tt = fract(TIME * 0.9 + h.x);
				if (h.y < rain_rate) {
					vec2 d = fract(g) - (0.25 + 0.5 * h);
					float dist = length(d);
					float ring = sin((dist - tt * 0.45) * 60.0) * smoothstep(0.08, 0.0, abs(dist - tt * 0.45)) * (1.0 - tt);
					slope += (dist > 0.001 ? d / dist : vec2(0.0)) * ring * 0.35;
				}
			}
		}
		slope += f_wave.yz;   // the sea's waves (SeaWaves)
		vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		// Depth colour: clear and bed-tinted in the shallows, deep further out.
		float deep = 1.0 - exp(-f_water.x * mix(depth_falloff, sea_depth_falloff, f_salt));
		vec3 col = mix(mix(shallow_colour, sea_shallow_colour, f_salt), mix(deep_colour, sea_deep_colour, f_salt), deep);
		float sea_a = mix(mix(sea_alpha.x, sea_alpha.y, 1.0 - exp(-f_water.x * sea_cloud.x)), sea_alpha.z, 1.0 - exp(-f_water.x * sea_cloud.y));
		float alpha = mix(mix(0.55, 0.96, deep), sea_a, f_salt);
		// Fresnel: more sky and less bed at a low angle.
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		alpha = mix(alpha, 1.0, fres * 0.5);
		// Foam: a broken line where it laps the bank, streaks in fast water
		// (and wherever the world marks white water in B).
		vec2 dir = speed > 0.01 ? f / speed : vec2(1.0, 0.0);
		// Far off, fine foam would shimmer: it fades to an even veil (aa).
		// Each noise below is read only where its result can show, since the
		// open sea and FarSea fill much of the screen (speed on weaker PCs).
		float aa = clamp(1.6 - length(fwidth(world_pos.xz)) * 6.0, 0.0, 1.0);
		// Water a block wide (a dug channel, a brook) has a bank at every
		// corner, so the bank share is as high in the middle as at the sides
		// and the foam covered it whole. There the share doesn't fall across
		// the water, which its slope tells: the foam keeps to the sides the
		// current runs along, and still water a block wide has hardly any
		// (the map's zero reads as 0.011 m/s).
		float bank = f_water.y;
		vec2 px = dFdx(world_pos.xz);
		vec2 py = dFdy(world_pos.xz);
		float area = px.x * py.y - px.y * py.x;
		if (bank > 0.35 && abs(area) > 1e-9) {
			float bx = dFdx(water.y);
			float by = dFdy(water.y);
			float fall = length(vec2(bx * py.y - by * px.y, by * px.x - bx * py.x) / area);
			vec2 side = abs(fract(world_pos.xz) - 0.5) * 2.0;
			float across = speed > 0.03 ? (abs(dir.x) > abs(dir.y) ? side.y : side.x) : 0.3;
			bank = mix(bank * across * across, bank, smoothstep(0.28, 0.45, fall));
		}
		float shore = 0.0;
		if (bank > 0.1 && aa > 0.0) {
			float lap = gnoise(world_pos.xz * 3.0 + vec2(TIME * 0.2, 0.0)).x * 0.5 + 0.5;
			shore = smoothstep(0.1, 0.5, bank) * smoothstep(0.45, 0.7, lap + bank * 0.4);
		}
		float white = clamp(fm.b + smoothstep(0.7, 1.6, speed) * 0.6, 0.0, 1.0);
		float fast = 0.0;
		if (white > 0.0 && aa > 0.0) {   // white is 0 only where fm.b is 0 too
			vec2 q = vec2(dot(world_pos.xz, dir), dot(world_pos.xz, vec2(-dir.y, dir.x)));
			float streak = gnoise(vec2(q.x * 0.6 - TIME * speed * 0.9, q.y * 3.5)).x * 0.5 + 0.5;
			fast = white * smoothstep(0.55, 0.8, streak);
			if (fm.b > 0.0) {
				float churn = gnoise(world_pos.xz * 1.3 - f * TIME * 0.6 + vec2(0.0, TIME * 0.7)).x * 0.5 + 0.5;
				fast = max(fast, fm.b * smoothstep(0.62 - fm.b * 0.3, 0.8, churn));
			}
		}
		fast = mix(max(fm.b, white * 0.5) * 0.35, fast, aa);
		// White caps on the high crests of a rough sea: lace and streaks of
		// foam along the wind, thickest where a crest's downwind face is
		// steep, never a solid patch. Before, the crest's height alone
		// filled whole patches white where the wave trains met, drawn as
		// large ovals with ragged edges (Kyle's picture tour, 2026-12-26).
		float caps = 0.0;
		if (wave_caps > 0.0 && f_wave.x > 0.0) {
			float crest = smoothstep(0.55, 0.95, f_wave.x / wave_total);
			float face = smoothstep(-0.02, 0.12, -dot(f_wave.yz, wd));   // the side the crest is spilling down
			// Far off the lace would shimmer: an even thin veil on the crests instead.
			float pattern = crest * 0.3;
			if (crest > 0.0 && aa > 0.0) {
				float streak = gnoise(wp * vec2(0.35, 2.6) - vec2(TIME * 0.9, 0.0)).x * 0.5 + 0.5;
				float lace = gnoise(wp * vec2(2.2, 5.5) - vec2(TIME * 1.4, TIME * 0.3)).x * 0.5 + 0.5;
				pattern = mix(pattern, smoothstep(0.5, 0.78, streak * 0.55 + lace * 0.45 + crest * 0.25 - 0.1), aa);
			}
			caps = wave_caps * 0.8 * crest * mix(0.35, 1.0, face) * pattern;
		}
		float foam = clamp(max(max(shore * 0.9 * aa, fast), caps), 0.0, 1.0);
		ALBEDO = mix(col, foam_colour, foam);
		ALPHA = mix(alpha, 0.95, foam);
		ROUGHNESS = mix(0.12, 0.7, foam);
		// Ice (question 200): over still water, thinner where it runs, solid
		// and snow-covered from ice_walk_cm.
		// (the flow map's alpha: 1 fresh water, a half sea that can freeze,
		// with its own ice, 0 sea that stays open: Sea.open_at_dist; fresh
		// water's ice goes from the shallows' to the deep water's by depth)
		float fresh = 0.0;
		if (ice_any > 0.0) {
			fresh = mix(ice_at(world_pos.y), deep_ice_at(world_pos.y), clamp((f_water.x - ice_shallow_m) / max(0.01, ice_deep_m - ice_shallow_m), 0.0, 1.0));
		}
		float hot = step(0.99, fm.a) * step(fm.a, 0.998);   // a hot spring's pool (alpha 254) never freezes
		float ice = (fm.a > 0.75 ? fresh : (fm.a > 0.25 ? sea_ice_cm : 0.0)) * max(0.0, 1.0 - speed / ice_open_mps) * (1.0 - hot) * in_map;
		for (int i = 0; i < ice_hole_n && ice > 0.3; i++) {
			if (all(lessThanEqual(abs(world_pos.xz - ice_holes[i].xy), vec2(0.5)))) {
				ice *= ice_holes[i].z;
			}
		}
		if (ice > 0.3) {
			float k = clamp(ice / ice_walk_cm, 0.0, 1.0);
			vec3 ice_col = mix(vec3(0.55, 0.66, 0.72), vec3(0.78, 0.84, 0.88), k);
			float sn = clamp(snow_at(world_pos.y) / 4.0, 0.0, 1.0) * k;
			ALBEDO = mix(ALBEDO, mix(ice_col, vec3(0.86, 0.89, 0.93), sn), 0.35 + 0.65 * k);
			ALPHA = mix(ALPHA, 1.0, 0.4 + 0.6 * k);
			ROUGHNESS = mix(0.2, 0.75, sn);
			NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, k));
		}
		// The tide out over the flats: the little water left thins to nothing
		// towards where the bed comes dry (a river's last reach keeps enough to
		// stay whole), instead of a pale sheet with square
		// holes in it (Kyle, 2026-12-23: "broken sea"). 1 away from the tide.
		float thin = smoothstep(0.04, thin_fade_m, f_tide_left);
		ALPHA *= thin;
		SPECULAR *= thin;
		vec3 up_to = world_pos - (CAMERA_POSITION_WORLD + world_origin);
		if (eye_under > 0.5 && up_to.y > 0.0) {
			from_below = 1.0;
			vec3 ray = normalize(up_to);
			float rise = ray.y - dot(slope, ray.xz) * 0.35;   // each ripple tips the window's edge in or out
			float window = smoothstep(0.62, 0.72, rise);
			// Where the ray goes once it is out in the air: bent flatter.
			vec2 flat_out = (ray.xz - slope * 0.3) * 1.333;
			vec3 out_ray = normalize(vec3(flat_out.x, sqrt(max(0.02, 1.0 - dot(flat_out, flat_out))), flat_out.y));
			float shine = pow(max(0.0, dot(out_ray, under_sun_dir)), 90.0) * under_sun;
			float glint = clamp(0.5 + (slope.x + slope.y) * 0.9, 0.0, 1.0);
			below = mix(under_deep * (0.75 + 0.7 * glint), under_sky * (0.8 + 0.35 * glint), window);
			below += vec3(1.0, 0.95, 0.82) * shine * window * 2.0;
			below = mix(below, foam_colour * under_sky * 0.8, foam * 0.6);
			// Ice lets a dim, even light through and no view of the sky.
			below = mix(below, mix(under_deep, under_sky, 0.35), clamp(ice / ice_walk_cm, 0.0, 1.0));
			below *= COLOR.a;   // (cave pools)
		}
	} else {
		// Side faces: water pouring down a step, or the open side of a pool.
		float fall = gnoise(vec2(world_pos.x * 4.0 + world_pos.z * 4.0, world_pos.y * 1.5 + TIME * 2.2)).x * 0.5 + 0.5;
		float foam = 0.25 + smoothstep(0.4, 0.7, fall) * 0.7;
		ALBEDO = mix(mix(shallow_colour, deep_colour, 0.5), foam_colour, foam);
		ALPHA = mix(0.88, 0.97, foam);
		ROUGHNESS = mix(0.1, 0.7, foam);
		// Seen from behind (from above a fall's lip, through the surface, or
		// from inside the water) the sheet is the water's inside: keep it
		// faint so the steps of a fall over a slanting lip don't stand up
		// out of the surface like fins. Which side is seen is worked out from
		// the face's own normal and where the camera stands, not FRONT_FACING:
		// on Kyle's card (Direct3D 12) that read the wrong way round, so every
		// waterfall's sheet was drawn faint from the front and the cliff
		// showed through it (2026-12-24).
		if (dot(world_normal, CAMERA_POSITION_WORLD + world_origin - world_pos) < 0.0) {
			ALPHA *= 0.25;
		}
		// Seen almost edge-on a side face is a hard line, not a sheet: where a
		// fall's lip steps back a cell, the short face joining the two parts
		// of the sheet runs across the current and is seen from the front at a
		// grazing angle, so at 0.88 to 0.97 cover it drew a vertical seam
		// through the fall (build 15's picture tour on Kyle's card,
		// 2026-12-26). It fades out over the last stretch of angle instead.
		float side_facing = abs(dot(normalize(world_normal), normalize(CAMERA_POSITION_WORLD + world_origin - world_pos)));
		ALPHA *= smoothstep(side_edge_lo, side_edge_hi, side_facing);
	}
	// Seen almost edge-on (the far sea towards the horizon) smooth water's
	// sun highlight runs past what half floats hold: Godot lights in half
	// precision on many graphics cards (Kyle's Radeon on Direct3D 12), so
	// the highlight came out infinite and was drawn as black dots once fog
	// and bloom mixed it (Kyle, 2026-12-25: "black dots when you look out
	// to sea"). Water that grazes the view is rougher, as far-off ripples
	// blur together anyway, which keeps the highlight in range.
	float ndv = dot(NORMAL, VIEW);
	float graze = 1.0 - smoothstep(0.0, graze_cos, abs(ndv));
	ROUGHNESS = max(ROUGHNESS, graze_roughness * graze);
	// That was not enough on Kyle's card (GPU tour, 2026-12-26: dots still on
	// the horizon line, one with a bloom halo): a ripple tipped away from the
	// eye leaves the surface seen at no angle at all, where the lighting's
	// visibility term divides by almost nothing. So the normal is turned
	// towards the eye until it is seen at least at graze_min_cos, and the
	// shine fades out over the last sliver of angle, where fog hides the
	// sea anyway.
	if (ndv < graze_min_cos) {
		NORMAL = normalize(NORMAL + VIEW * (graze_min_cos - ndv));
	}
	SPECULAR *= smoothstep(0.0, graze_min_cos, ndv);
	// Never hand the lighting a colour or cover it can't take: a non-number
	// or an infinity comes out of fog and bloom as a black dot.
	ALBEDO = dreary_look(clamp(ALBEDO, vec3(0.0), vec3(1.0)));
	ALPHA = clamp(ALPHA, 0.0, 1.0);
	if (from_below > 0.5) {
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
		NORMAL = VIEW;
		EMISSION = clamp(below, vec3(0.0), vec3(4.0));
		ALPHA = 0.97;
	}
}

