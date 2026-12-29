// The soft dark ring on the ground round a trunk or a stone (ContactShade;
// Block, 2026-12-28): darkens what is drawn already, most at the middle, and
// stops where the level ground does (INSTANCE_CUSTOM: -x, +x, -z, +z in shares
// of the disc's radius). It is darkest where the roots end and gone at the
// disc's edge.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_back;

uniform float far_m = 32.0;
uniform float dark = 0.58;   // how much darker the ground looks at the roots, as drawn (sRGB, like the blocks' corners)
varying vec2 at;
varying flat vec4 ends;
varying flat float foot;   // the share of the disc the trunk's foot covers
varying float shown;

void vertex() {
	at = VERTEX.xz;
	ends = INSTANCE_CUSTOM;
	foot = length(MODEL_MATRIX[1].xyz);
	float away = distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz);
	shown = 1.0 - smoothstep(far_m * 0.7, far_m, away);
}

void fragment() {
	float r = length(at);
	float ring = 1.0 - smoothstep(foot, 1.0, r);
	vec2 inside = step(at, ends.yw) * step(-ends.xz, at);
	ALBEDO = vec3(0.03, 0.028, 0.022);
	// The blend is in linear light, where the same share looks much fainter.
	ALPHA = 1.0 - pow(1.0 - ring * dark * shown * inside.x * inside.y, 2.2);
}
