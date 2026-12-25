// The player's body and clothes (PlayerModel): like surface_textured, one
// texture-array layer projected from three sides in object space, but read
// with nearest filtering so each texel shows as a crisp square, the chunky
// look of Block's 2026-12-18 reference sheets. tiles is repeats per metre
// (1 for the surface.player_* layers: one texel is about 1.5 cm on the body).
shader_type spatial;

#define ENTITY_FILTER filter_nearest_mipmap
#include "res://scripts/entities/entity_pages.gdshaderinc"
uniform float layer = -1.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 flat_colour : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float tiles = 1.0;

varying vec3 p;
varying vec3 nrm;

void vertex() {
	p = VERTEX * tiles;
	nrm = NORMAL;
}

void fragment() {
	if (layer < 0.0) {
		ALBEDO = flat_colour.rgb;
	} else {
		// Box faces: take the dominant axis outright, so texels stay square.
		vec3 a = abs(normalize(nrm));
		vec2 uv = a.x > a.y && a.x > a.z ? vec2(p.z, -p.y) : (a.y > a.z ? p.xz : vec2(p.x, -p.y));
		ALBEDO = ent_tex(vec3(uv, layer)).rgb * tint.rgb;
	}
	ALBEDO *= COLOR.rgb;
	ROUGHNESS = 1.0;
}
