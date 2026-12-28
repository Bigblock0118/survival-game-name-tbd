// The soft dark ring on the ground round a trunk or a stone (ContactShade;
// Block, 2026-12-28): darkens what is drawn already, most at the middle, and
// stops where the level ground does (INSTANCE_CUSTOM: -x, +x, -z, +z in shares
// of the disc's radius).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_back;

uniform float far_m = 32.0;
uniform float dark = 0.42;
varying vec2 at;
varying flat vec4 ends;
varying float shown;

void vertex() {
	at = VERTEX.xz;
	ends = INSTANCE_CUSTOM;
	float away = distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz);
	shown = 1.0 - smoothstep(far_m * 0.7, far_m, away);
}

void fragment() {
	float r = length(at);
	float ring = 1.0 - smoothstep(0.35, 1.0, r);
	vec2 inside = step(at, ends.yw) * step(-ends.xz, at);
	ALBEDO = vec3(0.03, 0.028, 0.022);
	ALPHA = ring * dark * shown * inside.x * inside.y;
}
