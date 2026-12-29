// Chunky voxel items (VoxelItems): one flat colour broken into square
// texture pixels of `texel` metres, each a little lighter or darker by a
// hash of its cell, so faces read as pixel art without a texture file and
// stay crisp (no filtering) at any size. Vertex colours (voxel stand-ins,
// one colour per cell) multiply the colour. Cells are in object space, so a
// model's pixels stay put on it wherever it lies. Look only.
// A model lying in the world fades by distance (fade_dither.gdshaderinc: its
// band comes per instance from EntityViews); anything else always shows.
shader_type spatial;
#include "res://scripts/entities/fade_dither.gdshaderinc"

#include "res://scripts/world/dreary.gdshaderinc"

uniform vec4 albedo : source_color = vec4(0.7, 0.6, 0.5, 1.0);
uniform float texel = 0.02;      // size of one pixel, metres
uniform float amount = 0.13;     // how much a pixel varies, +- share

uniform float keep = 0.0;        // colour kept on a dreary day (DrearyDays.keep_of)
uniform float wear = 0.0;        // how used it looks (ModelWear): 0 none, 1 used

// Struck face only. Height of the strike and highlight strength (Q1940).
uniform vec2 rings = vec2(0.0);

// How wet the thing is (MaterialLook), for a model drawn on its own; many
// drawn together carry it in their instance colour's alpha (1 matte, 0 wet).
uniform float wet = 0.0;

varying vec3 p;
varying vec3 nrm;
varying flat vec2 fade_show;

float hash3(vec3 c) {
	return fract(sin(dot(c, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

// Smooth noise over 3D cells, for stains larger than a pixel.
float blotch(vec3 c) {
	vec3 i = floor(c);
	vec3 f = fract(c);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	p = VERTEX;
	nrm = NORMAL;
	fade_show = fade_instance_levels(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz, INSTANCE_CUSTOM);
}

void fragment() {
	if (fade_hidden(fade_show, FRAGCOORD.xy)) {
		discard;
	}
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
	if (rings.y > 0.0 && nrm.x > 0.9 && p.x > 0.024) {
		vec2 point = round(p.zy / 0.003) * 0.003;
		float phase = fract(length((point - vec2(-0.007, rings.x)) * vec2(0.82, 1.0)) / 0.027);
		if (phase < 0.16) {
			ALBEDO = pow(mix(sqrt(ALBEDO), vec3(1.0), rings.y), vec3(2.0));
		} else if (phase < 0.31) {
			ALBEDO *= 0.5041;
		}
	}
	if (wear > 0.0) {
		// Used (Block, 2026-12-29): brown stains, dirt pixels and a few nicks.
		vec3 q = (floor(p / texel + 0.001) + 0.5) * texel;
		float stain = smoothstep(0.46, 0.68, blotch(q * 11.0 + 3.1));
		vec3 used = ALBEDO * mix(vec3(1.06), vec3(0.55, 0.48, 0.40), stain * 0.9);
		float grit = hash3(floor(q / texel) + 11.0);
		if (grit > 0.91) {
			used *= 0.68;
		} else if (grit < 0.018) {
			used *= 1.3;
		}
		ALBEDO = mix(ALBEDO, used, wear);
	}
	ALBEDO = dreary_keep(ALBEDO, keep);
	// Wet clay shines: smoother the wetter it is.
	ROUGHNESS = mix(0.28, 1.0, clamp(COLOR.a * (1.0 - wet), 0.0, 1.0));
}
