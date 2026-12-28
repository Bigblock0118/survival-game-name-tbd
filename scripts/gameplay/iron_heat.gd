class_name IronHeat
extends RefCounted
## A hot iron piece's heat while it is forged (Block, question 99804 (a),
## 2026-12-27: the piece has a heat that drops as it is hammered, shown by its
## glow; hammering it too cold adds flaws and too hot burns it, so it goes
## back in the fire; docs/roadmap/iron-forge.md).
##
## Only for a workpiece of wrought iron at a hot stage ("fire": true); copper
## and bronze keep the fixed heat-then-hammer stages. Iron's hot stages need
## a blown forge hearth beside the work (question 99802 (a), Forge).
## - A heating stage's turn (its tool ""), or an empty hand on a hammering
##   stage (back into the fire, no progress), brings the piece share of the
##   way to the forge's heat (FireHeat.temp_c: charcoal and the blast).
##   A turn that leaves it over burn_c burns it.
## - Each hammer blow takes blow_c off; it also cools toward the air over
##   cool_tau_h game hours. A blow below work_c adds a flaw.
## - The finished piece loses flaw_q quality points a flaw and burn_q a burn.
## Kept on the workpiece: "heat" (degrees C when last touched), "heat_at"
## (game hours then), "cold_flaws", "burnt". Numbers in data/metal.json "iron_heat".


static func cfg() -> Dictionary:
	return GameData.metal_cfg("iron_heat")


## True for a workpiece of wrought iron (an iron bar, sheet or bloom).
static func is_iron(wp: Dictionary) -> bool:
	return Bloomery.is_iron(wp.get("src", null))


## True when this stage of an iron workpiece is worked hot (IronHeat applies).
static func applies(wp: Dictionary, sg: Dictionary) -> bool:
	return bool(sg.get("fire", false)) and is_iron(wp)


## The piece's heat now (degrees C), cooled since it was last touched.
static func now_c(a: GameAuthority, wp: Dictionary) -> float:
	if a == null or a.clock == null:
		return float(Smelting.cfg()["ambient_c"])
	return at_hours(wp, a.clock.hours)


## Its heat at a game time (hours); NAN: as it was last left.
static func at_hours(wp: Dictionary, hours: float) -> float:
	var amb := float(Smelting.cfg()["ambient_c"])
	if not wp.has("heat"):
		return amb
	if is_nan(hours):
		return float(wp["heat"])
	var dt := maxf(0.0, hours - float(wp.get("heat_at", hours)))
	return amb + (float(wp["heat"]) - amb) * exp(-dt / maxf(float(cfg()["cool_tau_h"]), 0.001))


static func _store(a: GameAuthority, wp: Dictionary, t: float) -> void:
	wp["heat"] = roundf(t)
	wp["heat_at"] = a.clock.hours


## Why iron can't be worked hot here, or "".
static func refusal(a: GameAuthority, wp: Dictionary) -> String:
	if not Forge.blown_near(a, wp["pos"]).is_empty():
		return ""
	if not Forge.near(a, wp["pos"]).is_empty():
		return "The forge needs a blower going at its tuyere and a fire in its bowl to bring iron to a working heat."
	return "Iron needs a forge's heat: work it on an anvil right beside a forge hearth, burning, with a blower going."


## One turn in the forge: the piece comes share of the way to its heat. A
## turn past burn_c burns it. Returns a line to say, or "".
static func heat_turn(a: GameAuthority, wp: Dictionary) -> String:
	var f := Forge.blown_near(a, wp["pos"])
	if f.is_empty():
		return ""
	var c := cfg()
	var fc := FireHeat.temp_c(a, f)
	var t := now_c(a, wp)
	t += (fc - t) * float(c["share"])
	_store(a, wp, t)
	if t > float(c["burn_c"]):
		wp["burnt"] = int(wp.get("burnt", 0)) + 1
		return "White sparks fly from the iron: it is burning away in the fire. Take it out and hammer it now."
	return ""


## Empty hand on a hammering stage: back into the fire for a heat, with no
## progress (the player's own rate is paced like a heating turn).
static func reheat(a: GameAuthority, pid: int, id: int, wp: Dictionary) -> Dictionary:
	if not a._rate_ok(pid, 1.0):
		return {"ok": false, "reason": "rate"}
	var said := heat_turn(a, wp)
	a.entities.changed(id)
	a.feedback.emit(pid, said if said != "" else "Back into the fire: the iron is %s." % glow_words(now_c(a, wp)))
	return {"ok": true, "action": "reheat", "id": id, "heat": float(wp["heat"])}


## After a hit counts on an iron piece's hot stage: a heating turn, or
## `blows` hammer blows (cooling it, a flaw a blow when too cold).
static func after_hit(a: GameAuthority, pid: int, wp: Dictionary, sg: Dictionary, blows: int) -> void:
	if str(sg.get("tool", "")) == "":
		var said := heat_turn(a, wp)
		if said != "":
			a.feedback.emit(pid, said)
		return
	var c := cfg()
	var t := now_c(a, wp)
	if t < float(c["work_c"]):
		var first := int(wp.get("cold_flaws", 0)) == 0
		wp["cold_flaws"] = int(wp.get("cold_flaws", 0)) + blows
		if first or int(wp["cold_flaws"]) % 4 < blows:
			a.feedback.emit(pid, "Too cold: the iron is %s and cracks under the hammer. Put it back in the fire (hold left mouse with an empty hand)." % glow_words(t))
	_store(a, wp, t - float(c["blow_c"]) * float(blows))


## The finished piece pays for its flaws and burns in quality.
static func after_finish(a: GameAuthority, pid: int, wp: Dictionary, st: Dictionary) -> void:
	var fl := int(wp.get("cold_flaws", 0))
	var bu := int(wp.get("burnt", 0))
	if fl <= 0 and bu <= 0:
		return
	var c := cfg()
	var loss := float(fl) * float(c["flaw_q"]) + float(bu) * float(c["burn_q"])
	st["q"] = maxf(1.0, float(st.get("q", 50.0)) - loss)
	var why := PackedStringArray()
	if fl > 0:
		why.append("%d blow%s struck too cold" % [fl, "" if fl == 1 else "s"])
	if bu > 0:
		why.append("burned %d time%s in the fire" % [bu, "" if bu == 1 else "s"])
	a.feedback.emit(pid, "The iron shows it: %s." % " and ".join(why))


## "glowing yellow (about 1,150 °C)" and the like.
static func glow_words(t: float) -> String:
	return FireHeat.colour_words(t) + " (about %s)" % Units.temp(FireHeat.rounded(t), 0)


## The target box line for an iron piece on a hot stage, or "".
static func describe(a: GameAuthority, wp: Dictionary) -> String:
	var t := now_c(a, wp)
	var c := cfg()
	var line := "The iron is %s." % glow_words(t)
	if t < float(c["work_c"]):
		line += " Too cold to hammer: back into the fire."
	elif t > float(c["burn_c"]) - 60.0:
		line += " Near burning: hammer it now."
	return line


## 0 when cold up to 1 at white heat: how strongly the piece is drawn
## glowing (EntityViews; the heat when last touched, so clients draw it too).
static func glow(wp: Dictionary) -> float:
	if not wp.has("heat"):
		return 0.0
	return clampf((float(wp["heat"]) - 550.0) / 750.0, 0.0, 1.0)
