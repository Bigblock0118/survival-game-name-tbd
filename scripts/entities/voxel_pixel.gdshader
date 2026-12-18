// Chunky voxel items (VoxelItems): one flat colour broken into square
// texture pixels of `texel` metres, each a little lighter or darker by a
// hash of its cell, so faces read as pixel art without a texture file and
// stay crisp (no filtering) at any size. Vertex colours (voxel stand-ins,
// one colour per cell) multiply the colour. Cells are in object space, so a
// model's pixels stay put on it wherever it lies. Look only.
shader_type spatial;

uniform vec4 albedo : source_color = vec4(0.7, 0.6, 0.5, 1.0);
uniform float texel = 0.02;      // size of one pixel, metres
uniform float amount = 0.13;     // how much a pixel varies, +- share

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
	vec2 uv;
	float face;
	if (n.y >= n.x && n.y >= n.z) {
		uv = p.xz; face = 1.0;
	} else if (n.x >= n.z) {
		uv = p.zy; face = 2.0;
	} else {
		uv = p.xy; face = 3.0;
	}
	vec2 cell = floor(uv / texel + 0.001);
	float h = hash3(vec3(cell, face));
	float h2 = hash3(vec3(floor(cell * 0.5), face + 7.0));
	float k = 1.0 + amount * (h * 2.0 - 1.0) + amount * 0.5 * (h2 * 2.0 - 1.0);
	ALBEDO = albedo.rgb * COLOR.rgb * k;   // vertex colours: white when a mesh has none
	ROUGHNESS = 1.0;
}
