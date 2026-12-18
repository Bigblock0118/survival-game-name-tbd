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
// Wind ruffles the surface into waves running downwind (more on wide still
// water than it looks on streams); rain_rate (a global, 0..1) adds
// expanding rings where drops land.
global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform float rain_rate;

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
		float t = TIME * 0.6;
		float ph0 = fract(t);
		float ph1 = fract(t + 0.5);
		float w = abs(ph0 - 0.5) * 2.0;
		vec2 base = world_pos.xz * 1.6 + vec2(TIME * 0.05, TIME * 0.03);
		vec3 r0 = ripples(base - f * ph0 * 1.6);
		vec3 r1 = ripples(base + vec2(3.7, 1.3) - f * ph1 * 1.6);
		vec3 r = mix(r0, r1, w);
		float strength = 0.06 + clamp(length(f), 0.0, 1.0) * 0.1;
		vec2 slope = r.yz * strength;
		// Wind waves: two trains along the wind, scrolling downwind.
		vec2 wd = normalize(wind_dir + vec2(0.0001, 0.0));
		vec2 wp = vec2(dot(world_pos.xz, wd), dot(world_pos.xz, vec2(-wd.y, wd.x)));
		float k1 = wp.x * 2.4 - TIME * 3.0 + sin(wp.y * 0.7) * 0.8;
		float k2 = wp.x * 4.1 + wp.y * 1.3 - TIME * 4.6;
		float wa = wind_strength * 0.22;
		slope += wd * (cos(k1) * 2.4 * wa + cos(k2) * 4.1 * wa * 0.4);
		// Rain rings: a grid of cells, each with a drop at its own time.
		if (rain_rate > 0.0) {
			for (int i = 0; i < 2; i++) {
				vec2 g = world_pos.xz * (i == 0 ? 2.2 : 3.1) + float(i) * 7.3;
				vec2 cell = floor(g);
				vec2 h = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
				float tt = fract(TIME * 0.9 + h.x);
				if (h.y < rain_rate) {
					vec2 d = fract(g) - (0.25 + 0.5 * h);
					float dist = length(d);
					float ring = sin((dist - tt * 0.45) * 60.0) * smoothstep(0.08, 0.0, abs(dist - tt * 0.45)) * (1.0 - tt);
					slope += (dist > 0.001 ? d / dist : vec2(0.0)) * ring * 0.35;
				}
			}
		}
		vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	}
}
