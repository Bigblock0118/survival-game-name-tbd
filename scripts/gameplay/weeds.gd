class_name Weeds
extends RefCounted
## Weeds on farm plots (Block, question 2211, 2026-12-22: "three nutrients
## plus weeds"). Numbers in data/soil.json "weeds".
##
## A sown plot gathers weeds (0-1) over its growing hours, seeded from wild
## ground nearby: the pressure is worked out when it is sown, from the wild
## ground (grass) round it, and kept on the crop ("weed_p"). While a crop
## stands the weeds live on it ("weed", stepped with Farming.step), so the
## plot's block data isn't written every hour; at the harvest (or the
## crop's death) they go back to the plot record ("weed"), and the next
## sowing starts from there. Weeds slow the crop (slow()); E pulls some by
## hand and a till tool's right-click hoes them (pull()), which gives the
## weeds item (Block, question 2242).
##
## An unsown plot weeds over too (Block, question 2245): its "weed" grows
## from "weed_h" at fallow_mult of a sown plot's pace, worked out on read
## (fallow_level) so nothing is written each hour, by the pressure its last
## crop had or its own from tilling ("weed_p" on the plot). A plot nobody
## tends ("tend_h": tilled, sown, harvested, weeded, watered or fed) for
## wild_seasons seasons with no crop standing turns back to grass
## (goes_wild; Farming.go_wild does it when PlantSpread looks).


static func cfg() -> Dictionary:
	return GameData.soil_cfg().get("weeds", {})


## Weed pressure at plot b, 0-1: min_pressure plus the share of wild ground
## (open to the air) in the square of radius_blocks round it.
static func pressure(world: VoxelWorld, b: Vector3i) -> float:
	var c := cfg()
	var r := int(c.get("radius_blocks", 2))
	var wild: Array = c.get("wild", ["grass"])
	var n := 0
	var total := 0
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			if dx == 0 and dz == 0:
				continue
			total += 1
			for dy in [0, 1, -1]:
				var y: int = b.y + dy
				if world.get_block(b.x + dx, y + 1, b.z + dz) != VoxelDefs.AIR:
					continue
				if BlockRegistry.type_name(world.get_block(b.x + dx, y, b.z + dz)) in wild:
					n += 1
					break
	var lo := float(c.get("min_pressure", 0.25))
	return clampf(lo + (1.0 - lo) * float(n) / maxf(1.0, float(total)), 0.0, 1.0)


## How much the weeds slow a crop: its fit is times this.
static func slow(weed: float) -> float:
	return clampf(1.0 - clampf(weed, 0.0, 1.0) * float(cfg().get("slow", 0.6)), 0.0, 1.0)


## Grow the weeds on a crop over grow_dt growing hours.
static func grow(e: Dictionary, grow_dt: float) -> void:
	var days := maxf(0.1, float(cfg().get("grow_days", 6.0)))
	var w := float(e.get("weed", 0.0)) + grow_dt / (days * 24.0) * float(e.get("weed_p", 0.0))
	e["weed"] = clampf(w, 0.0, 1.0)


## A crop is sown on plot record p: the plot's weeds so far go onto it.
static func on_sow(world: VoxelWorld, b: Vector3i, p: Dictionary, e: Dictionary, hours: float) -> void:
	e["weed"] = fallow_level(p, hours)
	e["weed_p"] = pressure(world, b)
	p["weed"] = 0.0
	p["weed_h"] = hours


## The crop is gone (harvest, frost): its weeds stay on the plot and go on
## growing there at the fallow pace, by the crop's pressure.
static func on_gone(p: Dictionary, e: Dictionary, hours: float) -> void:
	p["weed"] = float(e.get("weed", 0.0))
	p["weed_h"] = hours
	if e.has("weed_p"):
		p["weed_p"] = float(e["weed_p"])


## Weeds on an unsown plot record now: what was there at weed_h plus
## fallow_mult of a sown plot's growth since, by the season (none in
## winter). A record from before this reads from its nut_h and the least
## pressure.
static func fallow_level(p: Dictionary, hours: float) -> float:
	var c := cfg()
	var w := float(p.get("weed", 0.0))
	var since := float(p.get("weed_h", p.get("nut_h", hours)))
	if hours <= since or w >= 1.0:
		return clampf(w, 0.0, 1.0)
	var days := maxf(0.1, float(c.get("grow_days", 6.0)))
	var press := float(p.get("weed_p", c.get("min_pressure", 0.25)))
	var grow_h := Climate.growing_hours(since, hours)
	return clampf(w + grow_h / (days * 24.0) * press * float(c.get("fallow_mult", 0.5)), 0.0, 1.0)


