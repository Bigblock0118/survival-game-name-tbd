# Questions 2700 to 2710: wording review

Raised by the wording review (asked for by Block, 2026-12-23: "go over names and words to ensure everything is easily understood"; report `docs/report/2026-12-23-wording-review.md`, which has the full table for each group: where it is, the words now, the proposed words and why).
Nothing changes in the game until a question is answered.
Every option changes display text only: item, block, plant and recipe IDs stay, so saves keep loading.
Words Block chose to keep on 2026-12-21 (questions 1780 to 1793) are not asked about again.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2700. **Finish the renames already chosen on 2026-12-21?** Answered (Block, 2026-12-23): (b), apply them all but keep "ret" and "retted" in running text; applied in pull request 524.
      The rename pull request missed some places: "peck" (37 places, chosen "chip"), "grog" alone in text (19, chosen "crushed pottery"), "ret" and "retted" in running text (chosen "soaked and dried (retted)"), "cakes" for copper ingots, "Rope walk" for the rope-making frame once set down, "rafter pole", "sphagnum moss", "Ramps grow", and the digging stick recipes still called improvised and basic.
      Options: (a) **apply them all, with "soften (retting)" as the plain words for retting in running text** (recommended: these follow choices already made); (b) apply them all but keep "ret" and "retted" in running text; (c) leave them.

2701. **One name for one thing?** Answered (Block, 2026-12-23): (a), each its one name as the report lists, the item renamed "Bark pot".
      The bark container is "Bark water container" as an item but "bark pot" in 18 guide lines; recipes named "Grass twine", "Flax cord" or "Rawhide strip" all make the item Cordage, while Twine is another item; Chert rubble and Chert fragments, Cut sod and Sod block, Chimney and Chimney block are each one thing; hide materials mix pelt, hide and skin; "Mullein down" beside "Soft feathers (down)"; "Malachite (copper ore)" puts the old word first; "Retouch" beside "Re-edge"; "Crude stone map" uses a quality word; "daub-packed log wall"; "husked grain"; "Shelter: Shelter"; and a copper shaft step uses "journals".
      Options: (a) **give each its one name as the report lists, with the item renamed "Bark pot"** (recommended: shortest, and what the guide already says); (b) the same, but the guide changed to "bark container" and the item kept; (c) leave them.

2702. **Plain words for how crafting works?** Answered (Block, 2026-12-23): (a), change them as the report lists, and gloss knap, weft and warp once.
      "Stock" and "craft stock" (to "material"), ply and plies (to strands), "dress its distaff", "charge" a crucible (to load), copper in "lots" (to pours), "flesh" a hide, "the grain comes out better", "opened with grog", "crazes", "slakes", "inclusions", "spall", "score lower" (to "make poorer things"), the condition "Dead, sound" (to "Dead and dry"), "stools", "understorey", "saddle", and "cell" outside the crafting grid; knap, weft and warp stay with a gloss the first time each appears.
      Options: (a) **change them as the report lists, and gloss knap, weft and warp once** (recommended); (b) only add glosses and change nothing; (c) leave them.

2703. **Plain words for machines and building steps?** Answered (Block, 2026-12-23): (c), leave them as they are.
      Breastshot, cams and tappets, helve, sash and pitman rod, clutch "dogs" and "the bright half", lantern pinion, cross-trees, windshaft, bedstone and runner, battens, "flush" (shown alone as "C: flush"), gable, courses, sheaf and butts, twill, bevel and bit, "upset a head".
      Options: (a) **change them as the report lists, keeping "cams" with a gloss once** (recommended: the steps still read as real work, in words a player knows); (b) change only what shows in the crosshair box and the guide ("C: flush", breastshot, helve, sash) and keep the recipe step lines as they are, for flavour; (c) leave them.

2704. **Numbers, keys and notation?** Answered (Block, 2026-12-23): (a), keys spelled out ("Hold left click"), percentages, low, even and steep pitch, the shelter tooltip reworded.
      Key badges read "Hold LMB" and "RMB" (63 lines); speeds and quality read as multipliers ("slowed x0.85", "Process modifiers x0.92 (clamped from x0.55)"); roof and rafter pitch reads "1:2, 1:1 or 2:1" with no word for which is steep; the HUD's shelter tooltip says "Structure class" and "tier".
      Options: (a) **spell the keys out ("Hold left click"), show percentages ("85% speed"), add low, even and steep to the pitch, and reword the tooltip** (recommended); (b) the same, but keep LMB and RMB and explain them once in F1 and the guide; (c) leave them.

