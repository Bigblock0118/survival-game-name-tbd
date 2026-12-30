class_name Quality
extends RefCounted
## The quality model. All constants come from data/items.json ("quality").
##
##   part quality = role suitability of its material after condition
##                  (weighted sum of traits, 0-100)
##   base         = weighted mean of parts, capped at weakest part + 20
##   modifier     = product of process modifiers, clamped to 0.6-1.1
##   final        = min(base x modifier, stage ceiling), clamped to 1-100
##   tiers        = Poor <25, Crude 25-45, Fair 45-65, Good 65-85, Fine 85+
##
## Items stack only within the same tier (and the same material and
## condition); a stack keeps the count-weighted average quality. Bundling
## items (sticks) stack across trees and tiers when equally dry (Bundles).

const NONE := -1.0   # items without quality (bulk material, cut blocks)


## Trait after the condition multiplier.
static func trait_value(material_id: String, condition_id: String, trait_id: String) -> float:
	var md := GameData.material(material_id)
	if md.is_empty():
		return 0.0
	var base := float(md.get("traits", {}).get(trait_id, 0.0))
	var cd := GameData.condition(md["category"], condition_id)
	return base * float(cd.get("mult", {}).get(trait_id, 1.0))


## How well a material in a condition suits a part role, 0-100. A material of
## the wrong category scores 0.
static func suitability(material_id: String, condition_id: String, role_id: String) -> float:
	var rd := GameData.role(role_id)
	var md := GameData.material(material_id)
	if rd.is_empty() or md.is_empty() or not GameData.role_takes(role_id, str(md["category"])):
		return 0.0
	var s := 0.0
	var w: Dictionary = rd["weights"]
	# Another category the role also takes may be scored its own way (copper
	# takes an edge by hammering, not by fracture).
	var wf: Dictionary = rd.get("weights_for", {})
	if wf.has(str(md["category"])):
		w = wf[str(md["category"])]
	for t in w:
		s += float(w[t]) * trait_value(material_id, condition_id, t)
	# A special use by rule (question 3445): a material the role lists under
	# "special" gets that many points more, e.g. ash for bow limbs and shafts.
	var sp: Dictionary = rd.get("special", {})
	if sp.has(material_id):
		s += float(sp[material_id])
	return clampf(s, 0.0, 100.0)


## parts: [{"q": float, "weight": float}]
static func combine(parts: Array) -> Dictionary:
	GameData.ensure_loaded()
	if parts.is_empty():
		return {"mean": 0.0, "weakest": 0.0, "cap": 0.0, "base": 0.0, "capped": false}
	var total := 0.0
	var wsum := 0.0
	var weakest := 1000.0
	for p in parts:
		total += float(p["q"]) * float(p["weight"])
		wsum += float(p["weight"])
		weakest = minf(weakest, float(p["q"]))
	var mean := total / maxf(wsum, 0.0001)
	var cap := weakest + float(GameData.quality_cfg()["cap_above_weakest"])
	return {"mean": mean, "weakest": weakest, "cap": cap, "base": minf(mean, cap), "capped": mean > cap}


static func modifier(mods: Array) -> Dictionary:
	GameData.ensure_loaded()
	var raw := 1.0
	for m in mods:
		raw *= float(m)
	return {"raw": raw, "value": clampf(raw, float(GameData.quality_cfg()["modifier_min"]), float(GameData.quality_cfg()["modifier_max"]))}


## Full calculation with every intermediate value (used by inspect).
static func compute(parts: Array, mods: Array, stage: String) -> Dictionary:
	var c := combine(parts)
	var m := modifier(mods)
	var ceiling := GameData.stage_ceiling(stage)
	var v: float = c["base"] * float(m["value"])
	var final := clampf(minf(v, ceiling), float(GameData.quality_cfg()["min"]), float(GameData.quality_cfg()["max"]))
	return {"mean": c["mean"], "weakest": c["weakest"], "cap": c["cap"], "base": c["base"], "capped": c["capped"],
		"mod_raw": m["raw"], "mod": m["value"], "ceiling": ceiling, "limited_by_stage": v > ceiling,
		"final": final, "tier": tier(final)}


