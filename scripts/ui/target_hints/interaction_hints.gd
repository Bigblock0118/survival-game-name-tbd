class_name InteractionHints
extends RefCounted
## Context for the live target box: Q drops stock loose, RMB uses the held
## item on the target, E interacts with what is there. No actions are changed.
## Kept separate from the per-system hints so their dispatch order stays intact.

const DROP_PORTIONS := {
	"stick": "stick",
	"billet": "piece of raw timber",
	"kindling": "piece of kindling",
	"birch_bark": "piece of birch bark",
	"nettle_stalks": "nettle stalk",
	"clay": "lump of clay",
	"storage_basket": "basket",
	"firewood": "piece of firewood",
}


static func with_context(c: HintCtx, box: Array, dir: Vector3) -> Array:
	var st: Variant = c.held()
	var off: Variant = Inventory.get_slot(c.authority.inventory(c.pid), Hands.OFFHAND)
	var hand_line := ""
	var sg := HandAssembly.asks(c.authority, c.pid) if st != null else {}
	if not sg.is_empty():   # the job in the hands waits at an optional step (Block, 2026-12-28)
		if box[0] == "":
			box = ["In your hands", "", []]
		var why := HandAssembly.ask_refusal(c.authority, c.pid, sg)
		box[2].push_front(CraftKeys.row("Hold R", "Leave it out", true))
		if why != "" or c.target.get("kind", "") != "entity":
			box[2].push_front(CraftKeys.row("RMB", Workpieces.stage_words(sg) if why == "" else why, why == ""))
		return box
	if st == null and HandAssembly.is_piece(off):
		hand_line = "Take the unfinished piece apart"
	elif st != null and off != null:
		if st["item"] == "arrowhead" and off["item"] == "withies":
			hand_line = "Start an arrow (F for a dart)"
		elif st["item"] == "withies" and off["item"] == "arrowhead":
			hand_line = "Start a dart (F for an arrow)"
		elif HandAssembly.is_piece(st) or HandAssembly.is_piece(off):
			var rid := HandAssembly.match_recipe(c.authority, c.pid)
			if rid in ["arrow", "dart"]:
				hand_line = "Continue the " + rid
	if hand_line == "" and box[0] != "" and ProgressHints.on():
		hand_line = JoinPartner.cue(c.authority, c.pid)
	if hand_line != "":
		if box[0] == "":
			box = ["In your hands", "", []]
		box[2].push_front(CraftKeys.row("Hold R", hand_line, true))
	if box[0] == "":
		return box
	if st == null or c.target.has("spot") or c.target.has("clay"):   # a piece worked by hand moves keeps a short box (HandMoveHints)
		return box
	var item := str(st["item"])
	var craftable := not GameData.recipes_for_input(item).is_empty()
	var storage := Storage.is_placeable(item)
	var fuel := Fires.is_tinder(item) or Fires.piece_kind(item) != ""
	var acts: Array = box[2]
	if not (craftable or storage or fuel or ItemDefs.placeable(item)):
		return box
	var t := c.target
	var on_ground: bool = t.get("kind", "") == "voxel" or t.get("ground_item", false)
	# For workpiece actions, show the actual authority refusal before the click.
	if craftable:
		for act in acts:
			if act[0] != "RMB" or not act[2]:
				continue
			var line := str(act[1])
			if line.begins_with("Lay the ") and (line.contains(" to craft with it") or line.contains(" to re-edge it")):
				var why := Workpieces.lay_refusal(c.authority, c.pid, st, Workpieces.surface_at(c.authority, t))
				if why != "":
					act[1] = why
					act[2] = false
			elif line.contains("Shift+right-click lays it down to craft with"):
				var why := Workpieces.lay_refusal(c.authority, c.pid, st, Workpieces.surface_at(c.authority, t))
				act[1] = "Place the %s" % ItemDefs.item_name(item).to_lower()
				acts.append(["Shift+RMB", "Lay one as a workpiece" if why == "" else why, why == ""])
				break
		_add_lay(c, st, acts)
	# Q on a piece of equipment drops loose IN FRONT of you, never into it.
	# Show only for ground/pile and equipment relevant to this distinction.
	if not on_ground and not c.entity_type(t) in ["workpiece", "storage", "fire", "woodpile"]:
		return box
	var at := Player.set_down_at(t, c.pos, dir)
	var why := GroundSpots.refusal(c.authority, c.pid, st, at)
	var portion: String = DROP_PORTIONS.get(item, "")
	var label := "Set down one %s loose" % portion if portion != "" else "Set down one loose"
	if not on_ground:
		label += " in front of you"
	if portion == "":
		if storage:
			label += " (not openable storage)"
		elif craftable:
			label += " (not a workpiece)"
	acts.append(["Q", label if why == "" else why, why == ""])
	return box


## Shift+right click lays the stock in hand down to craft with, where a plain
## one does something else with it (a beam or slab is built, a spear thrown).
static func _add_lay(c: HintCtx, st: Dictionary, acts: Array) -> void:
	if c.target.get("kind", "") != "voxel" or not Workpieces.lays(st, {"kind": "voxel", "lay": true}):
		return
	for act in acts:
		if act[0] == "Shift+RMB" or (act[0] == "RMB" and str(act[1]).begins_with("Lay the ")):
			return
	if Workpieces.lay_refusal(c.authority, c.pid, st, Workpieces.surface_at(c.authority, c.target)) == "":
		acts.append(["Shift+RMB", "Lay one as a workpiece", true])
