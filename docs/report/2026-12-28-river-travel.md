# River travel by boat (2026-12-28)

Asked for by Kyle; pull request 1086, Claude Code (Opus 5.6).

On main a boat with someone in it already drifted with the current and down one block steps.
Drifting canoes and rafts down the rivers of three test worlds, with nobody paddling, showed what was missing: a boat went sideways, jumped down waterfalls of up to 4 m in one frame, and hung for good at the lip of the 5 and 6 m ones.

What is new (`RiverRuns`, `docs/design/canoes.md` "On a river"):

- the bow swings downstream while nobody paddles or turns, and a boat glides on over small still pools;
- steps are ridden down smoothly; lying across the current in rapids rolls a canoe or hide boat, with a warning first (Block, question 3564 (b));
- a waterfall is heard from 45 m and throws everyone and the load out of any boat, which floats on in the pool below;
- no boat can be paddled up a waterfall.

River generation, the save format and the save version are unchanged.
In two test worlds a drifting canoe went over all 8 waterfalls tried, of 3 to 6 m, as described, and drifting rafts reached the lakes the rivers run into.
Not checked: a trip on a graphics card, in co-op, or on the longer rivers of pull request 1083.
