// Tall grass in the wind (included by tall_grass.gdshader and
// tall_grass_back.gdshader; globals set by WeatherView from Wind). Blades
// lean downwind by their height above the clump's base, gusts push them
// further, and each clump sways at its own phase.
// Clumps come in at the edge of the grass by distance from the camera
// (Block, 2026-12-19: grass popped in a 16 m square at a time): between
// grass_fade.x and grass_fade.y metres each clump, at its own distance, rises
// out of the ground and fills in by an ordered dither. `appear` (0 to 1, set
// per chunk column by TallGrassView) brings a newly found column in the same
// way over a moment, wherever it is.
global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform float wind_gust;
#include "res://scripts/world/world_origin.gdshaderinc"
#include "res://scripts/world/season.gdshaderinc"
#include "res://scripts/world/dreary.gdshaderinc"
#include "res://scripts/entities/fade_dither.gdshaderinc"
#include "res://scripts/world/snow_height.gdshaderinc"
#include "res://scripts/world/ground_tone.gdshaderinc"

// Snow over the grass (Kyle, 2026-12-28: "snow should not show the grass in
// it"): as it deepens to grass_bury_cm it presses the blades down, and from
// there they are out of sight. In SnowView's cover map a stand under a roof
// has no snow on it and stays; outside the map every stand is in the open.
uniform float snow_any = 0.0;
uniform float grass_bury_cm = 20.0;
uniform sampler2D cover : filter_nearest, repeat_disable;
uniform vec2 cover_origin = vec2(0.0);

uniform vec2 grass_fade = vec2(76.0, 92.0);
// How low a clump starts (share of its height) and the share of the band one
// clump takes to come in; the rest spreads the clumps' own distances out.
uniform float grass_low = 0.35;
uniform float grass_ramp = 0.4;
instance uniform float appear = 1.0;
// The grass's colour is its cells' colour times this (data/plants.json
// tall_grass "tone"; Block, 2026-12-21: tall grass was lighter than the
// grass block it stands on).
uniform vec3 grass_tone = vec3(1.0);

// Far grass thinned out (Kyle, 2026-12-21: draw grass further without it
// costing more): from grass_thin.x to grass_thin.y metres the share of
// stands drawn falls from all to grass_thin.z, each stand dropped at its own
// number (shrinking away over grass_thin_soft of the share, not popping),
// and the stands kept grow wider by the share to the power grass_widen, so
// the field still looks as full (TallGrassView.THIN_*; set only on the
// distant tufts' material, off for every other). A stand's number, 0 to 1,
// comes in its colour's alpha (below), so TallGrassView knows it too and
// sends a far tile only the stands some distance in it can show.
uniform vec3 grass_thin = vec3(100000.0, 100001.0, 1.0);
uniform float grass_thin_soft = 0.08;
uniform float grass_widen = 0.7;

// Every tuft bent into its own shape (Kyle, 2026-12-23: "the grass on top of
// the grass blocks need more models, they look all the same"). A chunk
// column draws each clump shape as one tuft mesh, so without this every tuft
// of a shape in 16 m was the same blades turned and sized. Here each tuft,
// by a hash of where it stands (so it keeps its shape at every detail level
// and when its column is drawn again), curls its blades round by up to
// grass_vary.x radians at grass_vary_h metres up, spreads them out or draws
// them in by grass_splay (in, out: shares at grass_vary_h), squashes into a
// flatter fan by up to grass_vary.y each way, and bows its outer blades over
// by up to grass_vary.z metres per metre out. Only the vertex shader: no
// more meshes, draws or triangles (TallGrassView.vary; data/plants.json
// tall_grass "tufts" "vary"). grass_vary_h 0 turns it off.
uniform vec3 grass_vary = vec3(0.0);
uniform vec2 grass_splay = vec2(0.0);
uniform float grass_vary_h = 0.0;
// And its own green: by up to grass_vary_tint.x warmer (yellow) or cooler
// (blue-green), and its tips paler toward straw by up to grass_vary_tint.y.
uniform vec2 grass_vary_tint = vec2(0.0);
varying vec3 grass_tint;

varying flat float grass_show;
// Which of a clump's detail levels this is drawn as (TallGrassView's
// LOD_*): the full clump near the camera hands over to lighter copies
// further off through fade_dither's ramps (fade_in, fade_out and
// fade_jitter, set per level on the material), each clump at its own
// distance, so between two levels every pixel is drawn exactly once.
varying flat vec2 grass_lod;

