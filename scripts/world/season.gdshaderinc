// The season's look (question 202; SeasonLook sets `season_look` from the
// calendar each frame, see project.godot [shader_globals]):
//   x  autumn, 0 to 1 over the autumn and 1 through the winter;
//   y  bare from the winter, 1 at the end of winter, 0 once the spring's
//      leaves are out (the new leaves are paler while it falls);
//   z  how dry and straw-coloured grass is, 0 to 1;
//   w  spring growth, 1 through the early spring and 0 by early summer
//      (Kyle, 2026-12-19): brighter, yellower fresh leaves, and lime new
//      shoots on the evergreens; grass blocks and tall grass green up
//      brighter too (Block, 2026-12-20, question 910).
// A deciduous species' leaves turn its autumn colour from turn.x to turn.y
// of the autumn and fall from turn.z to turn.w.
global uniform vec4 season_look;
// White frost on the ground, 0 to 1 (WinterSigns.frost).
global uniform float frost_look;
const vec3 FROST_COLOUR = vec3(0.36, 0.43, 0.5);

float season_hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

// How green a colour is (0 for bark, earth, straw; 1 for leaves and grass).
float season_green(vec3 c) {
	return clamp((c.g - max(c.r, c.b)) * 14.0, 0.0, 1.0);
}

// A leaf colour in this season: turned toward `autumn_col` (kept at the leaf's
// own brightness, varied a little by `n`, 0..1 per leaf), pale in spring.
vec3 season_leaf_colour(vec3 c, vec3 autumn_col, vec4 turn, float n) {
	float t = smoothstep(turn.x, turn.y, season_look.x + (n - 0.5) * 0.25);
	float lum = dot(c, vec3(0.3, 0.55, 0.15));
	vec3 a = autumn_col * (lum / max(dot(autumn_col, vec3(0.3, 0.55, 0.15)), 0.001));
	a *= mix(0.8, 1.15, n);
	vec3 young = mix(c, vec3(lum * 1.1, lum * 1.25, lum * 0.55), 0.35);
	c = mix(c, young, clamp(season_look.y * 1.6, 0.0, 1.0));
	return mix(c, a, t);
}

// Share of the leaves fallen now, for this species (0 in full leaf, 1 bare).
float season_leaf_drop(vec4 turn) {
	return max(smoothstep(turn.z, turn.w, season_look.x), season_look.y);
}

// Grass drying to straw (z), keeping its brightness; only green parts change.
vec3 season_dry(vec3 c) {
	float g = season_green(c) * season_look.z;
	float lum = dot(c, vec3(0.3, 0.55, 0.15));
	vec3 straw = vec3(0.62, 0.54, 0.34) * (lum / 0.535) * 1.05;
	return mix(c, straw, g * 0.85);
}

// --- Spring growth (season_look.w; data/climate.json "season_look" "spring",
// kept in step by the smoke test) -------------------------------------------
const float SPRING_HUE = 0.235;
const vec3 SPRING_LIFT_CARDS = vec3(0.6, 1.85, 1.2);
const vec3 SPRING_LIFT_GRASS = vec3(0.35, 1.12, 1.08);
const vec3 SPRING_TIP = vec3(150.0, 200.0, 70.0) / 255.0;
const float SPRING_TIP_STRENGTH = 0.55;
const float SPRING_TIP_PX = 2.0;
const float SPRING_TIP_CELL = 4.0;
const float SPRING_TIP_SHARE = 0.55;
const float SPRING_SPECK_CELL = 2.0;
const float SPRING_SPECK_SHARE = 0.16;
const float SPRING_SPECK_STRENGTH = 0.45;

vec3 season_to_srgb(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

vec3 season_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 season_rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}

vec3 season_hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

// Fresh spring leaves: a linear leaf colour's greens pulled toward the spring
// hue and lifted by `lift` (hue pull, brightness, saturation), by the spring.
vec3 season_spring_leaf(vec3 c, vec3 lift) {
	float w = season_look.w;
	if (w <= 0.0) {
		return c;
	}
	vec3 hsv = season_rgb2hsv(clamp(season_to_srgb(c), 0.0, 1.0));
	if (hsv.x <= 0.12 || hsv.x >= 0.45 || hsv.y <= 0.15) {
		return c;
	}
	vec3 n = vec3(hsv.x + (SPRING_HUE - hsv.x) * lift.x, min(1.0, hsv.y * lift.z), min(1.0, hsv.z * lift.y));
	return mix(c, season_to_linear(season_hsv2rgb(n)), w);
}

// Fresh spring grass (Block, 2026-12-20, question 910): grass blocks and tall
// grass get the same lift as the leaves through the early spring. Applied
// before `season_dry`; only the green parts change (seed heads, straw and
// earth keep their colour).
vec3 season_spring_grass(vec3 c) {
	if (season_look.w <= 0.0) {
		return c;
	}
	return mix(c, season_spring_leaf(c, SPRING_LIFT_GRASS), season_green(c));
}

// The evergreens' new shoots (pine, spruce, yew): a lime blend on a linear
// colour, `share` of it (0..1) by the spring.
vec3 season_spring_shoot(vec3 c, float strength) {
	vec3 lime = season_to_linear(mix(season_to_srgb(c), SPRING_TIP, strength));
	return mix(c, lime, season_look.w);
}
