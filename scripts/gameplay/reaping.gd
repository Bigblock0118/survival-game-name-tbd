class_name Reaping
extends RefCounted
## Reaping with a sickle (Block chose the flint sickle, 2026-12-22): three
## sharp flakes glued in a grooved haft (item "sickle", tool action "reap").
## Numbers are in data/plants.json "reaping".
##
## - Faster (question 2040): one E with the sickle reaps the stand aimed at
##   and the stands beside it. Tall grass: `grass_across` blocks across the
##   way the player faces. Wild or sown grain ("species" below): every ripe
##   stand of the same kind within `reach_m` of the one aimed at, at most
##   `most` in all. Each stand gives what one E on it would; the sickle wears
##   once a stroke.
## - Less seed lost (question 2041): ripe wild cereal ears shatter when the
##   stand is pulled by hand or sawn with a flake, so a `shatter` share of
##   the ears is lost; the sickle cuts the stalks cleanly and keeps them all.
##   Wild patches and sown plots alike.
## - Reeds and rushes (question 2044): the sickle sweeps their stands the
##   same way as grain ("sweeps" in the data), but their stalks don't
##   shatter, so by hand they give just as much. Flax stays pulled by hand.
## - A wider sweep (Block, question 3468, 2026-12-23): a sickle's own "reap"
##   numbers (`across`, `reach_m`, `most`) override these, so the cast bronze
##   sickle takes more stands a stroke than the stone one.
## Host only, called through GameAuthority.request_interact (Interactions).


static func cfg() -> Dictionary:
	return GameData.plants_cfg("reaping")


## How far a stroke of tool_id sweeps: its own "reap" number for key
## ("across", "reach_m" or "most"), else the stone sickle's in plants.json.
static func sweep(tool_id: String, key: String) -> float:
	var own: Dictionary = ToolDefs.tool_data(tool_id).get("reap", {})
	if own.has(key):
		return float(own[key])
	return float(cfg().get("grass_across" if key == "across" else key, {"across": 3, "reach_m": 1.1, "most": 5}[key]))


## True when tool_id reaps (has the "reap" action: the sickle).
static func reaps_with(tool_id: String) -> bool:
	return tool_id != ToolDefs.HAND and ToolDefs.tool_data(tool_id).has("reap")


## True when the sickle sweeps this species: a cereal (whose ears shatter)
## or one of the "sweeps" list (reeds and rushes, question 2044).
static func reaps_species(species: String) -> bool:
	return shatters(species) or (cfg().get("sweeps", []) as Array).has(species)


## True when the species is a cereal whose ripe ears shatter without a sickle.
static func shatters(species: String) -> bool:
	return (cfg().get("species", {}) as Dictionary).has(species)


## The share of a species' gives kept when gathered with tool_id: 1 with a
## sickle or for a species that doesn't shatter, else 1 - shatter (scaled down
## by saved seed line via Domestication.shatter_frac).
static func keep(species: String, tool_id: String, line := 0) -> float:
	if reaps_with(tool_id) or not shatters(species):
		return 1.0
	var sp: Dictionary = (cfg()["species"] as Dictionary)[species]
	var sh := float(sp.get("shatter", 0.0)) * Domestication.shatter_frac(species, line)
	return clampf(1.0 - sh, 0.0, 1.0)


## Apply shattering to a fresh gather's gives (in place). Returns how many
## were lost. Never takes a stack below 1.
static func shatter(species: String, tool_id: String, gives: Array) -> int:
	var k := keep(species, tool_id)
	if k >= 1.0:
		return 0
	var lost := 0
	for g in gives:
		var n := int(g["count"])
		var kept := maxi(1, roundi(n * k))
		lost += n - kept
		g["count"] = kept
	return lost


## A note for the gather message on ears lost by shattering ("" for none).
static func lost_note(lost: int) -> String:
	if lost <= 0:
		return ""
	return "  %d %s shattered as you gathered and the grain fell; a sickle cuts cleanly and saves it." % [lost, "ear" if lost == 1 else "ears"]


## True when a stroke with the held tool sweeps this plant: a sickle on a
## cereal, reed or rush stand.
static func sweeps_plant(a: GameAuthority, pid: int, e: Dictionary) -> bool:
	return reaps_with(str(a.held_tool(pid)[0])) and reaps_species(str(e.get("species", "")))


