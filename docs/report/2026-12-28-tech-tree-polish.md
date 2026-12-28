# Report: polishing the tech tree page

Asked for by Block, 2026-12-28: "I like the current style, it just needs polishing, the tech tree needs a lot more polishing then the inventory system".

## How it looks

- The tree takes the whole book: the guide's page list is hidden on this page, and Contents brings it back.
- The column of sixteen buttons is one bar over the tree, with the segments in one drop-down.
- Columns are named by their step from the start.
- Boxes are rounded cards filled by their state, with a larger picture and name; made boxes carry a tick and what can be made now glows.
- Lines have arrows, are dashed for a tool, and fade when they cross columns.
- The key runs along the foot of the tree instead of a paragraph under it.
- A picked box opens a card beside the tree, with the way there one step a line with pictures.
- The page no longer runs off the bottom of the book (at 1920x1080 the old one cut off its last buttons and text).

## What it covers

Block on the look (2026-12-28): "That looks good, the goal is to keep it covering all progression, but still be easy enough to follow to be useful without much effort. If that holds true with the actual in game systems I'm happy."

Checking it against the game's systems found the tree did not show most of bronze and iron, because those things are the copper items with another metal on them, and stations and gates live in code rather than in recipes.

- Added: black tin sand, washing and smelting tin, bronze, the bronze pick, hammer and tools, iron ore behind the bronze pick, the bloomery, the forge hearth, the iron bar behind the bronze hammer, iron tools, the updraft kiln, quicklime, lime putty, coke, the log raft and the dugout canoe.
- Fire drills, the workstations (drying rack, soaking jar, quern, spindle wheel, loom, pot bellows) and the mills and grindstone are boxes without asking for finished goods.
- Not in the tree: food and farming; hunting gear and hauling are under "Show finished goods".
- Fixed: copper takes crushed and picked ore, grains or nuggets with charcoal, a crucible, a mould and tongs (any one of the sources is enough); a copper head is cast, where the tree had drawn it forged from a bar, which is iron's way.
- Easier to follow: a long way folds its finished steps into one line, and the crucible's line goes only to the copper ingot.
- A bronze or iron thing now counts as found from the moment it lands in the inventory; things already stored away in an older world count once picked up again.

## Status

First draft on main (pull request 1128).