static func tier(q: float) -> String:
	GameData.ensure_loaded()
	if q < 0.0:
		return ""
	var name := ""
	for t in GameData.quality_cfg()["tiers"]:
		if q >= float(t[1]):
			name = t[0]
	return name


## Work speed multiplier for a tool of quality q (50 = x1.0).
static func tool_speed(q: float) -> float:
	GameData.ensure_loaded()
	if q < 0.0:
		return 1.0
	return lerpf(float(GameData.quality_cfg()["tool_speed_at_0"]), float(GameData.quality_cfg()["tool_speed_at_100"]), clampf(q, 0.0, 100.0) / 100.0)


## Build a stack of `count` items. choices: one {"material", "condition"} per
## part of the item (missing entries use the item's defaults). mods: process
## modifiers. Items without parts have no quality.
static func make_stack(item_id: String, count := 1, choices: Array = [], mods: Array = []) -> Dictionary:
	var d := GameData.item(item_id)
	var st := {"item": item_id, "count": count, "q": NONE, "state": {}}
	var defs: Array = d.get("parts", [])
	if not defs.is_empty():
		var parts := []
		var calc_parts := []
		for i in defs.size():
			var pd: Dictionary = defs[i]
			var ch: Dictionary = choices[i] if i < choices.size() else {}
			var mat: String = ch.get("material", pd["default"])
			var cond: String = ch.get("condition", pd["default_condition"])
			# A finished component passes its own quality on ("q" in the choice).
			var q := float(ch["q"]) if ch.has("q") else suitability(mat, cond, pd["role"])
			parts.append({"role": pd["role"], "label": pd.get("label", GameData.role(pd["role"]).get("name", pd["role"])),
				"material": mat, "condition": cond, "q": q, "weight": float(pd["weight"])})
			calc_parts.append({"q": q, "weight": float(pd["weight"])})
		var r := compute(calc_parts, mods, d["stage"])
		st["q"] = r["final"]
		st["state"] = {"parts": parts, "mods": mods.duplicate(), "stage": d["stage"]}
	Durability.init(st)
	if d.has("container"):
		var slots := []
		slots.resize(int(d["container"]["slots"]))
		st["contents"] = slots
	return st


## Q2217: a short, tool-only summary of the actual saved parts, before
## the full quality calculation. Do not infer an ore from the metal:
## the crucible can mix several ores and does not retain their origin.
static func made_from(st: Dictionary) -> String:
	if GameData.item(str(st.get("item", ""))).get("category") != "tool":
		return ""
	var parts: Array = st.get("state", {}).get("parts", [])
	var names := PackedStringArray()
	for part in parts:
		var material := str(part.get("material", ""))
		var md := GameData.material(material)
		if md.is_empty():
			continue
		var name := str(md.get("name", material)).to_lower()
		if parts.size() > 1:
			var label := str(part.get("label", GameData.role(str(part.get("role", ""))).get("name", ""))).to_lower()
			if not label.is_empty():
				name = "%s %s" % [name, label]
		names.append(name)
	return "" if names.is_empty() else "Made from: " + ", ".join(names)


