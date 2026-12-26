# Questions 4010 to 4011

Raised by building Block's answers to questions 2242 and 2245 (pulled weeds give an item; a fallow plot weeds over and, untended for a season, goes back to grass; `docs/design/farming.md`, report `docs/report/2026-12-24-weeds-fallow.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

4010. **How fast should a fallow plot get its strengths back?** Block asked that a plot left fallow regains its leaf, root and ash strength (2026-12-23, with question 2245).
      It does now at the first draft's pace: with nothing sown, a plot gets half of what its harvests took back every 20 game days (`recover_half_h` 480 game hours in `data/soil.json` "nutrients"), and a quarter as fast under a crop.
      A season is 28 game days, so a plot rested for a season gets back about 60% of what it lost, and a plot that goes back to grass after a season starts afresh at the soil's own levels when it is tilled again.
      Options: (a) **keep 20 days to halve the loss** (recommended: a season's rest is worth taking but doesn't undo everything, and rotation still pays more than waiting); (b) faster, 10 days to halve it (a season's rest gives back about 85%, so resting nearly always wins over rotating); (c) slower, 40 days to halve it (a season's rest gives back about 40%, so fertilizers and rotation matter most).
      **Answered by Block (2026-12-24, on a card): (a), "Halve in 20 days".** Built as the first draft already is (`recover_half_h` 480).

4011. **How fast should an unsown plot weed over?** Block chose (question 2245) that a fallow plot weeds over; the first draft lets weeds come up on it at half a sown plot's pace (`fallow_mult` 0.5 in `data/soil.json` "weeds"): a plot in the middle of a meadow is full of weeds in about 12 game days, one among other plots and bare ground in about 48.
      Options: (a) **keep half a sown plot's pace** (recommended: an unsown plot fills up in about two weeks in a meadow, so leaving one between crops costs a weeding); (b) the same pace as a sown plot (6 days in a meadow); (c) slower, a quarter of the pace (about 24 days in a meadow, so it is rarely full before the season turns it to grass).
      **Answered by Block (2026-12-24, on a card): (a), "Half a sown plot's pace".** Built so (`fallow_mult` 0.5, pull request 706).
