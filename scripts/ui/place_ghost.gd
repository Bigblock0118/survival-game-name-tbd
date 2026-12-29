class_name PlaceGhost
extends RefCounted
## The see-through copy of a building piece where a right-click would put it,
## green when it can go there and red when it can't, with the reason (the
## building review, Block chose option C on question 2100, 2026-12-22).
## Wall pieces, doors, shutters, posts, beds and the other placed shapes
## (Shapes.plan), roof coverings (Roofs.plan_lay) and a hewn beam laid
## level in one click (Beams.plan_level); rafters have their own two-click
## run preview (Beams.plan_to). Read only: the player draws
## `boxes` and the right-click line shows `text` (ItemHints.rmb_place).
## `boxes` is one box round the whole space the piece takes, not one per
## post, rail or panel in it (docs/design/aim-outlines.md).
## `solids` are the piece's own boxes, one per panel, step or post, drawn as a
## tinted see-through copy inside that outline (Block, 2026-12-28: a wireframe
## cube doesn't show a door's side, a stair's direction or a roof's slope).

const OK_COLOR := Color(0.4, 1.0, 0.45, 1.0)
const NO_COLOR := Color(1.0, 0.3, 0.25, 1.0)

const RUNS := {"north": "east to west", "south": "east to west", "east": "north to south", "west": "north to south"}


## {} when the held stack `st` at `target` isn't placed as a building piece;
## else {kind ("shape" or "roof"), ok, why, boxes: [AABB], text, sig}.
## `target` is the place target the player would send (with inset and
## roof_pitch).
static func plan(a: GameAuthority, pid: int, st: Variant, target: Dictionary) -> Dictionary:
	if st == null or target.is_empty() or bool(target.get("lay", false)):
		return {}
	var item := str((st as Dictionary)["item"])
	if BuildSites.starts(a, pid, item, target):
		return _site(a, pid, target)
	if Beams.is_run_item(item):
		if str(target.get("beam_pitch", "x")) != "" or not Beams.can_level(item) or str(target.get("kind", "")) != "voxel":
			return {}   # a rafter: the two-click run preview (player)
		return _level_beam(a, pid, item, target)
	if Roofs.wants(a, pid, item, target):
		return _roof(a, pid, item, target)
	if not Shapes.is_shape_item(item):
		return _earth(a, item, target)
	var kind := str(target.get("kind", ""))
	if kind != "voxel" and kind != "water":
		return {}
	if kind == "water" and str(GameData.item(item).get("drive_in", "")) == "":
		return {}
	var p := Shapes.plan(a, pid, item, target)
	if p["ok"] and TallGrass.placing_blocked(a, item, target):
		p["ok"] = false
		p["why"] = "Tall grass grows here: pull or cut it first."
	var boxes: Array = []
	for pt in p["parts"]:
		var pb: Vector3i = pt[0]
		for sb in a.world.piece_boxes(pb.x, pb.y, pb.z, int(pt[1])):
			boxes.append(AABB(Vector3(pb) + sb.position, sb.size))
	var solids := boxes
	boxes = merged(boxes)
	var text := str(p["why"])
	if p["ok"]:
		text = "Place the %s%s" % [ItemDefs.item_name(item).to_lower(), _shape_detail(int(p["state"]))]
		if str(p.get("continues", "")) in ["below", "line"]:
			text += ", in line with the wall"   # it copies the wall it continues (Block, question 2101)
		var tip := str(GameData.item(item).get("place_hint", ""))
		if tip != "":
			text += " (%s)" % tip   # what a building block is for (round 3 of simpler building)
	return _done("shape", p, boxes, text, solids)


