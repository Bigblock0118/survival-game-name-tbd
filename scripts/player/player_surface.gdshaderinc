// The player's and the bands' people's body and clothes (PlayerModel), and,
// with PLAYER_HEAD defined, the head with its eyes and face paint
// (player_head.gdshader). A material's own 64x64 tile (one texture-array
// layer, tinted) read with nearest filtering so each texel shows as a crisp
// square, the chunky look of Block's 2026-12-18 reference sheets.
//
// A part made by PlayerMesh.part carries its place on the painted sheet
// (assets/textures/player/player_sheet.png, tools/players/player_sheet_art.py)
// in UV and marks itself with a vertex alpha of 0: the tile is laid along the
// sheet's texels and multiplied by the sheet, 0.5 being unchanged. Anything
// else (straps, tufts, baskets) has the tile projected from three sides in
// object space, tiles repeats a metre, with only its vertex colour on it.
//
// The rigged body's layers (PeopleRig, rigged on) are laid out in full, since
// a projected tile would crawl over a limb as it bends: UV is a place on the
// sheet, or, from v = 1 down, a place on the tile alone, each whole step of v
// a fifth darker (1 plain, 2 the foot of a tuft, 3 an underside).

#define ENTITY_FILTER filter_nearest_mipmap
#include "res://scripts/entities/entity_pages.gdshaderinc"
uniform float layer = -1.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 flat_colour : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float tiles = 1.0;
uniform bool rigged = false;
// How rough the material is: fur and cloth 0.95, leather 0.72, skin 0.65,
// bone 0.35 (PlayerModel.roughness_of; Block, 2026-12-28).
uniform float rough = 0.95;
uniform sampler2D sheet : hint_default_white, filter_nearest_mipmap, repeat_disable;
// Light caught at the edges of the body, from the lamps and sun that reach
// it, so people stand out from dark woods and caves but never glow.
const float RIM_LIGHT = 0.3;
const float SHEET_PX = 512.0;
// Sheet texels a texel of the tile covers.
const float TILE_PX = 128.0;

#ifdef PLAYER_HEAD
uniform sampler2D face : hint_default_black, filter_nearest_mipmap, repeat_disable;
// The head part's place on the sheet and its size, in texels.
uniform vec4 head_at = vec4(0.0, 0.0, 144.0, 36.0);
uniform vec4 iris : source_color = vec4(0.2, 0.12, 0.07, 1.0);
uniform vec4 stubble : source_color = vec4(0.3, 0.22, 0.16, 0.0);
// Face paint (PlayerFace.PAINTS): patches in the face's texels, x from its
// middle, y from the top, as centre and half size.
const int PAINTS = 6;
uniform vec4 paint_at[PAINTS];
uniform vec4 paint_colour[PAINTS] : source_color;
uniform int paints = 0;
// 0 the eyes open, 1 shut (PlayerFace.set_blink).
instance uniform float blink = 0.0;
const float EYE_TOP = 12.0;
const float EYE_ROWS = 4.0;
#endif

varying vec3 p;
varying vec3 nrm;

void vertex() {
	p = VERTEX;
	nrm = NORMAL;
}

void fragment() {
	bool on_sheet = rigged ? UV.y < 1.0 : COLOR.a < 0.5;
	vec2 px = UV * SHEET_PX;
	float r = rough;
	float spec = 0.35;
	vec3 col = flat_colour.rgb;
	if (layer >= 0.0) {
		vec2 uv;
		if (rigged || on_sheet) {
			uv = px / TILE_PX * tiles;
		} else {
			// Box faces: take the dominant axis outright, so texels stay square.
			vec3 a = abs(normalize(nrm));
			uv = tiles * (a.x > a.y && a.x > a.z ? vec2(p.z, -p.y) : (a.y > a.z ? p.xz : vec2(p.x, -p.y)));
		}
		col = ent_tex(vec3(uv, layer)).rgb * tint.rgb;
	}
	col *= rigged ? vec3(on_sheet ? 1.0 : 1.2 - 0.2 * floor(UV.y)) : COLOR.rgb;
	if (on_sheet) {
		col *= texture(sheet, UV).rgb * 2.0;
	}
#ifdef PLAYER_HEAD
	vec2 at = px - head_at.xy;
	vec4 f = texture(face, at / head_at.zw);
	vec2 cell = floor(at) + 0.5;
	col = mix(col, stubble.rgb, f.a * stubble.a);
	for (int i = 0; i < paints; i++) {
		vec4 q = paint_at[i];
		if (abs(abs(cell.x - 18.0) - q.x) < q.z && abs(cell.y - q.y) < q.w && at.x < 36.0) {
			// Rubbed on by hand: thinner here and there.
			float worn = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
			col = mix(col, paint_colour[i].rgb, worn < 0.25 ? 0.45 : 0.8);
		}
	}
	float lid = step(cell.y - EYE_TOP, blink * EYE_ROWS);
	float eye = clamp(f.r + f.g + f.b, 0.0, 1.0);
	// The shade the lid throws on the top of the eye.
	float under = cell.y < EYE_TOP + 2.0 ? 0.72 : 1.0;
	vec3 eye_col = vec3(0.70, 0.66, 0.59) * under * f.r + iris.rgb * mix(1.5, 1.0, under) * f.g + vec3(0.012, 0.009, 0.008) * f.b;
	bool shut_line = blink > 0.6 && cell.y > EYE_TOP + EYE_ROWS - 1.0;
	vec3 lid_col = col * (shut_line ? 0.22 : 0.8);
	col = mix(col, mix(eye_col, lid_col, lid * step(0.01, blink)), eye);
	float wet = clamp(f.r + f.g + f.b, 0.0, 1.0) * (1.0 - lid * step(0.01, blink)) * step(EYE_TOP + 1.0, cell.y);
	r = mix(r, 0.3, wet);
	spec = mix(spec, 0.6, wet);
	// A glint at the top of each iris, on the side away from the nose's shade.
	if (wet > 0.5 && f.b > 0.5 && cell.y < EYE_TOP + 2.0) {
		col = vec3(0.62, 0.64, 0.66);
	}
#endif
	ALBEDO = col;
	ROUGHNESS = r;
	SPECULAR = spec;
	RIM = RIM_LIGHT;
	RIM_TINT = 0.6;
}
