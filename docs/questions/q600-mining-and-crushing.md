# Questions 600 to 609

Raised by mining and crushing (M8, 2026-12-18). Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

600. **How unsupported mine roofs cave in:** answered by Block (2026-12-18, on a card): **by rock strength.**
     Each rock spans its own width unsupported (granite widest, shale and copper ore narrowest, cracked rock less); past it the roof creaks and drops grit as a warning, then falls as rubble unless a beam frame holds it.
     Built (first draft, `Mining`, branch `claude/project-thread-rro2xr`).
601. **What crushing copper ore gives:** answered by Block (2026-12-18, on a card): **crush, sort, then wash.**
     The maul crushes ore on a stone into crushed ore; picking it over by hand gives rich ore lumps (picked ore, for smelting); washing the crushed ore in a pan or a sluice gives malachite grains.
     Built (first draft, same branch).
602. **How fire-setting cracks hard rock:** answered by Block (2026-12-18, on a card): **fire, then water helps.**
     A fire burned for hours against a rock face cracks the rock near it as it cools; water thrown on the hot rock cracks it deeper.
     Built (first draft, same branch).
603. **Roofs of soil:** answered by Block (2026-12-18, on a card): **(b) soil spans very little and falls as loose dirt.**
     Natural dirt, grass and clay span about half a metre unsupported; past it earth trickles down as the same warning, then the roof falls in as loose dirt, so a tunnel in earth needs a beam frame.
     Placed sod, cut dirt and packed earth never cave in, so built roofs stay up.
     Built (first draft, `Mining.caves`, `span_m` in `data/metal.json`, branch `claude/project-thread-rro2xr`).
604. **Taking a frame down:** answered by Block (2026-12-18, on a card): **(b) taking a beam down checks the roof it held.**
     When a beam run is taken down or falls, the roof over the space it could hold is checked again, so a wide roof creaks and falls after the warning.
     Built (first draft, `Mining.after_frame_gone`, called from `Beams._remove_run`, same branch).
605. **Picked ore and smelting (M9):** answered by Block (2026-12-18, on a card, as question 653): **malachite and native copper.**
     Malachite grains and picked ore smelt, native copper melts down too, and crushed ore must be washed first.
     Built (first draft, `Smelting`, branch `claude/project-thread-al5pth`).
