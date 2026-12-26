# A 2 block tide and bigger storm waves (2026-12-26)

Asked for by Kyle: "lets make the tide move 2 blocks now" and "bigger waves and swells in the deep sea with bad weather".

## The tide

- The sea now falls 2 m at full and new moon and 1 m at the half moons (`data/climate.json` "tides"; 1 m and 0.5 m before).
- What the falling tide leaves dry (aiming, animals, building a tidal weir) and breath under water were written for one metre and now follow however far the tide falls (`Sea.water_left`, `PlayerSurvival.head_under`).
- A river's last reach keeps 0.3 m of water for swimming and aiming too, as it is drawn (`Sea.RIVER_KEEPS_M`).
- Sea animals left by the tide look 48 m round them for water (32 m before), since wider flats fall dry.
- After a 6 hour skip the sea takes about 22 seconds to move 1.3 m, at the same speed as before.

## The waves

- Crests stand up to 3 m over still water in a gale (1.2 m before) and about 2.1 m in a thunderstorm, and the waves are twice as long; calm weather is nearly unchanged.
- They still stand only over deep water: nothing changes along the beach.
- Swimmers are carried up and down with the water (`SeaWaves.rise_mps`), since a storm sea rises faster than anyone swims.
- A canoe tips at a steeper wave (0.2 instead of 0.15), so bow on to the waves it is still never rolled over in a gale, and from the side it is.
- Swimming sea animals rise and fall with the waves, so no trough leaves a fish in the air, and aiming at them follows (`SeaWaves.lift_of`).
- Floating items stay at the still surface as before (question 3804).

No save change.
Not seen on a graphics card yet.

An empty canoe now goes up and down with the tide as well as the waves (`Canoes.sea_lift`).
It used to be drawn at the height the tide had when it was left, so once the tide had turned a wave could stand over it (seen in a test tour on Kyle's PC).
Aiming at it, opening it and getting in use the same height, and on a flat at low water it lies on the bed.

Kyle's test copy showed a straight wall of dark, streaky water beside a sand shore (2026-12-26).
No storm wave stands there: on three measured shores the waves begin 60 m out.
Kyle says it only shows when he flies fast.
The cause is the water's flow map, which also says where the tide goes: it covers 1024 m round the player and is built a little each frame, a minute or more in a busy one.
Past its edge the shader drew its last row on for ever, so the shore line there became a straight step from high water to low, 2 blocks tall with the new tide (reproduced with the shader alone, in a software render).
Past the edge the shader now takes water at the sea's height as the sea, and near the edge the next map is built at its full 2 ms a frame instead of waiting for spare time.

Kyle's next pictures showed a row of white spikes off a beach and behind it (2026-12-26: "broken water").
How much of a wave stands at a spot went only by the depth there, so where deep water lies right beside sand a full storm wave stood one block out and was cut off at the shore; the bigger waves made it plain.
Waves now die down over 24 m before any shallows, in the water that is drawn and in what swimmers, boats and fish feel.
A steep shore drawn with the shader alone in a software render had such a cut-off wave before and has none after; the spikes themselves were not seen again on a graphics card yet.
Building the map costs about 0.16 s more in all, spread over many frames.
