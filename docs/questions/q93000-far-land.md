# Questions 93001 to 93002

Raised while building far regions stowed whole (question 91008, Block, 2026-12-26; pull request 930, `docs/roadmap/memory-release.md` step 6).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

93001. **Whether a co-op client gives memory back on long trips too.**
     A client makes the land round its own player from the seed, like the host, but its tick steps nothing far (`ReplicaAuthority.tick`): it doesn't pack far column data, let far entities go or stow far regions, so a client who travels far grows memory as main did before question 1602 (more than the host's 140 MB per 1,000 blocks before this pull request).
     Options: (a) a client packs and stows the land's data (column data, placement caches, empty chunk objects) by its own player and the others it knows of, and lets far generated entities go from its copy, taking them back when the host's changes or its player reach them; (b) the land's data only, which is the seed's alone and needs nothing from the host; (c) leave it until a co-op playtest shows a client running short.
     Recommended: (b) first, in its own pull request, since it is safe without the host; (a) needs care with the host's changes to entities a client let go.
     **Answered by Block (2026-12-27, on a card): (b) first, the land's data only, in its own pull request.** First draft on branch `claude/project-thread-7izv52` (pull request 963); (a), a client letting its far generated entities go, is not built.
93002. **How far from every player a region is stowed, and how near it comes back.**
     Built: stowed beyond the keep distance + 512 m (`FarLand.STOW_M`), taken back within the keep distance + 384 m (`FarLand.BACK_M`), so a region is back before its entities join again (FarEntities, keep distance + 256 m) and turning round near the line doesn't stow and take back over and over; 1 ms of the shared frame budget a frame (`FarLand.BUDGET_US`).
     **As built until a playtest (Block's rule, 2026-12-24).**
