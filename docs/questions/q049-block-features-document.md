# Questions 49 to 57, 70 to 74

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by Block's features document (2026-12-16; the designs are decided, these details are not):

49. **Answered (Block, 2026-12-16): build the four Stone Age tiers now.** Was: when maps come: which milestone?
    Suggested: the crude stone, bark and wooden slab tiers in M5 with pigments and painting (marking already leads toward maps there), the bound multi-page Stone Age maps in M6 or with M8 travel, and better tiers in each later age.
50. **The off-hand:** answered by Block (2026-12-16): **a real off-hand slot for general use** ("the off hand slot needs to be implemented"); built on the maps branch, holding any item not marked `two_handed`.
    **Answered by Block (2026-12-16): two-handed work is blocked, not slowed, while the off-hand is full** (as built), with realistic logic for what takes both hands: digging stick, spade, hafted axe, fire and bow drills, spear, leister, and any braced or two-hands-on-the-tool action; eating, drinking, using a flake or knife and placing small items stay one-handed (see "Maps").
    Block noted that some actions are already thought of as one- or two-handed; the code had no such list before the maps branch.
51. **Shelter classes:** answered by Block (2026-12-16): **none, covered, partial, shelter and solid shelter,** with rules for openings, room size and heating, cellars, smokehouses and player feedback (see "Shelter classes" under M5).
    Whether the planned shapes (posts, beams, roof pieces, panels) count as components under the "no large placeable pieces" rule wasn't part of the answer; they are read that way for now.
52. **Season details:** answered by Block (2026-12-17): **about 28 game days a season** (a year is under four months of play time), and **weather (rain and snow) comes with seasons in world generation phase 2**, since precipitation follows the season.
53. **When food cleanliness comes:** answered by Block (2026-12-17): **in M5**, where split-plank cutting boards and ground and polished stone surfaces exist; butchering on the bare ground counts as a dirty surface.
54. **Soil data, how early:** answered by Block (2026-12-17): **now, in world generation**: each column gets its base soil traits (quality, hardness, nutrients, moisture, drainage) as its chunk generates, with the data shape in `data/`, ready for farming.
    With the endless map (question 36) this avoids patching saved ground later.
    Built on main: `data/soil.json`, `VoxelWorld.soil_ground`, `Soil.traits`; nothing reads it until farming.
55. **Husbandry species and products:** answered by Block (2026-12-17): **follow the real order.** In M5: pen captured young wild boar and small game (meat, fat, hides), tame dogs, and keep penned fowl for eggs.
    Later in the Stone Age: Neolithic goats, sheep and cattle, with milking.
    Woolly sheep come with the Bronze Age.
56. **Wear slots:** answered by Block (2026-12-16): **keep the face or scarf slot** (nine slots).
57. **When clothing condition and mobility arrive:** answered by Block (2026-12-16): **add more now**: clothing wear (condition) and mobility come with the equipment screen, together with the warmth and wetness effects (reading of Block's "add more").
70. **Map coverage per tier:** answered by Block (2026-12-16): **keep the proposed sizes**; future tiers roughly double useful coverage each age, with an age's early maps smaller and less convenient (see "Maps").
71. **Marking pace and sight:** answered by Block (2026-12-16): **scale strokes and range with tier** (low tiers shorter range and more strokes), within a believable visual distance for the era.
    Built as 8/24 m, 6/32 m, 5/48 m, 4/64 m (tuning).
72. **What each tier records:** answered by Block (2026-12-17): **as built, plus worn trails on the better maps.** Stone shows water, bare rock and hills; bark adds forest; the slab and bound maps add your fires, storage and traps, and also draw the trails worn into the ground (see "Trails from packed ground").
    The stone map doesn't show forest.
    Built on main. `Maps._record_trails` records worn paths on tiers that support trails and `MapCanvas` draws them as dashes.
73. **Map damage:** answered by Block (2026-12-16): **lower tiers lose quality over time and can be touched up; higher tiers lose quality only when you die carrying them**; wetness and fire optional later (see "Maps").
74. **Two-handed maps:** answered by Block (2026-12-16): **by tier, size and weight**: stone and bark two-handed, the slab in the off-hand, bound maps two-handed (as built).
