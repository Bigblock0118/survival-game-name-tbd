// Trees in the wind (asked for by Block, 2026-12-28: trees stood frozen in a
// storm while the grass under them moved). The same globals as the tall grass
// (grass_sway.gdshaderinc; set by WeatherView from Wind). A tree bends
// downwind above TREE_SWAY_FROM_M, so the trunk stays put where nests, taps
// and blazes are drawn on it and where an axe lands; its leaves also stir.
// The near models (voxel_tree.gdshaderinc) and the far view
// (tree_impostor.gdshader) take the same bend, so they keep in step where one
// hands over to the other, and shadows move with them.
// Offsets are smooth over a few metres: a crown's joined faces stay closed.
global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform float wind_gust;

const float TREE_SWAY_FROM_M = 3.0;
// The bend: about 15 cm at the top of a 10 m tree and 45 cm at 18 m in a full
// wind, gusts on top.
const float TREE_SWAY_BEND = 0.045;
// How far a leaf cell stirs each way, in metres, in a full wind.
const float TREE_FLUTTER_M = 0.045;

// How far (world metres, level) a point `up` metres above the foot of the tree
// standing at `spot` (x, z in the world) is pushed over.
vec3 tree_sway(vec2 spot, float up) {
	float h = max(up - TREE_SWAY_FROM_M, 0.0);
	float ph = dot(spot, vec2(0.41, 0.23)) - dot(spot, wind_dir) * 0.2;
	float push = wind_strength * (0.7 + 0.3 * sin(TIME * 1.3 + ph)) + wind_gust * 0.8 + 0.04 * sin(TIME * 0.9 + ph * 2.0);
	vec2 across = vec2(-wind_dir.y, wind_dir.x);
	vec2 d = wind_dir * push + across * (0.25 * wind_strength * sin(TIME * 1.9 + ph * 1.7));
	d *= TREE_SWAY_BEND * h * h / (h + 8.0);
	return vec3(d.x, 0.0, d.y);
}

// The stir of the leaves at `at` (a place in the world), `up` metres above the
// foot of their tree.
vec3 leaf_flutter(vec3 at_world, float up) {
	float a = TREE_FLUTTER_M * (0.2 + wind_strength + wind_gust * 0.5) * smoothstep(0.5, TREE_SWAY_FROM_M, up);
	return a * vec3(
		sin(TIME * 3.1 + dot(at_world, vec3(1.1, 1.5, 0.9))),
		0.6 * sin(TIME * 4.3 + dot(at_world, vec3(1.6, 0.7, 1.2))),
		sin(TIME * 2.7 + dot(at_world, vec3(0.8, 1.3, 1.6))));
}
