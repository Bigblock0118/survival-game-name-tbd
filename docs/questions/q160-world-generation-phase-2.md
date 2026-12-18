# Questions 160 to 164, 166

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by world generation phase 2, step 3 (the endless map):

160. **How far latitude runs:** answered by Block (2026-12-17): **about 5 km each way** from the temperate start; north (-z) gets colder up to arctic, south warmer.
     Read through `Climate.latitude_at` (the seasons thread's hook).
161. **Rivers on an endless map:** answered by Block (2026-12-17): **drainage basins after strips.** First one river per 512 m strip running north to south forever with streams joining it (as built now), then drainage basins about 2 km across, where streams join rivers that run downhill into a lake, in any direction.
     Drainage basins first draft built on `claude/worldgen-drainage` (Block said go ahead, 2026-12-18): the strips stay only in the first 1024 m map, whose rivers now drain into the start basin's lake.
162. **Rocks and ore now:** answered by Block (2026-12-17): **add sandstone, shale and copper ore** (malachite-stained rock, with textures) along with folding and faulting today's limestone, chert and granite, so M8 prospecting has real surface signs.
     Tin and iron come with their ages.
     Built, first draft, on `claude/worldgen-endless-map` (`Geology`).
163. **What the new rocks are for before metal:** answered by Block (2026-12-18): **all three:** sandstone beds quarried into grinding slabs, shale split into flat slabs for hearths and paving, and malachite ground into green paint (with the pigments).
     Built (branch `claude/project-thread-c6touw`): breaking sandstone sometimes frees a whole slab (12%), breaking shale often splits off a shale slab (30%) that is laid as `shale_paving` (a flat floor piece), a fire laid on paving is a hearth whose embers last 1.5 times as long, and malachite grains or copper ore grind into malachite powder for malachite green paint.
164. **What lies past the 5 km latitude limit:** answered by Block (2026-12-17): **the land keeps going and the climate stops changing.** North stays arctic and south stays warm past 5 km; the map opens about 8 km each way (single-precision positions start to show beyond that).
     Built, first draft, on `claude/worldgen-no-edge`.
166. **Should rivers and streams change with the seasons and the weather?** Answered by Block (2026-12-18): **the current changes, levels stay**: spring melt and rain raise the current and summer lowers it; water levels stay the same.
     Built (first draft) on `claude/worldgen-dams` (`WaterPower.flow_mult`: spring x1.4, summer x0.7, autumn x1.0, winter x0.85 at the middle of each season, eased between, raised by the last day's rain; numbers in `data/survival.json` "water" "power" "seasonal").
