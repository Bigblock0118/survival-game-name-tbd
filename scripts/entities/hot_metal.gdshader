// Metal being forged (SmithModels; Block, 2026-12-28): the voxel items'
// pixels (voxel_pixel.gdshader), and when hot its own light, `hot`, in place
// of an added film, so the faces keep their shading and the shape can still
// be read at a bright heat. Cooler at the corners of each pixel's hash. Look only.
shader_type spatial;

uniform vec3 hot : source_color = vec3(0.0);
uniform float share = 0.0;       // how much of its look is the glow, 0 cold to 1
uniform float texel = 0.0125;    // size of one pixel, metres

varying vec3 p;
varying vec3 nrm;

float hash3(vec3 c) {
	return fract(sin(dot(c, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	p = VERTEX;
	nrm = NORMAL;
}

void fragment() {
	vec3 n = abs(normalize(nrm));
	vec2 uv = p.xy;
	float face = 0.62;
	if (n.y >= n.x && n.y >= n.z) {
		uv = p.xz;
		face = 1.0;
	} else if (n.x >= n.z) {
		uv = p.zy;
		face = 0.46;
	}
	vec2 cell = floor(uv / texel + 0.001);
	float h = hash3(vec3(cell, face * 10.0));
	ALBEDO = COLOR.rgb * (1.0 + 0.16 * (h - 0.5)) * (1.0 - share);
	float scale = step(0.86, hash3(vec3(floor(cell * 0.5), face * 30.0)));   // dark flecks of scale
	EMISSION = hot * share * face * (0.88 + 0.24 * h) * (1.0 - 0.45 * scale);
	ROUGHNESS = 0.9;
}
