class_name ShadowCasting
extends RefCounted
## Which loose items and plants throw the sun's shadow (speed on weaker PCs):
## none under MIN_TALL_M as drawn. Their shadows are a pixel or two, and they
## are most of the things lying about.

const MIN_TALL_M := 0.25


## True when any of `entries` ([Transform3D, ...], as EntityViews packs them)
## of `mesh` stands at least MIN_TALL_M tall as it is drawn.
static func any_tall(mesh: Mesh, entries: Array) -> bool:
	var box := mesh.get_aabb()
	for en in entries:
		if (Transform3D((en[0] as Transform3D).basis) * box).size.y >= MIN_TALL_M:
			return true
	return false
