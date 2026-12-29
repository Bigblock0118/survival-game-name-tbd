extends RefCounted
## Hunting hit and wound feedback (Block, 2026-12-28): the flinch, the limp,
## the closer trail, marked tracks, the aim cue and the bow draw.


static func run(t) -> void:
	print("-- hunting: flinch, limp, blood trail and the draw cue")
	var full := float(Animals.spec("red_deer")["hp"])
	var e := Animals.make("red_deer", Vector3(10, 5, 10))
	e["id"] = 7
	t.check(not Wounds.limping(e), "a sound deer does not limp")
	e["hp"] = full * 0.2
	t.check(not Wounds.limping(e), "nor does a weak one nothing has struck (a young one)")
	e["hurt_h"] = 0.0
	t.check(Wounds.limping(e), "struck and under two fifths, it limps")
	e["hp"] = full * 0.6
	t.check(not Wounds.limping(e), "above two fifths it does not")

	var ents := EntityManager.new()
	var model := AnimalModels.build(e)
	var node := Node3D.new()
	node.add_child(model)
	t.root.add_child(node)
	var rig := model as AnimalRig
	WoundLook.apply(ents, node, e)
	t.check(rig.flinch_amount() == 0.0 and rig.limp_leg == -1, "drawn for the first time it stands still")
	e["hits"] = 1
	WoundLook.hold(ents, 7, 30.0)
	WoundLook.apply(ents, node, e)
	rig._process_step(0.1)
	t.check(rig.flinch_amount() == 0.0, "no flinch while the spear is still on its way")
	ents.remove_meta(WoundLook.LANDS)
	e["hp"] = full * 0.2
	WoundLook.apply(ents, node, e)
	rig._process_step(0.1)
	t.check(rig.flinch_amount() > 0.3 and absf(rig.rotation.z) > 0.05, "as it lands the animal reels")
	t.check(rig.limp_leg >= 0 and rig.limp_leg < rig.legs.size(), "and limps on one leg")
	rig._process_step(1.0)
	t.check(rig.flinch_amount() == 0.0 and is_zero_approx(rig.rotation.z), "then stands again")
	t.check(rig.legs[rig.limp_leg].rotation.x > 0.3, "with the hurt leg held up")
	rig.climbing = true
	rig.rotation.x = -PI * 0.5
	rig.flinch(1.0)
	rig._process_step(0.1)
	t.check(rig.rotation.x < -1.2, "one up a trunk stays head up as it reels")
	WoundLook.after(ents, {"hit": true, "target": 7}, 30.0)
	t.check(WoundLook.held(ents, 7), "another player's blow holds the flinch till it lands")
	node.free()

	t.check(AimCue.gap(0.0, 1.0) > AimCue.gap(1.0, 1.0), "the ticks close as the draw comes back")
	t.check(AimCue.gap(1.0, 0.35) > AimCue.gap(1.0, 1.0), "and stay apart on a chancy shot")
	t.check(float(ActionMotions.windup("shoot")["hold"]) < float(ActionMotions.windup("shoot")["release"]), "a bow holds before it looses")

	var call_e := Animals.make("red_deer", Vector3.ZERO)
	call_e["state"] = "flee"
	t.check(AnimalSounds.pick_call(call_e, 12.0, "spring", 5.0, 40.0, 0.5) == "", "a sound deer on the run keeps quiet")
	call_e["hp"] = full * 0.1
	call_e["hurt_h"] = 0.0
	t.check(AnimalSounds.pick_call(call_e, 12.0, "spring", 5.0, 40.0, 0.5) == "deer_bleat", "a badly hurt one cries out")
