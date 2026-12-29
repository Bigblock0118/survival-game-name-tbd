// A card tree's leaves: flat cards, seen from both sides.
shader_type spatial;
render_mode cull_disabled;
#define CARD_LEAF
#include "res://scripts/entities/voxel_tree.gdshaderinc"
