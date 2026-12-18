// Trees, plants and items lying on the ground (EntityViews MultiMeshes).
// INSTANCE_CUSTOM: r = texture-array layer (BlockTextures.entity_layer), or
// below 0 for no texture (flat instance colour, as before); g = mode
// (0 wraps the texture round a cylinder, 1 m per tile; 1 maps a cut-out
// sprite by UV; 2 projects it from three sides in object space, tinted by the
// instance colour, for items lying on the ground); b = brightness; a = for
// the segments of one trunk (TreeModels.stem), that trunk's base radius:
// they all share its number of tiles round, wrap by world direction and run
// up in world height, so the bark flows on across the joints and the root
// flare of a thick trunk instead of restarting at each segment.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2DArray textures : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// Wind (WeatherView sets these every frame from Wind; see project.godot
// [shader_globals]): plant sprites and leaf cards (mode 1) lean downwind
// with their height above the instance origin and flutter.
global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform float wind_gust;
global uniform float rain_wet;
// Undoes the node's own movement for the bark wrap, so the bark of a tree
// going over (EntityViews._step_falls) stays put on it.
uniform mat4 anchor = mat4(1.0);

varying flat float layer;
varying flat float mode;
varying flat float bright;
varying vec2 tex_uv;
varying flat float stem_tiles;
varying vec3 around;
varying vec3 obj;
varying vec3 obj_n;

void vertex() {
	layer = INSTANCE_CUSTOM.r;
	mode = INSTANCE_CUSTOM.g;
	bright = INSTANCE_CUSTOM.b;
	obj = VERTEX * 4.0;
	obj_n = NORMAL;
	stem_tiles = 0.0;
	if (mode > 0.5) {
		tex_uv = UV;
		if (mode < 1.5) {
			vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
			float hh = clamp(wp.y - MODEL_MATRIX[3].y, 0.0, 2.0);
			float ph = dot(MODEL_MATRIX[3].xz, vec2(0.37, 0.21));
			float sway = wind_strength * (0.6 + 0.4 * sin(TIME * 1.7 + ph)) + wind_gust * 0.8;
			float flutter = sin(TIME * 6.0 + ph * 3.0 + wp.x + wp.z) * 0.02 * (wind_strength + 0.15);
			vec3 disp = vec3(wind_dir.x, 0.0, wind_dir.y) * (sway * 0.12 * hh) + vec3(flutter, 0.0, flutter * 0.7) * hh;
			mat3 m = mat3(MODEL_MATRIX);
			VERTEX += vec3(dot(m[0], disp) / dot(m[0], m[0]), dot(m[1], disp) / dot(m[1], m[1]), dot(m[2], disp) / dot(m[2], m[2]));
		}
	} else if (INSTANCE_CUSTOM.a > 0.0) {
		stem_tiles = max(1.0, round(6.2832 * INSTANCE_CUSTOM.a));
		around = (anchor * MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 0.0)).xyz;
		tex_uv = vec2(0.0, -(anchor * MODEL_MATRIX * vec4(VERTEX, 1.0)).y);
	} else {
		// Cylinder meshes are 1 unit high with radius 1 at the bottom; the
		// instance scale gives the size in metres.
		float r = length(MODEL_MATRIX[0].xyz);
		float h = length(MODEL_MATRIX[1].xyz);
		float tiles = max(1.0, round(6.2832 * r));
		tex_uv = vec2(atan(VERTEX.z, VERTEX.x) / 6.2832 * tiles, -VERTEX.y * h);
	}
}

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	if (layer < 0.0) {
		ALBEDO = srgb_to_linear(COLOR.rgb);
	} else {
		if (mode > 1.5) {
			vec3 w = pow(abs(normalize(obj_n)), vec3(4.0));
			w /= (w.x + w.y + w.z);
			vec3 c = texture(textures, vec3(obj.yz, layer)).rgb * w.x
				+ texture(textures, vec3(obj.xz, layer)).rgb * w.y
				+ texture(textures, vec3(obj.yx, layer)).rgb * w.z;
			ALBEDO = c * srgb_to_linear(COLOR.rgb) * bright;
		} else if (stem_tiles > 0.0) {
			// Mip level from the seam-free half of the circle, so the wrap
			// seam doesn't show as a line (as in log_textured.gdshader).
			float a = atan(around.z, around.x) / 6.2832;
			vec2 uv = vec2(a * stem_tiles, tex_uv.y);
			vec2 uv2 = vec2(fract(a + 0.5) * stem_tiles, tex_uv.y);
			vec2 dx = abs(dFdx(uv.x)) < abs(dFdx(uv2.x)) ? dFdx(uv) : dFdx(uv2);
			vec2 dy = abs(dFdy(uv.x)) < abs(dFdy(uv2.x)) ? dFdy(uv) : dFdy(uv2);
			ALBEDO = textureGrad(textures, vec3(uv, layer), dx, dy).rgb * bright;
		} else {
			vec4 t = texture(textures, vec3(tex_uv, layer));
			if (mode > 0.5 && t.a < 0.5) {
				discard;
			}
			ALBEDO = t.rgb * bright;
		}
	}
	ROUGHNESS = 1.0;
}
