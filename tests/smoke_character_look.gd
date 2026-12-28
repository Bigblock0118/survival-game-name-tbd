extends RefCounted
## Smoke checks for character customization (asked for by Block, 2026-12-23;
## PlayerLook, PlayerHair, PlayerFace, LookPicker, CharacterCreator): a clean
## look from any input, the old look by default, height and build, hair
## styles, beards, eyes and tints on the body, the authority gateway with the
## look chosen once per world (question 3201), co-op forwarding, the look
## saved with the player, the last look remembered for the next creator, and
## the creator itself. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- Character look")
	var a: GameAuthority = t.authority
	var p: Dictionary = a.players[1]
	var had_body := p.has("body")
	var old_body := str(p.get("body", "male"))
	var had_look := p.has("look")
	var old_look = p.get("look")
	_clean(t)
	_model(t)
	_authority(t, a)
	_profile(t)
	_views(t, a)
	PlayerLook.reset_cache()
	if had_body:
		p["body"] = old_body
	else:
		p.erase("body")
	if had_look:
		p["look"] = old_look
	else:
		p.erase("look")


static func _clean(t) -> void:
	var c := PlayerLook.sanitize({"skin": 99, "hair": -3, "eyes": "2", "style": "mohawk", "beard": "wizard", "wings": true,
		"height": 40, "build": "huge"})
	t.check(c["skin"] == PlayerLook.SKIN_TONES.size() - 1 and c["hair"] == 0 and c["eyes"] == 2 and c["style"] == ""
		and c["beard"] == "none" and c["height"] == PlayerLook.HEIGHTS.size() - 1 and c["build"] == "average" and not c.has("wings"),
		"look: numbers are kept in range, unknown styles, builds and keys dropped (%s)" % str(c))
	t.check(PlayerLook.of({})["style"] == "short" and PlayerLook.of({"body": "female"})["style"] == "long"
		and PlayerLook.of({"body": "female", "look": {"style": "tied"}})["style"] == "tied" and PlayerLook.of({"body": "elf"})["body"] == "male",
		"look: the hair style is the body's own until one is chosen")
	var sk := PlayerLook.skin_look(PlayerLook.DEFAULT)
	var hr := PlayerLook.hair_look(PlayerLook.DEFAULT)
	t.check(sk[0] == PlayerModel.SKIN[0] and (sk[2] as Color).is_equal_approx(Color(1, 1, 1)) and hr[0] == PlayerModel.HAIR[0]
		and (hr[2] as Color).is_equal_approx(Color(1, 1, 1)), "look: the default skin and hair are the old colours (no tint)")
	var dark := PlayerLook.skin_look({"skin": 5})
	var fair := PlayerLook.skin_look({"skin": 0})
	t.check((dark[2] as Color).r < 0.6 and (fair[2] as Color).r > 1.0, "look: a dark skin tone tints the skin darker, a fair one lighter")
	t.check(PlayerLook.key(PlayerLook.of({})) != PlayerLook.key(PlayerLook.of({"look": {"beard": "short"}}))
		and PlayerLook.key(PlayerLook.of({})) != PlayerLook.key(PlayerLook.of({"look": {"build": "slim"}})),
		"look: its key changes when anything drawn changes, so remote players redraw")
	t.check(is_equal_approx(PlayerLook.height_scale(PlayerLook.DEFAULT), 1.0) and is_equal_approx(PlayerLook.width(PlayerLook.DEFAULT), 1.0),
		"look: the default height and build are the old body")


static func _skin_tint(m: Node3D) -> Color:
	var head := m.get_node("hips/torso/neck").get_child(1) as MeshInstance3D
	var mat := head.material_override as ShaderMaterial
	return mat.get_shader_parameter("tint") if mat != null else Color(-1, -1, -1)


## The tallest point of a model, in its parent's space.
static func _top(t, m: Node3D) -> float:
	var hi := -INF
	for mi in t._meshes(m):
		hi = maxf(hi, (m.transform * t._model_xform(mi) * mi.get_aabb()).end.y)
	return hi


