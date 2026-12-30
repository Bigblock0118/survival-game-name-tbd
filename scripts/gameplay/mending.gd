class_name Mending
extends RefCounted
## Mending worn clothing (Block, 2026-12-28, on a card: "Awl and patch, wears a bit").
## With an awl (bone, antler or copper) and sinew or cordage (or spun thread or
## twine), a matching patch restores most of a garment's lost condition and
## lowers its best condition a little each time.
##
## Best condition is kept on the stack under the optional key "max_cond"
## (default 1.0 when absent, so old saves load unchanged with no save version
## bump). It is checked against Durability.max_of(st), so a mended garment
## cannot be restored past its lowered ceiling, and Clothing.condition_mult
## naturally keeps less warmth as best condition drops.
##
## Works on both worn ("worn:N") and carried (hotbar, pack, pouch, off-hand)
## garments. Players can call GameAuthority.request_mend(pid, addr) directly,
## or right-click with an awl into open air to mend the most worn garment.

const MAX_COND_KEY := "max_cond"
const AWLS: Array[String] = ["bone_awl", "antler_awl", "copper_awl"]
const THREADS: Array[String] = ["sinew", "cordage", "thread", "twine"]
const FUR_BY_HIDE := {
	"hare_hide": "hare_fur",
	"wolf_hide": "wolf_fur",
	"beaver_hide": "beaver_fur",
	"fox_hide": "fox_fur",
	"lynx_hide": "lynx_fur",
	"wolverine_hide": "wolverine_fur",
	"marten_hide": "marten_fur",
	"squirrel_hide": "squirrel_fur",
	"otter_hide": "otter_fur",
	"badger_hide": "badger_fur",
	"bear_hide": "bear_fur",
	"sheep_hide": "sheepskin_fur",
	"seal_hide": "sealskin",
}
const FUR_FALLBACK: Array[String] = [
	"squirrel_fur", "hare_fur", "fox_fur", "badger_fur", "otter_fur", "marten_fur", "lynx_fur",
	"beaver_fur", "sheepskin_fur", "wolf_fur", "sealskin", "wolverine_fur", "bear_fur",
]
const RESTORE_SHARE := 0.75
const MAX_COND_LOSS := 0.05
const MIN_MAX_COND := 0.25
const PATCH_COUNT := 1
const THREAD_COUNT := 1
const AWL_WEAR := 2.0
const SECONDS := 3.0


static func max_cond(st: Variant) -> float:
	if st == null or not (st is Dictionary):
		return 1.0
	return clampf(float((st as Dictionary).get(MAX_COND_KEY, 1.0)), MIN_MAX_COND, 1.0)


static func cap_dur(st: Dictionary, mc := -1.0) -> int:
	var use_mc := max_cond(st) if mc < 0.0 else clampf(mc, MIN_MAX_COND, 1.0)
	return maxi(1, roundi(float(Durability.max_of(st)) * use_mc))


static func next_max_cond(st: Dictionary) -> float:
	return maxf(MIN_MAX_COND, snappedf(max_cond(st) - MAX_COND_LOSS, 0.0001))


static func is_awl(item_id: String) -> bool:
	return item_id in AWLS


static func is_mendable(st: Variant) -> bool:
	if st == null or not (st is Dictionary):
		return false
	var item_id := str((st as Dictionary).get("item", ""))
	return Clothing.is_clothing(item_id) and Durability.has_durability(item_id)


static func current_dur(st: Dictionary) -> int:
	if st.has("dur"):
		return int(st["dur"])
	return Durability.max_of(st)


static func needs_mend(st: Dictionary) -> bool:
	if not is_mendable(st):
		return false
	if max_cond(st) <= MIN_MAX_COND + 0.0001:
		return false
	var cur := current_dur(st)
	var after_cap := cap_dur(st, next_max_cond(st))
	return cur < cap_dur(st) and after_cap > cur


static func _main_part_role(st: Dictionary) -> String:
	var d := GameData.item(str(st.get("item", "")))
	var parts: Array = d.get("parts", [])
	if parts.is_empty():
		return ""
	return str((parts[0] as Dictionary).get("role", ""))


static func _main_part_mat(st: Dictionary) -> String:
	var state_parts: Array = (st.get("state", {}) as Dictionary).get("parts", [])
	if not state_parts.is_empty():
		return str((state_parts[0] as Dictionary).get("material", ""))
	var d := GameData.item(str(st.get("item", "")))
	var parts: Array = d.get("parts", [])
	if not parts.is_empty():
		return str((parts[0] as Dictionary).get("default", ""))
	return ""


