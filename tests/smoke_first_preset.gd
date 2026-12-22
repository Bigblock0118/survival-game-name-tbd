extends RefCounted
## Smoke checks for the preset a new player starts on (Block, question 1912,
## 2026-12-22): Low on integrated graphics, Medium otherwise, and a saved
## choice is kept. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- graphics preset on the first start")
	t.check(GameSettings.first_preset(RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU) == 0, "integrated graphics start on Low")
	t.check(GameSettings.first_preset(RenderingDevice.DEVICE_TYPE_DISCRETE_GPU) == 1 and GameSettings.first_preset(RenderingDevice.DEVICE_TYPE_OTHER) == 1
		and GameSettings.first_preset(RenderingDevice.DEVICE_TYPE_CPU) == 1, "any other card starts on Medium, as before")
	var low := GameSettings.start_values(null, RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU)
	var same := true
	for k in GameSettings.PRESETS[0]:
		same = same and low["graphics/%s" % k] == GameSettings.PRESETS[0][k]
	t.check(int(low["graphics/preset"]) == 0 and same and low["sound/master"] == GameSettings.option("sound", "master")[2],
		"with no settings file, integrated graphics get every Low value and the other options their defaults")
	var med := GameSettings.start_values(null, RenderingDevice.DEVICE_TYPE_DISCRETE_GPU)
	t.check(int(med["graphics/preset"]) == 1 and med["graphics/view_m"] == GameSettings.PRESETS[1]["view_m"], "a card of its own starts on Medium")
	# A settings file that already holds a preset keeps it, on any card.
	var cf := ConfigFile.new()
	cf.set_value("graphics", "preset", 2)
	cf.set_value("graphics", "view_m", 288)
	var kept := GameSettings.start_values(cf, RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU)
	t.check(int(kept["graphics/preset"]) == 2 and int(kept["graphics/view_m"]) == 288, "a player's saved preset is kept on integrated graphics")
	# A file with only other options (units, sound) is still a first start for graphics.
	var cf2 := ConfigFile.new()
	cf2.set_value("sound", "master", 40)
	var part := GameSettings.start_values(cf2, RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU)
	t.check(int(part["graphics/preset"]) == 0 and int(part["sound/master"]) == 40 and part["graphics/shadows"] == false,
		"a settings file without a preset starts the graphics on the card's preset and keeps the rest")
