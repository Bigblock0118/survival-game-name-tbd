class_name VoxelHints
extends RefCounted
## Target box lines for the ground, beds and tilled soil, and the right-click lines for
## dry stone and quenching hot rock.


static func fill(c: HintCtx, b: HintBox) -> void:
	var t := c.target
	var tool := c.tool
	var m: int = t["material"]
	var mc: Vector3i = t["micro"]
	var bm := c.world.get_block(mc.x >> 1, mc.y >> 1, mc.z >> 1)
	b.title = VoxelDefs.material_name(m)
	var run := BuildHints.run_line(c.authority, bm, Vector3i(mc.x >> 1, mc.y >> 1, mc.z >> 1))
	if run != "":
		b.info = run   # a beam or rafter: its span and how close to its limit it is
	var falls := BuildHints.fall_line(c.authority, bm, Vector3i(mc.x >> 1, mc.y >> 1, mc.z >> 1))
	if falls != "":
		b.info = falls if b.info == "" else b.info + "\n" + falls   # what taking it down would bring down too
	if Shapes.is_bedding(bm):
		# E lies down on it and sleeps (Kyle, 2026-12-20).
		b.title = VoxelDefs.material_name(bm)
		var tired := float(c.authority.vitals(c.pid)["awake"]) >= float(Survival.cfg("fatigue")["min_to_sleep"])
		var rest := float(GameData.item(VoxelDefs.drops(bm)).get("bed_rest", 1.0))
		var faster := "" if rest <= 1.0 else " (clears exhaustion %d%% faster)" % roundi((rest - 1.0) * 100.0)
		var theirs := CampWelcome.bed_owner(c.authority, Vector3(mc.x >> 1, mc.y >> 1, mc.z >> 1) + Vector3(0.5, 0.5, 0.5))
		if not theirs.is_empty():
			var no := CampWelcome.bed_refusal(theirs, c.pid)   # a camp's own bed (CampWelcome)
			b.info = "%s keeps watch while you sleep" % str(theirs["name"]) if no == "" else no
			if no != "":
				return
		b.acts.append(["E", "Lie down and sleep" + faster if tired else "Sleep: you're not exhausted enough yet", tired])
		# Hold E makes camp here (HomeCamp; Block, 2026-12-20).
		var camp_hint := HomeCamp.hint(c.world, c.entities, Vector3i(mc.x >> 1, mc.y >> 1, mc.z >> 1),
			c.authority.players.get(c.pid, {}).get("camp"))
		b.acts.append(["Hold E", camp_hint[0], camp_hint[1]])
	if Farming.is_tilled(bm):
		var pb := Vector3i(mc.x >> 1, mc.y >> 1, mc.z >> 1)
		b.info = Farming.reading(c.authority, pb)
		var weed := Weeds.at(c.authority, pb)
		if Weeds.shows(weed):
			b.acts.append(["E", "Pull the weeds by hand (%d%%)" % roundi(weed * 100.0), true])
	else:
		var turned := CropDamage.turned_note(c.authority, Vector3i(mc.x >> 1, mc.y >> 1, mc.z >> 1))
		if turned != "":
			b.info = turned   # a plot boar rooted up (CropRaiders)
	var grass_g := TallGrass.at_block(c.authority, Vector3i(mc.x >> 1, mc.y >> 1, mc.z >> 1))
	if grass_g >= 0.0:
		b.title = "Tall grass on %s" % ground_name(c.world, mc, m).to_lower()
		var cutting := TallGrass.cuts_with(c.tool)
		var n_grass := TallGrass.yield_at(grass_g, cutting)
		if n_grass > 0 and Reaping.reaps_with(c.tool):
			b.acts.append(["E", "Reap the grass with the sickle, and the stands beside it (%d cut grass a stand)" % n_grass, true])
		elif n_grass > 0 and cutting:
			b.acts.append(["E", "Cut the grass at the base (%d cut grass)" % n_grass, true])
		elif n_grass > 0:
			b.acts.append(["E", "Pull the grass by hand (%d cut grass)" % n_grass, true])
		else:
			b.acts.append(["E", "Pull the grass: still growing back (%d%%)" % roundi(grass_g * 100.0), false])
	elif TallGrass.buried(c.authority, Vector3i(mc.x >> 1, mc.y >> 1, mc.z >> 1)):
		b.info = "The tall grass here is buried under the snow"
	if Salt.is_crust(m):
		var key := Salt.scrape_key(c.world, mc)
		if key != "":
			var wait := Salt.scrape_wait(c.authority, key)
			var ready := wait <= 0.0 and Salt.can_scrape(tool)
			var msg := "Scrape one portion of salt" if ready else ("Crust replenishes in %d game hours" % ceili(wait) if wait > 0.0 else "Scraping salt needs a sharp flake or knife")
			b.acts.append(["Hold LMB", msg, ready])
		elif Salt.can_scrape(tool):
			b.acts.append(["Hold LMB", "No salt spring feeding this crust", false])
	var stone = Inventory.held(c.authority.inventory(c.pid))
	if StoneStriking.kind(stone) == "hard" and StoneStriking.is_rock(c.world, mc):
		var n := StoneStriking.blows(c.authority, c.pid, stone)
		b.acts.append(["Hold LMB", "Strike to shape a hammerstone" + ("" if n == 0 else " (%d of %d)" % [n, StoneStriking.blows_needed()]), true])
	elif Salt.is_crust(m) and Salt.can_scrape(tool):
		pass   # scraping, not digging, with a flake or knife
	elif ToolDefs.can_cut(tool, bm):
		var n := ToolDefs.cut_swings(tool, bm)
		var secs: float = n * ToolDefs.swing_time(tool, bm, true, c.tool_q)
		b.title = VoxelDefs.material_name(bm)
		b.acts.append(["Hold LMB", "Cut out an intact block: %d swings (~%.0f s)" % [n, secs], true])
	elif VoxelDefs.harvest_class(m) == VoxelDefs.CLASS_UNBREAKABLE:
		b.info = "Unbreakable"
	elif not Tamping.tamper(c.authority, c.pid).is_empty() and Tamping.tamps(m):
		b.acts.append(Tamping.hint(c.authority, c.pid, m))
		b.acts.append(["Hold E", "Scoop it up by hand: %s" % step_text(c, ToolDefs.HAND, m), true])
	else:
		var action := ToolDefs.action_for(m)
		if action == "scoop":
			if not (ToolDefs.profile_for(tool, m).is_empty() or tool == ToolDefs.HAND):
				b.acts.append(["Hold LMB", "Scoop it up: %s" % step_text(c, tool, m), true])
			b.acts.append(["Hold E", "Scoop it up by hand: %s" % step_text(c, ToolDefs.HAND, m), true])
		else:
			var verb := "Loosen" if action == "loosen" else "Break"
			if ToolDefs.hits_per_cell(tool, m) == 0:
				var need := "a digging tool" if action != "break" else ("a bronze pick" if IronGate.is_ore(m) else "a hammerstone")
				b.acts.append(["Hold LMB", "%s it: needs %s (you hold %s)" % [verb, need, ToolDefs.label(tool).to_lower()], false])
			elif action == "break" and IronGate.ore_refusal(c.authority, c.pid, tool, m) != "":
				b.acts.append(["Hold LMB", "Break it: needs a bronze pick", false])
			else:
				var into := VoxelDefs.material_name(VoxelDefs.breaks_to(m)).to_lower()
				b.acts.append(["Hold LMB", "%s into %s: %s" % [verb, into, step_text(c, tool, m)], true])
	var prints := Footprints.reading(c.authority, Vector3i(mc.x >> 1, mc.y >> 1, mc.z >> 1), c.pid)
	if prints != "":
		b.info = prints if b.info == "" else b.info + "\n" + prints
	var rmb2 := RmbHints.action(c, t)
	if not rmb2.is_empty():
		b.acts.append(rmb2)


