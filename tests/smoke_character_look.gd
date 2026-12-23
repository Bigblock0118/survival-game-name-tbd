extends RefCounted
## Smoke checks for character customization (asked for by Block, 2026-12-23;
## PlayerLook, PlayerHair, LookPicker, CharacterPage): a clean look from any
## input, the old look by default, hair styles, beards and tints on the body,
## the authority gateway and co-op forwarding, the look saved with the
## player, the start screen's look given to a player who never chose one, and
## the pickers. Own file so parallel branches don't collide in smoke_test.gd;
## run from there with `t` = the smoke test.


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
	_profile(t, a)
	_views(t)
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
	var c := PlayerLook.sanitize({"skin": 99, "hair": -3, "eyes": "2", "style": "mohawk", "beard": "goatee", "wings": true})
	t.check(c["skin"] == PlayerLook.SKIN_TONES.size() - 1 and c["hair"] == 0 and c["eyes"] == 2 and c["style"] == ""
		and c["beard"] == "none" and not c.has("wings"), "look: numbers are kept in range, unknown styles and keys dropped (%s)" % str(c))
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
	t.check(PlayerLook.key(PlayerLook.of({})) != PlayerLook.key(PlayerLook.of({"look": {"beard": "short"}})),
		"look: its key changes when anything drawn changes, so remote players redraw")


static func _skin_tint(m: Node3D) -> Color:
	var head := m.get_node("hips/torso/neck").get_child(1) as MeshInstance3D
	var mat := head.material_override as ShaderMaterial
	return mat.get_shader_parameter("tint") if mat != null else Color(-1, -1, -1)


static func _model(t) -> void:
	var plain := PlayerModel.build({})
	var neck := plain.get_node("hips/torso/neck")
	t.check(neck.has_node("hair") and not neck.has_node("beard") and not neck.has_node("long_hair") and not neck.has_node("tail"),
		"model: with no look, the old short hair and no beard")
	t.check(_skin_tint(plain).is_equal_approx(Color(1, 1, 1)), "model: with no look, the old skin colour")
	plain.free()
	var bearded := PlayerModel.build({}, Callable(), "male", {"beard": "full", "style": "tied", "skin": 5, "hair": 4})
	var bn := bearded.get_node("hips/torso/neck")
	t.check(bn.has_node("beard") and bn.has_node("tail") and not bn.has_node("long_hair"), "model: a full beard and hair tied back are drawn")
	t.check(_skin_tint(bearded).is_equal_approx(PlayerLook.skin_look({"skin": 5})[2]), "model: the skin takes the chosen tone")
	var hair_mat := (bn.get_node("hair") as MeshInstance3D).material_override as ShaderMaterial
	t.check(hair_mat != null and (hair_mat.get_shader_parameter("tint") as Color).is_equal_approx(PlayerLook.hair_look({"hair": 4})[2]),
		"model: the hair takes the chosen colour")
	t.check(str(bearded.get_meta("look", "")) == PlayerLook.key(PlayerLook.of({"look": {"beard": "full", "style": "tied", "skin": 5, "hair": 4}})),
		"model: it carries its look's key")
	bearded.free()
	var hatted := PlayerModel.build({"hat": "fur_hat"}, Callable(), "male", {"style": "tied"})
	var cropped := PlayerModel.build({}, Callable(), "female", {"style": "cropped"})
	t.check(hatted.get_node("hips/torso/neck").has_node("tail") and not cropped.get_node("hips/torso/neck").has_node("long_hair")
		and cropped.has_node("hips/torso/bra"), "model: a cropped female body has no long hair; a tail still shows under a hat")
	hatted.free()
	cropped.free()
	var bare := FpHands.look_of(Inventory.create(), PlayerLook.skin_look({"skin": 4}))
	t.check(bare == PlayerLook.skin_look({"skin": 4}) and FpHands.look_of(Inventory.create()) == PlayerModel.SKIN,
		"first person: bare hands are drawn in your skin tone")


