class_name StartTips
extends RefCounted
## The tips a new world opens with, in the tips box at the top right
## (`HUD.tip`), in pages: the basic controls first, then the numbered steps
## towards the first night, in Block's outline (2026-12-25: the old tips were
## "too vague and don't start you directly towards first night survival";
## "Top right hints start with basic controls for 45s, then 1- find 3 solid
## stones ... 2- strike one on a solid rock face to shape it into a
## hammerstone 3 use your hammerstone to knap one stone into a hand axe and
## the other into a crude knife..."). Steps 4 and 5 carry the outline on to
## the fire, and follow the next-step hints' order (`ProgressHints`).
##
## The first page shows in every new world; the rest only with Options →
## Gameplay "Tips at the start". Each page shows `at` seconds after the world
## opens (scaled by the message-time option, like the tips' own seconds, and
## waiting while the game is paused, as it is on the character creator). The
## tips box holds 4 tips at once (`HUD.MAX_TIPS`), so a page never has more,
## and each page shows as the one before it fades.

const PAGES := [
	{"at": 0.0, "tips": [
		["Early spring, day 1. You start with nothing, and the night will be near freezing. Move with WASD. E picks things up, left mouse works, right mouse lays down or uses what you hold, and 1-8 choose it. Tab is your inventory, G the field guide, F1 every control.", 45.0]]},
	{"at": 45.0, "tips": [
		["1. Find 3 hard stones along a stream or river: a round stone of granite, quartzite or basalt (not pale limestone) and 2 chert stones. Chert also lies on limestone hills. Pick them up with E.", 120.0],
		["2. Right-click the round stone onto solid rock, press E and choose Hammerstone. Hold left mouse to strike it against the rock until it is shaped.", 120.0],
		["3. With the hammerstone in hand, lay a chert stone on rock, press E and knap it into a Stone hand axe. Knap the other into Sharp flakes: a flake is your first knife.", 120.0]]},
	{"at": 165.0, "tips": [
		["4. Before dark, make fire. Gather 6 dry fallen sticks. Peel birch bark with a flake and press E on it to shred it into tinder. Lay a stick down, press E and make a Fire drill (2 dry sticks).", 120.0],
		["5. Right-click the tinder onto the ground, add 3 or 4 sticks and hold left mouse on it with the drill. Cut raw timber from a dead fallen log with the hand axe to keep it burning, and sleep beside it (Z).", 120.0]]},
]


## Show the start tips: the first page now, the later ones on timers when
## `steps` is on (the "Tips at the start" option).
static func show(hud: HUD, steps: bool) -> void:
	show_page(hud, 0)
	if not steps or not hud.is_inside_tree():
		return
	for i in range(1, PAGES.size()):
		var wait := float(PAGES[i]["at"]) * GameSettings.message_mult()
		hud.get_tree().create_timer(wait, false).timeout.connect(show_page.bind(hud, i))


## Put page i's tips in the tips box.
static func show_page(hud: HUD, i: int) -> void:
	if not is_instance_valid(hud):
		return
	for t in PAGES[i]["tips"]:
		hud.tip(str(t[0]), float(t[1]))
