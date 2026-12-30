class_name PlaceUses
## Where a right-click with a held item goes (GameAuthority.request_place
## forwards here; Q531, code health review, decided by Block 2026-12-18).
## The uses are rows in RmbTable, each made in its own system's file; the first
## that wants the item and target handles it. The rows kept here are the plain
## ones no system owns: a block or a cell set down.


static func route(a: GameAuthority, pid: int, addr: String, st: Dictionary, target: Dictionary) -> Dictionary:
	var c := RmbClick.make(a, pid, addr, st, st["item"], target)
	return RmbTable.pick(c).use.call(c)


## True when a block or cell dropped into water would sink there.
static func _into_water(c: RmbClick) -> bool:
	return c.kind == "water" and (ItemDefs.places_block(c.item) >= 0 or ItemDefs.places_cell(c.item) >= 0)


static func rmb_no_face() -> RmbRow:
	return RmbRow.make("place.no_face",
		func(c: RmbClick) -> bool: return c.kind != "voxel" and not PlaceUses._into_water(c),
		func(c: RmbClick) -> Dictionary: return c.a._fail(c.pid, "Aim at the ground or a block face."))


static func rmb_block() -> RmbRow:
	return RmbRow.make("place.block",
		func(c: RmbClick) -> bool: return ItemDefs.places_block(c.item) >= 0,
		func(c: RmbClick) -> Dictionary: return Digging.place_block(c.a, c.pid, c.addr, c.item, c.target))


static func rmb_cell() -> RmbRow:
	return RmbRow.make("place.cell",
		func(c: RmbClick) -> bool: return ItemDefs.places_cell(c.item) >= 0,
		func(c: RmbClick) -> Dictionary: return Digging.place_cell(c.a, c.pid, c.addr, c.item, c.target))


static func rmb_nothing() -> RmbRow:
	return RmbRow.make("place.nothing",
		func(_c: RmbClick) -> bool: return true,
		func(c: RmbClick) -> Dictionary: return c.a._fail(c.pid, "%s can't be placed." % ItemDefs.item_name(c.item)))