## Player-facing explanation of a stack's quality (the inspect breakdown).
static func describe(st: Dictionary) -> PackedStringArray:
	var lines := PackedStringArray()
	var d := GameData.item(st.get("item", ""))
	if d.is_empty():
		return lines
	var q: float = st.get("q", NONE)
	var head: String = Spoilage.display_name(st, ItemDefs.stack_name(st))
	if q >= 0.0:
		head += "  -  %s (%d)" % [tier(q), roundi(q)]
	lines.append(head + Paint.tint_tag(st) + Dyes.tag(st))
	lines.append("%s, %s each, stacks to %d" % [d["category"].capitalize(), Units.mass(float(d["weight"]), 2), int(d.get("stack", 1))])
	var materials := made_from(st)
	if not materials.is_empty():
		lines.append(materials)
	var state: Dictionary = st.get("state", {})
	if state.has("parts"):
		lines.append("Stage: %s (quality ceiling %d)" % [GameData.stage_name(state["stage"]), int(GameData.stage_ceiling(state["stage"]))])
		var calc := []
		for p in state["parts"]:
			var md := GameData.material(p["material"])
			var cd := GameData.condition(md.get("category", ""), p["condition"])
			var moist := ""
			if cd.has("moisture"):
				moist = ", %d%% moisture" % int(cd["moisture"])
			lines.append("  %s: %s, %s%s  ->  %s %d  (weight %.1f)" % [p["label"], md.get("name", p["material"]),
				cd.get("name", p["condition"]), moist, GameData.role(p["role"]).get("name", p["role"]).to_lower(), roundi(p["q"]), p["weight"]])
			calc.append({"q": p["q"], "weight": p["weight"]})
		var bundle := Bundles.describe(st)
		if bundle != "":
			lines.append(bundle)
		var r := compute(calc, state.get("mods", []), state["stage"])
		if calc.size() > 1:
			lines.append("Weighted mean %.1f; weakest part %d + %d = cap %d%s" % [r["mean"], roundi(r["weakest"]),
				int(GameData.quality_cfg()["cap_above_weakest"]), roundi(r["cap"]), "  (capped)" if r["capped"] else ""])
		if not state.get("mods", []).is_empty():
			lines.append("How it was made: %s%s" % [Percent.of(r["mod"]), ("  (held %s from %s)" % ["up" if r["mod"] > r["mod_raw"] else "down", Percent.of(r["mod_raw"])]) if absf(r["mod"] - r["mod_raw"]) > 0.001 else ""])
		if r["limited_by_stage"]:
			lines.append("Limited by the %s stage ceiling (%d)" % [GameData.stage_name(state["stage"]).to_lower(), int(r["ceiling"])])
		if int(st.get("count", 1)) > 1 and absf(r["final"] - q) > 0.5:
			lines.append("Stack average %d (%s averaged)" % [roundi(q), "the bundle's sticks" if bundle != "" else "items of the same tier"])
	if d.has("tool") and q >= 0.0:
		lines.append("Work speed %s from quality" % Percent.of(tool_speed(q)))
	if st.has("dur") and d.has("wear"):
		# Worn things count game hours of wear (GearWear), not uses.
		var cap := Mending.max_cond(st)
		var best := ("; best condition %s" % Percent.of(cap)) if cap < 0.999 else ""
		lines.append("Condition %d%%: about %d game hours of wear left (%s from quality%s)" % [roundi(Durability.fraction(st) * 100.0),
			int(st["dur"]), Percent.of(float(Durability.max_of(st)) / maxf(1.0, Durability.base_of(st["item"]))), best])
	elif st.has("dur"):
		lines.append("Durability %d / %d uses (%s from quality)" % [int(st["dur"]), Durability.max_of(st),
			Percent.of(float(Durability.max_of(st)) / maxf(1.0, Durability.base_of(st["item"])))])
	if d.has("container"):
		var g := Storage.grid(st.get("item", ""))
		var ways: Array[String] = []
		if d.get("wear", "") == "back":
			ways.append("worn on the back")
		if Storage.is_placeable(st.get("item", "")):
			ways.append("set down as storage")
		lines.append("Holds %d slots (%d x %d)%s" % [int(d["container"]["slots"]), g.x, g.y,
			(" " + " or ".join(ways)) if not ways.is_empty() else ""])
	lines.append_array(Survival.describe_food(st.get("item", ""), Stews.food_of_stack(st) if Stews.is_stew(st) else {}))
	lines.append_array(Remedies.describe(st.get("item", "")))
	var spoil := Spoilage.describe_line(st)
	if spoil != "":
		lines.append(spoil)
	if d.get("category", "") == "food" and q >= 0.0:
		lines.append("Boiled from spoiled food: gives %d%% of its food value" % roundi(q))
	var cure := Curing.describe_line(st)
	if cure != "":
		lines.append(cure)
	var sheaf := Sheaves.words(st)
	if sheaf != "":
		lines.append(sheaf)
	var pot := Pottery.describe_line(st)
	if pot != "":
		lines.append(pot)
	var item_id := str(st.get("item", ""))
	var uses := GameData.recipes_for_input(item_id)
	if not uses.is_empty():
		var names := PackedStringArray()
		for rid in uses:
			names.append(GameData.recipe(rid)["name"])
		var how := "Shift+right-click" if ItemDefs.placeable(item_id) or Systems.is_kit(item_id) or Hunting.can_throw(item_id) else "Right-click"
		lines.append("%s it onto a surface to craft: %s" % [how, ", ".join(names)])
	return lines
