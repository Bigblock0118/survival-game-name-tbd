class_name FirePots
extends RefCounted
## Clay cooking pots wear out over open flames (asked for by Block,
## 2026-12-18, question 633: a fireclay cooking pot that lasts longer over
## flames). A fireproof pot's item has "flame_life_h": the game hours it can
## stand over a burning fire (not embers) before the heating and cooling
## cracks it. The stack counts its hours in "flame_h". A hard-fired pot lasts
## hard_mult as long, a soft-fired one soft_mult. Fireclay, opened with grog,
## lasts four times as long as a plain clay pot (data/items.json). Numbers:
## data/fire.json "pot_wear".

const KEY := "flame_h"


static func cfg() -> Dictionary:
	return Fires.cfg()["pot_wear"]


## Game hours over flames this pot can take in all (0 = never wears).
static func life_h(st: Dictionary) -> float:
	var l := float(GameData.item(str(st.get("item", ""))).get("flame_life_h", 0.0))
	if bool(st.get("fire_hard", false)):
		l *= float(cfg()["hard_mult"])
	elif bool(st.get("fire_soft", false)):
		l *= float(cfg()["soft_mult"])
	return l


## 0-1 how worn by the fire.
static func worn(st: Dictionary) -> float:
	var l := life_h(st)
	return clampf(float(st.get(KEY, 0.0)) / l, 0.0, 1.0) if l > 0.0 else 0.0


## `dt` hours over flames. True when the pot cracks.
static func wear(st: Dictionary, dt: float) -> bool:
	var l := life_h(st)
	if l <= 0.0 or dt <= 0.0:
		return false
	st[KEY] = float(st.get(KEY, 0.0)) + dt
	return float(st[KEY]) >= l


## A note for the pot's line once the fire has marked it.
static func tag(st: Dictionary) -> String:
	var w := worn(st)
	if w >= float(cfg()["warn_from"]):
		return " (fine cracks from the fire: it will break soon)"
	if w >= 0.25:
		return " (fire-worn %d%%)" % roundi(w * 100.0)
	return ""
