# M6 repository audit (Codex, 2026-12-22 local time)

Requested by Block: review current main for issues and recommend what to do next.
Reviewed main at `7e6b0da64188584d4b663a41107b01fd96eee5b8` (merge of PR 531).
This is a review, not a new playtest, an implementation, or a decision by either developer.
Proposals are open questions [3020–3026](../questions/q3020-m6-audit.md).

## What is already on main

- Fire maintenance and feedback (PR 495), combined early storage (PRs 497, 502 and 510), player visuals and animations (PRs 500 and 511), no-free-items fixes (PR 521), wider map coverage (PR 525), water over ledges (PR 527) and co-op public-address invite help (PR 529).
- The storage decisions keep Q for loose drops, right-click for placement/use, Set it down for worn containers, six-slot bark boxes, four-stack ground piles, 36 kg woodpiles and Shift+right-click for bulk woodpile deposits.
- Building simplification option C is in first drafts on main, including placement previews and wall-line snapping (474), direct roofs (483), level beams (482), full-block wall materials (484) and four panels per weave.
- The next task for these systems is to verify their usability and balance together, rather than assume the features still need building.

## Reproduced functional issues

- **Woodpile bundle integrity (high):** `scripts/gameplay/woodpiles.gd:204-219` clones a bundle and changes its count, then subtracts only the count from the original.
  `Bundles.kinds` scales each partial tally independently when the saved tally and count differ.
  A headless authority test used `Woodpiles._put` to create a bundle of one green birch and one green oak stick, called `GameAuthority.request_woodpile_take` to withdraw one, then read both tallies: the player had one birch, and the pile had one birch.
  The count stayed two, but the oak was lost and birch duplicated.
  Proposed fix is to use existing `Inventory.piece_of` and `Inventory.drop_front` and verify the conserved tally, front kind, and quality when inventory room limits uptake.
- **Stale woodpile selection (medium):** `woodpiles.gd:180-199` validates the index against item id, not dryness or other stack identity, and falls back to another stack of the same item.
  A two-player authority test made a pile with one seasoned oak stick and two green oak sticks.
  Player 2 took the first stack; player 1's old index and item id still accepted a withdrawal from the green stack.
  This is a same-authority reproduction of a stale request, not a two-machine network playtest.
  Prefer refusing a stale choice and refreshing the displayed list to silently substituting wood.
- **Charcoal lock bypass (medium):** `woodpiles.gd:71-72` routes a ground placement near a pile directly to `Woodpiles.add`.
  Direct target interaction goes through `Charcoal.use` (`charcoal.gd:199-221`) and refuses wood when the pile has cover or is lit.
  In the headless test `Charcoal.use` refused an additional firewood piece on a covered pile, while `Woodpiles.add` accepted it.
  This verifies the shared handler inconsistency; the nearby-ground route was traced statically rather than driven through the actual player input.
  Check the clamp at the shared mutation boundary before changing inventory or pile contents.
- **Outdated cold-sleep feedback (easy):** `scripts/gameplay/survival.gd:268` still tells the player fire and shelter come later and to use F6 when waking from the cold, although both are built.
  Replace stale prototype-era instructions with actionable survival guidance as part of the feedback pass.

## Open PRs observed before drafting

- 468: actual playtest report of a joiner seeing its own world's terrain in the host's world; the draft fixes this, but needs a current-main retest and review (branch checks were green when inspected).
- 530: field guide usability questions 3000–3007; 524: wording review 2700–2710.
  Coordinate with those instead of writing a parallel guide/wording redesign.
- 532: Kyle's honeycomb answers and bee-snow questions 3010–3014; 519: Kyle's ocean/coast draft; 479: further grass-distance choices; 465: path-block side art.
  These are separate scopes, not prerequisites for the M6 progression test.

## Recommended M6 order (not decisions)

1. Update/review the existing co-op terrain fix in PR 468, and establish a reproducible host/guest different-seed and rejoin test.
2. Fix the storage metadata, stale selection and clamp handler issues in a small regression-tested branch.
3. Make the next survival action clear at the point of trouble: prioritise the most urgent condition, why it is happening and one concrete action; extend existing HUD status badges and fire/progression hints.
   Do not add another mandatory tutorial or alter survival tuning without playtest evidence.
4. Audit the current Q/RMB/Shift+RMB/E/Hold E hints for early dual-purpose items, including sticks, raw timber, kindling, bark, fibre, clay, baskets and firewood.
   Explain both drop-for-craft/fuel and placement/workpiece routes where relevant, plus refusal reasons.
   Keep Block's existing input decisions and avoid overlap with PRs 530 and 524.
5. Run an uncoached fresh-seed two-player playtest with no debug help, through night 3.
   Measure real minutes, actions, losses/refusals, inventory pressure, and what each player understands, including time to first fire, first camp storage, replenishing fuel, making and using a hafted tool, and completing a small enclosed hut.
   Test storing a worn basket with contents, bark boxes, mixed ground piles, woodpile bulk deposits and selected withdrawals, disconnect/rejoin, a saved world reload, and the guest's use of host-made structures and fire.
   Night 1 should be dangerous but fair, with organized stock and maintained fire; night 3 should retain the existing milestone goal of a hafted tool, a maintained fire and enclosed shelter.
   Then repeat over the internet with 3–4 people if the two-player run passes.
6. Check release/build compatibility during co-op testing: `NetSession._c_hello` already checks protocol and save version, but the invite asks for the same build while showing only the save version.
   Assess whether an explicit build identifier in the invite and handshake would help reject incompatible builds before syncing.
7. Defer new storage types, major balance changes, and unrelated content expansion until the playtest identifies remaining friction.
   The current storage roadmap still describes the historical one-piece deposit bottleneck and branch work, although PR 510 merged the bulk improvement; reconcile wording when the next storage plan branch lands.

## Verification and limits

- Godot 4.8 stable import, followed by `godot --headless --path . -s res://tests/smoke_test.gd -- --only=smoke_target_hints,smoke_storage_place,smoke_woodpile_bulk,smoke_fire_upkeep,smoke_coop_sync,smoke_coop_workpieces,smoke_coop_joining,smoke_coop_invite,smoke_map_coverage,smoke_no_free_items,smoke_ui_style`: **251 passed, 0 failed**, exit 0.
  Headless shutdown reported RenderingServer texture cleanup errors and six leaked object/RID allocations after the successful summary; these are not a proven in-game failure and should be checked separately if reproducible in normal play.
- Data key check: 36 JSON files, zero problems.
  Existing seven question-number baseline duplicates remain; no new reuse was detected on audited main.
- Recent merged PRs' lint/export/smoke checks passed; main 7e6b0da Windows export was successful and its full push smoke run was still running at the time of review.
- This was a targeted test run, not the whole smoke suite on the audited checkout, and neither a visual gameplay assessment nor real internet co-op.
- The independent repro script ran outside the repo; no game code, save format, tuning or assets changed.