2705. **Units written into guide text?** Answered (Block, 2026-12-23): (a), the existing unit tags, and the litre and horsepower lines reworded without a number.
      Eleven guide lines write metres, litres or kilometres as words, one writes "0.15 L" and one "about four horsepower", so the US setting doesn't apply to them (the `Units` rule in `CLAUDE.md`).
      Options: (a) **use the existing `{m:}` and `{cm:}` tags, and reword the litre and horsepower lines without a number** (recommended: no code change); (b) the same, but add `{l:}` and `{w:}` tags to `GuideBook` (a small change in `guide_book.gd`) to keep those numbers; (c) leave them.

2706. **Fix text that is out of date?** Answered (Block, 2026-12-23): (a), fix them all; applied in pull request 524 (the compost line was already fixed on main).
      Two lines still say "later in M4.1", the dried cattail root says "Later it can be ground into flour", rotten food "will go into compost later", "Starving to death sends you back to the start" (camps exist now), and pyrite and ochre lie at "the limestone hill" (there are many outcrops).
      Options: (a) **fix them all as the report lists** (recommended: they describe the game as it was); (b) leave them.

2707. **Co-op network words?** Answered (Block, 2026-12-23): (a), plain words first, one guide line on public IP and port forwarding, Tailscale named as a free private network app.
      "Open the port on my router (UPnP)", public IP, UDP port, forwarding, firewall and "use Tailscale".
      Options: (a) **put the plain words first ("Let my router open the way in for players (UPnP)"), add one guide line on what a public IP and port forwarding are, and call Tailscale "a free private network app such as Tailscale"** (recommended: players have to match these words to their router, so they stay, explained); (b) only add the guide line; (c) leave them.

2708. **Options and HUD labels?** Answered (Block, 2026-12-23): (a), a tooltip for each graphics option, hard labels reworded, "MSAA" and "F6 debug" off the screen (the F6 menu itself stays, listed in F1), "Field guide".
      Graphics options such as Ambient occlusion, V-Sync, Render scale and Eye adaptation have no explanation; "Frame target for loading" and "Full grass detail to" are hard to read; anti-aliasing shows "2x MSAA"; the HUD key line advertises "F6 debug" (the item-spawning panel); the guide window is titled "Field Guide" while everything else says "field guide"; the co-op panel says "Co-op (playtest)".
      Options: (a) **add a one-line tooltip to each graphics option (a small change in `options_panel.gd` and `game_settings.gd`), reword the hard labels, drop "MSAA" and "F6 debug" from what is shown, and write "Field guide"** (recommended); (b) the same but keep "F6 debug" in the HUD line while the game is in playtest; (c) leave them.

2709. **Spelling, style and small fixes?** Answered (Block, 2026-12-23): (a), fix them all (the curly quotes and the "Keeping animals" cross-reference were already fixed on main).
      "draft" for draught, "Fertilizers", one page with curly quotes, "Fire spreading" capitalised mid-sentence, three sentences that read oddly (the bark map, the bears, three cords laid), a cross-reference that isn't a link, and "sherds" beside "potsherds".
      Options: (a) **fix them all as the report lists** (recommended); (b) leave them.

2710. **Shorten the longest text?** Answered (Block, 2026-12-23): (a), the Fire page split into "Lighting a fire" and "Keeping a fire" (heat-treating moved to the knapping stones page), the machines page into "Shafts, gears and belts" and "Machines", the inventory and Join help trimmed; recipe names keep their parts in brackets.
      The Fire page is 1,017 words and the machines page 849; the inventory help line and the Join screen's help repeat what the guide has.
      Recipe names carry their whole parts list in brackets (329 of them); the report recommends keeping those, since the craft list shows the parts nowhere else.
      Options: (a) **split the Fire page into "Lighting a fire" and "Keeping a fire" (heat-treating moves to the knapping stones page), split the machines page in two, and trim the inventory and Join help to their first line** (recommended); (b) only split the two guide pages; (c) leave them.