## The head's own material, which draws the eyes, the stubble and the paint
## (the painted eyes, 2026-12-28; before that they were boxes on the face).
static func _face(m: Node3D) -> ShaderMaterial:
	var head := m.get_node_or_null("hips/torso/neck/" + PlayerFace.HEAD_NODE) as MeshInstance3D
	var mat := head.material_override as ShaderMaterial if head != null else null
	return mat if mat != null and mat.shader.resource_path == PlayerFace.HEAD_SHADER else null


static func _iris(m: Node3D, c: Color) -> bool:
	var f := _face(m)
	return f != null and (f.get_shader_parameter("iris") as Color).is_equal_approx(c)


static func _model(t) -> void:
	var plain := PlayerModel.build({})
	var neck := plain.get_node("hips/torso/neck")
	t.check(neck.has_node("hair") and not neck.has_node("beard") and not neck.has_node("long_hair") and not neck.has_node("tail"),
		"model: with no look, the old short hair and no beard")
	t.check(_skin_tint(plain).is_equal_approx(Color(1, 1, 1)) and is_equal_approx(plain.scale.y, 1.0), "model: with no look, the old skin colour and height")
	t.check(_iris(plain, PlayerLook.EYE_COLOURS[0][1]) and _face(plain).get_shader_parameter("face") != null,
		"model: the head draws its eyes, with the iris in the look's colour")
	var base_top := _top(t, plain)
	plain.free()
	var bearded := PlayerModel.build({}, Callable(), "male", {"beard": "full", "style": "tied", "skin": 5, "hair": 4, "eyes": 2})
	var bn := bearded.get_node("hips/torso/neck")
	t.check(bn.has_node("beard") and bn.has_node("tail") and not bn.has_node("long_hair"), "model: a full beard and hair tied back are drawn")
	t.check(_skin_tint(bearded).is_equal_approx(PlayerLook.skin_look({"skin": 5})[2]), "model: the skin takes the chosen tone")
	t.check(_iris(bearded, PlayerLook.EYE_COLOURS[2][1]), "model: the iris takes the chosen eye colour")
	var hair_mat := (bn.get_node("hair") as MeshInstance3D).material_override as ShaderMaterial
	t.check(hair_mat != null and (hair_mat.get_shader_parameter("tint") as Color).is_equal_approx(PlayerLook.hair_look({"hair": 4})[2]),
		"model: the hair takes the chosen colour")
	t.check(str(bearded.get_meta("look", "")) == PlayerLook.key(PlayerLook.of({"look": {"beard": "full", "style": "tied", "skin": 5, "hair": 4, "eyes": 2}})),
		"model: it carries its look's key")
	bearded.free()
	var tall := PlayerModel.build({"shirt": "rough_fibre_tunic"}, Callable(), "male", {"height": 4})
	var tall_top := _top(t, tall)
	t.check(tall_top > base_top * 1.04 and is_equal_approx(tall.scale.y, PlayerLook.HEIGHTS[4][1]),
		"model: a tall body stands taller (%s against %s)" % [Units.length(tall_top), Units.length(base_top)])
	tall.free()
	var stocky := PlayerModel.build({"shirt": "rough_fibre_tunic", "jacket": "fur_cloak"}, Callable(), "male", {"build": "stocky"})
	var hips := stocky.get_node("hips") as Node3D
	var sneck := stocky.get_node("hips/torso/neck") as Node3D
	t.check(hips.scale.x > 1.05 and is_equal_approx(hips.scale.y, 1.0) and is_equal_approx(hips.scale.x * sneck.scale.x, 1.0),
		"model: a stocky build is broader, its clothes with it, and the head keeps its size")
	stocky.free()
	var hatted := PlayerModel.build({"hat": "fur_hat"}, Callable(), "male", {"style": "tied"})
	var cropped := PlayerModel.build({}, Callable(), "female", {"style": "cropped"})
	t.check(hatted.get_node("hips/torso/neck").has_node("tail") and not cropped.get_node("hips/torso/neck").has_node("long_hair")
		and cropped.has_node("hips/torso/bra"), "model: a cropped female body has no long hair; a tail still shows under a hat")
	hatted.free()
	cropped.free()
	# More beards and styles (Block, 2026-12-23: "especially a long shaggy beard").
	t.check(PlayerLook.BEARDS.size() >= 7 and PlayerLook.STYLES.size() >= 8 and PlayerLook.sanitize({"beard": "shaggy", "style": "braids"})["beard"] == "shaggy",
		"look: seven beards (the long shaggy one too) and eight hair styles")
	var lowest := {}
	for be: String in ["full", "shaggy"]:
		var bm := PlayerModel.build({}, Callable(), "male", {"beard": be})
		var mi := bm.get_node("hips/torso/neck/beard") as MeshInstance3D
		lowest[be] = mi.get_aabb().position.y
		bm.free()
	t.check(float(lowest["shaggy"]) < float(lowest["full"]) - 0.1, "model: the long shaggy beard hangs well below a full beard")
	var braided := PlayerModel.build({}, Callable(), "female", {"style": "braids"})
	var knotted := PlayerModel.build({}, Callable(), "male", {"style": "topknot"})
	var knot_hat := PlayerModel.build({"hat": "fur_hat"}, Callable(), "male", {"style": "topknot"})
	var shaved := PlayerModel.build({}, Callable(), "male", {"style": "shaved", "beard": "stubble"})
	t.check(braided.has_node("hips/torso/neck/braids") and knotted.has_node("hips/torso/neck/knot")
		and not knot_hat.has_node("hips/torso/neck/knot") and shaved.has_node("hips/torso/neck/hair")
		and (_face(shaved).get_shader_parameter("stubble") as Color).a > 0.5 and (_face(knotted).get_shader_parameter("stubble") as Color).a == 0.0,
		"model: braids, a top knot (none under a hat), a shaved head and stubble are drawn")
	for m: Node in [braided, knotted, knot_hat, shaved]:
		m.free()
	var bare := FpHands.look_of(Inventory.create(), PlayerLook.skin_look({"skin": 4}))
	t.check(bare == PlayerLook.skin_look({"skin": 4}) and FpHands.look_of(Inventory.create()) == PlayerModel.SKIN,
		"first person: bare hands are drawn in your skin tone")


