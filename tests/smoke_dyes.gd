extends RefCounted
## Smoke checks for stained and dyed cloth (Dyes; asked for by Block,
## 2026-12-21, questions 1496, 1463 and 1497): straining mash through a cloth
## stains it, dipping cloth in berry juice dyes it, dyed stacks stay apart,
## and a dyed piece looks dyed as an icon, on the ground and worn. Own file so
## parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.


static func _vessel(a: GameAuthority, at: Vector3, kind := "") -> int:
	var st := Quality.make_stack("water_jar")
	st["sealed"] = true
	var id := a.entities.add({"type": "vessel", "pos": at + Vector3(0.8, 0.0, 0.0), "stack": st, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, true)
	if kind != "":
		Liquids.add(a.entities.get_entity(id)["stack"], kind, 0.5)
	return id


static func run(t, site: Vector3i) -> void:
	print("-- Dyes: stained and dyed cloth")
	var a: GameAuthority = t.authority
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the dye tests")
	if site.x < 0:
		return
	a.survival_frozen = true
	t._clear_inv()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(at + Vector3(0, 0, -1.0))
	t.check(Dyes.dyeable("cloth") and Dyes.dyeable("cloth_tunic") and not Dyes.dyeable("cordage"), "cloth and its garments take a dye, cord does not")
	t.check(Dyes.of_liquid("berry_juice") == "red" and Dyes.of_liquid("elderberry_juice") == "purple" and Dyes.of_liquid("water") == "", "berry juice dyes red, elderberry juice purple, water not at all")
	# Straining stains one cloth.
	var vid := _vessel(a, at)
	var tgt := {"kind": "entity", "id": vid}
	a.give(1, "cloth", 3)
	a.give(1, "berry_mash", 2)
	t._select("berry_mash")
	var r: Dictionary = a.request_place(1, "", tgt)
	t.check(r.get("strainer", "") == "cloth", "the mash is strained through a cloth")
	var plain := 0
	var red := 0
	for pair in Inventory.stacks(a.inventory(1)):
		var st: Dictionary = pair[1]
		if str(st["item"]) != "cloth":
			continue
		if Dyes.of(st) == "red" and str(st.get("dye_how", "")) == "stained":
			red += int(st["count"])
		elif Dyes.of(st) == "":
			plain += int(st["count"])
	t.check(red == 1 and plain == 2, "straining stains one cloth red and leaves two plain (%d red, %d plain)" % [red, plain])
	t.check(Inventory.label(_cloth(a, "red")).contains("stained red"), "its name says it is stained red (%s)" % Inventory.label(_cloth(a, "red")))
	t.check(not Inventory.same_kind(_cloth(a, "red"), _cloth(a, "")), "stained cloth doesn't stack with plain cloth")
	t._select("berry_mash")
	r = a.request_place(1, "", tgt)
	t.check(red == 1 and _count(a, "cloth", "red") == 1, "a second straining does not stain the same colour again (%d red)" % _count(a, "cloth", "red"))
	a.entities.remove(vid)
	# Elderberry juice stains purple.
	vid = _vessel(a, at)
	tgt = {"kind": "entity", "id": vid}
	a.give(1, "elderberry_mash", 1)
	t._select("elderberry_mash")
	r = a.request_place(1, "", tgt)
	t.check(_count(a, "cloth", "purple") == 1 and _count(a, "cloth", "") == 1, "elderberry mash stains another cloth purple")
	a.entities.remove(vid)
	# Dipping dyes a garment.
	t._clear_inv()
	vid = _vessel(a, at, "elderberry_juice")
	tgt = {"kind": "entity", "id": vid}
	var ve := a.entities.get_entity(vid)
	a.give(1, "cloth_tunic", 2)
	t._select("cloth_tunic")
	t.check(RightClick.sends(a, 1, "cloth_tunic", tgt) and Dyes.wants("cloth_tunic", ve), "a tunic right-clicked at a jar of elderberry juice is sent")
	r = a.request_place(1, "", tgt)
	t.check(r.get("action", "") == "dye" and _count(a, "cloth_tunic", "purple") == 1 and _count(a, "cloth_tunic", "") == 1,
		"one tunic comes out dyed purple (%s)" % str(r.get("reason", "")))
	t.check(absf(Liquids.amount(ve["stack"]) - (0.5 - float(Dyes.cfg()["dip_l"]))) < 0.001, "the dip uses a little juice (%.3f l left)" % Liquids.amount(ve["stack"]))
	t.check(Inventory.label(_cloth(a, "purple", "cloth_tunic")).contains("dyed purple"), "its name says it is dyed purple")
	t.check(Dyes.refuse(_cloth(a, "purple", "cloth_tunic"), ve).contains("already dyed"), "a piece already dyed that colour is refused")
	# Looks: icon, ground model key, worn.
	var dyed := _cloth(a, "purple", "cloth_tunic")
	var key := ItemDefs.look_id(dyed)
	t.check(key == "cloth_tunic~dye:purple:dyed" and ItemDefs.look_id(_cloth(a, "", "cloth_tunic")) == "cloth_tunic", "a dyed stack has its own look key (%s)" % key)
	var plain_icon := BlockTextures.icon("cloth_tunic")
	var dyed_icon := BlockTextures.icon(key)
	t.check(plain_icon != null and dyed_icon != null and _mean(dyed_icon).distance_to(_mean(plain_icon)) > 0.04,
		"the dyed icon is a different colour from the plain one")
	t.check(VoxelItems.has_model("cloth_tunic") == VoxelItems.has_model(key), "the ground model resolves for the dyed key")
	var plain_look := PlayerModel.cloth_look("nettle")
	var dyed_look := PlayerModel.cloth_look("nettle~dye:purple:dyed")
	t.check((dyed_look[1] as Color).g < (plain_look[1] as Color).g - 0.1 and (dyed_look[1] as Color).r > (dyed_look[1] as Color).g, "a worn dyed garment is drawn dyed (a purple, not the pale nettle)")
	var inv := a.inventory(1)
	var worn: Array = inv["worn"]
	var shirt := Inventory.WORN_SLOTS.find("shirt")
	worn[shirt] = dyed
	t.check(str(Clothing.worn_materials(inv).get("shirt", "")).contains("~dye:purple"), "the worn material names the dye")
	worn[shirt] = null
	var preview := OS.get_environment("DYE_PREVIEW_DIR")
	if preview != "":
		_preview(preview)
	a.entities.remove(vid)
	t._clear_inv()


static func _preview(dir: String) -> void:
	for item in ["cloth", "cloth_tunic", "cloth_leggings", "cloth_cloak", "cloth_blanket", "cloth_pouch"]:
		for variant in ["", "red:stained", "purple:stained", "red:dyed", "purple:dyed"]:
			var key: String = item
			if variant != "":
				key = "%s~dye:%s" % [item, variant]
			var tex := BlockTextures.icon(key)
			if tex != null:
				tex.get_image().save_png("%s/%s_%s.png" % [dir, item, variant.replace(":", "_") if variant != "" else "plain"])


static func _mean(tex: Texture2D) -> Vector3:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	var n := 0.0
	var s := Vector3.ZERO
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x, y)
			if p.a > 0.5:
				s += Vector3(p.r, p.g, p.b)
				n += 1.0
	return s / maxf(n, 1.0)


static func _count(a: GameAuthority, item: String, dye: String) -> int:
	var n := 0
	for pair in Inventory.stacks(a.inventory(1)):
		var st: Dictionary = pair[1]
		if str(st["item"]) == item and Dyes.of(st) == dye:
			n += int(st["count"])
	return n


## A one-piece stack of `item` with the given dye (for labels and keys).
static func _cloth(a: GameAuthority, dye: String, item := "cloth") -> Dictionary:
	var st := Quality.make_stack(item)
	if dye != "":
		st["dye"] = dye
		st["dye_how"] = "stained" if item == "cloth" else "dyed"
	return st
