class_name RackHints
extends RefCounted
## Target box lines for drying racks and hung cords, and the right-click lines for
## hanging food, hanging a cord and setting a rack up.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var rl := DryingRacks.describe(e)
	b.title = rl[0].trim_suffix(".")
	b.info = "  ·  ".join(rl.slice(1))
	b.acts.append(["E", "Take the driest piece" if DryingRacks.piece_count(e) > 0 else "Take the rack down", true])


## Right-click onto a rack: hang the held item on it.
static func rmb_hang(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if c.entity_type(t) == "rack":
		var fr := c.entities.get_entity(t["id"])
		if FishFrames.is_frame(fr) and not FishFrames.hangs(item):
			return ["RMB", "Only fish hang on a fish frame", false]
		if Mushrooms.is_raw(item):   # only some mushrooms dry, once you know them (question 2025)
			if not Mushrooms.known_here(Mushrooms.kind_of(item)):
				return ["RMB", "Study it first (I): you don't know yet whether it dries", false]
			if not DryingRacks.dries(item):
				return ["RMB", Mushrooms.RACK_ONLY_THREE, false]
		if DryingRacks.hangs(item):
			var rk := c.entities.get_entity(t["id"])
			var smoky := not Smoking.fire_at(c.authority, rk["pos"]).is_empty() or not Smokehouses.smoke_at(c.authority, rk["pos"], bool(rk.get("hung", false))).is_empty()
			if DryingRacks.needs_salt(st) and not smoky:
				return ["RMB", "Hang young cheese (needs salt to harden, or smoke to preserve)", DryingRacks.piece_count(rk) < DryingRacks.max_pieces(rk)]
			var verb := "smoke" if Smoking.smokes(item) and smoky else "dry"
			return ["RMB", "Hang the %s on the %s to %s" % [name, "cord" if bool(rk.get("hung", false)) else ("frame" if FishFrames.is_frame(rk) else "rack"), verb], DryingRacks.piece_count(rk) < DryingRacks.max_pieces(rk)]
		return ["RMB", "Only birch bark and raw fish, meat, cattail roots or nettle tops dry on the rack", false]
	return null


## Right-click a beam: hang a smokehouse cord.
static func rmb_cord(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if Smokehouses.wants_hang(c.authority, item, t):
		return ["RMB", "Hang a cord from the beam (food hung on it smokes fastest in a smokehouse)", true]
	return null


## Set the held drying rack up here.
static func rmb_set_down(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if DryingRacks.is_rack_item(item):
		return ["RMB", "Set up the %s here" % ItemDefs.item_name(item).to_lower(), t.get("kind", "") == "voxel"]
	return null