## Existing items that can patch this garment, preferred (scrap/smallest) first.
static func patch_candidates(st: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var role := _main_part_role(st)
	var mat := _main_part_mat(st)
	match role:
		"hide":
			out.append("hide_scraps")
			var base := mat.replace("_hide", "")
			var match_raw := base + "_rawhide"
			if mat != "" and GameData.items().has(match_raw) and not out.has(match_raw):
				out.append(match_raw)
			var raws: Array[String] = []
			for iid in GameData.items():
				var s := str(iid)
				if s.ends_with("_rawhide") and not out.has(s):
					raws.append(s)
			raws.sort()
			out.append_array(raws)
			out.append("leather")
		"fur":
			if FUR_BY_HIDE.has(mat):
				out.append(str(FUR_BY_HIDE[mat]))
			for fid in FUR_FALLBACK:
				if not out.has(fid) and GameData.items().has(fid):
					out.append(fid)
		"yarn":
			out.append("cloth")
		"binding":
			out.append("cordage")
			out.append("twine")
			out.append("thread")
		"weave":
			if str(st.get("item", "")) == "bark_rain_cape" or mat == "birch_bark":
				out.append("birch_bark")
			else:
				out.append("cut_grass")
				out.append("reeds")
	return out


static func patch_label(st: Dictionary) -> String:
	var role := _main_part_role(st)
	var mat := _main_part_mat(st)
	match role:
		"hide":
			return "hide scraps, rawhide or leather"
		"fur":
			return "a tanned fur piece"
		"yarn":
			return "woven cloth"
		"binding":
			return "cordage, twine or thread"
		"weave":
			if str(st.get("item", "")) == "bark_rain_cape" or mat == "birch_bark":
				return "birch bark"
			return "cut grass or reeds"
	return "a matching patch"


static func _search_addrs(inv: Dictionary) -> Array[String]:
	var addrs := Inventory.addresses(inv)
	addrs.reverse()   # pack and pouch first, hotbar last
	if inv.has("offhand"):
		addrs.append(Hands.OFFHAND)
	return addrs


static func _awl_addrs(inv: Dictionary) -> Array[String]:
	var out: Array[String] = []
	out.append(Inventory.selected_addr(inv))
	if inv.has("offhand"):
		out.append(Hands.OFFHAND)
	for i in Belt.hangs(inv).size():
		out.append("belt:%d" % i)
	for addr in Inventory.addresses(inv):
		if not out.has(addr):
			out.append(addr)
	return out


static func find_awl(inv: Dictionary) -> String:
	for addr in _awl_addrs(inv):
		var st = Inventory.get_slot(inv, addr)
		if st != null and is_awl(str((st as Dictionary)["item"])):
			return addr
	return ""


static func find_item(inv: Dictionary, candidates: Array[String], reserved: Dictionary, skip_addr := "") -> String:
	var addrs := _search_addrs(inv)
	for want in candidates:
		for addr in addrs:
			if addr == skip_addr:
				continue
			var st = Inventory.get_slot(inv, addr)
			if st == null or str((st as Dictionary)["item"]) != want:
				continue
			var avail := int((st as Dictionary)["count"]) - int(reserved.get(addr, 0))
			if avail > 0:
				return addr
	return ""


static func _garment_addrs(inv: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var worn: Array = inv.get("worn", [])
	for i in worn.size():
		out.append("worn:%d" % i)
	for addr in Inventory.addresses(inv):
		out.append(addr)
	if inv.has("offhand"):
		out.append(Hands.OFFHAND)
	return out


## The most worn mendable garment (worn slots first, else carried).
static func find_target(inv: Dictionary) -> String:
	var best_worn := ""
	var best_worn_f := 2.0
	var best_carried := ""
	var best_carried_f := 2.0
	for addr in _garment_addrs(inv):
		var st = Inventory.get_slot(inv, addr)
		if st == null or not needs_mend(st as Dictionary):
			continue
		var frac := float(current_dur(st as Dictionary)) / float(maxi(1, Durability.max_of(st as Dictionary)))
		if addr.begins_with("worn:"):
			if frac < best_worn_f:
				best_worn_f = frac
				best_worn = addr
		else:
			if frac < best_carried_f:
				best_carried_f = frac
				best_carried = addr
	return best_worn if best_worn != "" else best_carried


## Does a right-click with an awl into open air mean mending?
static func wants(inv: Dictionary, item_id: String, target: Dictionary) -> bool:
	if not is_awl(item_id):
		return false
	if not str(target.get("kind", "")) in ["", "none"]:
		return false
	return find_target(inv) != ""


static func use(a: GameAuthority, pid: int, _addr: String, _target: Dictionary) -> Dictionary:
	return mend(a, pid, "")


## Mend the garment at `addr` (worn or carried), or the most worn garment
## when `addr` is empty.
static func mend(a: GameAuthority, pid: int, addr := "") -> Dictionary:
	var inv := a.inventory(pid)
	var garment_addr := addr if addr != "" else find_target(inv)
	if garment_addr == "":
		return a._fail(pid, "Nothing to mend: worn or carried clothes are not worn down enough yet.")
	if not Inventory.valid_address(inv, garment_addr):
		return a._fail(pid, "No such slot.")
	var st = Inventory.get_slot(inv, garment_addr)
	if st == null:
		return a._fail(pid, "There is no garment there to mend.")
	var gs: Dictionary = st
	var name := ItemDefs.stack_name(gs).to_lower()
	if not is_mendable(gs):
		if Clothing.is_clothing(str(gs.get("item", ""))):
			return a._fail(pid, "The %s does not wear out and needs no mending." % name)
		return a._fail(pid, "Only clothing can be mended with an awl and a patch.")
	if not gs.has("dur"):
		Durability.init(gs)
	if max_cond(gs) <= MIN_MAX_COND + 0.0001:
		return a._fail(pid, "The %s is too worn and patched to mend again." % name)
	var cur := current_dur(gs)
	var next_mc := next_max_cond(gs)
	var next_cap := cap_dur(gs, next_mc)
	if cur >= cap_dur(gs) or next_cap <= cur:
		return a._fail(pid, "The %s doesn't need mending yet." % name)
	var awl_addr := find_awl(inv)
	if awl_addr == "":
		return a._fail(pid, "Needs an awl (bone, antler or copper) to mend the %s." % name)
	var reserved := {}
	var thread_addr := find_item(inv, THREADS, reserved, garment_addr)
	if thread_addr == "":
		return a._fail(pid, "Needs sinew, cordage, thread or twine to mend the %s." % name)
	reserved[thread_addr] = int(reserved.get(thread_addr, 0)) + THREAD_COUNT
	var patch_addr := find_item(inv, patch_candidates(gs), reserved, garment_addr)
	if patch_addr == "":
		return a._fail(pid, "Needs %s to patch the %s." % [patch_label(gs), name])
	if not a._rate_ok(pid, SECONDS):
		return {"ok": false, "reason": "rate"}
	var thread_item := str((Inventory.get_slot(inv, thread_addr) as Dictionary)["item"])
	var patch_item := str((Inventory.get_slot(inv, patch_addr) as Dictionary)["item"])
	Inventory.remove(inv, patch_addr, PATCH_COUNT)
	Inventory.remove(inv, thread_addr, THREAD_COUNT)
	var lost := next_cap - cur
	var gain := maxi(1, roundi(float(lost) * RESTORE_SHARE))
	gs[MAX_COND_KEY] = next_mc
	gs["dur"] = mini(next_cap, cur + gain)
	gs.erase("wear_acc")
	var msg := "You mend the %s with %s and %s (best condition now %s)." % [
		name,
		ItemDefs.item_name(patch_item).to_lower(),
		ItemDefs.item_name(thread_item).to_lower(),
		Percent.of(next_mc),
	]
	var res := {
		"ok": true,
		"action": "mend",
		"item": str(gs["item"]),
		"addr": garment_addr,
		"dur": int(gs["dur"]),
		"max_cond": next_mc,
		"patch": patch_item,
		"thread": thread_item,
	}
	var awl_st = Inventory.get_slot(inv, awl_addr)
	if awl_st != null and Durability.has_durability(str((awl_st as Dictionary)["item"])):
		var awl_d: Dictionary = awl_st
		if not awl_d.has("dur"):
			Durability.init(awl_d)
		var awl_item := str(awl_d["item"])
		if Durability.wear(awl_d, AWL_WEAR):
			Inventory._put(inv, awl_addr, null)
			res["broke"] = awl_item
			msg += "  The %s wears through and snaps." % ItemDefs.item_name(awl_item).to_lower()
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, msg)
	return res


# --- right click (RmbTable) ----------------------------------------------


static func rmb_mend() -> RmbRow:
	# Worn clothes mended with an awl, thread and patch (Block, 2026-12-28).
	return RmbRow.make("mending.clothes",
		func(c: RmbClick) -> bool: return Mending.wants(c.a.inventory(c.pid), c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Mending.use(c.a, c.pid, c.addr, c.target)).sent()
