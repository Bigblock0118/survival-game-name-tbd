// Water surface (moving water, asked for by Block; look reworked with Block's
// water textures pass). Colour and alpha come from the depth tint below
// (`shallow_colour`, `deep_colour`), not the vertex colour. On top faces the mesher writes UV.x = depth to the bed in blocks
// (mean of the four columns meeting at a corner, banks 0) and UV.y = how much
// of the bank meets that corner, so the surface is clear and brownish-green in
// the shallows, deep blue-green and darker further out, and shows a thin foam
// line where it laps the bank. Ripples are gradient noise drifting downstream
// with the current, read from a flow map of the area around the player
// (`flow`, from `flow_origin` over `world_size` metres: RG = current x, z,
// stored as 0.5 + v / (2 * flow_max); B = extra white water from 0 to 1 where
// the world marks it, 0 elsewhere). Two offset phases are blended so the
// pattern never stretches (the usual flow-map trick). Fast water gets foam
// streaks along the current; water pouring down a step (side faces) gets
// falling white streaks. Ponds stay still apart from a slow shimmer.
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
uniform vec3 shallow_colour : source_color = vec3(0.36, 0.42, 0.30);
uniform vec3 deep_colour : source_color = vec3(0.04, 0.13, 0.16);
uniform vec3 foam_colour : source_color = vec3(0.86, 0.89, 0.88);
uniform float depth_falloff = 0.55;   // per block of depth

varying vec3 world_pos;
varying vec3 world_normal;
varying vec2 water;   // depth, bank share

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
	water = UV;
}

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453);
}

// Gradient noise with its derivative: (value, d/dx, d/dy).
vec3 gnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	vec2 ga = hash2(i);
	vec2 gb = hash2(i + vec2(1.0, 0.0));
	vec2 gc = hash2(i + vec2(0.0, 1.0));
	vec2 gd = hash2(i + vec2(1.0, 1.0));
	float va = dot(ga, f);
	float vb = dot(gb, f - vec2(1.0, 0.0));
	float vc = dot(gc, f - vec2(0.0, 1.0));
	float vd = dot(gd, f - vec2(1.0, 1.0));
	float v = va + u.x * (vb - va) + u.y * (vc - va) + u.x * u.y * (va - vb - vc + vd);
	vec2 d = ga + u.x * (gb - ga) + u.y * (gc - ga) + u.x * u.y * (ga - gb - gc + gd)
		+ du * (u.yx * (va - vb - vc + vd) + vec2(vb, vc) - va);
	return vec3(v, d);
}

// Ripple height and slope: two octaves of noise.
vec3 ripples(vec2 p) {
	return gnoise(p) * 0.65 + gnoise(p * 2.3 + vec2(5.2, 1.3)) * vec3(0.35, 0.35 * 2.3, 0.35 * 2.3);
}

void fragment() {
	ROUGHNESS = 0.12;
	SPECULAR = 0.3;
	vec4 fm = texture(flow, (world_pos.xz - flow_origin) / world_size);
	vec2 f = (fm.rg - 0.5) * 2.0 * flow_max;
	float speed = length(f);
	if (world_normal.y > 0.5) {
		float t = TIME * 0.5;
		float ph0 = fract(t);
		float ph1 = fract(t + 0.5);
		float w = abs(ph0 - 0.5) * 2.0;
		vec2 p = world_pos.xz * 1.4 + vec2(TIME * 0.04, TIME * 0.03);
		vec3 r0 = ripples(p - f * ph0 * 1.4);
		vec3 r1 = ripples(p + vec2(3.7, 1.3) - f * ph1 * 1.4);
		vec3 r = mix(r0, r1, w);
		float strength = (0.10 + clamp(speed, 0.0, 1.0) * 0.18) * clamp(1.4 - length(fwidth(world_pos.xz)) * 3.0, 0.3, 1.0);
		vec3 n = normalize(vec3(-r.y * strength, 1.0, -r.z * strength));
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		// Depth colour: clear and bed-tinted in the shallows, deep further out.
		float deep = 1.0 - exp(-water.x * depth_falloff);
		vec3 col = mix(shallow_colour, deep_colour, deep);
		float alpha = mix(0.55, 0.96, deep);
		// Fresnel: more sky and less bed at a low angle.
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		alpha = mix(alpha, 1.0, fres * 0.5);
		// Foam: a broken line where it laps the bank, streaks in fast water
		// (and wherever the world marks white water in B).
		vec2 dir = speed > 0.01 ? f / speed : vec2(1.0, 0.0);
		vec2 q = vec2(dot(world_pos.xz, dir), dot(world_pos.xz, vec2(-dir.y, dir.x)));
		float streak = gnoise(vec2(q.x * 0.6 - TIME * speed * 0.9, q.y * 3.5)).x * 0.5 + 0.5;
		float lap = gnoise(world_pos.xz * 3.0 + vec2(TIME * 0.2, 0.0)).x * 0.5 + 0.5;
		float shore = smoothstep(0.1, 0.5, water.y) * smoothstep(0.45, 0.7, lap + water.y * 0.4);
		float white = clamp(fm.b + smoothstep(0.7, 1.6, speed) * 0.6, 0.0, 1.0);
		float churn = gnoise(world_pos.xz * 1.3 - f * TIME * 0.6 + vec2(0.0, TIME * 0.7)).x * 0.5 + 0.5;
		float fast = max(white * smoothstep(0.55, 0.8, streak), fm.b * smoothstep(0.62 - fm.b * 0.3, 0.8, churn));
		// Far off, fine foam would shimmer: fade it to an even veil.
		float aa = clamp(1.6 - length(fwidth(world_pos.xz)) * 6.0, 0.0, 1.0);
		fast = mix(max(fm.b, white * 0.5) * 0.35, fast, aa);
		float foam = clamp(max(shore * 0.9 * aa, fast), 0.0, 1.0);
		ALBEDO = mix(col, foam_colour, foam);
		ALPHA = mix(alpha, 0.95, foam);
		ROUGHNESS = mix(0.12, 0.7, foam);
		// Ice (question 200): over still water, thinner where it runs, solid
		// and snow-covered from ice_walk_cm.
		float ice = ice_cm * max(0.0, 1.0 - speed / ice_open_mps);
		if (ice > 0.3) {
			float k = clamp(ice / ice_walk_cm, 0.0, 1.0);
			vec3 ice_col = mix(vec3(0.55, 0.66, 0.72), vec3(0.78, 0.84, 0.88), k);
			float sn = clamp(snow_cm / 4.0, 0.0, 1.0) * k;
			ALBEDO = mix(ALBEDO, mix(ice_col, vec3(0.86, 0.89, 0.93), sn), 0.35 + 0.65 * k);
			ALPHA = mix(ALPHA, 1.0, 0.4 + 0.6 * k);
			ROUGHNESS = mix(0.2, 0.75, sn);
			NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, k));
		}
	} else {
		// Side faces: water pouring down a step, or the open side of a pool.
		float fall = gnoise(vec2(world_pos.x * 4.0 + world_pos.z * 4.0, world_pos.y * 1.5 + TIME * 2.2)).x * 0.5 + 0.5;
		float foam = 0.25 + smoothstep(0.4, 0.7, fall) * 0.7;
		ALBEDO = mix(mix(shallow_colour, deep_colour, 0.5), foam_colour, foam);
		ALPHA = mix(0.88, 0.97, foam);
		ROUGHNESS = mix(0.1, 0.7, foam);
	}
}
