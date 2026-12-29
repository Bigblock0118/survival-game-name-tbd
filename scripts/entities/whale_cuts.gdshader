// A whale or basking shark being cut up (WhaleCuts): the animal's own voxels,
// each showing how deep it is cut. `map` holds one texel for each voxel of the
// two flanks: r how deep (0 skin, 1 flesh, 2 ribs, 3 taken, 4 a slit), g the
// pale edge of the blubber round what is still fast, b how far out the body
// goes, so fins keep their skin. Between ribs, and where they are taken, one
// looks through at the dark inside.
shader_type spatial;
render_mode cull_disabled;

#include "res://scripts/entities/entity_pages.gdshaderinc"
#include "res://scripts/world/dreary.gdshaderinc"
uniform float layer = -1.0;
uniform float flesh = -1.0;
uniform vec3 tint = vec3(1.0);
uniform vec3 flesh_tint = vec3(1.0);
uniform float tiles = 3.0;
uniform float v = 0.1;            // metres a voxel
uniform vec3 o = vec3(0.0);       // the map's first voxel; x: the middle line
uniform ivec2 dims = ivec2(1, 1); // voxels along the body and up
uniform float ribs = 1.0;
uniform sampler2D map : filter_nearest;

varying vec3 at;
varying vec3 p;
varying vec3 nrm;

void vertex() {
	at = VERTEX - NORMAL * v * 0.5;
	p = VERTEX;
	nrm = abs(NORMAL);
}

vec3 linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	ivec3 k = ivec3(floor((at - vec3(0.0, o.y, o.z)) / v + 0.001));
	float out_x = abs(at.x - o.x) / v;
	vec4 m = vec4(0.0);
	if (k.z >= 0 && k.z < dims.x && k.y >= 0 && k.y < dims.y) {
		m = texelFetch(map, ivec2(k.z, k.y + (at.x > o.x ? dims.y : 0)), 0) * 255.0;
	}
	int deep = int(m.r + 0.5);
	if (deep != 3 && (m.b < 0.5 || out_x > m.b + 0.6)) {
		deep = 0;   // a fin; it goes when the bones under it do
	}
	float shade = fract(sin(dot(vec3(k), vec3(12.99, 78.23, 37.72))) * 43758.5);
	vec2 uv = nrm.x > 0.5 ? p.yz : (nrm.y > 0.5 ? p.xz : p.yx);
	vec3 c;
	if (deep == 0) {
		c = linear(COLOR.rgb * tint);
		if (layer >= 0.0) {
			c *= ent_tex_grad(vec3(uv * tiles, layer), dFdx(uv) * tiles, dFdy(uv) * tiles).rgb;
		}
	} else {
		c = linear(flesh_tint) * ent_tex_grad(vec3(uv * 6.0, flesh), dFdx(uv) * 6.0, dFdy(uv) * 6.0).rgb * (0.85 + 0.3 * shade);
	}
	if (deep == 1 && m.g > 0.5) {
		c = linear(vec3(0.86, 0.72, 0.62)) * (0.9 + 0.15 * shade);   // the blubber cut through
	}
	bool spine = m.g > 1.5;
	bool bone = false;
	if (deep == 2) {
		bool rib = (ribs > 0.5 && k.z % 3 == 0) || spine;
		bone = rib;
		if (rib) {
			c = linear(spine && k.z % 3 != 0 ? vec3(0.7, 0.6, 0.5) : vec3(0.85, 0.79, 0.67)) * (0.88 + 0.16 * shade);
		} else if (ribs > 0.5) {
			discard;
		} else {
			c = linear(vec3(0.72, 0.47, 0.42)) * (0.75 + 0.35 * shade);   // a shark has no ribs: paler flesh further in
		}
	}
	if (deep == 3) {
		discard;
	}
	if (deep == 4) {
		c *= 0.25;
	}
	if (!FRONT_FACING) {
		c = bone ? c * 0.55 : vec3(0.045, 0.012, 0.01);   // a rib is bone on its inside too
	}
	ALBEDO = dreary_look(c);
	ROUGHNESS = deep == 0 ? 1.0 : 0.6;
}
