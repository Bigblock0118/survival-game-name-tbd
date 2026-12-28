// The raised snow layer near the camera (SnowView; Kyle, 2026-12-26: "the
// more it snows it should build up"). The mesh is one quad top and four
// sides for each 1 m column of SnowView's cover map (UV = the column, UV2.x
// 1 on a top edge, 0 at a side's foot). Each column's top is lifted to its
// cover height (R; a flat top open to the sky) plus the snow lying at that
// height, and its sides run down below it as far as the snow is deep, so
// steps stay steps and meet the snow below.
// Water and sloped covers (B >= 0.5), unknown columns and snow under
// min_cm get no layer (the block shader's white tops show thin snow). The
// layer thins out over fade_m before cover_far (Chebyshev distance from
// cover_centre, as the block shader's map) and is patchy while thin, with
// the same patch noise as the block shader.
// A trodden column (`trod`, SnowTrailViews) is left out: snow_trail.gdshader
// draws it, with the path pressed into it.
shader_type spatial;
render_mode cull_disabled;

#include "res://scripts/world/snow_layer.gdshaderinc"
uniform sampler2D trod : filter_nearest, repeat_disable, hint_default_black;
uniform vec2 trod_origin = vec2(0.0);

void vertex() {
	ivec2 cell = ivec2(UV + 0.25);
	vec3 cv = texelFetch(cover, cell, 0).rgb;
	float cm = layer_cm(cell, cv);
	ivec2 tc = ivec2(round(cover_origin - trod_origin)) + cell;
	ivec2 ts = textureSize(trod, 0);
	if (tc.x >= 0 && tc.y >= 0 && tc.x < ts.x && tc.y < ts.y && texelFetch(trod, tc, 0).r > 0.5) {
		cm = 0.0;
	}
	v_cm = cm;
	v_pressed = 0.0;
	if (cm < min_cm) {
		VERTEX.y = -10000.0;   // no layer: out of sight under the world
	} else {
		if (UV2.x > 0.5) {
			VERTEX.y = cv.r + cm * 0.01;
		} else {
			VERTEX.y = cv.r - side_m(cell, cv, NORMAL, cm);
			VERTEX.xz += sign(VERTEX.xz - UV - 0.5) * OUT_M;
		}
	}
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + world_origin;   // in the world, so the patches stay put when the origin moves
}
