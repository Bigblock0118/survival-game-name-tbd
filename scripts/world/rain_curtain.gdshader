// Far rain (RainLook): faint falling streaks and drifting sheets on the
// inside of a ring round the camera. Land nearer than the ring hides it.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_front, shadows_disabled;

#include "res://scripts/world/dreary.gdshaderinc"

uniform float radius = 20.0;
uniform float amount = 0.5;   // how hard it rains, 0-1
uniform float open = 1.0;     // fades out underground
uniform vec2 slant = vec2(0.0);   // the drops' speed over the ground, m/s
uniform vec3 tint : source_color = vec3(0.66, 0.69, 0.71);

varying vec3 local;

void vertex() {
	local = VERTEX;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float a = atan(local.z, local.x);
	vec2 tangent = vec2(-sin(a), cos(a));
	float x = a * radius + local.y * dot(slant, tangent) / 9.0;
	float col_w = 0.05 + radius * 0.0022;
	float col = floor(x / col_w);
	float h = hash(vec2(col, radius));
	float period = 1.6 + 2.0 * h;
	float s = fract((local.y + TIME * 9.0) / period + h * 17.0);
	float len = 0.55 / period;
	float streak = smoothstep(0.0, len * 0.4, s) * smoothstep(len, len * 0.6, s);
	float across = 1.0 - abs(fract(x / col_w) * 2.0 - 1.0);
	streak *= across * step(h, 0.2 + 0.6 * amount);
	// Sheets: wide soft bands that drift past, so the rain comes in waves.
	float sheet = vnoise(vec2(x * 0.11 + TIME * 0.7, (local.y + TIME * 6.0) * 0.035 + radius));
	sheet = smoothstep(0.35, 0.85, sheet);
	float edge = smoothstep(-20.0, -12.0, local.y) * smoothstep(20.0, 4.0, local.y);
	ALBEDO = dreary_look(tint);
	ALPHA = (streak * (0.12 + 0.18 * amount) + sheet * 0.09 * amount) * edge * open;
}
