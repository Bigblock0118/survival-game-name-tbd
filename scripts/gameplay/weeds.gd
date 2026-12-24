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
## hand and a till tool's right-click hoes them (pull()).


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


## A crop is sown on plot record p: the plot's leftover weeds go onto it.
static func on_sow(world: VoxelWorld, b: Vector3i, p: Dictionary, e: Dictionary) -> void:
	e["weed"] = float(p.get("weed", 0.0))
	e["weed_p"] = pressure(world, b)
	p["weed"] = 0.0


## The crop is gone (harvest, frost): its weeds stay on the plot.
static func on_gone(p: Dictionary, e: Dictionary) -> void:
	p["weed"] = float(e.get("weed", 0.0))


## Weeds on plot b now: the standing crop's, else the plot's own.
static func at(a: GameAuthority, b: Vector3i) -> float:
	var e := crop_on(a, b)
	if not e.is_empty():
		return float(e.get("weed", 0.0))
	return float(Farming.plot(a, b).get("weed", 0.0))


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
	var had := float(e.get("weed", 0.0)) if not e.is_empty() else float(p.get("weed", 0.0))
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
		a.world.set_block_data(b, Farming.KEY, p, a.clock.hours)
	if hoe > 0.0:
		a._wear_held(pid, tool_id, a.world.get_block(b.x, b.y, b.z), {"ok": true}, HoeEdge.wear(a, pid, tool_id))
	var how := "hoe out" if hoe > 0.0 else "pull up"
	var rest := " The plot is clear of weeds." if left <= 0.0 else " Weeds %d%% left." % roundi(left * 100.0)
	a.feedback.emit(pid, "You %s weeds.%s" % [how, rest])
	return {"ok": true, "action": "weed", "weed": left, "was": had}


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
