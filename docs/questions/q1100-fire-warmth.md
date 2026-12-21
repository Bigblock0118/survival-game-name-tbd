# Questions 1100 to 1109: a fire's warmth

Raised while making a fire's warmth stronger (asked for by Block, 2026-12-20; branch `claude/project-thread-g1jgcg`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1100. **How strong should a fire feel?** First draft: a player feels `felt_mult` (2) times the air warmth, so up to about 28 degrees beside a fire of good wood on fuel (was 14), about 14 on kindling and 10 on embers, fading to nothing at 5 m.
     Options: (a) keep 2 (recommended: a first night by a fire is comfortable in light clothes, a winter night still needs furs or a shelter); (b) 1.5, a gentler change; (c) 2.5 or more, so a fire alone carries you through winter.
     **Answered by Block (2026-12-21): (a), keep felt_mult 2.**
1101. **How fast should you warm back up?** First draft: 1.5 degrees a game hour plus 0.08 for each degree the air you feel is above what you need, up to 4 (`data/survival.json` body); before, always 1.5.
     Options: (a) keep these (recommended); (b) faster, up to 6 an hour; (c) back to a flat 1.5.
     **Answered by Block (2026-12-21): (a), keep the warm-back-up rate (1.5 degrees an hour plus 0.08 per degree above need, up to 4).**
1102. **Should the fire's reach or its embers give more too?** Right now only the strength changed: full warmth within 1.5 m, fading to nothing at 5 m, embers about a third of a burning fire.
     Options: (a) leave them (recommended until you've played with 1100); (b) full warmth to 2 m and a reach of 6 m; (c) embers give half a burning fire's warmth.
     **Answered by Block (2026-12-21): (b), wider reach: full warmth to 2 m and a reach of 6 m. NEEDS CODE (data/fire.json numbers and any tests).**
     **Built (2026-12-21, branch `claude/project-thread-3k891c`): `full_radius_m` 2 and `radius_m` 6 in `data/fire.json`; embers unchanged.**