static func _authority(t, a: GameAuthority) -> void:
	var p: Dictionary = a.players[1]
	p.erase("look")
	p.erase("body")
	t.check(PlayerLook.needs_choice(a, 1) and not PlayerLook.needs_choice(a, 999), "authority: a player with no look in this world still has to choose one")
	var r := a.request_set_look(1, {"body": "female", "skin": 4, "hair": 1, "style": "cropped", "beard": "short", "eyes": 9, "height": 1, "build": "slim"})
	var l := a.look_of(1)
	t.check(bool(r.get("ok", false)) and a.body_of(1) == "female" and l["skin"] == 4 and l["style"] == "cropped" and l["beard"] == "short"
		and l["eyes"] == PlayerLook.EYE_COLOURS.size() - 1 and l["height"] == 1 and l["build"] == "slim",
		"authority: a look and body are chosen and cleaned (%s)" % str(l))
	var again := a.request_set_look(1, {"skin": 0})
	t.check(not bool(again.get("ok", true)) and a.look_of(1)["skin"] == 4 and not PlayerLook.needs_choice(a, 1),
		"authority: once chosen, the look is locked for this world")
	t.check(not bool(a.request_set_body(1, "male").get("ok", true)) and a.body_of(1) == "female", "authority: the body is locked with it")
	t.check(not bool(a.request_set_look(999, {}).get("ok", true)), "authority: an unknown player's look is refused")
	var saved: Dictionary = a.to_save()
	t.check((saved["players"][1]["look"] as Dictionary)["beard"] == "short", "save: the look is kept with the player")
	t.check(ReplicaAuthority.FORWARDED.get("request_set_look", []) == [TYPE_DICTIONARY] and ReplicaAuthority.new().has_method("request_set_look"),
		"co-op: a client's look goes to the host")
	t.check(NetSync.player_lite(a.players[1]).has("look"), "co-op: the look is in what clients mirror of a player")


