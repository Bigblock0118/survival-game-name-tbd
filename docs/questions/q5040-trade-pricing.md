# Questions 5040 to 5049: how a band prices what it is short of

Raised by the goodwill loop fix, 2026-12-24 (pull request 800): the first-band walk (vault task T-0105) found that giving a band one salt and taking its salt back in the same trade raised goodwill every time while the band was short of salt, and that swapping salt for thread and back did the same.
Block kept the fix as built (question 5040, option (a), 2026-12-24).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

5040. **How should a band price a trade, now that it can't be looped for goodwill?** Answered (decided by Block, 2026-12-24): (a), keep it as built.
      As built: each kind is priced over the change the trade makes to what the band holds, at the band's want averaged over it.
      What they give is worth times that want; what they ask is worth times 1.15 times that want, and never under worth times 1.15.
      So a band short of salt pays more for salt and also asks more for its last salt; a big sale fetches the same as the same goods sold one at a time.
      A band with plenty of a thing asks what it always did (worth times 1.15).
      Options:
      (a) Keep it as built (recommended: it closes every loop that returns the band's stores to where they were, and scarce goods cost more, as they would).
      (b) Keep their asking price flat at worth times 1.15, and instead never pay more than that for anything (the "they need this" premium for salt, pots, cloth, metal and winter food goes).
      (c) Only refuse the same item on both sides of one trade (smaller, but swapping two scarce kinds back and forth still raises goodwill: 15 hours in 60 trades in the check).
