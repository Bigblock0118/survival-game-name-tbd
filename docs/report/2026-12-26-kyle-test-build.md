# Test build of Kyle's drafts, and the draft approval rule (2026-12-26)

Branch: `claude/draft-approval-rule-1798300000`, docs only.

## The rule

Block chose "Sort by risk" on a card (2026-12-26) and said "either of us can approve drafts".
`CLAUDE.md` ("Workflow", beside the CI rules) now says a gameplay draft the tests cover goes ready once green, and only drawing and art drafts wait for a look by Block or Kyle in a shared test build.
`CONVENTIONS.md` has the same short line.
Kyle's drafts that are already open stay as they are until Block or Kyle says otherwise, and 726 stays on hold.
The permission settings file that would let Kyle's sessions mark drafts ready is not part of this change: it is Kyle's to agree to.

## The shared test build

Branch `claude/kyle-test-build-1798290000` (testing only, no pull request, nothing merges from it): main plus 33 of Kyle's drafts, with save version 99 of its own, so it needs a new world.
Left out: 726 (held), 663 (waits on question 3830 and lifts the world by 64), 664 (its far-view atlases don't match 722's new elm pictures), 809 and 810 (they conflict with the other sea drafts and need Kyle to rebase).
Known failing steps on it: 705's 14 new ground models fail the "centred on the ground" check, and 790 and 791 both number questions from 4810.