static func step_text(c: HintCtx, tool: String, m: int) -> String:
	var hits := ToolDefs.hits_per_cell(tool, m)
	var per_cell: float = hits * ToolDefs.swing_time(tool, m, false, c.tool_q if tool != ToolDefs.HAND else -1.0)
	return "%d swing%s per piece (%.1f s)" % [hits, "" if hits == 1 else "s", per_cell]


## Right-click a stone at the ground: fit it as dry stone or tip it loose.
static func rmb_dry_stone(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if DryStone.fits(item) and t.get("kind", "") == "voxel" and not Input.is_key_pressed(KEY_SHIFT) and not (c.marker and TrailMarkers.is_stone(item)):
		var mortar := DryStone.mortar_of(item)
		if mortar != "":
			if not c.fitted:
				return null   # laid flat as a hearth: the shape's own hint
			return ["RMB", "Lay the %s in %s (C: lay it flat instead)" % [name, ItemDefs.item_name(mortar).to_lower()],
				Inventory.count_item(c.authority.inventory(c.pid), mortar) > 0]
		return ["RMB", ("Fit the %s as dry stone (C: stack a trail cairn instead)" if c.fitted else "Tip the %s loose (C: fit it as dry stone)") % name, true]
	return null


## Right-click hot rock with water: it cracks.
static func rmb_quench(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if Mining.wants_quench(c.authority, Inventory.get_slot(c.authority.inventory(c.pid), Inventory.selected_addr(c.authority.inventory(c.pid))), t):
		return ["RMB", "Throw water on the hot rock to crack it", true]
	return null


## The name of the ground under tall grass at cell mc: the block's own
## state, a half-height block's full block (grass_half reads as grass), or,
## for a block worked into cells, the cell aimed at (cell_m). Never "?"
## (the Stone Age playtest, 2026-12-24: "Tall grass on ?" in tree shade and
## by a clay bank, where the block read as subdivided).
static func ground_name(world: VoxelWorld, mc: Vector3i, cell_m: int) -> String:
	var g := world.ground_block(mc.x >> 1, mc.y >> 1, mc.z >> 1)
	if g >= 0 and g < VoxelDefs.state_count() and g != VoxelDefs.SUBDIV:
		return VoxelDefs.material_name(g)
	if cell_m >= 0 and cell_m < VoxelDefs.state_count() and cell_m != VoxelDefs.SUBDIV:
		return VoxelDefs.material_name(cell_m)
	return "Ground"
