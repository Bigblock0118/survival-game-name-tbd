// The sea animals' small-voxel models (SeaModels). Their colours are on the
// vertices, in sRGB, so dark skins keep their shades in 8 bits; surface.pix
// gives each voxel its own slight shade, one texture pixel cell to a voxel.
// `colours` 0 leaves the vertex colours out: a skinned carcass is all flesh.
shader_type spatial;

#include "res://scripts/entities/entity_pages.gdshaderinc"
#include "res://scripts/world/dreary.gdshaderinc"
uniform float layer = -1.0;
uniform vec3 tint = vec3(1.0);   // sRGB, on the vertex colours
uniform float colours = 1.0;
uniform float tiles = 3.0;       // texture repeats per metre

varying vec3 p;
varying vec3 nrm;

void vertex() {
	p = VERTEX * tiles;
	nrm = abs(NORMAL);
}

void fragment() {
	vec3 c = mix(vec3(1.0), COLOR.rgb, colours) * tint;
	c = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
	if (layer >= 0.0) {
		vec2 uv = nrm.x > 0.5 ? p.yz : (nrm.y > 0.5 ? p.xz : p.yx);
		c *= ent_tex_grad(vec3(uv, layer), dFdx(uv), dFdy(uv)).rgb;
	}
	ALBEDO = dreary_look(c);
	ROUGHNESS = 1.0;
}
