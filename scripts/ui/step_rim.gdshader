// The soft outline round a trunk or a fallen log a start step asks for
// (StepGuide): a sleeve just outside it that shows only toward its edges, so
// it stays a rim even where the thing inside is thinner than the sleeve.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.9, 0.55, 0.8);
uniform float soft = 1.6;   // higher: a thinner rim

void fragment() {
	float edge = 1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	// A cylinder's side runs from 0 to 0.5 in UV.y: fade out at both ends.
	float ends = smoothstep(0.0, 0.08, UV.y) * smoothstep(0.0, 0.08, 0.5 - UV.y);
	ALBEDO = color.rgb;
	ALPHA = color.a * pow(edge, soft) * ends;
}
