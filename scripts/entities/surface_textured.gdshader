// Built pieces (fire pits, drying racks, woodpiles, bark vessels, workpieces):
// one texture-array layer projected from three sides in object space, so any
// mesh gets texture without UVs. Grain runs along the object's Y axis (the
// length of a rod). tint multiplies the texture; a layer below 0 shows the
// flat colour instead. Vertex colours, where a mesh has them, multiply it.
shader_type spatial;

uniform sampler2DArray textures : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float layer = -1.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 flat_colour : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float tiles = 3.0;   // texture repeats per metre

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
		vec3 w = pow(abs(normalize(nrm)), vec3(4.0));
		w /= (w.x + w.y + w.z);
		vec3 c = texture(textures, vec3(p.yz, layer)).rgb * w.x
			+ texture(textures, vec3(p.xz, layer)).rgb * w.y
			+ texture(textures, vec3(p.yx, layer)).rgb * w.z;
		ALBEDO = c * tint.rgb;
	}
	ALBEDO *= COLOR.rgb;   // vertex colours (white when a mesh has none)
	ROUGHNESS = 1.0;
}
