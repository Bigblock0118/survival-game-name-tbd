class_name CropDamage
extends RefCounted
## What deer and boar leave in a field (CropRaiders; docs/design/
## crop-raiders.md): crops bitten back, plots rooted up, their tracks, and
## what the crosshair says about it. Host only but for the notes.

const DEER := "browse"
const TURNED := "rooted"   # per-block data on a rooted up plot: {"by", "h", "what", "plot"}
const KEEP_OUT := "A closed fence keeps them out."


static func eat(a: GameAuthority, e: Dictionary, sp: String, hour: float) -> void:
	if str((CropRaiders.cfg()["species"][sp] as Dictionary)["does"]) == DEER:
		_browse(a, e, sp, hour)
	else:
		_root(a, e, sp, hour)


## Bitten back a step, to grow again. What is left has done worse for it
## (bitten_fit), so the harvest is poorer even once it has grown back.
static func _browse(a: GameAuthority, e: Dictionary, sp: String, hour: float) -> void:
	var g := minf(1.0, float(e.get("g", 0.0)))
	var left := maxf(0.02, g - float(CropRaiders.cfg()["setback"]))
	e["fit_sum"] = float(e.get("fit_sum", 0.0)) * left / maxf(g, 0.02) * float(CropRaiders.cfg()["bitten_fit"])
	e["g"] = left
	e["g_h"] = a.clock.hours
	e["sown_h"] = a.clock.hours - left * PlantGrowth._grow_h(GameData.plant(e["species"]))
	e["browsed"] = {"by": sp, "h": hour}
	a.entities.changed(int(e["id"]))


## Rooted up: the crop is gone and the plot is bare turned earth.
static func _root(a: GameAuthority, e: Dictionary, sp: String, hour: float) -> void:
	var b := Farming.plot_under(e)
	var p := Farming.plot(a, b)
	SoilNutrients.on_lost(p, a.clock.hours)
	p["weed"] = 0.0
	p["weed_h"] = a.clock.hours
	a.entities.remove(int(e["id"]))
	a.world.set_block(b.x, b.y, b.z, BlockRegistry.id("dirt"))
	a.world.set_block_data(b, TURNED, {"by": sp, "h": hour, "what": e["species"], "plot": p}, a.clock.hours)
	PlantSpread.watch(a, b)


## What a boar left at block b, or {}.
static func turned(a: GameAuthority, b: Vector3i) -> Dictionary:
	var got := a.world.get_block_data(b, TURNED)
	return {} if got.is_empty() or not got[0] is Dictionary else got[0]


## Prints over the last few metres between the trees and the plot. Returns
## where they start. None from before this year's snow (Snow.anchor_hour: looking
## that far back would reset its series), and none onto land not filled yet.
static func tracks(a: GameAuthority, sp: String, pos: Vector3, trees: Vector3, hour: float, away := false) -> Vector3:
	var way := Vector3(trees.x - pos.x, 0, trees.z - pos.z)
	if way.length() < 0.5 or hour < Snow.anchor_hour(a.clock.hours):
		return trees
	way = way.normalized().rotated(Vector3.UP, 0.35 if away else 0.0)
	var path: Array[Vector3] = [pos]
	for i in int(CropRaiders.cfg()["prints"]):
		if not FloatingItems.filled_at(a.world, path[-1] + way):
			break
		var q: Variant = Animals.land_spot(a, path[-1].x + way.x, path[-1].z + way.z, path[-1].y)
		if q == null:
			break
		path.append(q)
	if not away:
		path.reverse()
	for i in range(1, path.size()):
		Footprints.lay(a, sp, path[i - 1], path[i], hour)
	return trees


# --- what the player reads ----------------------------------------------------

## A bitten crop's line, or "".
static func crop_note(a: GameAuthority, e: Dictionary) -> String:
	var r: Dictionary = e.get("browsed", {})
	if r.is_empty() or a.clock.hours - float(r["h"]) > float(CropRaiders.cfg()["note_h"]):
		return ""
	return " A %s bit it back %s: it grows again. %s" % [_who(r), when_words(a.clock.hours - float(r["h"])), KEEP_OUT]


## A rooted up plot's line, or "".
static func turned_note(a: GameAuthority, b: Vector3i) -> String:
	var r := turned(a, b)
	if r.is_empty():
		return ""
	return "Turned earth: a %s rooted up the %s here %s. Till it and sow it again. %s" % [_who(r),
		str(GameData.plant(r["what"]).get("name", r["what"])).to_lower(), when_words(a.clock.hours - float(r["h"])), KEEP_OUT]


static func _who(r: Dictionary) -> String:
	return Animals.name_of({"species": r["by"]}).to_lower()


static func when_words(h: float) -> String:
	if h < 3.0:
		return "just now"
	if h < 24.0:
		return "in the night"
	return "a night or two ago" if h < 72.0 else "some nights ago"


## Is this a plot raiders have been at? For the first-time tip.
static func raided(a: GameAuthority, target: Dictionary) -> bool:
	match str(target.get("kind", "")):
		"entity":
			return crop_note(a, a.entities.get_entity(int(target.get("id", -1)))) != ""
		"voxel":
			return target.has("micro") and not turned(a, GameAuthority.block_of(target["micro"])).is_empty()
	return false
