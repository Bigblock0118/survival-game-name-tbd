# Dogs, step one (2026-12-27)

Built from Block's answer to question 95508 ("a and be for dogs", options (a) and (b) together) in pull request 961 (branch `claude/project-thread-aq57g5`).

- New helper `Dogs` (`scripts/gameplay/dogs.gd`): a grown dog follows its owner or stays to guard a spot (E on it, or the "Come here" and "Stop" gestures), growls toward wild wolves, bears, boar, lynx, foxes and badgers it senses and tells its owner which way, goes off hungry when unfed (no guarding, warning or commands, no health lost) and leaves for good after two days hungry, and fights an animal hunting or charging its owner or its camp, biting and bitten, and can die.
- Fighting follows Block's answer to question 95509 (a), only to defend you or the camp; `husbandry.dog.fights` can still switch it to `never` or `any`.
- `Husbandry` hands dogs to `Dogs` (commands, hunger, movement; `dog_near` counts only fed dogs), `GameAuthority.request_emote` tells `Dogs` of a gesture, `AnimalSounds` hears a growl as the kind's charge sound and a fight start like a charge, and the target box shows "E: Tell it to stay and guard here" or "Call it to follow you" on your own dog.
- Field guide: a new page "Your dog" (`data/guide/dogs.json`) in the hunting and keeping chapter, after "Keeping animals", which now links to it.
- No new art or sound (the wolf model and its growl, snarl and yelp recordings), no save version change (the state is on the dog's own entity), no new forwarded call.
- Tests: `tests/smoke_dogs.gd` (found step `smoke_dogs`).
- Questions 96101 (how to call the dog; answered by Block on a card: E on the dog, plus the Come here and Stop gestures) and 96102 (its numbers, as built until a playtest) in `docs/questions/q96100-dogs.md`.
