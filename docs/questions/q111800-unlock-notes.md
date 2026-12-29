# Open questions: recipe unlock tip lines (q111800)

Follow-up choices made while building `UnlockNotes` (`scripts/ui/unlock_notes.gd`) for Block's answer to question 4122 (`docs/questions/q4120-tech-tree.md`, pull request 1118; `docs/design/progression-hints.md`).

Both are superseded by Block's change to question 4122 (2026-12-28): there is one grouped line at once and no queue or gap (`docs/questions/q4120-tech-tree.md`).

111801. **One-minute gap clock (real time vs game time):** `UnlockNotes.COOLDOWN_S := 60.0` uses `hf["now"]` (`Time.get_ticks_msec() / 1000.0`, real seconds) rather than game clock hours.
        Real time keeps the tips box readable when sleeping (time x10) or jumping the clock, and matches `FirstTips`.
        Should the gap stay real time, or follow game time?
        Suggestion: keep real time.
        **As built until a playtest (Block's rule, 2026-12-24).**
111802. **Many unlocks at once (one-by-one queue vs summary line):** when picking up a new material unlocks several recipes at once (for example, a dry stick unlocks many early tools), `UnlockNotes` queues the new output names sorted alphabetically and emits them one at a time, one per 60 real seconds.
        The other option is to collapse a burst into a summary line such as `"Unlocked: 3 new things (field guide)"` so a long queue never lingers minutes after the pickup.
        Should bursts stay queued one by one, or collapse into a summary line once more than one unlocks?
        Suggestion: keep one by one for now, and switch to a summary line if playtests find early pickups trailing tips too long.
        **As built until a playtest (Block's rule, 2026-12-24).**
