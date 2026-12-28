// Metal being forged (SmithModels; Block, 2026-12-28): the voxel items'
// pixels (voxel_pixel.gdshader), and when hot its own light at its heat
// `heat_c` (HeatLook.STOPS), pixel by pixel: the ends and thin edges
// (COLOR.a) are cooler than the middle, and flakes of dark scale spread as it
// cools. Faces keep their shading, so the shape can be read at a bright heat.
// Look only.
shader_type spatial;

const int STOPS = 9;
uniform vec4 stops[STOPS];       // xyz the light it gives, w at this heat (degrees C)
uniform float texel = 0.0125;    // size of one pixel, metres
instance uniform float heat_c = 20.0;
instance uniform float in_coals = 0.0;   // 1: the fire keeps it hot all through

varying vec3 p;
varying vec3 nrm;

float hash3(vec3 c) {
	return fract(sin(dot(c, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

vec3 glow(float t) {
	vec3 c = vec3(0.0);
	for (int i = 1; i < STOPS; i++) {
		c = mix(c, stops[i].xyz, clamp((t - stops[i - 1].w) / (stops[i].w - stops[i - 1].w), 0.0, 1.0));
	}
	return c;
}

void vertex() {
	p = VERTEX;
	nrm = NORMAL;
}

void fragment() {
	vec3 n = abs(normalize(nrm));
	vec2 uv = p.xy;
	float face = 0.7;
	if (n.y >= n.x && n.y >= n.z) {
		uv = p.xz;
		face = 1.0;
	} else if (n.x >= n.z) {
		uv = p.zy;
		face = 0.52;
	}
	vec2 cell = floor(uv / texel + 0.001);
	float h = hash3(vec3(cell, face * 10.0));
	float flake = hash3(vec3(cell + 71.0, face * 30.0));
	float scaled = step(mix(0.62, 0.9, smoothstep(780.0, 1200.0, heat_c)), flake);
	float t = heat_c - COLOR.a * mix(150.0, 50.0, in_coals) - scaled * mix(130.0, 55.0, smoothstep(800.0, 1150.0, heat_c)) + (h - 0.5) * 34.0;
	t += 14.0 * sin(TIME * 2.3 + p.x * 21.0) * sin(TIME * 1.7 - p.z * 17.0 + p.x * 9.0);
	float lit = smoothstep(560.0, 900.0, t);
	ALBEDO = COLOR.rgb * (1.0 + 0.16 * (h - 0.5)) * (1.0 - 0.92 * lit) * (1.0 - 0.25 * scaled * smoothstep(300.0, 600.0, heat_c));
	EMISSION = glow(t) * face;
	ROUGHNESS = 0.9;
}
