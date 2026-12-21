# Questions 1600 to 1604

Raised by the efficiency audit against the plans still to build (asked for by Block, 2026-12-21; report `docs/report/2026-12-21-efficiency-audit.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1600. **Which of the audit's fixes to build first?** The report ranks ten items; the cheap ones that change nothing about how the game plays are: pens worked out once per pass instead of once per kept animal (item 1, a 17 ms flood fill per animal every game hour), power networks kept until a drive piece changes instead of any entity anywhere (item 2), the curing pass skipping trees and items that never change (item 3, step 1: 22 ms a pass that changed nothing), and autosave comparing only land that was stepped, with the file written on a worker thread (item 5, 112 ms).
      Options: (a) **these four, each its own small pull request** (recommended: no look or play change, each checked by the smoke test); (b) these four plus the tree far-view textures (item 6, needs a preview first, question 1601); (c) only some of them; (d) none for now.
      **Answered by Block (2026-12-21): (b), these four plus the tree far-view textures, each fix its own small pull request; the textures go in only after Block sees the before and after pictures (question 1601).**

1601. **Compress the built trees' far-view pictures?** The 24 far-view pictures of pine, spruce, elm and yew take about 298 MB of video memory, uncompressed and without mipmaps (the shader asks for mipmaps); compressed with mipmaps they take about 99 MB, and far trees read less memory each frame.
      Compression changes the look slightly (soft blocks in fine detail), most visible on a tree just past where the full model ends.
      Options: (a) **render before and after pictures at that distance first, then decide** (recommended); (b) mipmaps only, no compression (about 400 MB, sharper far away but more memory than now); (c) leave them.
      **Answered by Block (2026-12-21, with question 1600): (a), render before and after pictures first, then decide.**
      **Approved by Block (2026-12-21) from the pictures (`/mnt/project-files/previews/tree-textures/`): the far views go in compressed with mipmaps (pull request 383).**

1602. **Give memory back when players leave land behind?** Every 512 m region built adds about 60 MB that is never freed (1.7 GB after boot, 2.9 GB after walking 2 km in a straight line, headless).
      About a third of it is named: far generated entities, a second copy of every generated entity kept for saves, and the generator's data for columns no longer loaded.
      Options: (a) **first split the rest of the growth by cause, then unload far regions' untouched generated entities and column data, making them again from the seed when a player comes back** (recommended, before a wider playtest or long sessions; it touches saves, entity ids, views and co-op mirroring, so it is its own careful branch); (b) only the low-risk part: free the generator's column data and the empty chunk objects of unloaded columns (about 170 MB of the 480 MB named after walking 950 m), leaving entities as they are; (c) leave it until a playtester runs out of memory.
      **Answered by Block (2026-12-21, on a card): (a), first split the rest of the growth by cause, then unload far regions' untouched generated entities and column data, making them again from the seed when a player comes back.** Not built yet: its own careful branch (saves, entity ids, views, co-op mirroring), sent to the coordinator.
      **Answered by Block (2026-12-21, "work on each of these"): (a), built in small pull requests one cause at a time, biggest and safest first; plan and status in `docs/roadmap/memory-release.md`.**

1603. **Make adding a placed system touch fewer shared files?** The waterwheel mill changed 13 existing script files (curing `match`, interactions, place uses, right click, take up, boxes, views, hints and more), and those shared lines are where parallel branches conflict.
      A small registry where each system lists its type and hooks in its own file would let a new system touch one or two shared files.
      Options: (a) **build it before the bronze and iron systems, one dispatcher at a time with the smoke test green after each** (recommended); (b) build it now; (c) keep adding lines to the shared dispatchers.
      **Answered by Block (2026-12-21, "work on each of these" about the audit's remaining items): (b), build it now.** Built as `Systems` (`docs/design/system-registry.md`) with the mills, shafts, machines and juice press moved into it first; what moves next is question 1650.
      A later card (2026-12-21, in this pass) answered (a), build it before the bronze and iron systems; it was already built by then, so main's answer above stands.

1604. **When should co-op stop sending every change to every player?** Today each client gets every entity and chunk change wherever it happens, each changed entity whole, each dig its whole chunk, and the whole trails state every 4 s while anyone walks.
      Options: (a) **before full co-op (dedicated server, 2 to 8 players), with trail deltas as a small branch sooner** (recommended); (b) all of it now, before more systems are added; (c) only when full co-op starts.
      **Answered by Block (2026-12-21, on a card): (a), interest-based sending before full co-op (dedicated server, 2 to 8 players), with trail deltas as a small branch sooner.**
      Built already on branch `claude/project-thread-kng773` (pull request 391, from Block's "Work on each of these" the same day): shared state and players sent as changes (`StateDelta`), entity and chunk changes only to players near them (`NetInterest`), and no hashing of every entity when hosting starts; follow-ups are questions 1660 to 1662.
