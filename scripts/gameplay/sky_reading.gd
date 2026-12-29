class_name SkyReading
extends RefCounted
## Reading the sky for the way (Kyle, 2026-12-24: finding your way at sea by
## landmarks and stars; no compass on the screen). I aimed at the open sky
## gives the character's thought on what they look at: the still star over
## north, the groups that turn round it, or the sun's side of the sky. Look
## only, read from SkyLight, so it says the same as the sky draws.

const POLE_DEG := 6.0      # how near the still star the aim must be
const GROUP_DEG := 9.0     # how near a star of a group
const SUN_DEG := 30.0      # how near the sun
const UP_DEG := 15.0       # how far above the horizon counts as looking at the sky


## The thought for looking along `look` at game time `hours` from world z,
## with `night` the stars' strength (SkyLight.state "stars") and `overcast`
## the cloud (0-1). "" when there is nothing to say. `decl` is the sun's
## declination as drawn (NAN reads the data's), and `reads_rise` is true once
## the player has read a line of standing stones (Ruins): the morning sun's
## place on the horizon then also tells the season.
static func line(look: Vector3, hours: float, z: float, night: float, overcast: float, decl := NAN, reads_rise := false) -> String:
	look = look.normalized()
	if rad_to_deg(asin(clampf(look.y, -1.0, 1.0))) < UP_DEG:
		return ""
	var way := _way(look, hours, z, night, overcast, decl, reads_rise)
	var season := WinterSigns.sky_thought(hours)   # "" outside autumn
	return season if way == "" else way if season == "" else "%s %s" % [way, season]


## What the sky says of the way, looking up along `look`.
static func _way(look: Vector3, hours: float, z: float, night: float, overcast: float, decl: float, reads_rise: bool) -> String:
	var sun := SkyLight.sun_dir(fposmod(hours, 24.0), decl)
	if sun.y > 0.0:
		if overcast > 0.7:
			return "Cloud hides the sun. No telling which way is which."
		if _deg(look, sun) > SUN_DEG:
			return ""
		var noon := float(SkyLight.cfg()["sun"]["noon_hour"])
		var hour := fposmod(hours, 24.0)
		if absf(hour - noon) < 1.0:
			return "The sun stands at its highest, due south. North is behind me."
		if hour < noon:
			if reads_rise:
				return season_line(float(SkyLight.cfg()["sun"]["declination_deg"]) if is_nan(decl) else decl)
			return "The sun climbs out of the east. By midday it will stand in the south."
		return "The sun is sinking toward the west. It stood in the south at midday."
	if night < 0.3 or overcast > 0.6:
		return "Cloud hides the stars. No telling north tonight."
	var lat := SkyLight.star_lat_deg(z)
	var turn := SkyLight.star_turn(hours)
	var best := ""
	var best_d := INF
	var pole := ""
	for st in SkyLight.named_stars(turn, lat):
		var dv: Vector3 = st[0]
		var dd := _deg(look, dv)
		if pole == "":
			pole = str(st[2])
			if dd < POLE_DEG:
				return "%s. The others turn round it all night; north lies right under it. Here it stands %s." % [pole, _height(lat)]
			continue
		if dd < GROUP_DEG and dd < best_d:
			best_d = dd
			best = str(st[2])
	if best == "The Plough":
		return "The seven stars of the Plough. The last two of its pan point to the still star, over north."
	if best == "The W":
		return "The W of five stars, across the still star from the Plough. North lies between them."
	return "Stars wheel round one still star over north. Find it and I have my way."


## Where the sun came up this morning, read as the standing stones teach
## (Ruins): far north of east near midsummer, far south of it near midwinter,
## due east at the spring and autumn turns.
static func season_line(decl: float) -> String:
	var r := Ruins.rise_dir_at(decl)
	var north := rad_to_deg(atan2(-r.y, r.x))   # degrees north of due east
	var full := rad_to_deg(atan2(-Ruins.rise_dir(false).y, Ruins.rise_dir(false).x))
	var k := north / maxf(full, 1.0)
	if k > 0.8:
		return "The sun came up far round to the north-east, as far as the stones' line for midsummer. The longest days are here."
	if k > 0.3:
		return "The sun came up north of east, short of the midsummer stone. Late spring or late summer, then."
	if k > -0.3:
		return "The sun came up nearly due east. Spring or autumn is turning; day and night are near even."
	if k > -0.8:
		return "The sun came up south of east, short of the midwinter mark. Late autumn or late winter."
	return "The sun came up far round to the south-east, as the stones mark for midwinter. The shortest days are here."


static func _deg(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(acos(clampf(a.dot(b), -1.0, 1.0)))


## How high the still star stands, in fists held at arm's length (about ten
## degrees each), as a person would measure it.
static func _height(lat: float) -> String:
	var fists := int(round(lat / 10.0))
	if fists <= 1:
		return "barely a fist above the sea"
	return "about %d fists above the horizon" % fists
