class_name TidalWeirs
extends RefCounted
## Stone tidal weirs (asked for by Kyle, 2026-12-24: "fish traps";
## docs/design/tidal-weirs.md). Numbers in data/animals.json "tidal_weirs".
##
## A tidal weir is a low wall of dry stone (DryStone) built out on the sea
## flats while the tide is out, in arms that lead to a basket fish trap or
## net set at its mouth, as the old stone fish traps of the coasts were. At
## high water the sea covers the wall and fish feed over it; as the tide
## falls they follow the water out, the wall turns them, and they end in the
## basket. So the weir works only on the ebb (`ebbing`), only for a trap on
## the flats the tide covers (high water no deeper than `flats_m` over the
## bed), and only with dry stone standing in sea columns round it.
##
## Its arms are counted as a wattle weir's are (`Traps.arms_from`: groups of
## at least `per_arm` stone columns within `radius_m`, two arms meeting in a
## V): one arm multiplies the trap's catch by mult[0], a V by mult[1], and
## the sea fish in `catch` that a basket wouldn't take in open water are
## added (flounder, herring, young cod coming in over the flats).


static func cfg() -> Dictionary:
	return GameData.animals_cfg("tidal_weirs")


## Is a block state dry stone (fitted, moss-packed or clay-packed)?
static func is_stone(s: int) -> bool:
	return BlockRegistry.type_name(s).contains("dry_stone")


## Does the block hold dry stone, whole or in any of its cells?
static func _stone_in(w: VoxelWorld, x: int, y: int, z: int) -> bool:
	var s := w.get_block(x, y, z)
	if s != VoxelDefs.SUBDIV:
		return is_stone(s)
	for i in 8:
		if is_stone(w.get_micro(x * 2 + (i & 1), y * 2 + ((i >> 1) & 1), z * 2 + ((i >> 2) & 1))):
			return true
	return false


## Is `pos` on the tidal flats: sea water no deeper than flats_m at high water?
static func on_flats(a: GameAuthority, pos: Vector3) -> bool:
	if a.world == null or not Sea.at(a.world, floori(pos.x), floori(pos.z)):
		return false
	var top := a.world.water_surface(floori(pos.x), floori(pos.z))
	var bed := floori(pos.y)
	while bed > 0 and a.world.get_block(floori(pos.x), bed, floori(pos.z)) == VoxelDefs.WATER:
		bed -= 1
	return top >= 0 and float(top - bed) <= float(cfg().get("flats_m", 1.5))


## How many stone arms lead to the trap at pos (0, 1, or 2 for a V).
static func arms(a: GameAuthority, kind: String, pos: Vector3) -> int:
	var c := cfg()
	if not (c.get("traps", []) as Array).has(kind) or not on_flats(a, pos):
		return 0
	var r := float(c.get("radius_m", 6.0))
	var ri := int(ceil(r))
	var cx := floori(pos.x)
	var cy := floori(pos.y)
	var cz := floori(pos.z)
	var angs: Array[float] = []
	for x in range(cx - ri, cx + ri + 1):
		for z in range(cz - ri, cz + ri + 1):
			var off := Vector2(x + 0.5 - pos.x, z + 0.5 - pos.z)
			if off.length() > r or off.length() < 0.5 or not Sea.at(a.world, x, z):
				continue
			for y in range(cy - 1, cy + 2):
				if _stone_in(a.world, x, y, z):
					angs.append(rad_to_deg(atan2(off.y, off.x)))
					break
	return Traps.arms_from(angs, c)


## Is the tide falling at game hour h?
static func ebbing(h: float) -> bool:
	return Sea.tide_m(h) < Sea.tide_m(h - 0.25) - 0.0001


## The trap's catch chances in the hour at h with `n` weir arms.
static func catch_at(catch: Dictionary, n: int, h: float) -> Dictionary:
	if n <= 0 or not ebbing(h):
		return catch
	var c := cfg()
	var mults: Array = c.get("mult", [2.0, 4.0])
	var m := float(mults[mini(n, mults.size()) - 1])
	var out := catch.duplicate()
	var more: Dictionary = c.get("catch", {})
	for sp in more:
		out[sp] = maxf(float(out.get(sp, 0.0)), float(more[sp]))
	for sp in out:
		out[sp] = float(out[sp]) * m
	return out
