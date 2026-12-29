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
// a below 0 marks a deciduous built tree's crown (TreeModels: minus
// SeasonLook's species code): it turns and falls with the season, a clump
// at a time (question 202), brighter while young in spring; minus 4 to 6
// marks an evergreen's (pine, spruce, yew), lime-tipped in spring (Kyle).
// Plant sprites and item shapes (the scatter) fade by distance
// (fade_dither.gdshaderinc): out toward the edge of the view, and in where
// a plant's or item's near model hands over to it. Trees set no fade.
shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/world/season.gdshaderinc"
#include "res://scripts/world/dreary.gdshaderinc"
#include "res://scripts/entities/fade_dither.gdshaderinc"

#include "res://scripts/entities/entity_pages.gdshaderinc"
// Wind (WeatherView sets these every frame from Wind; see project.godot
// [shader_globals]): plant sprites and leaf cards (mode 1) lean downwind
// with their height above the instance origin and flutter.
global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform float wind_gust;
global uniform float rain_wet;
#include "res://scripts/world/world_origin.gdshaderinc"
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
// A trunk that changes bark part way up (TreeModels.blend_bark): the upper
// bark's layer (-1 for none), the band's half height and the upper bark's
// brightness, and the vertex's height above the middle of the band.
varying flat float up_layer;
varying flat float up_half;
varying flat float up_bright;
varying float up_rel;
varying flat float decid;
varying flat float clump_n;
varying flat vec2 fade_show;

// A built tree's part carries the way back to its tree's base in its
// colour's alpha (EntityViews.fade_home, below -0.5), so it fades by the
// tree's distance as the tree's far view does: fading by each part's own
// distance left the far side of a crown hidden by both looks at once.
vec3 fade_home_origin(vec3 origin, float a) {
	if (a > -0.5) {
		return origin;
	}
	float q = -1.0 - a;
	float qy = floor(q / 16384.0);
	q -= qy * 16384.0;
	float qz = floor(q / 128.0);
	float qx = q - qz * 128.0;
	return origin + vec3(qx - 64.0, qy - 128.0, qz - 64.0) * 0.25;
}

