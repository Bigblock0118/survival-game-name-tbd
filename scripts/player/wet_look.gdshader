// Wet look (WetLook): drawn over a player's body and clothes as a material
// overlay. A dark, glossy film whose strength follows how wet they are
// (0-1): skin and cloth darken and pick up sharp highlights, more on top
// surfaces where water runs and beads.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, depth_test_default;

uniform float wet = 0.0;

varying vec3 wn;

void vertex() {
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	float up = clamp(normalize(wn).y * 0.5 + 0.5, 0.0, 1.0);
	ALBEDO = vec3(0.015, 0.017, 0.02);
	ALPHA = clamp(wet, 0.0, 1.0) * (0.5 + 0.15 * up);
	ROUGHNESS = mix(0.55, 0.18, wet);
	SPECULAR = 0.75;
}
