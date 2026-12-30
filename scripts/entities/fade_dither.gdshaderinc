// Things that come and go by distance from the camera without popping
// (Block, 2026-12-19: grass and plants popped in). An instance is shown only
// over a band of distances and handed over by an ordered dither: it fades as
// a whole, by the distance of its own origin, so two looks of the same thing
// that use the same ramp (a plant's far sprite and its near model, a full
// model and its lighter one) cover every pixel exactly once between them.
// `fade_jitter` moves each instance's band by up to that many metres either
// way (by a hash of where it stands, the same for both of its looks), so a
// field of plants comes in plant by plant and not as one ring.
// A shader that includes this calls fade_levels() in vertex() into a
// `varying flat vec2` and discards in fragment() when fade_hidden() says so,
// at the end of fragment(), after its texture reads: a discard before them
// gives real graphics cards the wrong mip level on the pixels kept.
// Models lying in the world (EntityViews' plant and ground item models) share
// their materials with the same things held or placed, so they carry their
// band per instance instead: fade_instance_levels() reads it from
// INSTANCE_CUSTOM (fade_in.x, fade_in.y, fade_out.x, 1000 + fade_out.y; no
// fade when the last is under 1000, as it is for anything that isn't such a
// model: zeros, or a building piece's cut) and moves it by
// FADE_INSTANCE_JITTER (EntityViews.MODEL_JITTER_M, which the
// sprites' material sets as its fade_jitter so the two match).
const float FADE_INSTANCE_JITTER = 1.5;

#include "res://scripts/world/world_origin.gdshaderinc"

// Shown from fade_in.x (nothing) to fade_in.y (all), hidden from fade_out.x
// (all) to fade_out.y (nothing). Distances in metres from the camera.
uniform vec2 fade_in = vec2(-2.0, -1.0);
uniform vec2 fade_out = vec2(100000.0, 100001.0);
uniform float fade_jitter = 0.0;

float fade_ramp(vec2 r, float d) {
	return clamp((d - r.x) / max(r.y - r.x, 0.001), 0.0, 1.0);
}

// 0..1 for a spot on the ground (quarter-metre cells, steady far from 0).
// `xz` is a place in the world: a caller with a drawn position (shifted by
// the floating origin, WorldOrigin) adds world_origin first, as fade_levels()
// and fade_instance_levels() do, or every band would jump when the origin moves.
float fade_hash(vec2 xz) {
	vec3 q = fract(floor(xz * 4.0).xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// x: how far in it is (0 nothing, 1 all); y: how far out (0 all, 1 nothing).
vec2 fade_levels(vec3 origin, vec3 cam) {
	float d = distance(origin, cam);
	if (fade_jitter > 0.0) {
		d += (fade_hash(origin.xz + world_origin.xz) * 2.0 - 1.0) * fade_jitter;
	}
	return vec2(fade_ramp(fade_in, d), fade_ramp(fade_out, d));
}

vec2 fade_instance_levels(vec3 origin, vec3 cam, vec4 band) {
	if (band.w < 1000.0) {
		return vec2(1.0, 0.0);
	}
	float d = distance(origin, cam) + (fade_hash(origin.xz + world_origin.xz) * 2.0 - 1.0) * FADE_INSTANCE_JITTER;
	return vec2(fade_ramp(band.xy, d), fade_ramp(vec2(band.z, band.w - 1000.0), d));
}

float fade_bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}

// True for the pixels (FRAGCOORD.xy) an instance at these levels leaves out.
bool fade_hidden(vec2 levels, vec2 frag) {
	if (levels.x >= 1.0 && levels.y <= 0.0) {
		return false;
	}
	float b = fade_bayer4(frag);
	return b >= levels.x || b < levels.y;
}

// The same hand-over with interleaved gradient noise in place of the 4x4 grid
// (trees on trial, voxel_tree.gdshaderinc). Both looks of one thing must use
// the same test, or they no longer cover every pixel exactly once.
bool fade_hidden_noise(vec2 levels, vec2 frag) {
	if (levels.x >= 1.0 && levels.y <= 0.0) {
		return false;
	}
	float b = fract(52.9829189 * fract(dot(floor(frag), vec2(0.06711056, 0.00583715))));
	return b >= levels.x || b < levels.y;
}