static func _authority(t, a: GameAuthority) -> void:
	var r := a.request_set_look(1, {"skin": 4, "hair": 1, "style": "cropped", "beard": "short", "eyes": 9})
	var l := a.look_of(1)
	t.check(bool(r.get("ok", false)) and l["skin"] == 4 and l["style"] == "cropped" and l["beard"] == "short"
		and l["eyes"] == PlayerLook.EYE_COLOURS.size() - 1, "authority: a look is set and cleaned (%s)" % str(l))
	t.check(not bool(a.request_set_look(999, {}).get("ok", true)), "authority: an unknown player's look is refused")
	var saved: Dictionary = a.to_save()
	t.check((saved["players"][1]["look"] as Dictionary)["beard"] == "short", "save: the look is kept with the player")
	t.check(ReplicaAuthority.FORWARDED.get("request_set_look", []) == [TYPE_DICTIONARY] and ReplicaAuthority.new().has_method("request_set_look"),
		"co-op: a client's look goes to the host")
	var lite := NetSync.player_lite(a.players[1])
	t.check(lite.has("look"), "co-op: the look is in what clients mirror of a player")


static func _profile(t, a: GameAuthority) -> void:
	PlayerLook.set_profile("female", {"skin": 1, "hair": 3, "style": "tied", "beard": "none", "eyes": 2}, false)
	t.check(PlayerLook.profile_body() == "female" and PlayerLook.profile_look()["hair"] == 3, "profile: the start screen's look is kept")
	var p: Dictionary = a.players[1]
	p.erase("look")
	p.erase("body")
	t.check(PlayerLook.apply_profile(a, 1) and a.body_of(1) == "female" and a.look_of(1)["style"] == "tied" and a.look_of(1)["eyes"] == 2,
		"profile: a player who never chose a look takes the start screen's")
	a.request_set_look(1, {"skin": 0})
	t.check(not PlayerLook.apply_profile(a, 1) and a.look_of(1)["skin"] == 0, "profile: a look chosen in the world is kept")
	p.erase("look")
	p["body"] = "male"
	PlayerLook.apply_profile(a, 1)
	t.check(a.body_of(1) == "male" and a.look_of(1)["hair"] == 3, "profile: a body already chosen in an older save is kept")
	PlayerLook.set_profile("bear", {}, false)
	t.check(PlayerLook.profile_body() == "male", "profile: an unknown body falls back to male")


static func _views(t) -> void:
	var ev := EquipmentView.new()
	var got := []
	ev.build(func(addr: String, hint: String) -> ItemSlot: return ItemSlot.new().setup(addr, true, hint),
		Callable(), func(lk: Dictionary) -> void: got.append(lk))
	ev.refresh(Inventory.create(), "male", "", {"beard": "full", "hair": 5})
	t.check(ev.model() != null and ev.model().get_node("hips/torso/neck").has_node("beard")
		and ev.look_pick().pick("beard").selected == 2 and ev.look_pick().pick("hair").selected == 5,
		"You column: the body shows the look and the pickers show it too")
	var skin := ev.look_pick().pick("skin")
	skin.select(3)
	skin.item_selected.emit(3)
	t.check(got.size() == 1 and int((got[0] as Dictionary)["skin"]) == 3 and str((got[0] as Dictionary)["beard"]) == "full",
		"You column: picking a skin tone asks for the whole look")
	ev.free()
	PlayerLook.set_profile("male", PlayerLook.DEFAULT, false)
	var page := CharacterPage.new().setup(false)
	t.check(page.model() != null and page.picker().body() == "male", "Character page: shows the body in the starting clothes")
	var beard := page.picker().pick("beard")
	beard.select(1)
	beard.item_selected.emit(1)
	t.check(PlayerLook.profile_look()["beard"] == "short", "Character page: a pick is kept for the next world")
	var body := page.picker().pick("body")
	body.select(1)
	body.item_selected.emit(1)
	t.check(PlayerLook.profile_body() == "female", "Character page: the body pick is kept too")
	page.free()