static func _profile(t) -> void:
	PlayerLook.set_profile("female", {"skin": 1, "hair": 3, "style": "tied", "beard": "none", "eyes": 2, "build": "stocky"}, false)
	t.check(PlayerLook.profile_body() == "female" and PlayerLook.profile_look()["hair"] == 3 and PlayerLook.profile_look()["build"] == "stocky",
		"profile: the last look chosen is kept for the next world")
	PlayerLook.set_profile("bear", {}, false)
	t.check(PlayerLook.profile_body() == "male", "profile: an unknown body falls back to male")


static func _views(t, a: GameAuthority) -> void:
	var ev := EquipmentView.new()
	ev.build(func(addr: String, hint: String) -> ItemSlot: return ItemSlot.new().setup(addr, true, hint))
	ev.refresh(Inventory.create(), "male", "", {"beard": "full", "hair": 5})
	t.check(ev.model() != null and ev.model().get_node("hips/torso/neck").has_node("beard") and ev.find_children("*", "LookPicker", true, false).is_empty(),
		"You column: the body shows the look, with no pickers (the look is chosen once)")
	ev.free()
	var p: Dictionary = a.players[1]
	p.erase("look")
	p.erase("body")
	PlayerLook.set_profile("male", {"skin": 3, "beard": "short"}, false)
	var cc := CharacterCreator.new().setup(a, 1, false)
	t.check(cc.model() != null and cc.picker().body() == "male" and cc.picker().look()["skin"] == 3 and cc.picker().look()["beard"] == "short",
		"creator: starts from the last look chosen")
	(cc.find_child("skin_5", true, false) as Button).pressed.emit()
	for i in 3:
		(cc.find_child("height_more", true, false) as Button).pressed.emit()
	(cc.find_child("body_1", true, false) as Button).pressed.emit()
	t.check(cc.picker().selected("skin") == 5 and (cc.find_child("skin_5", true, false) as Button).button_pressed
		and not (cc.find_child("skin_2", true, false) as Button).button_pressed, "creator: a clicked colour shows as chosen")
	t.check(str(cc.model().get_meta("body", "")) == "female" and is_equal_approx(cc.model().scale.y, PlayerLook.HEIGHTS[4][1]),
		"creator: the preview follows the picks")
	cc.choose()
	t.check(PlayerLook.locked(p) and a.body_of(1) == "female" and a.look_of(1)["skin"] == 5 and a.look_of(1)["height"] == 4
		and PlayerLook.profile_body() == "female" and PlayerLook.profile_look()["skin"] == 5,
		"creator: Start chooses the look for this world and keeps it for the next")
	cc.free()
	var rc := CharacterCreator.new().setup(a, 1, false)
	rc.randomize_look(7)
	var r1 := rc.picker().look()
	rc.randomize_look(7)
	var r1_look := r1.duplicate()
	r1_look.erase("class")
	t.check(rc.picker().look() == r1 and PlayerLook.sanitize(r1_look) == r1_look and Classes.ids().has(r1["class"]),
		"creator: Random look picks a whole look (keeping the class), the same for the same seed")
	rc.free()
	p.erase("look")
	p["body"] = "female"
	PlayerLook.set_profile("male", {}, false)
	var old := CharacterCreator.new().setup(a, 1, false)
	t.check(old.picker().body() == "female", "creator: a body chosen in an older save is where it starts")
	old.free()
