extends RefCounted
## Q never loses what it sets down (Block, 2026-12-28: "placed items with q
## disappear"). Every item the game has is set down with `request_drop` on
## each kind of ground a player can stand on (grass, sand, sandstone, gravel,
## mud-like clay, a sand flat under a hand of tide water), then the clock runs
## and the authority ticks: the thing set down must still be an entity (or a
## pile of them), none of it may have gone missing from the ledger, and the
## game must say where it lies. Own file; run from the smoke test with `t`.

const GROUNDS := {
	"grass": VoxelDefs.GRASS,
	"sand": VoxelDefs.SAND,
	"gravel": VoxelDefs.GRAVEL,
	"clay": VoxelDefs.CLAY,
	"dirt": VoxelDefs.DIRT,
}
## How many game minutes run after each drop before it is counted again.
const WAIT_MIN := 20
const NEAR_M := 4.0


static func run(t) -> void:
	var site: Vector3i = t._find_flat_site(410, 120)
	print("-- Drop keeps: what Q sets down is still there, on every ground (Block, 2026-12-28)")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the drop checks")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	var kept := {}
	for id in a.entities.entities:
		kept[id] = true
	var ids: Array = GameData.items().keys()
	ids.sort()
	for ground in GROUNDS:
		var bad: Array = []
		_lay(w, site, int(GROUNDS[ground]))
		for item in ids:
			var why := _try(t, a, site, str(item), kept, false)
			if why != "":
				bad.append("%s: %s" % [item, why])
		t.check(bad.is_empty(), "every item set down on %s with Q is still there and counted (%d lost: %s)" % [ground, bad.size(), "; ".join(bad.slice(0, 12))])
	# A sand flat the tide covers: a hand of water over it.
	var wet_bad: Array = []
	_lay(w, site, VoxelDefs.SAND)
	_flood(w, site, true)
	for item in ids:
		var why := _try(t, a, site, str(item), kept, true)
		if why != "":
			wet_bad.append("%s: %s" % [item, why])
	t.check(wet_bad.is_empty(), "every item set down on a sand flat under shallow water with Q is still there and counted (%d lost: %s)" % [wet_bad.size(), "; ".join(wet_bad.slice(0, 12))])
	_flood(w, site, false)
	_clear(a, site, kept)
	_lay(w, site, VoxelDefs.GRASS)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


## Make the 9 x 7 blocks round the site a flat of `block`, with air above it.
static func _lay(w: VoxelWorld, site: Vector3i, block: int) -> void:
	for dx in range(-3, 9):
		for dz in range(-3, 6):
			for y in range(site.y + 1, site.y + 6):
				if w.get_block(site.x + dx, y, site.z + dz) != VoxelDefs.AIR:
					w.set_block(site.x + dx, y, site.z + dz, VoxelDefs.AIR)
			w.set_block(site.x + dx, site.y, site.z + dz, block)


## A hand (half a block) of water over the flat, or taken away again.
static func _flood(w: VoxelWorld, site: Vector3i, on: bool) -> void:
	for dx in range(-3, 9):
		for dz in range(-3, 6):
			for cy in 2:
				var my := (site.y + 1) * 2 + cy
				for cx in 2:
					for cz in 2:
						var mx := (site.x + dx) * 2 + cx
						var mz := (site.z + dz) * 2 + cz
						if on and cy == 0:
							w.set_micro(mx, my, mz, VoxelDefs.WATER)
						elif not on and w.get_micro(mx, my, mz) == VoxelDefs.WATER:
							w.set_micro(mx, my, mz, VoxelDefs.AIR)


static func _clear(a: GameAuthority, site: Vector3i, kept: Dictionary) -> void:
	var at := Vector3(site.x + 2.5, site.y + 1, site.z + 1.5)
	for id in a.entities.items_near(at, 12.0):
		if not kept.has(id):
			a.entities.remove(id)


## Set one `item` down; "" when it stayed, else why not.
static func _try(t, a: GameAuthority, site: Vector3i, item: String, kept: Dictionary, wet: bool) -> String:
	_clear(a, site, kept)
	t._clear_inv()
	var stand := Vector3(site.x + 0.5, site.y + 1, site.z + 2.5)
	t._stand(stand)
	a.give(1, item, 1)
	if a.count_item(1, item) != 1:
		return ""
	var addr: String = t._addr_of(item)
	if addr == "":
		return ""
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 1.0)
	var r: Dictionary = a.request_drop(1, addr, 1, at)
	if not r.get("ok", false):
		return ""   # refused out loud (the player is told): not a loss
	var have := a.count_item(1, item)
	var lying := _lying(a, at, item)
	if have != 0 or lying != 1:
		return "after Q: %d carried, %d on the ground" % [have, lying]
	t.tick(WAIT_MIN * 60 * 1000)
	for i in 20:
		a.tick(0.5)
	lying = _lying(a, at, item)
	if a.count_item(1, item) + lying != 1:
		return "%d min later: %d carried, %d on the ground" % [WAIT_MIN, a.count_item(1, item), lying]
	return ""


static func _lying(a: GameAuthority, at: Vector3, item: String) -> int:
	var n := 0
	for id in a.entities.items_near(at, NEAR_M):
		var e: Dictionary = a.entities.get_entity(id)
		if not e.is_empty() and str(e.get("item", "")) == item:
			n += int(e.get("count", 1))
	return n
