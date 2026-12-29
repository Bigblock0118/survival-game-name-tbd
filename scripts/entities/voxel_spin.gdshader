// voxel_pixel.gdshader for the turning parts of mills and drive trains
// (SpinParts): the same pixel-art look, and the part turned in the vertex
// shader instead of its node in GDScript each frame (the efficiency audit,
// 2026-12-21). Per part: the axis and speed (`spin`, radians a second), the
// angle it had at a time on the shared clock (`spin_at`), and for a stamp a
// lift in place of a turn (`lift`: metres, phase offset; below 0, a saw's
// sash stroking up and down with its crank), and for a trip hammer's helve
// a rock on its axle (`rock`). The CPU sets
// these only when a speed changes; the clock is the `spin_time` global.
// The pixels are worked out before the turn, so they stay on the part.
shader_type spatial;
#include "res://scripts/entities/fade_dither.gdshaderinc"
#include "res://scripts/world/dreary.gdshaderinc"

uniform vec4 albedo : source_color = vec4(0.7, 0.6, 0.5, 1.0);
uniform float texel = 0.02;      // size of one pixel, metres
uniform float amount = 0.13;     // how much a pixel varies, +- share
global uniform float spin_time;
instance uniform vec4 spin = vec4(1.0, 0.0, 0.0, 0.0);   // axis xyz (unit), rate w
instance uniform vec2 spin_at = vec2(0.0, 0.0);          // angle, at spin_time
instance uniform vec2 lift = vec2(0.0, 0.0);             // stamp: lift metres, phase offset
instance uniform float rock = 0.0;                       // a trip hammer's helve: radians it rocks (phase in lift.y)

varying vec3 p;
varying vec3 nrm;
varying flat vec2 fade_show;

float hash3(vec3 c) {
	return fract(sin(dot(c, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

vec3 turn(vec3 v, vec3 k, float c, float s) {
	return v * c + cross(k, v) * s + k * dot(k, v) * (1.0 - c);
}

void vertex() {
	p = VERTEX;
	nrm = NORMAL;
	float ang = spin_at.x + spin.w * (spin_time - spin_at.y);
	if (rock != 0.0) {
		// SpinParts.rock_at: rocked on its axle through `rock` radians as a
		// cam presses it, twice a turn, then dropped back.
		float ph = mod(ang * 2.0 + lift.y, 6.2831853);
		float a = ph < 6.2831853 * 0.8 ? rock * ph / (6.2831853 * 0.8) : 0.0;
		float c = cos(a);
		float s = sin(a);
		VERTEX = turn(VERTEX, spin.xyz, c, s);
		NORMAL = turn(NORMAL, spin.xyz, c, s);
	} else if (lift.x > 0.0) {
		// SpinParts.stamp_lift: up through most of a half turn, then dropped.
		float ph = mod(ang * 2.0 + lift.y, 6.2831853);
		VERTEX.y += ph < 6.2831853 * 0.8 ? lift.x * ph / (6.2831853 * 0.8) : 0.0;
	} else if (lift.x < 0.0) {
		// SpinParts.stroke_at: a saw's sash worked up and down by a crank,
		// -lift.x metres top to bottom, at the top when the crank's angle is 0.
		VERTEX.y += -lift.x * 0.5 * cos(ang + lift.y);
	} else {
		float c = cos(ang);
		float s = sin(ang);
		VERTEX = turn(VERTEX, spin.xyz, c, s);
		NORMAL = turn(NORMAL, spin.xyz, c, s);
	}
	fade_show = fade_instance_levels(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz, INSTANCE_CUSTOM);
}

void fragment() {
	if (fade_hidden(fade_show, FRAGCOORD.xy)) {
		discard;
	}
	vec3 n = abs(normalize(nrm));
	vec2 uv;
	float face;
	if (n.y >= n.x && n.y >= n.z) {
		uv = p.xz; face = 1.0;
	} else if (n.x >= n.z) {
		uv = p.zy; face = 2.0;
	} else {
		uv = p.xy; face = 3.0;
	}
	vec2 cell = floor(uv / texel + 0.001);
	float h = hash3(vec3(cell, face));
	float h2 = hash3(vec3(floor(cell * 0.5), face + 7.0));
	float k = 1.0 + amount * (h * 2.0 - 1.0) + amount * 0.5 * (h2 * 2.0 - 1.0);
	ALBEDO = albedo.rgb * COLOR.rgb * k;   // vertex colours: white when a mesh has none
	ALBEDO = dreary_look(ALBEDO);
	ROUGHNESS = 1.0;
}
