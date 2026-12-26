extends RefCounted
## Join protection for outside testers (Block, 2026-12-25): the optional
## host password, characters kept for the computer that made them
## (JoinGuard), the router's forward renewed while hosting (RouterPort),
## the invite's password line and bug report screenshots without names,
## chat or messages (ShotPrivacy).

const PORT := 17799
const KEY_A := "0123456789abcdef0123456789abcdef"
const KEY_B := "fedcba9876543210fedcba9876543210"


static func run(t) -> void:
	_password(t)
	_keys(t)
	_router(t)
	_invite(t)
	_shot(t)
	_coop(t)


static func _password(t) -> void:
	t.check(JoinGuard.hash_password("") == "" and JoinGuard.hash_password("  ") == ""
		and JoinGuard.hash_password("flint") != "" and JoinGuard.hash_password("flint") != "flint"
		and JoinGuard.hash_password(" flint ") == JoinGuard.hash_password("flint"),
		"join guard: a blank password sends nothing, a typed one only its hash")
	var g := JoinGuard.new()
	t.check(not g.has_password() and g.password_refusal("", "a", 0) == "" and g.password_refusal(JoinGuard.hash_password("x"), "a", 0) == "",
		"join guard: with no password set anyone joins")
	g.set_password("flint")
	var right := JoinGuard.hash_password("flint")
	var wrong := JoinGuard.hash_password("chert")
	t.check(g.has_password() and g.password_refusal(right, "a", 0) == "", "join guard: the right password joins")
	t.check(g.password_refusal("", "a", 0).contains("has a password") and g.password_refusal(wrong, "a", 0).begins_with("Wrong password"),
		"join guard: none or a wrong one is refused, saying which")
	var g2 := JoinGuard.new()
	g2.set_password("flint")
	for i in JoinGuard.MAX_WRONG:
		g2.password_refusal(wrong, "a", 1000)
	t.check(g2.password_refusal(right, "a", 2000).begins_with("Too many"),
		"join guard: after %d wrong tries even the right one waits" % JoinGuard.MAX_WRONG)
	t.check(g2.password_refusal(right, "b", 2000) == "", "join guard: another connection isn't held back")
	t.check(g2.password_refusal(right, "a", 1000 + JoinGuard.WAIT_MS + 1) == "", "join guard: after the wait the right one joins again")


static func _keys(t) -> void:
	var path := "user://smoke_join_guard.key"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var k1 := JoinGuard.my_key(path)
	var k2 := JoinGuard.my_key(path)
	t.check(k1.length() >= JoinGuard.KEY_MIN and k1 == k2, "join guard: a copy makes its player key once and keeps it")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	t.check(JoinGuard.my_key(path) != k1, "join guard: keys are random")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var a: GameAuthority = t.authority
	a.away[901] = {"name": "Ann", JoinGuard.KEY_HASH: JoinGuard.hash_key(KEY_A)}
	a.away[902] = {"name": "Old"}
	t.check(JoinGuard.key_refusal(a, "Ann", KEY_A) == "" and JoinGuard.key_refusal(a, "Ann", KEY_B).contains("another player's character"),
		"join guard: an away character comes back only to the key that made it")
	t.check(JoinGuard.key_refusal(a, "Old", KEY_B) == "" and JoinGuard.key_refusal(a, "New", KEY_B) == "",
		"join guard: a character from before keys, or a new name, joins with any key")
	t.check(JoinGuard.key_refusal(a, "New", "short") != "", "join guard: a join with no key is refused")
	t.check(not str(a.away[901][JoinGuard.KEY_HASH]).contains(KEY_A), "join guard: the save keeps only a hash of the key")
	a.away.erase(901)
	a.away.erase(902)


static func _router(t) -> void:
	t.check(RouterPort.LEASE_S == 7200 and RouterPort.RENEW_MS < RouterPort.LEASE_S * 1000,
		"router: the forward is asked for 2 hours and renewed before it runs out")
	var r := RouterPort.new()
	r.port = 7777
	r.take({"result": UPNP.UPNP_RESULT_SUCCESS, "step": "map", "external": "203.0.113.5", "upnp": UPNP.new(), "permanent": false})
	var now := Time.get_ticks_msec()
	t.check(r.state == "open" and not r.renew_due(now) and r.renew_due(now + RouterPort.RENEW_MS),
		"router: an open forward is renewed after an hour, not before")
	r.answer["permanent"] = true
	t.check(not r.renew_due(now + RouterPort.RENEW_MS), "router: a router that takes only lasting forwards isn't asked again")
	r._upnp = null
	r.state = "closed"


static func _invite(t) -> void:
	var lan := PackedStringArray(["192.168.1.20"])
	var none := PackedStringArray()
	var open: Dictionary = CoopInvite.build(7777, "open", {"external": "203.0.113.5"}, lan, none, "", false)
	var locked: Dictionary = CoopInvite.build(7777, "open", {"external": "203.0.113.5"}, lan, none, "", true)
	t.check(not str(open["text"]).contains("password") and str(locked["text"]).contains("password"),
		"invite: says when the game has a password, never the password itself")


