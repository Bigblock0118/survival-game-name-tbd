// A slow change of tone over the land (Block, 2026-12-28), so a hillside
// isn't one picture repeated in a grid: brightness up and down by about 8
// percent as drawn and a touch warmer here and cooler there, over patches of
// about 24 m and 6 m. Worked out from the place in the world (add
// world_origin first), and slow enough to take at a face's corners, so it
// costs the pixels nothing. The blocks' vertex shader and the tall grass
// standing on them read the same place, so they keep the same colour.
#ifndef GROUND_TONE_INC
#define GROUND_TONE_INC
float ground_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float ground_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(ground_hash(i), ground_hash(i + vec2(1.0, 0.0)), f.x),
		mix(ground_hash(i + vec2(0.0, 1.0)), ground_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// What to multiply a colour by (linear) at world place `at`.
vec3 ground_tone(vec3 at) {
	vec2 p = at.xz + at.y * vec2(0.83, 0.57);   // a cliff changes with height too
	float big = ground_noise(p / 24.0 + 7.3) - 0.5;
	float small = ground_noise(p / 6.0 + 31.7) - 0.5;
	float light = 1.0 + big * 0.11 + small * 0.07;   // as drawn: 0.91 to 1.09
	float warm = (big - small) * 0.08;
	return pow(vec3(light), vec3(2.2)) * vec3(1.0 + warm, 1.0, 1.0 - warm * 1.4);
}
#endif
