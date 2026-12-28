# Tip wording (2026-12-28)

Block, playing test build 7: "most of the text in the tips screens arent worded right".

Rewritten in plain sentences, with no change to what any tip says to do:

- the loading screen tips (`scripts/ui/loading_screen.gd`);
- the death screen tips (`scripts/ui/death_screen.gd`);
- the controls tip a new world opens with (`scripts/ui/start_tips.gd`);
- the next-step hints in the tips box that a player can still see, from the fire onwards (`scripts/ui/progress_hints.gd`);
- the three tips shown when a weave, a pot or a knapping job is chosen (`scripts/main.gd`).

The numbered start steps are not touched here: pull request 1054 rewrites them.

One tip also changed in substance: the loading screen's "Lay a material on a rock or stump" now says Shift+right-click, since a plain right-click places clay or rubble as ground.
