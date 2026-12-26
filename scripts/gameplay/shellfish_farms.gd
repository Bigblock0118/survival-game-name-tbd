class_name ShellfishFarms
extends RefCounted
## Shellfish farming (asked for by Kyle, 2026-12-24: "maybe add the ability
## to farm some type of shellfish like muscle farms"; mussel poles and oyster
## beds chosen for him, question 93716):
##   - A mussel pole: right-click a stake onto the sand or gravel of the
##     shallow sea, near the shore. Wild mussel spat settles on it, and a
##     season of growing later it is clothed in mussels to pick with E; they
##     grow back. Pulling it up (hold the left mouse button) gives the stake
##     back with any mussels on it.
##   - An oyster bed: right-click oyster shells onto shallow gravel, sand or
##     rock (CULTCH_SHELLS of them). Young oysters settle on the old shells
##     and grow into a cluster to pick, slower than mussels.
## Both are plant stands (species mussel_pole and oyster_cultch, where
## "farmed": never generated), so growth, the seasons, picking, regrowth,
## views and saving are the plant framework's (PlantGrowth, Gathering).
## A registered system (Systems): its "place_on" hook takes the right-click,
## so the shared dispatchers need no line of their own.

const POLE := "mussel_pole"
const CULTCH := "oyster_cultch"
const CULTCH_SHELLS := 4
const MAX_OUT_M := 60.0   # metres out from the shore: the low-water shallows
## Water over the bed at high water (Basins.SEA_LEVEL, no tide), metres.
const POLE_DEEP := [0.3, 1.6]
const CULTCH_DEEP := [0.3, 3.1]


static func system_hooks() -> Dictionary:
	return {
		"types": {},
		"place_on": [wants, place],
		"rmb_hint": rmb_hint,
	}


static func _species_for(item: String) -> String:
	if item == "stake":
		return POLE
	if item == "oyster_shell":
		return CULTCH
	return ""


## The top cell of the sea bed aimed at (micro cell coordinates), or y -1:
## the cell whose top face is aimed at, or the bed under the water aimed at
## (aiming down through the sea hits its surface first).
static func _bed(a: GameAuthority, target: Dictionary) -> Vector3i:
	var none := Vector3i(-1, -1, -1)
	var kind := str(target.get("kind", ""))
	if not target.has("micro") or (kind != "voxel" and kind != "water"):
		return none
	var m: Vector3i = target["micro"]
	if kind == "voxel" and target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return none
	if not Sea.at(a.world, m.x >> 1, m.z >> 1):
		return none
	if kind == "water":
		var lowest := m.y - 16
		while m.y > lowest and m.y > 0 and a.world.get_micro(m.x, m.y, m.z) == VoxelDefs.WATER:
			m.y -= 1
		if a.world.get_micro(m.x, m.y, m.z) == VoxelDefs.WATER:
			return none
	return m


## True when `item` right-clicked at `target` is setting out a mussel pole
## or an oyster bed (it may still be refused, with the reason).
static func wants(a: GameAuthority, item: String, target: Dictionary) -> bool:
	return _species_for(item) != "" and _bed(a, target).y >= 0


## Why the bed whose top cell is m can't take the species, or "" when it can.
static func refusal(a: GameAuthority, species: String, m: Vector3i) -> String:
	var g := a.world.get_micro(m.x, m.y, m.z)
	var soft := g == VoxelDefs.SAND or g == VoxelDefs.LOOSE_SAND or g == VoxelDefs.GRAVEL
	var rock := VoxelDefs.harvest_class(g) == VoxelDefs.CLASS_STONE and g != VoxelDefs.GRAVEL
	var out_m := -Basins.sea_dist_at(m.x * 0.5 + 0.25, m.z * 0.5 + 0.25, a.world.world_seed)
	var deep := water_over(a.world, m)
	var dr: Array = POLE_DEEP if species == POLE else CULTCH_DEEP
	if out_m > MAX_OUT_M:
		return "Too far out: set it in the shallows near the shore."
	if deep < float(dr[0]):
		return "The water here leaves it dry too long: set it a little further out."
	if deep > float(dr[1]):
		return "Too deep here: set it where the low tide nearly bares the bed."
	if species == POLE and not soft:
		return "A stake can't be driven into this: find sand or gravel."
	if species == CULTCH and not (soft or rock):
		return "Lay the shells on firm gravel, sand or rock."
	if not a.entities.near(_top(m), 0.45, "plant").is_empty():
		return "Something already grows here."
	return ""


## Metres of water over the bed cell m, counted in 0.5 m cells (at high
## water, the cells the world holds; the tide is drawn, not stored).
static func water_over(w: VoxelWorld, m: Vector3i) -> float:
	var y := m.y + 1
	while y < m.y + 24 and w.get_micro(m.x, y, m.z) == VoxelDefs.WATER:
		y += 1
	return float(y - m.y - 1) * 0.5


## Where a stand set out on bed cell m stands: the middle of its block, on
## the cell's top.
static func _top(m: Vector3i) -> Vector3:
	return Vector3((m.x >> 1) + 0.5, (m.y + 1) * 0.5, (m.z >> 1) + 0.5)


## Right-click: drive the stake or lay the shells.
static func place(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "")
	var item: String = st["item"]
	var species := _species_for(item)
	var b := _bed(a, target)
	if species == "" or b.y < 0:
		return a._fail(pid, "")
	var top := _top(b)
	if not a._in_reach(pid, top):
		return a._fail(pid, "Too far away.")
	var why := refusal(a, species, b)
	if why != "":
		return a._fail(pid, why)
	var need := CULTCH_SHELLS if species == CULTCH else 1
	if a.count_item(pid, item) < need:
		return a._fail(pid, "An oyster bed takes %d oyster shells for the young oysters to settle on." % need)
	Inventory.take_item(inv, item, need)
	a.inventory_changed.emit(pid)
	var e := Gathering.make_plant(species, top)
	e["sown_h"] = a.clock.hours
	e["farmed"] = true
	var id := a.entities.add(e)
	if species == POLE:
		a.feedback.emit(pid, "You drive the stake into the sea bed. Young mussels will settle on it; give them a season to grow.")
	else:
		a.feedback.emit(pid, "You lay the old shells on the bed. Young oysters will settle on them; give them two seasons to grow.")
	return {"ok": true, "action": "farm_shellfish", "id": id, "species": species}


## The right-click line with a stake or oyster shells over the sea bed.
static func rmb_hint(c: HintCtx, t: Dictionary, _st: Dictionary, item: String, _name: String) -> Variant:
	var species := _species_for(item)
	if species == "":
		return null
	var b := _bed(c.authority, t)
	if b.y < 0:
		return null
	var why := refusal(c.authority, species, b)
	var text := "Drive in a mussel pole" if species == POLE else "Lay an oyster bed (%d shells)" % CULTCH_SHELLS
	if why != "":
		return ["RMB", why, false]
	return ["RMB", text, true]
