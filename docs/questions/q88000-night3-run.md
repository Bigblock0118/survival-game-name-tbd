# Questions 88001 to 88002

Raised by the scripted run to night 3 in the smoke test (pull request 880, chosen by Block on a card, 2026-12-25).

88001. **Should the scripted run also be played with the survival meters on?** The run freezes hunger, thirst and cold (as most smoke steps do) and plays under the tests' fixed clear sky, so it shows that the crafting and building road works but not that a player can eat, drink and keep warm along it.
     Options: (a) **keep the meters frozen (as built)**, so the step fails only when the road itself breaks; (b) a second run with the meters on, where the player also drinks, forages and warms up by the fire, failing if it dies or starves before night 3; (c) turn the meters on in this run.
     Recommended: (a) for now, with (b) as a later step of its own, since a meters run fails on any food or warmth number that is tuned and would need its own upkeep.
     **Answered by Block (2026-12-26, on a card): (b), "Add a second run with them on".** First draft on main (pull request PRNUM2): `tests/smoke_night3_survive.gd` plays the same road with hunger, thirst, cold and the seeded weather on, and the player also drinks, eats, keeps warm and sleeps, to nightfall on day 3 (`docs/report/2026-12-26-night3-door-and-survival.md`).

88002. **Should the run's hut have a door?** The run builds the smallest hut the game calls a Shelter: wattle panels on three sides, one more closing the gable, a bough roof laid on the walls and the fourth side left open as the doorway (a room may have up to 3 openings).
     It does not weave a hurdle door, so a merge that breaks doors does not fail this step (the wall and door steps cover them).
     Options: (a) **no door (as built)**: the run stays on the shortest road to the goal "Build an enclosed shelter"; (b) add a hurdle door (22 rods, 4 poles and 2 cordage more), closer to what a player builds for warmth.
     Recommended: (a), since the goal the player is shown asks only for a closed shelter and the door has its own checks.
     **Answered by Block (2026-12-26, on a card): (b), "Add a door".** First draft on main (pull request PRNUM2): the run twists two more lengths of cordage, weaves a hurdle door, hangs it in the doorway and opens and shuts it.
