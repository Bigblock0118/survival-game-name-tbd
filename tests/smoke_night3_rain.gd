extends RefCounted
## The scripted run to night 3 with a morning of rain (chosen by Block on a
## card, 2026-12-26): the same road as tests/smoke_night3_run.gd with hunger,
## thirst, cold and the weather on, as in tests/smoke_night3_survive.gd, and
## on the morning of day 2 the weather is held at rain over the camp. The
## fire stands in the open, so the rain puts it out; the player beside it
## gets wet, shelters in the hut it built, and when the rain stops has to
## peel new bark for tinder, light the fire again and dry off by it. It must
## still be alive and well when the third night falls, with that fire
## burning. A merge that breaks relighting after rain, the roof keeping rain
## off or drying by a fire fails this step.
##
## Outside the held rain (and the overcast hours while the fire is lit again)
## the weather is the test world's own.
## Found by tests/step_finder.gd; it finds its own site, away from the other runs'.

const Road := preload("res://tests/smoke_night3_run.gd")


static func run(t) -> void:
	print("-- the run to night 3 with a morning of rain that puts the fire out")
	Road.play(t, true, true)
	_guide(t)


## What the run found a new player needs to be told (the coordinator's pick
## for Block's card, 2026-12-26): the guide's page on keeping a fire says how
## soon a pit chokes on its ash and how to clear it, from the data's numbers,
## and the first-days page points there.
static func _guide(t) -> void:
	var fc := GameData.fire_cfg()
	var lengths := floori(float(fc["ash_max_kg"]) / (float(GameData.item("billet")["weight"]) * float(fc["ash_per_kg"])))
	var page := GuideBook.plain("entry:fire_keeping")
	t.check(page.contains("How soon") and page.contains("about %d lengths of raw timber" % lengths) and page.contains("Clearing it") and page.contains("let it go out first"),
		"the guide's page on keeping a fire says how soon a pit chokes (about %d lengths of raw timber) and how to clear it" % lengths)
	t.check(GuideBook.plain("entry:first_day").contains("chokes the fire"), "and the first-days page says ash chokes a fire in time, and points there")
