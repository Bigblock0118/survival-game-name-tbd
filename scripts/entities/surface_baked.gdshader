// The same look as surface_textured.gdshader, for a mesh joined from several
// parts (AnimalFar: an animal seen from far off, drawn as one mesh). The
// texture is projected in each part's own object space, so every joined
// vertex carries where it was in its part (CUSTOM0) and which way its part
// faced (CUSTOM1), and the picture stays what the parts gave (question 1613).
// Parts that differ only by colour share this material (question 1712): each
// vertex carries its part's tint, or its flat colour when there is no texture
// layer, in linear light in CUSTOM2.rgb, and its roughness in CUSTOM2.a.
shader_type spatial;
#include "res://scripts/entities/fade_dither.gdshaderinc"

#include "res://scripts/entities/entity_pages.gdshaderinc"
#include "res://scripts/world/dreary.gdshaderinc"
uniform float layer = -1.0;
uniform float tiles = 3.0;   // texture repeats per metre

varying vec3 p;
varying vec3 nrm;
varying flat vec2 fade_show;
varying flat vec4 tone;

void vertex() {
	p = CUSTOM0.xyz * tiles;
	nrm = CUSTOM1.xyz;
	tone = CUSTOM2;
	fade_show = fade_instance_levels(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz, INSTANCE_CUSTOM);
}

void fragment() {
	// Which pixels the dither leaves out is decided here, but they go only at
	// the end: a discard before the texture reads leaves holes in the 2x2
	// pixel groups a graphics card takes mip levels from, and real cards then
	// read the wrong mip on the pixels kept, which showed as a dotted pattern
	// across crowns being handed over (Block, 2026-12-26; fade_dither.gdshaderinc).
	bool dither_out = fade_hidden(fade_show, FRAGCOORD.xy);
	if (layer < 0.0) {
		ALBEDO = tone.rgb;
	} else {
		vec3 w = pow(abs(normalize(nrm)), vec3(4.0));
		w /= (w.x + w.y + w.z);
		vec3 c = ent_tex(vec3(p.yz, layer)).rgb * w.x
			+ ent_tex(vec3(p.xz, layer)).rgb * w.y
			+ ent_tex(vec3(p.yx, layer)).rgb * w.z;
		ALBEDO = c * tone.rgb;
	}
	ALBEDO *= COLOR.rgb;
	ALBEDO = dreary_look(ALBEDO);
	ROUGHNESS = tone.a;
	if (dither_out) {
		discard;
	}
}
