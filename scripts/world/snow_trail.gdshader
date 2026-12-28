// The columns of the raised snow layer that have been walked through
// (SnowTrailViews; Kyle, 2026-12-28: "we should leave a trail in the snow").
// One instance a column, in place of the layer's own (snow_layer.gdshader):
// 4 by 4 cells of 25 cm, each a top and four sides (UV = the cell, UV2.x 1 on
// a top edge, 0 at a side's foot). A pressed cell stands lower by the
// column's groove. The instance's colour is the column counted from
// trod_origin (r, g) and the groove in cm (b); its custom data the pressed
// cells, a row of four in each number (bit x of number z).
shader_type spatial;
render_mode cull_disabled;

#include "res://scripts/world/snow_layer.gdshaderinc"
uniform vec2 trod_origin = vec2(0.0);
const float FLOOR_CM = 1.0;   // the least snow left under a foot

void vertex() {
	ivec2 cell = ivec2(round(trod_origin + COLOR.rg - cover_origin));
	ivec2 size = textureSize(cover, 0);
	float cm = 0.0;
	vec3 cv = vec3(0.0);
	if (cell.x >= 0 && cell.y >= 0 && cell.x < size.x && cell.y < size.y) {
		cv = texelFetch(cover, cell, 0).rgb;
		cm = layer_cm(cell, cv);
	}
	ivec2 part = ivec2(UV + 0.25);
	v_pressed = float((int(INSTANCE_CUSTOM[part.y] + 0.5) >> part.x) & 1);
	v_cm = cm;
	if (cm < min_cm) {
		VERTEX.y = -10000.0;
	} else {
		float top = v_pressed > 0.5 ? max(cm - COLOR.b, min(cm, FLOOR_CM)) : cm;
		VERTEX.y = cv.r + (UV2.x > 0.5 ? top * 0.01 : -cm * 0.01);
	}
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + world_origin;
}
