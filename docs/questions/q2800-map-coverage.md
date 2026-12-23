# Questions 2800 to 2809: maps that cover much more ground

Raised by Block's 2026-12-23 ask: "make all maps much larger."
Read as the in-game maps (the four Stone Age tiers, the minimap and the map screen) covering much more ground; the world itself is already endless.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

What the maps cover now (`data/maps.json`, Block's question 70): a page is stone 96 to 160 m, bark 128 to 224 m, slab 192 to 320 m and bound 256 to 512 m a side by quality, over 12, 16, 24 or 32 squares a side, so a square is about 13 to 16 m.
A live map stops marking when you walk off its one page, and the minimap draws the whole page in 210 px.
This changes Block's own question 70 answer (keep the Stone Age sizes), so it needs only his say.

Measured on main bba259f0 in this container (Godot 4.8 headless, a fully marked slab page; the numbers grow with marked squares):

- Drawing a page costs about 14 microseconds a marked square: 8 ms for a full 24 x 24 slab page, 50 ms at 64 x 64, 240 ms at 128 x 128.
  The minimap redraws the page each time the live map marks (every 4 m walked), so a well-marked slab page is already a few-millisecond hitch a step on main.
- `Maps.view` copies and scans the page every frame for the minimap: 42 microseconds at 24 x 24, 0.5 ms at 64 x 64, 1.7 ms at 128 x 128.
- A full page in the save: 0.6 KB compressed at 24 x 24, 2.3 KB at 64 x 64, 6.5 KB at 128 x 128.
  Co-op sends the changed map with the player (compressed), so about the same per live step.

2800. **How much more ground should each page cover?**
     **Answered by Block (2026-12-23): (a) 4 times wider, same detail.** Built: pages 4 times as wide with 4 times the squares, the page drawn in kept tiles (`docs/design/maps.md`).
     Options were: (a) **4 times wider, same detail** (recommended): stone 384 to 640 m, bark 512 to 896 m, slab 768 to 1280 m, bound 1024 to 2048 m a page (4 pages), with 48, 64, 96 and 128 squares a side so a square stays about 13 m; the page drawing is reworked first (the ground kept as a picture and only changed squares drawn again, the view no longer copied every frame), which also removes today's minimap hitch; (b) 4 times wider, coarser squares: same sizes and square counts as now, so a slab square is about 53 m and rivers and woods turn blocky, no rework needed; (c) 2 times wider, same detail: stone 192 to 320 m up to bound 512 to 1024 m; (d) bigger on screen instead: coverage as now, the minimap and map screen drawn larger.
2801. **What should the minimap show once a page is that big?**
     **Answered by Block (2026-12-23): (a) about 256 m round you**, with zoom and drag on the map screen. Built (`settings.minimap_m`).
     Options were: (a) **about 256 m round you** (recommended), scrolling with you over the page, and the map screen (M) gets mouse-wheel zoom and drag; (b) about 128 m round you, same zoom and drag; (c) the whole page, as now.
2802. **What should a live map do when you walk off its page?**
     **Answered by Block (2026-12-23): (b) start the next page by itself.** Built: bark and slab maps lay their next page edge to edge with the first and turn to the page you are on (`auto_pages`); this changes the roadmap's plan that self-turning pages wait for later ages.
     Options were: (a) **stop marking, as now** (recommended: pages that follow you are planned for the later ages in `docs/roadmap/maps.md`, and a 1 km slab page rarely runs out); (b) start the next page by itself: bark and slab maps get several pages, the next laid beside the last, the minimap showing the page you are on; (c) slide the page along with you, forgetting the land that slides off its far side.
2803. **Sight and strokes stay as Block set them (question 71: stone 24 m up to bound 64 m)** unless Block says otherwise: with bigger pages a live map fills a strip as wide as twice its sight as you walk.
     Seeing further from high ground is a possible later addition, not proposed here; it would read far land from the generator's data rather than filling chunks, to avoid hitches.
      **Answered by Block (2026-12-23): (c), keep the sight as set now; seeing further from high ground is a later addition.** Not built: the live sight stays as it was set.

2804. **How many pages should bark and slab maps hold before they're full?** (Raised by the answer to 2802.)
     **Answered by Block (2026-12-23): (a) bark 4, slab 9**, as built (`auto_pages` in `data/maps.json`); a full map marks no new land and the stroke says to make another map.
     Options were: (a) **bark 4, slab 9** (recommended: the better map holds more, and a limit keeps a map something you make and carry); (b) bark 2, slab 4; (c) no limit (each full page adds about 4 KB to the save).
