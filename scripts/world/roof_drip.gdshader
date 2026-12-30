// Drips off a roof's edge (RainLook): each instance stands where a drop
// leaves the edge; it falls, breaks on what is below, and the next one forms.
// Custom data: how far it falls (m), phase, the wait between drops (s), and a
// draw that thins them out in light rain.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;

#include "res://scripts/world/dreary.gdshaderinc"

uniform float amount = 0.5;
uniform vec3 tint : source_color = vec3(0.75, 0.78, 0.82);

varying flat float strength;

void vertex() {
	float fall = sqrt(2.0 * INSTANCE_CUSTOM.r / 9.8);
	float wait = INSTANCE_CUSTOM.b * mix(1.8, 0.5, amount);
	float period = fall + wait;
	float t = fract(TIME / period + INSTANCE_CUSTOM.g) * period;
	vec3 top = MODEL_MATRIX[3].xyz;
	vec3 centre = top;
	float len = 0.05;
	float wide = 0.018;
	strength = step(INSTANCE_CUSTOM.a, 0.35 + 0.65 * amount);
	if (t < wait) {
		// The drop swelling on the edge.
		len = 0.02 + 0.04 * t / wait;
		centre.y -= len * 0.5;
	} else if (t < wait + fall - 0.02) {
		float f = t - wait;
		len = clamp(9.8 * f * 0.035, 0.05, 0.22);
		centre.y -= 4.9 * f * f;
	} else {
		// Where it lands: a short flat spatter.
		len = 0.03;
		wide = 0.11;
		centre.y -= INSTANCE_CUSTOM.r - 0.03;
		strength *= 0.6;
	}
	vec3 to_cam = INV_VIEW_MATRIX[3].xyz - centre;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to_cam) + vec3(1e-5, 0.0, 0.0));
	vec3 wpos = centre + side * VERTEX.x * wide + vec3(0.0, VERTEX.y * len, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(wpos, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(to_cam), 0.0)).xyz);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	ALBEDO = dreary_look(tint);
	ALPHA = 0.75 * across * strength;
}