## True when stand e would give something now (so a swept neighbour never
## sends a refusal).
static func ripe(a: GameAuthority, e: Dictionary) -> bool:
	if bool(e.get("crop", false)):
		return float(e.get("g", 0.0)) >= 1.0 - 0.0001
	if Gathering.plant_picked(e) and not e.has("left"):
		return false
	if not e.has("left") and not (PlantGrowth.ready(e, a.clock.hours) and PlantGrowth.fruit_ready(e, a.clock.hours)):
		return false
	return not (Gathering.plant_dug(e) and not e.has("left"))


## E with a sickle on a cereal, reed or rush stand: reap it and the ripe
## stands of its kind around it.
static func reap_plants(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var tool := str(a.held_tool(pid)[0])
	var res := Gathering.gather_plant(a, pid, id, e)
	if not res.get("ok", false) or res.get("action", "") == "weed":
		return res   # E on a weedy growing crop pulls weeds (question 2211)
	var species := str(e["species"])
	var crop := bool(e.get("crop", false))
	var stands := 1
	var total := int(res.get("count", 0))
	for o in a.entities.near(e["pos"], sweep(tool, "reach_m"), "plant"):
		if stands >= int(sweep(tool, "most")):
			break
		var oid := int(o["id"])
		if oid == id or str(o.get("species", "")) != species or bool(o.get("crop", false)) != crop:
			continue
		if not ripe(a, o) or not a._in_reach(pid, o["pos"]):
			continue
		var r := Gathering.gather_plant(a, pid, oid, o, true)
		if r.get("ok", false):
			stands += 1
			total += int(r.get("count", 0))
	res["stands"] = stands
	res["reaped"] = total
	a._wear_held(pid, tool, -1, res)
	if stands > 1:
		a.feedback.emit(pid, "One sweep of the sickle took %d stands." % stands)
	return res


## The blocks across the player's facing beside block b, nearest first.
static func across(a: GameAuthority, pid: int, b: Vector3i) -> Array[Vector2i]:
	var yaw := float(a.players.get(pid, {}).get("yaw", 0.0))
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var side := Vector2i(0, 1) if absf(fwd.x) > absf(fwd.y) else Vector2i(1, 0)
	var out: Array[Vector2i] = []
	var n := int(sweep(str(a.held_tool(pid)[0]), "across"))
	for i in range(1, n):
		var step := int((i + 1) / 2.0)
		var sgn := 1 if i % 2 == 1 else -1
		out.append(Vector2i(b.x, b.z) + side * step * sgn)
	return out


## E with a sickle on tall grass: cut the stand at b and the ones beside it
## across the way the player faces.
static func reap_grass(a: GameAuthority, pid: int, b: Vector3i) -> Dictionary:
	var tool := str(a.held_tool(pid)[0])
	var g0 := TallGrass.at_block(a, b)
	if g0 < 0.0 or TallGrass.yield_at(g0, true) == 0:
		return TallGrass.gather(a, pid, b)   # nothing to cut there: its own message
	var res := TallGrass.gather(a, pid, b, true)
	if not res.get("ok", false):
		return res
	var stands := 1
	var total := int(res.get("count", 0))
	var died := bool(res.get("died", false))
	for xz in across(a, pid, b):
		var y := TallGrass.stand_y(a.world, xz.x, xz.y)
		var nb := Vector3i(xz.x, y, xz.y)
		var g := TallGrass.at_block(a, nb)
		if g < 0.0 or TallGrass.yield_at(g, true) == 0:
			continue
		if not a._in_reach(pid, Vector3(nb.x + 0.5, nb.y + 1.0, nb.z + 0.5)):
			continue
		var r := TallGrass.gather(a, pid, nb, true)
		if r.get("ok", false):
			stands += 1
			total += int(r.get("count", 0))
			died = died or bool(r.get("died", false))
	res["stands"] = stands
	res["count"] = total
	a._wear_held(pid, tool, -1, res)
	var msg := "Reaped %d %s of tall grass with the sickle: %d handfuls of cut grass (fresh). Spread it on the ground for a day to dry, or twist it into twine." % [stands, "stand" if stands == 1 else "stands", total]
	if died:
		msg += "  Cut once too often, some of it has died back to bare ground."
	a.feedback.emit(pid, msg)
	return res