void vertex() {
	grass_tint = vec3(1.0);
	float gd = distance(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	// A distant tuft whose column has no nearer tufts to hand over to yet
	// (TallGrassView lays those out once the column is near) comes with a
	// colour alpha under 0.5 and is drawn at every distance, so there is
	// never a gap; every other tuft's alpha is 0.5 or more (1 on a laid-out
	// tuft). Twice the alpha's fraction is a distant tuft's thinning number.
	grass_lod = COLOR.a < 0.5 ? vec2(1.0, 0.0) : fade_levels(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	float band = max(grass_fade.y - grass_fade.x, 0.001);
	float own = band * clamp(grass_ramp, 0.05, 1.0);
	float start = grass_fade.x + fade_hash(MODEL_MATRIX[3].xz + world_origin.xz) * (band - own);
	grass_show = (1.0 - clamp((gd - start) / own, 0.0, 1.0)) * clamp(appear, 0.0, 1.0);
	// A clump that is all the way out, or drawn by another detail level at
	// this distance, is drawn as nothing at all.
	bool shown = grass_show > 0.0 && grass_lod.x > 0.0 && grass_lod.y < 1.0;
	VERTEX *= shown ? vec3(1.0, mix(grass_low, 1.0, grass_show), 1.0) : vec3(0.0);
	if (grass_thin.z < 1.0) {
		float keep = mix(1.0, grass_thin.z, clamp((gd - grass_thin.x) / max(grass_thin.y - grass_thin.x, 0.001), 0.0, 1.0));
		float stay = clamp((keep - fract(COLOR.a * 2.0)) / max(grass_thin_soft, 0.001), 0.0, 1.0);
		float wide = pow(max(keep, 0.05), -grass_widen);
		VERTEX *= vec3(wide * stay, stay, wide * stay);
	}
	if (grass_vary_h > 0.0) {
		vec2 at = floor((MODEL_MATRIX[3].xz + world_origin.xz) * 64.0);   // where it stands in the world, not where it is drawn
		vec4 q = fract(at.xyxy * vec4(0.1031, 0.1030, 0.0973, 0.1099));
		q += dot(q, q.wzxy + 33.33);
		vec4 r = fract((q.xxyz + q.yzzw) * q.zywx);
		float t = clamp(VERTEX.y / grass_vary_h, 0.0, 1.6);
		float curl = (r.x - 0.5) * 2.0 * grass_vary.x * t;
		float sq = (r.z - 0.5) * 2.0 * grass_vary.y;
		vec2 xz = VERTEX.xz * (1.0 + mix(-grass_splay.x, grass_splay.y, r.y) * t) * vec2(1.0 + sq, 1.0 - sq);
		float c = cos(curl);
		float s = sin(curl);
		VERTEX.xz = vec2(c * xz.x - s * xz.y, s * xz.x + c * xz.y);
		VERTEX.y -= grass_vary.z * r.w * t * length(xz);
		NORMAL.xz = vec2(c * NORMAL.x - s * NORMAL.z, s * NORMAL.x + c * NORMAL.z);
		float warm = (fract(r.x * 7.13 + r.y * 3.7) - 0.5) * 2.0 * grass_vary_tint.x;
		float tip = fract(r.z * 5.31 + r.w * 2.9) * grass_vary_tint.y * clamp(t - 0.4, 0.0, 1.0);
		grass_tint = mix(vec3(1.0 + warm * 0.6, 1.0, 1.0 - warm), vec3(1.25, 1.12, 0.7), tip);
	}
	grass_tint *= ground_tone(MODEL_MATRIX[3].xyz + world_origin);   // as the ground it stands on
	if (snow_any > 0.05) {
		vec3 foot = MODEL_MATRIX[3].xyz + world_origin;
		ivec2 sc = ivec2(floor(foot.xz - cover_origin));
		ivec2 ss = textureSize(cover, 0);
		bool roofed = sc.x >= 0 && sc.y >= 0 && sc.x < ss.x && sc.y < ss.y && texelFetch(cover, sc, 0).r > foot.y + 0.6;
		float buried = roofed ? 0.0 : snow_cm_at(foot.y) / max(grass_bury_cm, 0.1);
		VERTEX *= buried >= 1.0 ? vec3(0.0) : vec3(1.0, mix(1.0, 0.15, smoothstep(0.2, 1.0, buried)), 1.0);
	}
	// Height above the clump's base in metres (pack meshes come in their
	// own units, scaled by the instance transform).
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float hh = clamp(wp.y - MODEL_MATRIX[3].y, 0.0, 1.6);
	float ph = dot(MODEL_MATRIX[3].xz + world_origin.xz, vec2(0.41, 0.23));
	float wave = sin(TIME * 1.9 + ph + dot(wp.xz + world_origin.xz, wind_dir) * 0.35);
	float sway = (wind_strength * (0.7 + 0.3 * wave) + wind_gust) * 0.22 + 0.025 * sin(TIME * 2.3 + ph * 2.0);
	vec3 disp = vec3(wind_dir.x, 0.0, wind_dir.y) * sway * hh * hh;
	disp.y = -length(disp.xz) * 0.35 * hh;
	mat3 m = mat3(MODEL_MATRIX);
	VERTEX += vec3(dot(m[0], disp) / dot(m[0], m[0]), dot(m[1], disp) / dot(m[1], m[1]), dot(m[2], disp) / dot(m[2], m[2]));
}

void fragment() {
	if (grass_show < 1.0 && fade_bayer4(FRAGCOORD.xy) >= grass_show) {
		discard;
	}
	if (fade_hidden(grass_lod, FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = dreary_look(season_dry(season_spring_grass(COLOR.rgb * grass_tint * grass_tone)));   // fresh in early spring (question 910), straw in autumn and winter (question 202)
	ALBEDO = mix(ALBEDO, FROST_COLOUR, frost_look * 0.16);   // rimed blades (WinterSigns)
	ROUGHNESS = 1.0;
}