## Weeds on plot b now: the standing crop's, else the plot's own.
static func at(a: GameAuthority, b: Vector3i) -> float:
	var e := crop_on(a, b)
	if not e.is_empty():
		return float(e.get("weed", 0.0))
	return fallow_level(Farming.plot(a, b), a.clock.hours)


## Game hours since anyone tended plot record p.
static func untended_h(p: Dictionary, hours: float) -> float:
	return maxf(0.0, hours - float(p.get("tend_h", p.get("nut_h", hours))))


## Game hours an unsown plot lies untended before it goes back to grass.
static func wild_h() -> float:
	return float(cfg().get("wild_seasons", 1.0)) * Calendar.season_days() * 24.0


## Whether an unsown plot record has gone untended long enough to go back
## to grass.
static func goes_wild(p: Dictionary, hours: float) -> bool:
	return untended_h(p, hours) >= wild_h()


static func crop_on(a: GameAuthority, b: Vector3i) -> Dictionary:
	for e in a.entities.near(Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5), 0.45, "plant"):
		if bool((e as Dictionary).get("crop", false)):
			return e
	return {}


static func shows(weed: float) -> bool:
	return weed >= float(cfg().get("show_min", 0.05))


## Pull or hoe weeds off plot b: by hand (tool_id "" or the hand) pull_hand
## of them, with a till tool its power x hoe_mult. Wears the tool.
static func pull(a: GameAuthority, pid: int, b: Vector3i, tool_id: String) -> Dictionary:
	var e := crop_on(a, b)
	var p := Farming.plot(a, b)
	var had := float(e.get("weed", 0.0)) if not e.is_empty() else fallow_level(p, a.clock.hours)
	if not shows(had):
		return a._fail(pid, "There are no weeds to speak of.")
	var hoe := HoeEdge.power(a, pid, tool_id) if Farming.till_power(tool_id) > 0.0 else 0.0   # bronze hoes faster (question 4261)
	var amount := hoe * float(cfg().get("hoe_mult", 1.25)) if hoe > 0.0 else float(cfg().get("pull_hand", 0.4))
	var left := maxf(0.0, had - amount)
	if left < float(cfg().get("show_min", 0.05)):
		left = 0.0
	if not e.is_empty():
		e["weed"] = left
		a.entities.changed(int(e["id"]))
	else:
		p["weed"] = left
		p["weed_h"] = a.clock.hours
	Farming.tend(p, a.clock.hours)
	var got := item_count(p, had - left)
	a.world.set_block_data(b, Farming.KEY, p, a.clock.hours)
	if hoe > 0.0:
		a._wear_held(pid, tool_id, a.world.get_block(b.x, b.y, b.z), {"ok": true}, HoeEdge.wear(a, pid, tool_id))
	give_item(a, pid, b, got)
	var how := "hoe out" if hoe > 0.0 else "pull up"
	var rest := " The plot is clear of weeds." if left <= 0.0 else " Weeds %d%% left." % roundi(left * 100.0)
	var took := " (%d %s)" % [got, ItemDefs.item_name(item_id()).to_lower()] if got > 0 else ""
	a.feedback.emit(pid, "You %s weeds%s.%s" % [how, took, rest])
	return {"ok": true, "action": "weed", "weed": left, "was": had, "items": got}


static func item_id() -> String:
	return str(cfg().get("item", "weeds"))


## How many weeds items pulling `removed` (0-1) of plot record p's weeds
## gives: items_full for a whole plot, the part of an item left over kept
## on the plot ("weed_part") for the next pull, so pulling little and often
## gives no more than pulling once (Grok's review of pull request 706).
static func item_count(p: Dictionary, removed: float) -> int:
	if removed <= 0.0 or not GameData.has_item(item_id()):
		return 0
	var due := removed * float(cfg().get("items_full", 4)) + float(p.get("weed_part", 0.0))
	var n := floori(due + 0.0001)
	p["weed_part"] = maxf(0.0, due - float(n))
	return n


## Give n weeds items; what won't fit falls beside the plot.
static func give_item(a: GameAuthority, pid: int, b: Vector3i, n: int) -> int:
	var id := item_id()
	if n <= 0:
		return 0
	var stk := Gathering._give_stack({"item": id, "count": n})
	var given := a.give_stack(pid, stk)
	if given < n:
		var rest := stk.duplicate(true)
		rest["count"] = n - given
		a._spawn_item(rest, Vector3(b.x + 0.5, b.y + 1.1, b.z + 0.5))
	return n


## The reading's line, or "".
static func text(weed: float) -> String:
	if not shows(weed):
		return ""
	var word := "a few weeds"
	if weed >= 0.6:
		word = "choked with weeds"
	elif weed >= 0.3:
		word = "weedy"
	return "Weeds %d%% (%s): pull them (E) or hoe them." % [roundi(weed * 100.0), word]