static func _shot(t) -> void:
	var root := Control.new()
	t.get_root().add_child(root)
	var msg := Label.new()
	root.add_child(msg)
	var off := Label.new()
	off.visible = false
	root.add_child(off)
	var other := Label.new()
	root.add_child(other)
	var n3 := Node3D.new()
	t.get_root().add_child(n3)
	var tag := Label3D.new()
	n3.add_child(tag)
	ShotPrivacy.mark(msg)
	ShotPrivacy.mark(off)
	ShotPrivacy.mark(tag)
	var hidden := ShotPrivacy.hide_all(t.get_root().get_tree())
	# Other marked nodes (a HUD an earlier step made) may be hidden too; ours are.
	t.check(not msg.visible and not tag.visible and other.visible and hidden.has(msg) and hidden.has(tag) and not hidden.has(off),
		"bug report shot: names, chat and messages are hidden for the picture")
	ShotPrivacy.restore(hidden)
	t.check(msg.visible and tag.visible and not off.visible, "bug report shot: and shown again after, as they were")
	root.queue_free()
	n3.queue_free()


## Over real ENet on loopback.
static func _coop(t) -> void:
	var a: GameAuthority = t.authority
	var stand: Vector3 = a.players[1]["pos"]
	var hroot := Node.new()
	hroot.name = "JoinGuardHost"
	t.get_root().add_child(hroot)
	var hapi := SceneMultiplayer.new()
	t.set_multiplayer(hapi, hroot.get_path())
	var hnet := NetSession.new()
	hnet.name = "Net"
	hroot.add_child(hnet)
	hnet.set_process(false)
	hnet.setup(t.world, t.entities, a, t.clock)
	hnet.spawn_point = stand
	var croot := Node.new()
	croot.name = "JoinGuardClient"
	t.get_root().add_child(croot)
	var capi := SceneMultiplayer.new()
	t.set_multiplayer(capi, croot.get_path())
	var cworld := VoxelWorld.new()
	croot.add_child(cworld)
	cworld.generate(t.SEED, true)
	var cents := EntityManager.new()
	croot.add_child(cents)
	GeneratedEntities.spawn_all(cworld, cents)
	var cclock := GameClock.new()
	cclock.paused = true
	croot.add_child(cclock)
	var cauth := ReplicaAuthority.new()
	croot.add_child(cauth)
	cauth.setup(cworld, cents, cclock)
	cauth.add_player(1, stand)
	var cnet := NetSession.new()
	cnet.name = "Net"
	croot.add_child(cnet)
	cnet.set_process(false)
	cnet.setup(cworld, cents, cauth, cclock)
	var nets := [hnet, cnet]
	var apis := [hapi, capi]
	var got := {"pid": 0, "left": ""}
	cnet.joined.connect(func(pid): got["pid"] = pid)
	cnet.left.connect(func(why): got["left"] = str(why))
	var hname := str(a.players[1].get("name", ""))
	var try := func(who: String, password: String, key: String) -> void:
		got["pid"] = 0
		got["left"] = ""
		cnet.player_key = key
		cnet.join("127.0.0.1", PORT, who, password)
		t._coop_pump(nets, apis, func(): return int(got["pid"]) != 0 or str(got["left"]) != "", 8000)
	t.check(hnet.host(PORT, "Block", false, "flint") == OK and hnet.guard.has_password(), "join guard co-op: hosting with a password starts")
	try.call("Ann", "", KEY_A)
	t.check(int(got["pid"]) == 0 and str(got["left"]).contains("has a password"), "join guard co-op: a join with no password is refused (%s)" % str(got["left"]))
	try.call("Ann", "chert", KEY_A)
	t.check(int(got["pid"]) == 0 and str(got["left"]).begins_with("Wrong password"), "join guard co-op: a wrong password is refused (%s)" % str(got["left"]))
	try.call("Ann", "flint", KEY_A)
	var pid := int(got["pid"])
	t.check(pid != 0 and str(a.players.get(pid, {}).get(JoinGuard.KEY_HASH, "")) == JoinGuard.hash_key(KEY_A),
		"join guard co-op: the right password joins, and the character is kept for this computer")
	if pid != 0:
		cnet.stop()
		t._coop_pump(nets, apis, func(): return a.away.has(pid), 4000)
		try.call("Ann", "flint", KEY_B)
		t.check(int(got["pid"]) == 0 and str(got["left"]).contains("another player's character"),
			"join guard co-op: another computer can't take an away player's name (%s)" % str(got["left"]))
		try.call("Ann", "flint", KEY_A)
		t.check(int(got["pid"]) == pid, "join guard co-op: the computer that made it gets the character back")
		cnet.stop()
		t._coop_pump(nets, apis, func(): return a.away.has(pid), 4000)
		a.away.erase(pid)
	cnet.stop()
	hnet.stop()
	t._coop_settle(nets, apis, 3)
	t.set_multiplayer(null, hroot.get_path())
	t.set_multiplayer(null, croot.get_path())
	hroot.queue_free()
	croot.queue_free()
	if hname == "":
		a.players[1].erase("name")
	else:
		a.players[1]["name"] = hname
	if a.has_meta(Chat.META):
		a.remove_meta(Chat.META)
