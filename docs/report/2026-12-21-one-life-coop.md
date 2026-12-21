# 2026-12-21: one life in co-op, watching and looking around

Built Block's answers to questions 1390 (b), 1700 (a), 1391 (c) and 1392 (b) on branch `claude/project-thread-02vby8`.

- In a one-life co-op world only the player who dies is out for good; the others play on. The world ends when every player, here or away, is out (alone: the first death, as before).
- An out player is skipped by survival, animals, raiders, fire burns, the active area and the "you're standing there" check; the host refuses their calls, and they can't join that world again.
- Watch the others (`Spectator`): the camera circles the watched player's head; left and right click change player, F flies freely; Esc then Main menu leaves.
- As the world ends the host saves once more with the end in it; the end screen and the start screen's Load game card offer Look around, which flies over the ended world, never playing, saving or hosting it.
- A "One life" badge beside the clock (`OneLifeHud`); its ember icon is a stand-in until Block picks one (question 1803).
- Changed on purpose: the first draft's "any death ends it for everyone" and "the end screen offers only Main menu"; their smoke checks were updated.
- Tests: new smoke step `smoke_one_life_coop` (75 checks, including real ENet loopback: an out client's call refused, its rejoin refused); boot test passes.
- New open questions 1800 to 1803.
