# Questions 2310 to 2319: M6 early camp storage

Raised by Block's playtest (2026-12-22): collecting useful materials fills the inventory, loose ground storage is messy, and baskets are used as worn inventory rather than camp stores.
Block chose a combination of placed containers and organized material piles/racks (PR 497); the following choices remain open.
Claude Code handed storage to Codex in PR 499 (`docs/handover/storage-for-codex.md`).
These are proposals, not decisions or built features. Fire questions 2300 to 2303 are separate (PR 495).

2310. **Which stationary container should be the first practical camp store?**
      (a) **Promote the existing lidded bark box** (recommended): 3 bark, 2 root lashing from a spruce root, 6 slots, optional pitch; keep wearable baskets at 6 slots and the existing 16-slot coiled basket as a larger upgrade.
      (b) Make the coiled grass storage basket cheaper: proposed 12 cut grass and 3 twine instead of 24 and 6, retain its carving step and 16 slots; no new item.
      (c) Keep existing recipes and use a spare wearable basket (6 slots) as the first camp container.
      If a different recipe or capacity is wanted, specify it before implementation.
      **Answered by Block (2026-12-22): (a), Existing 6-slot lidded bark box as the first dedicated camp store, recipe and other capacities unchanged. Approved; implementation separate.**

2311. **How should a player set down a worn basket?**
      (a) **Add a "Set it down" action beside the back slot in inventory** (recommended), using the same valid aimed placement and authority rules as right-clicking from the hotbar, preserving its contents.
      If placement is refused, the basket stays equipped with its contents and the player sees why.
      (b) Keep the hotbar transfer as the only route, but teach it explicitly.
      (c) Add a different direct interaction (name the gesture).
      **Answered by Block (2026-12-22): (a), Set it down button beside the back slot, contents preserved. Approved; implementation separate.**

2312. **What should Q / Ctrl+Q do to a placeable container?**
      (a) **Keep Q as the ordinary drop, but explain that right-click places a container as openable storage** (recommended); preserve the distinction between dropping items and intentionally placing storage.
      (b) Q places a selected placeable container as storage on valid ground; Ctrl+Q remains bulk item drop, with placeable containers exempted from bulk dropping (specify fallback if placement is refused).
      (c) Both Q and Ctrl+Q place storage (define the behaviour for multiple containers and invalid spots).
      The existing right-click placement remains available.
      **Answered by Block (2026-12-22): (a), Keep Q as ordinary drop, explain RMB places usable storage. Approved; implementation separate.**

2313. **How much storage discoverability feedback should be added?**
      (a) **All proposed feedback fixes** (recommended): honest target hint using the same placement checks as authority (top face, reach, occupancy, tall grass); one clear tip on first equipping a basket; correct controls help and storage guide, including the worn-to-placed path.
      (b) Honest target hint and guide/help text only; no first-equip tip.
      (c) Help/guide text only.
      Kyle's rule requiring tall grass to be pulled or cut before placing remains; no auto-clearing is proposed.
      **Answered by Block (2026-12-22): (a), All proposed feedback fixes; tall grass must still be cleared. Approved; implementation separate.**

2314. **Do we need specialized material stockpiles beyond the existing piles?**
      (a) **Improve existing ground piles and woodpile usability first, then playtest** (recommended); ask again about dedicated stockpiles if stones, poles, clay or other bulk materials still cause clutter.
      (b) Build dedicated stockpiles for selected materials now, using existing systems where possible; choose materials, recipes, shapes and capacities in a follow-up question before code.
      Do not duplicate wood storage or racks; existing tool and clothes racks keep their purposes.
      **Answered by Block (2026-12-22): (a), Improve existing ground piles and woodpiles first, then playtest before dedicated stockpiles. Approved; implementation separate.**

2315. **Change ground-pile capacities?**
      (a) **Keep 4 inventory stacks per pile and 4 spots per block** (recommended; Block's Q970 and ground-spot design); measure actual clutter first.
      (b) Test 8 stacks per pile with the same 4 spots per block (assess the look and carrying friction).
      Existing Q / Ctrl+Q deposit and tap E / Shift+E / hold E pickup stay as decided, except for the container-specific choice in Q2312.
      **Answered by Block (2026-12-22): (a), Keep four stacks per pile and four spots per block. Approved; implementation separate.**

2316. **How should bulk deposit to an existing woodpile work?**
      (a) **Shift+right-click deposits as much of the held stack as fits, plain right-click one piece** (recommended; match Block's Q2303 fire control after PR 495 lands).
      (b) Hold right-click to place successive pieces.
      (c) Add a "Put all" action in the woodpile list.
      Keep the 36 kg limit unless Q2317 changes it, Kyle's worst-stick-first rule, curing, pickup controls and charcoal clamp behaviour.
      Apply on the host and preserve item metadata and any remainder that cannot fit.
      **Answered by Block (2026-12-22): (a), Shift+RMB deposits as much of the held stack as fits; RMB deposits one. Wait for PR 495. Approved; implementation separate.**

2317. **How much wood should a woodpile hold?**
      (a) **Keep 36 kg for the first usability test** (recommended); faster deposits may be enough.
      (b) Increase to 72 kg as a proposed tuning value; test the effect on the physical pile, carrying, curing and charcoal clamps before implementation.
      No change to fire keys in `data/fire.json` or fire implementation is part of storage work.
      **Answered by Block (2026-12-22): (a), Keep 36 kg initially, tune only after playtest. Approved; implementation separate.**
