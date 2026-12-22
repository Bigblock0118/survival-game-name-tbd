class_name Durability
extends RefCounted
## Tool wear. Numbers live in data/items.json: each tool's "durability" is its
## number of uses at quality 50, and "durability" -> at_q0 / at_q100 scale it
## by quality (poor tools wear out sooner). Every swing that does work costs
## the tool's "wear" (default 1) times the target's wear factor (stone wears
## tools faster than soil). At 0 the tool breaks and is gone.


static func base_of(item_id: String) -> int:
	return int(GameData.item(item_id).get("durability", 0))


static func has_durability(item_id: String) -> bool:
	return base_of(item_id) > 0


## Maximum uses for this stack's quality.
static func max_of(st: Dictionary) -> int:
	var base := base_of(st["item"])
	if base <= 0:
		return 0
	var cfg: Dictionary = GameData.durability_cfg()
	var q := float(st.get("q", 50.0))
	if q < 0.0:
		q = 50.0
	var mult := lerpf(float(cfg["at_q0"]), float(cfg["at_q100"]), clampf(q, 0.0, 100.0) / 100.0)
	if bool(st.get("hardened", false)):
		mult *= FireHardening.dur_mult()
	mult *= ToolDefs.edge_mult(st)   # the edge material (tool forms)
	return maxi(1, roundi(base * mult))


## Give a fresh stack its full durability (no-op for items without it).
static func init(st: Dictionary) -> void:
	if has_durability(st["item"]):
		st["dur"] = max_of(st)


static func fraction(st: Variant) -> float:
	if st == null or not (st as Dictionary).has("dur"):
		return -1.0
	return clampf(float(st["dur"]) / float(maxi(1, max_of(st))), 0.0, 1.0)


## How much one use against voxel material m (or -1 for a tree) costs.
static func wear_cost(item_id: String, m: int) -> float:
	var w := float(GameData.item(item_id).get("wear", 1.0))
	if m >= 0:
		match VoxelDefs.harvest_class(m):
			VoxelDefs.CLASS_STONE:
				w *= float(GameData.durability_cfg().get("stone_factor", 2.0))
			VoxelDefs.CLASS_LOOSE:
				w *= float(GameData.durability_cfg().get("loose_factor", 0.5))
	return w


## Apply wear; returns true if the tool broke. Fractions accumulate in
## "wear_acc" so a 0.5-cost use takes a point every second time.
static func wear(st: Dictionary, cost: float) -> bool:
	if not st.has("dur"):
		return false
	cost = WoodFinish.on_wear(st, cost)   # an oiled tool wears slower (linseed oil, question 1757)
	var acc := float(st.get("wear_acc", 0.0)) + cost
	var whole := int(floor(acc + 0.0001))
	st["wear_acc"] = acc - whole
	st["dur"] = int(st["dur"]) - whole
	return int(st["dur"]) <= 0
