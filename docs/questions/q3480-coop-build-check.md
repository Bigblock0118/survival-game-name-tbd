# Questions 3480 to 3489: the co-op build check

Raised while building Block's answer to question 3025 (2026-12-23): the invite shows a build identifier and the host refuses an incompatible build before it sends its world.
See `docs/design/coop.md` ("Which build a player runs") and `CoopBuild`.

3480. **What should make two copies too different to play together?**
      Built: the host refuses a different protocol, save version or game data (`data/*.json` hashed, `CoopBuild.data_print`); the commit is shown in the invite and the refusal but not checked.
      So two copies whose scripts differ but whose data and save version match still join: a fix on a developer's branch plays with main, and so might a branch whose code changes what the host and client agree on without touching data.
      Options: (a) **as built: the data must match, the commit is only shown** (recommended: a developer's branch plays with main, which question 3025 asked not to break without agreement, and the save version and protocol already move with the format); (b) also hash the scripts, so any code change refuses (an exported build's scripts are compiled, so a clone and an export of the same commit would refuse each other unless the export writes the hash in); (c) the exact commit must match, where both copies know theirs.
      **Answered by Block (2026-12-23, on a card): (a), the data must match, the commit is only shown.** Built so (pull request 601).
