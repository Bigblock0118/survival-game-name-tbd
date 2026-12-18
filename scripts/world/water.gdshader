// Water surface (moving water, asked for by Block). The vertex colour carries
// the water colour and alpha, as before. Small ripples are drawn into the
// normal from the world position; on the river and streams they drift
// downstream with the current, read from a flow map of the area around the
// player (`flow`, from `flow_origin` over `world_size` metres: RG = current x, z, stored as 0.5 + v / (2 * flow_max)). Ponds stay
// still apart from a slow shimmer. Two offset phases are blended so the
// pattern never stretches (the usual flow-map trick).
shader_type spatial;
render_mode blend_mix, cull_disabled;

uniform sampler2D flow : filter_linear, repeat_disable;
uniform vec2 world_size = vec2(512.0, 512.0);
uniform vec2 flow_origin = vec2(0.0, 0.0);
uniform float flow_max = 2.0;
// Ice (Ice, SnowView; question 200): the ice on still water at the camera's
// latitude (cm); running water freezes thinner in proportion to its current
// and stays open from ice_open_mps. From ice_walk_cm it is solid ice; snow
// lies on it like on the ground.
uniform float ice_cm = 0.0;
uniform float ice_walk_cm = 6.0;
uniform float ice_open_mps = 0.5;
uniform float snow_cm = 0.0;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
}

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

// Height of a ripple pattern and its slope (x, z).
vec3 ripples(vec2 p) {
	float a = p.x * 1.9 + p.y * 0.6;
	float b = p.y * 2.3 - p.x * 0.8;
	float c = (p.x + p.y) * 3.1;
	float h = sin(a) * 0.5 + sin(b) * 0.35 + sin(c) * 0.15;
	float dx = cos(a) * 1.9 * 0.5 - cos(b) * 0.8 * 0.35 + cos(c) * 3.1 * 0.15;
	float dz = cos(a) * 0.6 * 0.5 + cos(b) * 2.3 * 0.35 + cos(c) * 3.1 * 0.15;
	return vec3(h, dx, dz);
}

void fragment() {
	ALBEDO = srgb_to_linear(COLOR.rgb);
	ALPHA = COLOR.a;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
	if (world_normal.y > 0.5) {
		vec2 f = (texture(flow, (world_pos.xz - flow_origin) / world_size).rg - 0.5) * 2.0 * flow_max;
		float ice = ice_cm * max(0.0, 1.0 - length(f) / ice_open_mps);
		if (ice > 0.3) {
			float k = clamp(ice / ice_walk_cm, 0.0, 1.0);
			vec3 ice_col = mix(vec3(0.55, 0.66, 0.72), vec3(0.78, 0.84, 0.88), k);
			float sn = clamp(snow_cm / 4.0, 0.0, 1.0) * k;
			ALBEDO = mix(ALBEDO, mix(ice_col, vec3(0.86, 0.89, 0.93), sn), 0.35 + 0.65 * k);
			ALPHA = mix(ALPHA, 1.0, 0.4 + 0.6 * k);
			ROUGHNESS = mix(0.2, 0.75, sn);
		} else {
			float t = TIME * 0.6;
			float ph0 = fract(t);
			float ph1 = fract(t + 0.5);
			float w = abs(ph0 - 0.5) * 2.0;
			vec2 base = world_pos.xz * 1.6 + vec2(TIME * 0.05, TIME * 0.03);
			vec3 r0 = ripples(base - f * ph0 * 1.6);
			vec3 r1 = ripples(base + vec2(3.7, 1.3) - f * ph1 * 1.6);
			vec3 r = mix(r0, r1, w);
			float strength = 0.06 + clamp(length(f), 0.0, 1.0) * 0.1;
			vec3 n = normalize(vec3(-r.y * strength, 1.0, -r.z * strength));
			NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		}
	}
}
