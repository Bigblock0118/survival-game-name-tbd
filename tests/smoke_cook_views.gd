extends RefCounted
## Smoke checks for food drawn cooking on a fire (CookViews; asked for by
## Block, 2026-12-20): every cookable food has a model raw and cooked, fish
## and meat hang on the spit and the rest lie on the ring stones, nothing
## floats or overlaps however many portions are on, portions brown halfway
## and the fire is redrawn (and sent to co-op clients) when they do. Own file
## so parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Cooking on a fire: food on the spit and the ring stones")
	var cookable: Array[String] = []
	for k in GameData.items():
		if GameData.item(k).has("cooks_into"):
			cookable.append(str(k))
	cookable.sort()
	var no_model: Array[String] = []
	var wrong_spot: Array[String] = []
	for k in cookable:
		var into := str(GameData.item(k)["cooks_into"])
		for look in [0, 1, 2]:
			var ck := {"item": into if look == 2 else k, "done_h": 1.0 if look == 1 else 0.0, "cooked": look == 2}
			var lk := CookViews.look_of(ck)
			if VoxelItems.tinted_mesh(str(lk["model"]), lk["tint"], float(lk["amount"])) == null:
				no_model.append("%s/%d" % [k, look])
		var want := "spit" if k in ["fish_raw", "meat_raw"] else "stone"
		var lay := CookViews.layout({"cook": [{"item": k, "done_h": 0.0}, {"item": into, "done_h": 1.0, "cooked": true}]})
		if str(lay[0]["spot"]) != want or str(lay[1]["spot"]) != want:
			wrong_spot.append(k)
	t.check(cookable.size() >= 11 and no_model.is_empty(),
		"every cookable food (%d) has a voxel model raw, browning and cooked (%s)" % [cookable.size(), ", ".join(no_model)])
	t.check(wrong_spot.is_empty(), "fish and meat hang on the spit, roots, dough, shellfish, grubs and eggs lie on the stones, raw or cooked (%s)" % ", ".join(wrong_spot))
	var dough := CookViews.look_of({"item": "grain_flour", "done_h": 0.0})
	t.check(str(dough["model"]) == "grain_flatbread" and float(dough["amount"]) > 0.0,
		"flour on a fire shows as a pale flatbread of dough, not a heap of flour")

	# Any number of portions, mixed: spit ones on the spit without
	# overlapping, stone ones resting on the stone under them, apart.
	var ring := CookViews.ring_heights("campfire_burning")
	t.check(not ring.is_empty(), "the campfire model's ring stones give a height field to set food on")
	var bad: Array[String] = []
	for n in [1, 2, 3, 4, 6, 9]:
		var cook := []
		for i in n:
			cook.append({"item": cookable[(i * 5) % cookable.size()], "done_h": 0.0})
		cook[0] = {"item": "fish_raw", "done_h": 0.0}
		if n > 1:
			cook[1] = {"item": "meat_raw", "done_h": 0.0}
		for r in [ring, {}]:
			var parts := CookViews.layout({"cook": cook}, r)
			if parts.size() != n:
				bad.append("%d: %d drawn" % [n, parts.size()])
				continue
			for p in parts:
				var w := _world_box(p)
				if p["spot"] == "spit":
					if absf(w.get_center().y - CookViews.SPIT_Y) > 0.01 or absf(w.get_center().z) > 0.01:
						bad.append("%d: %s off the spit" % [n, p["model"]])
					if w.position.x < -CookViews.POST_X or w.end.x > CookViews.POST_X:
						bad.append("%d: %s past the spit's posts" % [n, p["model"]])
				else:
					var xf: Transform3D = p["xf"]
					var s: AABB = p["size"]
					var sc := _sc(p)
					var foot := xf * (Vector3(s.get_center().x, s.position.y, s.get_center().z) / sc)
					var under := CookViews.rest_height(r, Vector3(foot.x, 0, foot.z), xf.basis, s.size / sc)
					if absf(w.position.y - under) > 0.005 or under <= 0.0:
						bad.append("%d: %s floats %.3f over its stone (%.3f)" % [n, p["model"], w.position.y - under, under])
			# Overlap: compare spit with spit and stone with stone.
			for i in parts.size():
				for j in range(i + 1, parts.size()):
					if parts[i]["spot"] != parts[j]["spot"]:
						continue
					var ba := _world_box(parts[i])
					var bb := _world_box(parts[j])
					var ra := Rect2(ba.position.x, ba.position.z, ba.size.x, ba.size.z).grow(-0.012)
					var rb := Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z).grow(-0.012)
					if parts[i]["spot"] == "spit":
						if ba.end.x - 0.012 > bb.position.x and bb.end.x - 0.012 > ba.position.x:
							bad.append("%d: %s and %s overlap on the spit" % [n, parts[i]["model"], parts[j]["model"]])
					elif ra.intersects(rb) and _centre_gap(ba, bb) < 0.06:
						bad.append("%d: %s and %s pile on one stone" % [n, parts[i]["model"], parts[j]["model"]])
	t.check(bad.is_empty(), "1 to 9 portions: spit food on the spit between its posts, stone food resting on its stone, none on top of another (%s)" % ", ".join(bad.slice(0, 6)))

	# Drawn: one model per portion, the spit only when something hangs on it.
	var root := Node3D.new()
	CookViews.build({"cook": [{"item": "cattail_root", "done_h": 0.0}, {"item": "bird_egg", "done_h": 0.0}]}, root, "campfire_burning")
	var no_spit := root.get_node_or_null("Spit") == null and root.get_child_count() == 2
	root.free()
	root = Node3D.new()
	CookViews.build({"cook": [{"item": "fish_raw", "done_h": 0.0}, {"item": "bird_egg", "done_h": 0.0}, {"item": "meat_cooked", "done_h": 0.2, "cooked": true}]}, root, "")
	var with_spit := root.get_node_or_null("Spit") != null and root.get_child_count() == 4
	var ranged := true
	var shadowless := true
	for c in root.get_children():
		if (c as GeometryInstance3D).visibility_range_end <= 0.0:
			ranged = false
		if (c as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			shadowless = false
	root.free()
	t.check(no_spit and with_spit, "each portion draws its model; the spit and its posts only when fish or meat is on")
	t.check(ranged, "food on a fire stops being drawn past %s" % Units.length(CookViews.DRAW_M))
	# Food sits in the firelight: it casts no shadow, and the light drops
	# below the spit while something hangs on it (Kyle, 2026-12-22).
	var ly_spit := CookViews.light_y({"cook": [{"item": "meat_raw", "done_h": 0.0}]})
	var ly_stone := CookViews.light_y({"cook": [{"item": "bird_egg", "done_h": 0.0}]})
	t.check(shadowless and ly_spit < CookViews.SPIT_Y - 0.1 and ly_stone == CookViews.LIGHT_Y and CookViews.light_y({}) == CookViews.LIGHT_Y,
		"food and the spit cast no shadow, and the firelight sits under the spit while food hangs on it (%.2f, %.2f)" % [ly_spit, ly_stone])

	# Browning halfway, and the fire redrawn (and synced) when it starts.
	var cm := float(Fires.cfg()["cook_minutes"]) / 60.0
	var ck := {"item": "fish_raw", "done_h": cm * 0.3}
	var l0 := Fires.cook_look(ck)
	ck["done_h"] = cm * (Fires.SEAR_AT() + 0.05)
	var l1 := Fires.cook_look(ck)
	t.check(l0 == 0 and l1 == 1 and Fires.cook_look({"item": "fish_cooked", "cooked": true}) == 2,
		"a portion looks raw, then browning from halfway, then cooked")
	var a: GameAuthority = t.authority
	var fe := Fires.make_fire(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5))
	fe["stage"] = "fuel"
	fe["burn_h"] = 5.0
	fe["heat_v"] = 60.0
	fe["cook"] = [{"item": "fish_raw", "done_h": cm * Fires.SEAR_AT() - 0.5 / 60.0}]
	var fid := a.entities.add(fe, false)
	var seen := [0]
	var on_changed := func(id: int) -> void:
		if id == fid:
			seen[0] += 1
	a.entities.entity_changed.connect(on_changed)
	Fires.step_all(a, 1.0 / 60.0)
	a.entities.entity_changed.disconnect(on_changed)
	var e := a.entities.get_entity(fid)
	t.check(Fires.cook_look((e["cook"] as Array)[0]) == 1 and seen[0] >= 1,
		"when a portion starts browning the fire is marked changed, so it is redrawn and sent to co-op players")
	a.entities.remove(fid)

	# Cooked food left on a burning fire chars (question 1292): drawn black,
	# worth less, the fire redrawn when it does; a fire that is out doesn't.
	var fc: Dictionary = Fires.cfg()
	var cm_h := float(fc["char_food_minutes"]) / 60.0
	var ce := Fires.make_fire(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5))
	ce["stage"] = "fuel"
	ce["burn_h"] = 5.0
	ce["heat_v"] = 60.0
	ce["cook"] = [{"item": "fish_cooked", "done_h": cm, "cooked": true}, {"item": "meat_cooked", "done_h": cm, "cooked": true, "q": 80.0}]
	var cid := a.entities.add(ce, false)
	var cseen := [0]
	var on_char := func(id: int) -> void:
		if id == cid:
			cseen[0] += 1
	a.entities.entity_changed.connect(on_char)
	Fires.step_all(a, cm_h * 0.5)
	var ce2 := a.entities.get_entity(cid)
	var early: bool = not bool(((ce2["cook"] as Array)[0] as Dictionary).get("charred", false)) and cseen[0] == 0
	Fires.step_all(a, cm_h * 0.6)
	a.entities.entity_changed.disconnect(on_char)
	var ce3 := a.entities.get_entity(cid)
	var c0: Dictionary = (ce3["cook"] as Array)[0]
	var c1: Dictionary = (ce3["cook"] as Array)[1]
	var qm := float(fc["char_food_q_mult"])
	t.check(early and bool(c0.get("charred", false)) and bool(c1.get("charred", false)) and cseen[0] >= 1,
		"cooked food left on a burning fire chars after %d minutes, and the fire is marked changed" % roundi(float(fc["char_food_minutes"])))
	t.check(absf(float(c0["q"]) - 100.0 * qm) < 0.01 and absf(float(c1["q"]) - 80.0 * qm) < 0.01
			and Spoilage.entry_stack(c0)["q"] == c0["q"],
		"charred food is worth %d%% of its quality and keeps it when taken off the fire" % roundi(100.0 * qm))
	t.check(Fires.cook_look(c0) == 3 and float(CookViews.look_of(c0)["amount"]) > 0.0
			and VoxelItems.tinted_mesh(str(CookViews.look_of(c0)["model"]), CookViews.look_of(c0)["tint"], float(CookViews.look_of(c0)["amount"])) != null
			and "charred" in " ".join(Fires.describe(ce3)),
		"charred food is drawn black on the fire and the fire says so")
	Fires.step_all(a, cm_h * 4.0)
	t.check(float(((a.entities.get_entity(cid)["cook"] as Array)[0] as Dictionary)["q"]) == c0["q"],
		"food charred once is not charred again")
	a.entities.remove(cid)
	var oe := Fires.make_fire(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5))
	oe["cook"] = [{"item": "fish_cooked", "done_h": cm, "cooked": true}]
	var oid := a.entities.add(oe, false)
	Fires.step_all(a, cm_h * 4.0)
	t.check(not bool(((a.entities.get_entity(oid)["cook"] as Array)[0] as Dictionary).get("charred", false)),
		"cooked food on a fire that is out does not char")
	a.entities.remove(oid)


## The world-space bounds of a laid-out portion.
static func _world_box(p: Dictionary) -> AABB:
	var s: AABB = p["size"]
	var sc := _sc(p)
	var local := AABB(s.position / sc, s.size / sc)
	return (p["xf"] as Transform3D) * local


static func _sc(p: Dictionary) -> float:
	var b := VoxelItems.box_bounds(str(p["model"]))
	if b.size == Vector3.ZERO:
		return 1.0
	return GroundLook.scale_for(maxf(b.size.x, maxf(b.size.y, b.size.z)))


static func _centre_gap(a: AABB, b: AABB) -> float:
	var ca := a.get_center()
	var cb := b.get_center()
	return Vector2(ca.x - cb.x, ca.z - cb.z).length()
