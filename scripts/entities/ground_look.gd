class_name GroundLook
extends RefCounted
## How big an item lying on the ground is drawn (asked for by Block,
## 2026-12-19: bones, flakes, cut grass and other small things were specks a
## few metres away). Small things are drawn larger than life on the ground
## only (in the hand, in racks and in the inventory they keep their size):
## BOOST times under FULL_BELOW_M, easing to life size at NONE_ABOVE_M, by
## the model's longest side. Look only.

const BOOST := 1.6            # how much larger the smallest things are drawn
const FULL_BELOW_M := 0.12    # things this long or shorter get the whole boost
const NONE_ABOVE_M := 0.6     # things this long or longer are drawn life size
## Tall grass where something lies is drawn pressed flat (TallGrassView):
## this share of its height, this much wider.
const GRASS_FLAT := 0.18
const GRASS_WIDE := 1.1
## The suffix of a look's egg-shaped twin (variant).
const EGG := "_egg"
const STYLES: Array[String] = ["_egg", "_flat", "_angular"]   # the twins a look can have, in order


## The scale an item whose model is `longest` metres at its longest side is
## drawn at on the ground: boost for the smallest, 1 for anything big.
static func scale_for(longest: float) -> float:
	var boost := BOOST
	var lo := FULL_BELOW_M
	var hi := NONE_ABOVE_M
	if longest <= 0.0 or longest >= hi:
		return 1.0
	if longest <= lo:
		return boost
	var t := (longest - lo) / (hi - lo)
	return lerpf(boost, 1.0, t * t * (3.0 - 2.0 * t))


## The look a loose item is drawn in on the ground: its own, or one of its
## twins (`STYLES`: "_egg", "_flat", "_angular") that it has a model for, by
## its id (Block, 2026-12-26: "ridged lumps and egg shapes can spawn still
## being the same item"; 2026-12-27: every cobble has 3 or 4 looks). Look only:
## the item, its icon and what it does are the same, and the id keeps it the
## same every time, in co-op and after a reload.
static func variant(look: String, id: int) -> String:
	var looks: Array[String] = [look]
	# A recoloured look ("<item>~<stone>") is the item's one model: has_model
	# reads past the "~", so a twin's suffix on it would only lose the colour
	# (bronze and iron bars drawn as copper).
	if not look.contains(StoneLooks.SEP):
		for st in STYLES:
			if VoxelItems.has_model(look + st):
				looks.append(look + st)
	return looks[absi(id) % looks.size()]


## The turn (radians) a loose ground item or a plant is drawn at, by its id
## (EntityViews._scatter_model_xf; ItemPick aims at it the same way).
static func turn(id: int) -> float:
	return float(id * 2654435761 % 6283) / 1000.0


## The longest side of a mesh's bounds.
static func longest_of(m: Mesh) -> float:
	if m == null:
		return 0.0
	var s := m.get_aabb().size
	return maxf(s.x, maxf(s.y, s.z))
