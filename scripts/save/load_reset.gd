class_name LoadReset
extends RefCounted
## What the running game remembers about the world it is in, but never saves:
## loading a save into it (F9) drops these, so nothing of the world left
## behind is carried into the loaded one (from Gemini's review, 2026-12-28).
## A hand line that was down came back in a world where it was never cast, a
## minute of fire spread went on rolling for fires that weren't there, a pack
## of wolves kept its plan, and the tide and the day's strandings compared
## the loaded hour with the hour left behind.
## Caches that look again by themselves (keyed by `VoxelWorld.edit_count`,
## which a load bumps) and switches of the session (budgets, the host's debug
## switch) aren't here. A new one that holds something about players, things
## or hours goes in `keys`, unless its own `from_save` drops it.


static func keys() -> Array[String]:
	return [
		LineFishing.META,        # lines out in the water
		WolfPacks.META,          # each pack's plan
		AnimalSenses.META,       # how fast each player was going
		AnimalSenses.COVER_META,
		Animals.SPAWN_META,      # species still to be spawned round players
		Animals.FAR_META,
		FireSpread.JOB_META,     # a minute's spread still rolling
		"wild_fires",
		FireEmbers.TELL_META,    # when each player was last told of embers
		Strandings.META,         # the day last rolled
		TideWatch.META,          # which way the tide ran for each player
		FloatingItems.SCAN_META,
		"cave_air",              # the air where each player stood
		"footprint_actors",
		"footprint_wet",
		"footprint_rain",
		"smith_sites",           # how many camps the first smith was looked for among
		"settle_acc",
		"camp_visit_acc",        # how long until a camp is asked again whether it sends someone (CampVisits)
		BlockPrank.TIMERS,
		Arrivals.META,           # joined players' held moves
		LookPitch.META,          # where each player was looking
	]


static func forget(a: GameAuthority) -> void:
	for k in keys():
		if a.has_meta(k):
			a.remove_meta(k)


## What a player carries that is told in this computer's running time (when they
## last swung, sipped, turned the spindle or the wheel). It is saved with them,
## and after the game was started again that time can lie hours ahead of now:
## everything it paces was refused as too soon until the game had run that long,
## so the spindle was dead for two hours after a two-hour evening. Called for
## everyone a save brings (GameAuthority.from_save) and for a player who comes
## back to a co-op game (NetSync.join_player). A new such stamp goes in here.
static func restart_clocks(p: Dictionary) -> void:
	p["last_swing"] = -100000
	p["last_sip"] = -100000
	for k in ["spin_ms", "wheel_ms", "line_cast", "toss_ms", "fishing", "milking"]:   # Spinning, SpinningWheels, HarpoonLines (the cast still being drawn), WindToss, LineFishing, HandMilking
		p.erase(k)
