# Readable early progression (asked for by Block, 2026-12-17, from the M6 playtest)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

Block's brief: make the path from nothing to fire, then shelter, readable in the world without living in the field guide.
No pop-up tutorials; prefer the crosshair box and the craft panel; hints read as observations, not instructions; the field guide stays the deeper reference.
His priority: (1) contextual next-step hints, (2) a "Leads to" line on recipes, (3) a small goals list only if the first two are not enough.

- **Built (first draft, branch `claude/project-thread-qfxlhv`):**
  - **Next-step hints (`ProgressHints`, `scripts/ui/progress_hints.gd`):** one short line, first in the crosshair box and since 2026-12-18 in the tips box at the top right (see below) for the step after the furthest one the player has reached: sticks, a digging stick, a hammerstone, chert, sharp flakes, tinder, dry raw timber, a fire drill, a lit fire, then shelter (extended through pottery, copper, charcoal, crucible, mould and casting, then tin, shaft furnace, bronze and bronze tools in pull request 840, and iron ore, iron bloom and wrought iron bars/tools in T-0231).
    Skipping a step never leaves an old hint behind.
    The hint for a stick in the hand aimed at the ground names right-click.
    The chert hint points to the nearest limestone hill by compass direction.
    The facts behind the hints were checked against world generation (hammerstones lie by the streams and river, chert nodules on the four limestone hills and, since the playtest fixes, among the bank cobbles too; the smoke test checks both).
  - **Shelter in parts** (asked for by the M5 work, because building was hard to find): poles and withies from hazel and willow, then a wattle panel, then a rafter or hewn beam for the roof, then thatch from reeds, rushes or cut grass with cordage.
    Holding clay or limestone rubble at the ground says Shift+RMB lays it to craft (clay coils into a pot, later a chimney block; limestone rubble a fat lamp).
  - A lit fire and a shelter are remembered for the session once reached.
    H hides the shown hint; Esc → Options → Gameplay → "Warnings and new-thing tips" turns them all off and on (on again shows the hidden ones).
    The switch is a player setting in `user://settings.cfg`; what H hid is saved with each world, per player (decided by Block, question 136; first draft on main, pull request 1323).
  - **Where hints and tips show (decided by Block, 2026-12-18):** help tips and hints sit in the top right of the screen, not on the crosshair.
    The next-step hint and the first-day tips (with the opening "Early spring, day 1" line) share one tips box there (`HUD.set_hint`, `HUD.tip`), under the minimap when an off-hand map shows it; tips fade out like messages and the box hides when empty.
    The crosshair box keeps only what you aim at and its actions.
    Built on `claude/project-thread-j0kbah`.
  - Hints read only the local player's inventory, held item, target, nearby fires and structure class, so each co-op player sees their own; only hiding one goes through the authority.
  - **"Leads to" line (`GuideBook.leads_to`):** under each recipe in the craft panel, one quiet line: what the output does in the world (raw timber, birch bark, fire, loose earth), fire for tinder and fuel, what a building part makes (shelter walls, a roof frame, a roof, a smokehouse), then the recipes that take it, then the recipes its tool actions can work.
    Recipes in the field guide's first-day walkthrough (plus tinder and the fire drill) come first; at most three, then "and more".
- **Goals list (priority 3; Block decided to build it, 2026-12-17, question 135; first draft, branch `claude/project-thread-qfxlhv`):** `ProgressGoals` (`scripts/ui/progress_goals.gd`) shows "Current goals" in the Tab panel under Surroundings: the next 3 not yet done of make a stone tool, make a hafted tool (a tool with a haft and a binding), light a fire, keep a fire going through the night (the same fire burning near the player at night, 21:00 to 05:00, and again before 10:00), and build an enclosed shelter, with "N of 5 early goals done".
  The header folds it away (kept in `user://settings.cfg`).
  Goals reached stay done for the session; they aren't saved.
  Read-only, from the same facts as the hints, so each co-op player sees their own.
- **New-player gaps (asked for by Block, 2026-12-24):** hint and field guide fixes for the gaps Grok's path walks found (fish, shelter, held clay, wild grain), first draft on main (pull request 857); report `docs/report/2026-12-24-new-player-gaps.md`; questions 85701 to 85704 answered by Block the same day (`docs/questions/q85701-new-player-gaps.md`): a thought on a swimming fish, a "Build a Solid shelter" goal after the first closed room (decided by Block), wild grain giving ears all year with the guide saying so, and the "likely" craft kept as built.
- **Start tips as a first-night plan (asked for by Block, 2026-12-25, after playing the build from `main` b2bbe186: the start tips were "too vague and don't start you directly towards first night survival"):** the opening tips (`StartTips`, `scripts/ui/start_tips.gd`) follow Block's outline ("basic controls for 45s, then 1- find 3 solid stones ... 2- strike one on a solid rock face to shape it into a hammerstone 3 use your hammerstone to knap one stone into a hand axe and the other into a crude knife..."; Block: "you can improve them and make sure the structure and phrasing are clear"): the controls alone for 45 seconds, then steps 1 to 3, then steps 4 and 5 on to the fire and the night, each with its key and the pick list's recipe name; first draft on main (pull request 870).
  Each step shows one at a time and stays until its task is done or H skips it (decided by Block, 2026-12-25: "Each tip 1- should stay up until that task is completed, or skipped"); the next-step hint waits while a step shows, and the step reached is kept per world.
  Step 1 follows as the controls line fades (6 s of play since the smaller popups, not 45 s), and tips don't count down while the game is paused or the character creator is up, where the line used to run out unseen (decided by Block, 2026-12-29; replaces the 45 seconds of his outline).
  The tips start in every new world and for a new player joining a host (decided by Block, 2026-12-25: "The hints start with every new world [or] new player joining").
- **Tips follow all added content (asked for by Block, 2026-12-28: "make sure tips and hints follow through all added content"):** first draft on main (this pull request): a one-line tip the first time each new thing is met, one data file per feature, and a smoke check that every field guide page has one or a reason for none (`docs/report/2026-12-28-first-time-tips.md`).
  Showing each tip once is the coordinating session's pick for now, not yet Block's or Kyle's.
