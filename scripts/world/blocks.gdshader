// Block faces: one Texture2DArray layer per block texture (BlockTextures).
// UV.x carries the layer from the mesher; texture coordinates come from the
// world position, 1 texture per 1 m block face, so a 0.5 m cell shows the
// matching quarter and cells line up with whole blocks. The vertex colour
// carries face shade and per-block tint (and the flat material colour on
// untextured faces, which sample layer 0, plain white). UV.y shifts side
// textures up (0.5 on a half-height ground block's sides, so its top edge
// shows the top of the side texture, such as the grass fringe).
shader_type spatial;

uniform sampler2DArray blocks : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world_pos;
varying vec3 world_normal;
varying flat float layer;
varying flat float voff;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
	layer = UV.x;
	voff = UV.y;
}

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	vec2 uv;
	vec3 n = world_normal;
	if (abs(n.y) > 0.5) {
		uv = vec2(world_pos.x, world_pos.z);
	} else if (abs(n.x) > 0.5) {
		uv = vec2(n.x > 0.0 ? -world_pos.z : world_pos.z, -(world_pos.y + voff));
	} else {
		uv = vec2(n.z > 0.0 ? world_pos.x : -world_pos.x, -(world_pos.y + voff));
	}
	vec3 tex = texture(blocks, vec3(uv, layer)).rgb;
	ALBEDO = tex * srgb_to_linear(COLOR.rgb);
	ROUGHNESS = 0.95;
	SPECULAR = 0.3;
}
