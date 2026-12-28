# Trails in the snow

109701. **How deep do trails get and how long do they last?** Built: snow from 5 cm takes a path; the first walk presses it down by half, each later one by a tenth more, to 85%; it fills by half of any new snow and 0.15 cm an hour of drift ("snow_trail" in `data/climate.json`). Why: a path walked daily stays open, one walked once is gone in a few days or one good snowfall. **As built until a playtest (Block's rule, 2026-12-24).**

109702. **Should a trodden path be easier to walk than untouched deep snow?** Options: (a) slow by the snow left in the path, so breaking a trail to the woodpile pays off (recommended, since it gives trails a use); (b) keep trails for looks and tracking only. **Answered by Kyle (2026-12-28): (a), "Yes, faster on trails".** Built (`SnowTrails.walk_ease`): the path is read just ahead of the feet, so breaking a new one is as slow as before.

109703. **At what depth does snow hide the grass?** Built: pressed down from about 4 cm, gone from 20 cm, and then it can't be pulled either (`bury_cm` in `data/plants.json`). Why: the shorter grass is covered by about then, and the taller bends under the weight. **As built until a playtest (Block's rule, 2026-12-24).**
