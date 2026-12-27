// The raised snow layer near the camera (SnowView; Kyle, 2026-12-26: "the
// more it snows it should build up"). The mesh is one quad top and four
// sides for each 1 m column of SnowView's cover map (UV = the column, UV2.x
// 1 on a top edge, 0 at a side's foot). Each column's top is lifted to its
// cover height (R; a flat top open to the sky) plus the snow lying at that
// height, and its sides run down below it as far as the snow is deep, so
// steps stay steps and meet the snow below.
// Water and sloped covers (B >= 0.5), unknown columns and snow under
// min_cm get no layer (the block shader's white tops show thin snow). The
// layer thins out over fade_m before cover_far (Chebyshev distance from
// cover_centre, as the block shader's map) and is patchy while thin, with
// the same patch noise as the block shader.
shader_type spatial;
render_mode cull_disabled;

#include "res://scripts/world/world_origin.gdshaderinc"
uniform sampler2D cover : filter_nearest, repeat_disable;
uniform vec2 cover_origin = vec2(0.0);
uniform vec2 cover_centre = vec2(0.0);
uniform float cover_far = 32.0;
uniform float fade_m = 8.0;
uniform float min_cm = 2.0;
uniform float snow_levels[8];
uniform float cool_from_m = 50.0;
uniform float cool_per_m = 0.075;
uniform float cool_max_c = 14.0;
uniform float level_c = 2.0;

varying float v_cm;
varying vec3 v_world;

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

void vertex() {
	ivec2 cell = ivec2(UV + 0.25);
	vec3 cv = texelFetch(cover, cell, 0).rgb;
	vec2 mid = cover_origin + vec2(cell) + 0.5;
	vec2 off = abs(mid - cover_centre);
	float fade = 1.0 - smoothstep(cover_far - fade_m, cover_far, max(off.x, off.y));
	float cm = 0.0;
	if (cv.r < 1.0e5 && cv.b < 0.5) {
		cm = by_height(snow_levels[0], snow_levels[1], snow_levels[2], snow_levels[3],
			snow_levels[4], snow_levels[5], snow_levels[6], snow_levels[7], cv.r) * fade;
	}
	v_cm = cm;
	if (cm < min_cm) {
		VERTEX.y = -10000.0;   // no layer: out of sight under the world
	} else {
		// A side's foot goes as far below the column's top as the snow is deep,
		// so a lower neighbour's snow meets it with no gap.
		VERTEX.y = cv.r + (UV2.x > 0.5 ? cm * 0.01 : -cm * 0.01);
	}
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + world_origin;   // in the world, so the patches stay put when the origin moves
}

void fragment() {
	if (v_cm < min_cm) {
		discard;
	}
	// Patchy at first, whole once it is a few cm deep (as the block shader).
	float patch = snow_noise(v_world.xz * 1.3) * 0.6 + snow_noise(v_world.xz * 4.1) * 0.4;
	float share = smoothstep(0.0, 1.0, v_cm / 6.0 - patch * 0.9 + 0.2);
	if (share < 0.5) {
		discard;
	}
	float grain = 0.94 + 0.06 * snow_noise(v_world.xz * 9.0 + v_world.y * 3.0);
	ALBEDO = vec3(0.86, 0.89, 0.93) * grain;
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
}