## A sod or dirt block aimed at an empty cell over open air: the one case where
## laying earth can be refused (it reaches two blocks from a block that stands,
## question 105602), so it shows its cell green or red like a building piece.
## Earth set on ground, a wall or a block, or into water, shows nothing, as before.
static func _earth(a: GameAuthority, item: String, target: Dictionary) -> Dictionary:
	var placed := ItemDefs.places_block(item)
	if placed < 0 or Shapes.hang_reach(placed) <= 0 or str(target.get("kind", "")) != "voxel":
		return {}
	var w := a.world
	var b := GameAuthority.block_of(target["micro"] + target["normal"])
	if not w.in_bounds_block(b.x, b.y, b.z) or w.get_block(b.x, b.y, b.z) != VoxelDefs.AIR \
			or w.get_block(b.x, b.y - 1, b.z) != VoxelDefs.AIR or HalfSteps.sets_in(w, target):
		return {}
	var ok := Shapes.supported(w, b, placed)
	var why := "" if ok else Shapes.unsupported_why(w, b, placed, item)
	var box := AABB(Vector3(b), Vector3.ONE)
	var name := ItemDefs.item_name(item).to_lower()
	var p := {"ok": ok, "why": why, "block": b, "state": placed}
	return _done("block", p, [box], "Lay the %s here" % name if ok else why, [box])


## A big thing the player chose, where it would be started (BuildSites; drawn by BuildPreview).
static func _site(a: GameAuthority, pid: int, target: Dictionary) -> Dictionary:
	var p := BuildSites.spot(a, pid, BuildSites.plan_of(a, pid), target)
	p["block"] = p["pos"]
	p["state"] = p["yaw"]
	var text := "Start the %s here (Shift+right click: lay it down for something else)" % BuildSites.thing(str(p["recipe"])) if p["ok"] else str(p["why"])
	var out := _done("site", p, [], text)
	out.merge({"recipe": p["recipe"], "layout": p["layout"], "pos": p["pos"], "yaw": p["yaw"]})
	return out


static func _roof(a: GameAuthority, pid: int, item: String, target: Dictionary) -> Dictionary:
	var p := Roofs.plan_lay(a, pid, item, target)
	var boxes: Array = []
	var solids: Array = []
	var at: Vector3i = p.get("block", Vector3i.ZERO)
	var s := int(p.get("state", -1))
	if s >= 0 and not bool(p.get("layer", false)):
		# A slope's boxes are thin steps, hard to see as lines: outline the
		# space the piece takes instead, and show the steps as the copy.
		var parts: Array = []
		for sb in VoxelDefs.shape_boxes(s):
			parts.append(AABB(Vector3(at) + sb.position, sb.size))
		solids = parts
		boxes = merged(parts)
	elif p.has("block"):
		boxes.append(AABB(Vector3(at), Vector3.ONE))
	var nm := ItemDefs.item_name(item).to_lower()
	var text := str(p["why"])
	if p["ok"]:
		if bool(p.get("layer", false)):
			text = "Lay another layer of %s on this roof" % nm
		elif BlockRegistry.type_name(s).ends_with("_cap"):
			text = "Lay %s over the beam as a ridge cap" % nm
		elif BlockRegistry.property(s, "corner") in ["outer", "inner"]:
			text = "Lay %s as a %s" % [nm, "hip corner" if BlockRegistry.property(s, "corner") == "outer" else "valley corner"]
		elif bool(p.get("direct", false)) or bool(p.get("up", false)):
			text = "Lay %s %s, %s, rising %s" % [nm, "on the wall" if bool(p.get("direct", false)) else "as the next piece up the slope",
				BlockRegistry.property(s, "pitch").replace("_", ":"), BlockRegistry.property(s, "facing")]
		else:
			text = "Lay %s here" % nm
	return _done("roof", p, boxes, text, solids)


