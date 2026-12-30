class_name Interactions
## What E on an entity or a block does (GameAuthority.request_interact
## forwards here; Q531, code health review, decided by Block 2026-12-18).
## Entities go by type first, then by what they carry (sap taps, bee
## trees, fungus, grubs); blocks open doors, sleep on bedding, read tilled
## soil, pull tall grass or gather leaf litter, else describe the block.


## How much a tap of E takes off a pile on the ground: one thing, or with
## Shift held (the target's "stack" key, set by the player) one inventory
## stack's worth of it (Block, question 1160, 2026-12-21).
static func take_count(e: Dictionary, target: Dictionary) -> int:
	if not bool(target.get("stack", false)):
		return 1
	return Inventory.stack_limit(str(GameAuthority.entity_stack(e)["item"]))


static func route(a: GameAuthority, pid: int, target: Dictionary) -> Dictionary:
	match target.get("kind", ""):
		"entity":
			var e := a.entities.get_entity(int(target["id"]))
			if e.is_empty():
				return a._fail(pid, "")
			var keep := Smithies.hands_off(a, pid, e)
			if not keep.is_empty():
				return keep
			if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
				return a._fail(pid, "Too far away.")
			match e["type"]:
				"item":
					return a._pickup(pid, int(target["id"]), e, take_count(e, target))   # one (Shift+E: a stack's worth); hold E takes the pile (TakeUp)
				"plant":
					if Reaping.sweeps_plant(a, pid, e):
						return Reaping.reap_plants(a, pid, int(target["id"]), e)   # a sickle on grain, reeds or rushes (Block, 2026-12-22)
					return Gathering.gather_plant(a, pid, int(target["id"]), e)
				"workpiece":
					if BuildSites.is_site(e) and not BuildSites.untouched(e):
						return BuildUndo.take_last(a, pid, int(target["id"]))   # the last part set comes out again
					return {"ok": true, "action": "workpiece", "id": int(target["id"])}
				"fire":
					var blo := Bloomery.interact(a, pid, int(target["id"]), e)
					if not blo.is_empty():
						return blo   # the bloom out of the bloomery, or how it stands (Block, 2026-12-27)
					var roa := OreRoasting.take_out(a, pid, int(target["id"]), e)
					if not roa.is_empty():
						return roa   # roasted ore raked out of the fire (question 98703)
					var kil := Kiln.take_out(a, pid, int(target["id"]), e)
					if not kil.is_empty():
						return kil   # pots and quicklime out of the kiln's chamber
					var ovn := Oven.take_out(a, pid, int(target["id"]), e)
					if not ovn.is_empty():
						return ovn   # bread out of the clay oven (question 2213)
					var cru := Smelting.interact(a, pid, int(target["id"]), e)
					if not cru.is_empty():
						return cru
					var sha := ShaftFurnace.interact(a, pid, int(target["id"]), e)
					if not sha.is_empty():
						return sha
					var fur := Furnace.interact(a, pid, int(target["id"]), e)
					if not fur.is_empty():
						return fur
					var seat := CampWelcome.sit(a, pid, e)
					if not seat.is_empty():
						return seat   # a place at a camp's fire (Block, 2026-12-29)
					return Fires.interact(a, pid, int(target["id"]), e)
				"woodpile":
					var clamp := Charcoal.interact(a, pid, int(target["id"]), e)
					if not clamp.is_empty():
						return clamp
					return Woodpiles.interact(a, pid, int(target["id"]), e)
				"vessel":
					var jar := SoakingJars.lift_lid(a, pid, int(target["id"]), e)
					if jar.is_empty():
						jar = SoakingJars.take_out(a, pid, int(target["id"]), e)
					if not jar.is_empty():
						return jar   # a soaking jar's lid lifted, or a tanned hide out of it
					var hide := Liming.take_out(a, pid, int(target["id"]), e)
					if not hide.is_empty():
						return hide   # a hide lifted out of the limewater
					return HotStones.interact(a, pid, int(target["id"]), e)
				"rack":
					return DryingRacks.interact(a, pid, int(target["id"]), e)
				"storage":
					var web := Looms.interact(a, int(target["id"]))
					if not web.is_empty():
						return web   # the cloth on a loom
					return Storage.open(a, pid, int(target["id"]), e)
				"mortar":
					return Mortars.interact(a, pid, int(target["id"]), e)
				"trap":
					return Traps.interact(a, pid, int(target["id"]), e)
				"animal":
					return Husbandry.interact(a, pid, int(target["id"]), e)
				"beehive":
					return Bees.interact(a, pid, int(target["id"]), e)
				Lights.PLACED:
					return Lights.take(a, pid, int(target["id"]), e)
				_:
					if Systems.owns(str(e["type"])):
						return Systems.interact(a, pid, int(target["id"]), e)   # a registered system (a sluice, a threshing floor, a compost bin, mills, shafts, machines...)
			if not BeeNests.log_nest(e).is_empty():
				return BeeNests.gather_log(a, pid, int(target["id"]), e)   # a felled bee tree's broken hollow
			var tapped := SapTaps.interact(a, pid, int(target["id"]), e)
			if not tapped.is_empty():
				return tapped
			if Bees.has_hive(e):
				return Bees.gather(a, pid, int(target["id"]), e)
			if Embers.fungus_left(e) > 0:
				return Embers.gather(a, pid, int(target["id"]), e)
			if WildFoods.grubs_left(e) > 0:
				return WildFoods.gather_grubs(a, pid, int(target["id"]), e)
			if Boughs.lops(e) and Boughs.can_lop(str(a.held_tool(pid)[0])):
				return Boughs.lop(a, pid, int(target["id"]), e)   # early building (Block, 2026-12-20)
			a.feedback.emit(pid, (TreeLogic.describe(e) + "  " + SapTaps.describe(a, e)).strip_edges())
			return {"ok": true, "action": "inspect"}
		"voxel":
			var mc: Vector3i = target["micro"]
			var b := a.block_of(mc)
			if Doors.is_openable(a.world.get_block(b.x, b.y, b.z)):
				return Doors.toggle(a, pid, b)
			if Shapes.is_bedding(a.world.get_block(b.x, b.y, b.z)):
				return PlayerSurvival.sleep_in_bed(a, pid, b)   # lie down on it (Kyle, 2026-12-20)
			if Farming.is_tilled(a.world.get_block(b.x, b.y, b.z)):
				if Weeds.shows(Weeds.at(a, b)) and a._in_reach(pid, a.micro_center(mc)):
					return Weeds.pull(a, pid, b, "")   # pull the weeds by hand (question 2211)
				a.feedback.emit(pid, "Tilled soil. %s" % Farming.reading(a, b))
				return {"ok": true, "action": "inspect"}
			var grass := TallGrass.at_block(a, b)
			var litter := LeafLitter.under_trees(a, b) and a._in_reach(pid, a.micro_center(mc))
			if grass >= 0.0 and a._in_reach(pid, a.micro_center(mc)) and (TallGrass.yield_at(grass) > 0 or not litter):
				if Reaping.reaps_with(str(a.held_tool(pid)[0])):
					return Reaping.reap_grass(a, pid, b)   # a sickle sweeps the stands beside it
				return TallGrass.gather(a, pid, b)
			if litter:
				return LeafLitter.gather(a, pid, b)
			var m := a.world.get_micro(mc.x, mc.y, mc.z)
			var left := 0
			for v in a.world.get_cells(b.x, b.y, b.z):
				if VoxelDefs.solid(v):
					left += 1
			var extra := ""
			if a.work.has(a.work_key("cell", mc)):
				extra += "  Cell %.0f%% worked." % (100.0 * float(a.work[a.work_key("cell", mc)]) / Mining.toughness(a, mc, m))
			extra += Mining.note(a, mc)
			if a.work.has(a.work_key("cut", b)):
				extra += "  Spade cut in progress."
			a.feedback.emit(pid, "%s. Block has %d/8 pieces.%s" % [VoxelDefs.material_name(m), left, extra])
			return {"ok": true, "action": "inspect"}
		"":
			var lid := JarLids.lift(a, pid)   # E aiming at nothing: lift the held jar's lid (question 611)
			if not lid.is_empty():
				return lid
	return a._fail(pid, "")
