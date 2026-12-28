// What the raised snow layer (snow_layer.gdshader) and the trails pressed
// into it (snow_trail.gdshader) share, so the two always meet: SnowView's
// cover map, how deep the snow stands on a column, and the snow's look.
#include "res://scripts/world/world_origin.gdshaderinc"
#include "res://scripts/world/snow_height.gdshaderinc"
uniform sampler2D cover : filter_nearest, repeat_disable;
uniform vec2 cover_origin = vec2(0.0);
uniform vec2 cover_centre = vec2(0.0);
uniform float cover_far = 32.0;
uniform float fade_m = 8.0;
uniform float min_cm = 2.0;

varying float v_cm;       // the untrodden snow's depth on this column
varying float v_pressed;  // 1 on trodden snow
varying vec3 v_world;

// The raised layer's depth (cm) over the cover map's column `cell`, whose
// texel is `cv`; 0 where it has none.
float layer_cm(ivec2 cell, vec3 cv) {
	vec2 mid = cover_origin + vec2(cell) + 0.5;
	vec2 off = abs(mid - cover_centre);
	float fade = 1.0 - smoothstep(cover_far - fade_m, cover_far, max(off.x, off.y));
	return cv.r < 1.0e5 && cv.b < 0.5 ? snow_cm_at(cv.r) * fade : 0.0;
}

// How far (m) below a column's top (`cv`) the snow on its side toward `way`
// reaches. As deep as the snow, so a lower neighbour's snow meets it with no
// gap; and down a step of one block it hangs on to the foot of the step, so
// no dark strip of the block shows between the two (Kyle, 2026-12-28), sooner
// the deeper it is. A higher wall or cliff keeps its bare face.
const float STEP_M = 1.05;
const float HANG = 8.0;   // times the snow's depth
float side_m(ivec2 cell, vec3 cv, vec3 way, float cm) {
	ivec2 next = cell + ivec2(round(way.xz));
	ivec2 size = textureSize(cover, 0);
	float foot = cm * 0.01;
	if (next.x >= 0 && next.y >= 0 && next.x < size.x && next.y < size.y) {
		float drop = cv.r - texelFetch(cover, next, 0).r;
		if (drop > 0.0 && drop <= STEP_M) {
			foot = max(foot, min(drop, cm * 0.01 * HANG));
		}
	}
	return foot;
}

// A side's foot stands this far out from the block's face, or the two would
// flicker through each other.
const float OUT_M = 0.02;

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
	ALBEDO = vec3(0.86, 0.89, 0.93) * grain * mix(vec3(1.0), vec3(0.86, 0.90, 0.95), v_pressed);   // trodden snow is a little darker
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
}
