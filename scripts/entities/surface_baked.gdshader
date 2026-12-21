// The same look as surface_textured.gdshader, for a mesh joined from several
// parts (AnimalFar: an animal seen from far off, drawn as one mesh). The
// texture is projected in each part's own object space, so every joined
// vertex carries where it was in its part (CUSTOM0) and which way its part
// faced (CUSTOM1), and the picture stays what the parts gave (question 1613).
shader_type spatial;
#include "res://scripts/entities/fade_dither.gdshaderinc"

uniform sampler2DArray textures : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float layer = -1.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 flat_colour : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float tiles = 3.0;   // texture repeats per metre

varying vec3 p;
varying vec3 nrm;
varying flat vec2 fade_show;

void vertex() {
	p = CUSTOM0.xyz * tiles;
	nrm = CUSTOM1.xyz;
	fade_show = fade_instance_levels(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz, INSTANCE_CUSTOM);
}

void fragment() {
	if (fade_hidden(fade_show, FRAGCOORD.xy)) {
		discard;
	}
	if (layer < 0.0) {
		ALBEDO = flat_colour.rgb;
	} else {
		vec3 w = pow(abs(normalize(nrm)), vec3(4.0));
		w /= (w.x + w.y + w.z);
		vec3 c = texture(textures, vec3(p.yz, layer)).rgb * w.x
			+ texture(textures, vec3(p.xz, layer)).rgb * w.y
			+ texture(textures, vec3(p.yx, layer)).rgb * w.z;
		ALBEDO = c * tint.rgb;
	}
	ALBEDO *= COLOR.rgb;
	ROUGHNESS = 1.0;
}
