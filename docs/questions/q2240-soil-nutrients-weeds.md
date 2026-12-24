# Questions 2240 to 2245

Raised by building three soil nutrients, crop rotation and weeds (Block, question 2211, 2026-12-22: "three nutrients plus weeds"; `docs/design/farming.md`, report `docs/report/2026-12-22-soil-nutrients-weeds.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2240. **What should the plot call its three nutrients?** The first draft shows "nitrogen, phosphorus, potassium", as Vintage Story does (N, P, K).
      Stone Age people had no such words.
      Options: (a) **keep nitrogen, phosphorus and potassium** (recommended: clear, what players of farming games know, and the guide can explain them); (b) folk names that say what each does, such as "leaf", "root" and "ash" strength; (c) letters only (N, P, K).
      **Answered by Block (2026-12-23): (b), folk names that say what each does: leaf, root and ash strength.** First draft on main (pull request 706): leaf strength for nitrogen (`n`), root strength for phosphorus (`p`), ash strength for potassium (`k`, what wood ash gives back), in the plot reading, the harvest message and the field guide; the keys stay `n`, `p` and `k`.

2241. **Which nutrient does each crop feed on, and what does each fertilizer give?** The first draft (`feeds` in each crop in `data/plants.json`, `mix` in `data/soil.json` farming fertilizers): einkorn wheat, barley and nettles feed on nitrogen, flax and dandelions on potassium, ramps on phosphorus; wood ash is mostly potassium (no nitrogen), manure mostly nitrogen, bone meal phosphorus, compost a little of all three.
      Each crop's draw went up about half (einkorn 0.08 to 0.12), since it now falls mostly on one nutrient.
      Options: (a) **keep these** (recommended: grain needs nitrogen most, ash is potash, bones are phosphate, and it leaves a rotation of grain, flax and ramps); (b) change them (say which).
      **Answered by Block (2026-12-23): (a), keep these matches.** Built as the first draft already is (PR 494).

2242. **Should pulled weeds give an item?** Pulling and hoeing weeds gives nothing now.
      Options: (a) **pulled weeds give a "weeds" item (green waste: compost, or feed for kept goats and sheep), with its own icon** (recommended: it closes the loop with the compost bin); (b) nothing, they rot where they fall.
      **Answered by Block (2026-12-23): (a), pulled weeds give a "weeds" item.** First draft on main (pull request 706): pulling or hoeing gives 4 weeds for a whole plot, part items carried to the next pull; they go on the compost bin and feed kept goats and sheep; icon and ground model approved by Block after a preview (2026-12-24).

2243. **Should weeds show on the plot?** Weeds are read from the crosshair box and the plot reading now, but not drawn.
      Options: (a) **small weed tufts drawn on a weedy plot, more as the weeds grow, through the tall grass tufts' meshes** (recommended: the player sees a plot needs weeding without looking at it closely; art shown as a preview first); (b) only the reading.
      **Answered by Block (2026-12-23): (a), draw weed tufts on a weedy plot.** First draft on branch `claude/weed-tufts-1798104950` (pull request 783): the tall grass tufts drawn on the plot, more and taller as the weeds grow; look approved by Block after a preview (`previews/weeds/weed_tufts_v1.png`, 2026-12-24).

2244. **Should weeds take nutrients too?** Weeds now only slow the crop (its growth and so its yield).
      Options: (a) **no, slowing the crop is enough** (recommended: one clear effect, easy to read); (b) a weedy harvest also draws more from the plot.
      **Answered by Block (2026-12-23): (a), no, slowing the crop is enough.** Built as the first draft already does.

2245. **What happens to a plot left unsown for a long time?** Weeds grow only on a sown plot, and a fallow plot stays tilled soil for ever.
      Options: (a) **a fallow plot slowly weeds over too, and after a season untended turns back to grass** (recommended: real fields go back to meadow, and it makes resting a plot a choice with a cost); (b) leave fallow plots as they are.
      **Answered by Block (2026-12-23): (a), a fallow plot weeds over, and after a season turns back to grass.** First draft on main (pull request 706): an unsown plot weeds over at half a sown plot's pace, and one nobody tills, sows, harvests, weeds, waters or feeds for a season (28 game days) with no crop standing goes back to grass.
      Block added (2026-12-23, in the thread): a fallow plot should regain nutrients too. It does at the first draft's pace (half the loss back every 20 game days); how fast is question 4010 (`docs/questions/q4010-fallow-plots.md`).