## One click with a hewn beam: the level beam it would lay (Block, question 2107).
static func _level_beam(a: GameAuthority, pid: int, item: String, target: Dictionary) -> Dictionary:
	var p := Beams.plan_level(a, pid, item, target)
	var boxes: Array = []
	var blocks: Array = p["blocks"]
	var states: Array = p["states"]
	for i in blocks.size():
		for sb in VoxelDefs.shape_boxes(int(states[i])):
			boxes.append(AABB(Vector3(blocks[i] as Vector3i) + sb.position, sb.size))
	var solids := boxes
	boxes = merged(boxes)   # one box along the whole beam
	var text := str(p["why"])
	if p["ok"]:
		text = "Lay a level beam %s long (%d × %s)" % [Units.length(float(blocks.size()), 0), int(p["need"]), ItemDefs.item_name(item).to_lower()]
		if p.has("braced"):
			text += ", braced with %d iron brackets" % int(p["braced"])
	p["block"] = p.get("start", "")
	p["state"] = blocks.size()
	return _done("beam", p, boxes, text, solids)


## One box round all of `boxes` ([] when there are none): a piece is
## outlined once, round the space it takes.
static func merged(boxes: Array) -> Array:
	if boxes.is_empty():
		return []
	var whole: AABB = boxes[0]
	for b in boxes:
		whole = whole.merge(b as AABB)
	return [whole]


static func _done(kind: String, p: Dictionary, boxes: Array, text: String, solids: Array = []) -> Dictionary:
	var sig := "%s|%s|%s|%s|%s" % [kind, str(p["ok"]), str(p.get("block", "")), str(p.get("state", "")), str(p["why"])]
	return {"kind": kind, "ok": bool(p["ok"]), "why": str(p["why"]), "boxes": boxes, "solids": solids, "text": text, "sig": sig}


## Faces of the see-through copy: the six sides of each box, tinted `col`
## (its alpha is how solid the copy looks). Triangles into `mesh`, which has
## a surface begun as PRIMITIVE_TRIANGLES; at most `FILL_MAX` boxes are drawn.
const FILL_MAX := 96


static func fill(mesh: ImmediateMesh, solids: Array, col: Color) -> void:
	var n := 0
	for sb in solids:
		if n >= FILL_MAX:
			break
		n += 1
		var bb: AABB = (sb as AABB).grow(0.004)
		var p := bb.position
		var q := bb.end
		for f in _FACES:
			var shade := float(f[4])
			var c := Color(col.r * shade, col.g * shade, col.b * shade, col.a)
			var v: Array = []
			for i in 4:
				var ci: Array = f[i]
				v.append(Vector3(q.x if ci[0] == 1 else p.x, q.y if ci[1] == 1 else p.y, q.z if ci[2] == 1 else p.z))
			for k in [0, 1, 2, 0, 2, 3]:
				mesh.surface_set_color(c)
				mesh.surface_add_vertex(v[k])


## Each face: four corners (0 = min, 1 = max on x, y, z) and a shade so the
## sides read as solid.
const _FACES := [
	[[0, 1, 0], [1, 1, 0], [1, 1, 1], [0, 1, 1], 1.0],   # top
	[[0, 0, 0], [0, 0, 1], [1, 0, 1], [1, 0, 0], 0.6],   # bottom
	[[0, 0, 0], [1, 0, 0], [1, 1, 0], [0, 1, 0], 0.8],   # north
	[[1, 0, 1], [0, 0, 1], [0, 1, 1], [1, 1, 1], 0.8],   # south
	[[1, 0, 0], [1, 0, 1], [1, 1, 1], [1, 1, 0], 0.7],   # east
	[[0, 0, 1], [0, 0, 0], [0, 1, 0], [0, 1, 1], 0.7],   # west
]


## ", flush, running east to west" for a facing piece; "" otherwise.
static func _shape_detail(s: int) -> String:
	var facing := BlockRegistry.property(s, "facing")
	if facing == "" or BlockRegistry.property(s, "end") != "":
		return ""
	var out := ""
	var inset := BlockRegistry.property(s, "inset")
	if inset == "flush":
		out += ", flush"
	elif inset == "middle":
		out += ", across the middle"
	return out + ", running " + str(RUNS.get(facing, ""))
