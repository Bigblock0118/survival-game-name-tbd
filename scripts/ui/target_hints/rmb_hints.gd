class_name RmbHints
extends RefCounted
## What right-click would do here with the held item, as an action
## ["RMB", text, possible] ([] = nothing to say). The first helper that
## answers wins, so the order below is the order the checks have always had
## (more specific things first). Each check lives in its system's helper as
## `rmb...(c, t, st, item, name) -> Variant`: null means "not mine, ask the
## next one", an Array (even an empty one) is the answer.


static func action(c: HintCtx, t: Dictionary) -> Array:
	var lifted := StorageHints.rmb_lifted(c, t)   # a basket or box in both hands (Lifting)
	if not lifted.is_empty():
		return lifted
	if Guard.wants(c.authority, c.pid, t, false):
		return ["RMB", "Hold to raise your shield", true]
	var st = c.held()
	var snow := StorageHints.rmb_snow(c, t, st)   # bare hands or a spade, while snow lies (ColdStores)
	if not snow.is_empty():
		return snow
	if st == null:
		var left := SeedCast.seed_for(c.authority, c.pid, t)   # the last of the seed, for the plot it was taken for
		return Farming.hint(c.authority, left, t) if left != "" else FireHints.rmb_empty(c, t)
	return CKeyHints.add_to(_action(c, t, st), str(st["item"]), c.c_settings)   # ends with what C is set to (question 2104)


static func _action(c: HintCtx, t: Dictionary, st: Dictionary) -> Array:
	var item: String = st["item"]
	var name := ItemDefs.item_name(item).to_lower()
	if not c.ghost.is_empty() and t.get("micro") == c.target.get("micro") and t.get("id") == c.target.get("id"):
		return ["RMB", str(c.ghost["text"]), bool(c.ghost["ok"])]   # a building piece: where it goes, or why it can't (PlaceGhost)
	var said := RowHints.rmb(c, t, st)   # uses no system's helper words (RmbTable)
	if not said.is_empty():
		return said
	var liq := LiquidHints.rmb(c, t, st)
	if not liq.is_empty():
		return liq
	var r: Variant = LightHints.rmb(c, t, st, item, name)
	if r != null:
		return r
	if Farming.wants(c.authority, item, t):
		return Farming.hint(c.authority, item, t)
	if WallFinishes.wants(c.authority, item, t):
		return WallFinishes.hint(c.authority, item, t)
	r = VoxelHints.rmb_dry_stone(c, t, st, item, name)
	if r != null:
		return r
	r = FireHints.rmb(c, t, st, item, name)
	if r != null:
		return r
	r = WoodpileHints.rmb_mound(c, t, st, item, name)
	if r != null:
		return r
	r = Systems.rmb_hint(c, t, st, item, name)   # registered systems, in their order (panning and the sluice, the threshing floor, mills, shafts and machines, the press...)
	if r != null:
		return r
	r = VoxelHints.rmb_quench(c, t, st, item, name)
	if r != null:
		return r
	r = WoodpileHints.rmb_pile(c, t, st, item, name)
	if r != null:
		return r
	r = RackHints.rmb_hang(c, t, st, item, name)
	if r != null:
		return r
	r = MortarHints.rmb_load(c, t, st, item, name)
	if r != null:
		return r
	r = RackHints.rmb_cord(c, t, st, item, name)
	if r != null:
		return r
	r = BoatHints.rmb(c, t, st, item, name)   # a raft lashed, a hide boat greased (Kyle, 2026-12-24)
	if r != null:
		return r
	r = StorageHints.rmb_pit(c, t, st, item, name)
	if r != null:
		return r
	r = MortarHints.rmb_set_down(c, t, st, item, name)
	if r != null:
		return r
	r = Systems.rmb_set_down_hint(c, t, st, item, name)   # registered systems setting their own things down (a crushing stone, a threshing floor)
	if r != null:
		return r
	r = RackHints.rmb_set_down(c, t, st, item, name)
	if r != null:
		return r
	r = StorageHints.rmb_brine(c, t, st, item, name)
	if r != null:
		return r
	r = StorageHints.rmb_put(c, t, st, item, name)
	if r != null:
		return r
	r = StorageHints.rmb_set_down(c, t, st, item, name)
	if r != null:
		return r
	r = VesselHints.rmb_tub(c, t, st, item, name)
	if r != null:
		return r
	r = VesselHints.rmb_container(c, t, st, item, name)
	if r != null:
		return r
	r = WoodpileHints.rmb_start(c, t, st, item, name)
	if r != null:
		return r
	r = FireHints.rmb_tinder(c, t, st, item, name)
	if r != null:
		return r
	r = ItemHints.rmb_eat(c, t, st, item, name)
	if r != null:
		return r
	r = WorkpieceHints.rmb(c, t, st, item, name)
	if r != null:
		return r
	r = ItemHints.rmb_throw(c, t, st, item, name)   # a spear or harpoon is thrown, never placed
	if r != null:
		return r
	r = ItemHints.rmb_place(c, t, st, item, name)
	if r != null:
		return r
	return []