void vertex() {
	fade_show = fade_levels(fade_home_origin(MODEL_MATRIX[3].xyz, COLOR.a), MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	layer = INSTANCE_CUSTOM.r;
	mode = INSTANCE_CUSTOM.g;
	bright = INSTANCE_CUSTOM.b;
	obj = VERTEX * 4.0;
	obj_n = NORMAL;
	stem_tiles = 0.0;
	up_layer = -1.0;
	up_half = 1.0;
	up_bright = 1.0;
	up_rel = 0.0;
	decid = INSTANCE_CUSTOM.a < -0.5 ? -INSTANCE_CUSTOM.a : 0.0;
	clump_n = season_hash((MODEL_MATRIX[3].xyz + world_origin) * 3.1);
	if (mode > 0.5) {
		tex_uv = UV;
		if (mode < 1.5) {
			vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
			float hh = clamp(wp.y - MODEL_MATRIX[3].y, 0.0, 2.0);
			float ph = dot(MODEL_MATRIX[3].xz + world_origin.xz, vec2(0.37, 0.21));
			float sway = wind_strength * (0.6 + 0.4 * sin(TIME * 1.7 + ph)) + wind_gust * 0.8;
			float flutter = sin(TIME * 6.0 + ph * 3.0 + wp.x + wp.z + world_origin.x + world_origin.z) * 0.02 * (wind_strength + 0.15);
			vec3 disp = vec3(wind_dir.x, 0.0, wind_dir.y) * (sway * 0.12 * hh) + vec3(flutter, 0.0, flutter * 0.7) * hh;
			mat3 m = mat3(MODEL_MATRIX);
			VERTEX += vec3(dot(m[0], disp) / dot(m[0], m[0]), dot(m[1], disp) / dot(m[1], m[1]), dot(m[2], disp) / dot(m[2], m[2]));
		}
	} else if (INSTANCE_CUSTOM.a > 0.0) {
		stem_tiles = max(1.0, round(6.2832 * INSTANCE_CUSTOM.a));
		around = (anchor * MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 0.0)).xyz;
		tex_uv = vec2(0.0, -(anchor * MODEL_MATRIX * vec4(VERTEX, 1.0)).y);
		if (COLOR.r >= 2.0) {
			up_layer = COLOR.r - 2.0;
			up_half = max(COLOR.b, 0.01);
			up_bright = COLOR.a;
			up_rel = (anchor * MODEL_MATRIX * vec4(VERTEX, 0.0)).y - COLOR.g;
		}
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

vec3 linear_to_srgb(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

// How much more a plant sprite's cover counts per mip level it is drawn at.
const float SPRITE_COVER_KEEP = 0.3;

void fragment() {
	// Which pixels the dither leaves out is decided here, but they go only at
	// the end: a discard before the texture reads leaves holes in the 2x2
	// pixel groups a graphics card takes mip levels from, and real cards then
	// read the wrong mip on the pixels kept, which showed as a dotted pattern
	// across crowns being handed over (Block, 2026-12-26; fade_dither.gdshaderinc).
	bool dither_out = fade_hidden(fade_show, FRAGCOORD.xy);
	if (layer < 0.0) {
		ALBEDO = srgb_to_linear(COLOR.rgb);
	} else {
		if (mode > 1.5) {
			vec3 w = pow(abs(normalize(obj_n)), vec3(4.0));
			w /= (w.x + w.y + w.z);
			vec3 c = ent_tex(vec3(obj.yz, layer)).rgb * w.x
				+ ent_tex(vec3(obj.xz, layer)).rgb * w.y
				+ ent_tex(vec3(obj.yx, layer)).rgb * w.z;
			ALBEDO = c * srgb_to_linear(COLOR.rgb) * bright;
		} else if (stem_tiles > 0.0) {
			// Mip level from the seam-free half of the circle, so the wrap
			// seam doesn't show as a line (as in log_textured.gdshader).
			float a = atan(around.z, around.x) / 6.2832;
			vec2 uv = vec2(a * stem_tiles, tex_uv.y);
			vec2 uv2 = vec2(fract(a + 0.5) * stem_tiles, tex_uv.y);
			vec2 dx = abs(dFdx(uv.x)) < abs(dFdx(uv2.x)) ? dFdx(uv) : dFdx(uv2);
			vec2 dy = abs(dFdy(uv.x)) < abs(dFdy(uv2.x)) ? dFdy(uv) : dFdy(uv2);
			vec3 c = ent_tex_grad(vec3(uv, layer), dx, dy).rgb * bright;
			if (up_layer >= 0.0) {
				// The plates reach up in uneven tongues: a broad, blurred
				// read of the lower bark moves the edge up and down round
				// the trunk, and the raised plates (lighter) hold on longer
				// than the cracks between them, where the orange shows first.
				float lum = dot(c / max(bright, 0.01), vec3(0.3, 0.5, 0.2));
				float ang = a * 6.2832;
				float tongues = sin(ang * 3.0 + up_half * 17.0) * 0.5
					+ sin(ang * 7.0 + 1.3 + tex_uv.y * 0.6) * 0.3
					+ sin(ang * 13.0 + 2.1 - tex_uv.y * 1.7) * 0.2;
				float edge = up_rel / up_half - tongues * 1.1 - (lum - 0.4) * 1.4;
				float f = smoothstep(-0.3, 0.3, edge);
				if (f > 0.0) {
					vec3 u = ent_tex_grad(vec3(uv, up_layer), dx, dy).rgb * up_bright;
					c = mix(c, u, f);
				}
			}
			ALBEDO = c;
		} else {
			vec4 t = ent_tex(vec3(tex_uv, layer));
			float keep = t.a;
			if (mode > 0.5 && decid < 0.5) {
				// A plant sprite (Block, 2026-12-20: plants must be easy to
				// tell apart). Its clear pixels are saved black, so a mipmap
				// texel holds its colour times its cover: undo that, or a
				// plant goes dark a few metres off. And thin stems and
				// blades would drop below the cut-out line as the mips
				// average them away, so the cover counts for more the
				// smaller the sprite is drawn, and a plant keeps its shape.
				vec2 ts = vec2(textureSize(textures, 0).xy);
				vec2 du = dFdx(tex_uv * ts);
				vec2 dv = dFdy(tex_uv * ts);
				float lod = max(0.0, 0.5 * log2(max(dot(du, du), dot(dv, dv))));
				t.rgb = srgb_to_linear(min(linear_to_srgb(t.rgb) / max(t.a, 0.02), vec3(1.0)));
				keep = t.a * (1.0 + lod * SPRITE_COVER_KEEP);
			}
			if (mode > 0.5 && keep < 0.5) {
				discard;
			}
			vec3 c = t.rgb;
			if (decid > 3.5 && decid < 6.5) {
				// Pine, spruce, yew (SeasonLook codes 4-6): lime new shoots in
				// spring (Kyle, 2026-12-19). On a cut-out spray the shoots are
				// the tips, near its edge, in patches; a solid crown is flecked.
				if (season_look.w > 0.0) {
					vec2 ts = vec2(textureSize(textures, 0).xy);
					vec2 px = tex_uv * ts;
					if (mode > 0.5) {
						vec2 d = SPRING_TIP_PX / ts;
						float edge = min(min(ent_tex(vec3(tex_uv + vec2(d.x, 0.0), layer)).a,
							ent_tex(vec3(tex_uv - vec2(d.x, 0.0), layer)).a),
							min(ent_tex(vec3(tex_uv + vec2(0.0, d.y), layer)).a,
							ent_tex(vec3(tex_uv - vec2(0.0, d.y), layer)).a));
						float shoot_cell = season_hash(vec3(floor(px / SPRING_TIP_CELL), layer + 5.0));
						if (edge < 0.5 && shoot_cell < SPRING_TIP_SHARE) {
							c = season_spring_shoot(c, SPRING_TIP_STRENGTH);
						}
					} else if (season_hash(vec3(floor(px / SPRING_SPECK_CELL), layer + 11.0)) < SPRING_SPECK_SHARE) {
						c = season_spring_shoot(c, SPRING_SPECK_STRENGTH);
					}
				}
				c *= bright;
			} else if (decid > 0.5) {
				c = season_spring_leaf(c, SPRING_LIFT_CARDS) * bright;
				// Birch, oak, elm (SeasonLook codes 1-3), beech and linden (7, 8;
				// data/climate.json "season_look").
				vec3 acol = decid < 1.5 ? vec3(0.86, 0.66, 0.12) : (decid < 2.5 ? vec3(0.58, 0.34, 0.12) : vec3(0.8, 0.62, 0.18));
				vec4 turn = decid < 1.5 ? vec4(0.05, 0.4, 0.3, 0.8) : (decid < 2.5 ? vec4(0.2, 0.6, 0.55, 1.0) : vec4(0.12, 0.45, 0.4, 0.9));
				// Ash, maple, hornbeam, crab apple and wild cherry (9 to 13).
				if (decid > 12.5) {
					acol = vec3(0.9, 0.3, 0.1);
					turn = vec4(0.08, 0.42, 0.38, 0.82);
				} else if (decid > 11.5) {
					acol = vec3(0.84, 0.7, 0.16);
					turn = vec4(0.1, 0.45, 0.42, 0.86);
				} else if (decid > 10.5) {
					acol = vec3(0.88, 0.68, 0.14);
					turn = vec4(0.15, 0.55, 0.52, 0.95);
				} else if (decid > 9.5) {
					acol = vec3(0.95, 0.6, 0.06);
					turn = vec4(0.12, 0.5, 0.45, 0.9);
				} else if (decid > 8.5) {
					acol = vec3(0.72, 0.7, 0.2);
					turn = vec4(0.05, 0.3, 0.25, 0.7);
				} else if (decid > 7.5) {
					acol = vec3(0.95, 0.75, 0.08);
					turn = vec4(0.08, 0.4, 0.35, 0.85);
				} else if (decid > 6.5) {
					acol = vec3(0.85, 0.38, 0.06);
					turn = vec4(0.18, 0.55, 0.6, 1.0);
				}
				if (clump_n < season_leaf_drop(turn) * 1.02) {
					discard;
				}
				c = season_leaf_colour(c, acol, turn, fract(clump_n * 7.13));
			} else {
				c *= bright;
			}
			ALBEDO = c;
		}
	}
	// A plant in fruit far off (mode 1.25, EntityViews._plant_instance) keeps
	// the colour of its fruit on a dreary day.
	ALBEDO = dreary_keep(ALBEDO, mode > 1.1 && mode < 1.5 ? 0.5 : 0.0);
	ROUGHNESS = 1.0;
	if (dither_out) {
		discard;
	}
}
