class_name Sparks
extends RefCounted
## Flint and pyrite sparks (M4, decided by Block): a pyrite nodule held on the
## hotbar is struck with a flint or chert edge carried in the pack, and the
## sparks land in the laid tinder. It works through Fires.drill like a drill
## (hold LMB on laid tinder), with these extra rules:
## - a striker (any item in the tool's spark.strikers list) must be carried;
## - pyrite sparks are weak: without amadou they only catch in tinder at least
##   spark.min_dryness dry;
## - carrying amadou, the sparks are caught on it first: any tinder will do, it
##   takes spark.amadou_mult as many strokes, and one amadou is used up.
## Lighting never fails by chance (Kyle's rule): only the strokes change.


static func spark_cfg(tool_id: String) -> Dictionary:
	return ToolDefs.tool_data(tool_id).get("ignite", {}).get("spark", {})


static func is_spark(tool_id: String) -> bool:
	return not spark_cfg(tool_id).is_empty()


## Is a flake, knapping stone, core or hand axe of a stone that strikes useful
## sparks (spark.stones: flint, chert, quartzite and quartz; basalt and obsidian
## don't; Block, question 1041)?
static func strikes_sparks(tool_id: String, st: Dictionary) -> bool:
	if not (spark_cfg(tool_id).get("strikers", []) as Array).has(str(st.get("item", ""))):
		return false
	var stones: Array = spark_cfg(tool_id).get("stones", [])
	return stones.is_empty() or stones.has(ItemDefs.stone_of(st))


static func has_striker(a: GameAuthority, pid: int, tool_id: String) -> bool:
	for pair in Inventory.with_belt(a.inventory(pid)):
		if strikes_sparks(tool_id, pair[1]):
			return true
	return false


static func has_amadou(a: GameAuthority, pid: int) -> bool:
	return Inventory.count_item(a.inventory(pid), "amadou") > 0


## Why sparks can't light this fire now, or "" when they can.
static func refusal(a: GameAuthority, pid: int, e: Dictionary, tool_id: String) -> String:
	if not has_striker(a, pid, tool_id):
		return "Strike the pyrite with a flint, chert, quartzite or quartz edge: carry a sharp flake, a knapping stone or a hand axe of one of them (basalt and obsidian strike no useful sparks)."
	if has_amadou(a, pid):
		return ""
	var t: Dictionary = e.get("tinder", {})
	var dry := Fires.tinder_dryness(t["material"], t["condition"], Fires.tinder_item(t))
	if dry < float(spark_cfg(tool_id).get("min_dryness", 0.0)):
		return "Pyrite sparks die in this tinder: it isn't dry enough. Use drier tinder, or carry fungus tinder to catch the sparks on."
	return ""


## Strokes needed with sparks, from the drill count for this tinder.
static func strokes(a: GameAuthority, pid: int, tool_id: String, base: int) -> int:
	if has_amadou(a, pid):
		return maxi(1, ceili(base * float(spark_cfg(tool_id).get("amadou_mult", 1.0)) - 0.0001))
	return base


## The fire caught: the amadou that caught the sparks is used up.
static func on_lit(a: GameAuthority, pid: int) -> bool:
	if not has_amadou(a, pid):
		return false
	Inventory.take_item(a.inventory(pid), "amadou", 1)
	a.inventory_changed.emit(pid)
	return true
