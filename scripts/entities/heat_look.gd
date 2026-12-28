class_name HeatLook
extends RefCounted
## The colour metal glows at each heat, one table for the metal itself
## (hot_metal.gdshader), the light it throws and the gauge in the target box
## (Block, 2026-12-28, on the forging video: "the metal needs a better heat
## visual probably with a temperature shown in the tip").

## [degrees C, the light it gives]: linear light, past 1 where it blooms.
## Dark below the first, then dull red, cherry, orange, yellow, near white.
const STOPS := [
	[500.0, Vector3(0.0, 0.0, 0.0)],
	[620.0, Vector3(0.09, 0.004, 0.001)],
	[750.0, Vector3(0.36, 0.022, 0.004)],
	[850.0, Vector3(0.8, 0.1, 0.008)],
	[950.0, Vector3(1.2, 0.29, 0.016)],
	[1050.0, Vector3(1.5, 0.53, 0.04)],
	[1150.0, Vector3(1.7, 0.8, 0.12)],
	[1250.0, Vector3(2.1, 1.35, 0.42)],
	[1350.0, Vector3(2.6, 2.15, 1.15)],
]


static func light(t: float) -> Vector3:
	var was: Array = STOPS[0]
	for s: Array in STOPS:
		if t <= float(s[0]):
			var span := float(s[0]) - float(was[0])
			return (was[1] as Vector3).lerp(s[1], 0.0 if span <= 0.0 else clampf((t - float(was[0])) / span, 0.0, 1.0))
		was = s
	return was[1]


## The same for the shader: xyz the light, w the heat.
static func shader_stops() -> PackedVector4Array:
	var out := PackedVector4Array()
	for s: Array in STOPS:
		var v: Vector3 = s[1]
		out.append(Vector4(v.x, v.y, v.z, float(s[0])))
	return out


## As a colour on the screen (the gauge, the number, the light it throws):
## cold metal is a cool grey.
static func colour(t: float) -> Color:
	var v := light(t)
	var most := maxf(1.0, maxf(v.x, maxf(v.y, v.z)))
	var c := Color(v.x / most, v.y / most, v.z / most).linear_to_srgb()
	return Color(0.42, 0.44, 0.47).lerp(c, clampf((t - 480.0) / 180.0, 0.0, 1.0))
