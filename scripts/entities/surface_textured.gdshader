// Built pieces (fire pits, drying racks, woodpiles, bark vessels, workpieces):
// one texture-array layer projected from three sides in object space, so any
// mesh gets texture without UVs. Grain runs along the object's Y axis (the
// length of a rod). tint multiplies the texture; a layer below 0 shows the
// flat colour instead. Vertex colours, where a mesh has them, multiply it.
// A model lying in the world fades by distance (fade_dither.gdshaderinc: its
// band comes per instance from EntityViews); anything else always shows.
shader_type spatial;
#include "res://scripts/entities/fade_dither.gdshaderinc"

#include "res://scripts/entities/entity_pages.gdshaderinc"
#include "res://scripts/world/dreary.gdshaderinc"
uniform float layer = -1.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 flat_colour : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float tiles = 3.0;   // texture repeats per metre

varying vec3 p;
varying vec3 nrm;
varying flat vec2 fade_show;

void vertex() {
	p = VERTEX * tiles;
	nrm = NORMAL;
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
		ALBEDO = flat_colour.rgb;
	} else {
		vec3 w = pow(abs(normalize(nrm)), vec3(4.0));
		w /= (w.x + w.y + w.z);
		vec3 c = ent_tex(vec3(p.yz, layer)).rgb * w.x
			+ ent_tex(vec3(p.xz, layer)).rgb * w.y
			+ ent_tex(vec3(p.yx, layer)).rgb * w.z;
		ALBEDO = c * tint.rgb;
	}
	ALBEDO *= COLOR.rgb;   // vertex colours (white when a mesh has none)
	ALBEDO = dreary_look(ALBEDO);
	ROUGHNESS = 1.0;
	if (dither_out) {
		discard;
	}
}
