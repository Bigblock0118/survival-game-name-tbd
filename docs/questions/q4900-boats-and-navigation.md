# Questions 4900 to 4909: rafts, hide boats and finding the way

Unanswered questions here are open as issue #1258: answer there.

Raised by the first drafts of the log raft, the hide boat and finding the way at sea (asked for by Kyle, 2026-12-24; `docs/design/rafts-and-hide-boats.md`, `docs/design/finding-the-way.md`).
These are suggestions, not decisions: each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.

4900. **How the first draft's six choices were made.**
      Kyle picked the bigger boats and finding the way at sea (2026-12-24) and was offered six choices (A to F) with Claude's recommendation for each; the project's coordinator went ahead with all six recommended picks for him, saying he can change any after a playtest, and Kyle approved the boat pictures ("Looks good").
      Built that way: (A) a raft of 4 to 6 lashed logs carrying two and a big load, never rolling, washed over in a storm; (B) a hide boat of rawhide over bent rods carrying three, riding storm waves better, taken up when empty, its hides soaking and needing grease; (C) the stern seat steers and every other paddler adds speed; (D) a still star over north with the Plough and the W turning round it, higher the farther north, no compass; (E) coasts and islands in sight from a boat drawn on the map, rougher far off; (F) the map shows you only inside its page.
      Open: whether Kyle (or Block) wants any of the six changed.
4901. **Do a hide boat's hides wear out for good?**
      Built: soaked hides only leak until greased again; they never rot through.
      Options: (a) as built; (b) each soaking through costs the boat some quality, and at none it must be covered with new hides; (c) the hides rot through after a season afloat whatever you do.
      Claude's suggestion, not decided: (b), so a hide boat is upkeep like the real ones (re-covered every few years).
4902. **Should a raft take a sail later?**
      Not built: rafts and hide boats are paddled only.
      Options: (a) no sails in the Stone Age; (b) a hide or woven sail on a pole for the raft and hide boat, driven by the wind (`Wind`); (c) sails only with woven cloth.
      Claude's suggestion, not decided: (c), since cloth is already in the game and sails are a big step in finding the way at sea.
4903. **Should the sun's path follow the latitude too?**
      Built: the still star climbs as you go north, but the sun's path keeps the lighting's fixed latitude (45 degrees), so days and shadows don't change with it.
      Options: (a) as built; (b) the sun's path uses the same latitude, so far north the midday sun is lower (the day length already changes by latitude in `Calendar`).
      Claude's suggestion, not decided: (b), but it changes the light everywhere and needs a look on a graphics card.
4904. **Should band camps' old bark maps show nearby islands?**
      Not built: islands are on main (pull request 627), so band camps' old bark maps could show them.
      Options: (a) yes, the islands within the old map's page drawn in outline; (b) no, only what is seen.
      Claude's suggestion, not decided: (a), so islands are a reason to set out.
4905. **How should crew move between the host's updates in co-op?**
      Built: a crew member's own client puts them on their seat of the boat as it was last sent (every 0.25 m with a crew), so on a client the crew can see the boat move in small steps.
      Options: (a) as built; (b) the crew's client also steps the boat from its heading and speed between updates, like the steerer's.
      Claude's suggestion, not decided: (b) once tried in co-op.
4906. **Raft numbers.**
      Built: logs 2 to 3.5 m long and 20 to 50 cm across, two poles and a rope to start, a rope a log, 4 to 6 logs, 40 kg of load a log, 0.9 m/s paddled, soaked in a rough sea up to 60 points of wetness an hour.
      Claude's suggestion, not decided: keep until a playtest.
      **As built until a playtest (Block's rule, 2026-12-24).**
4907. **Hide boat numbers.**
      Built: 5 poles, 24 willow rods, 14 cordage, three red deer or boar rawhides (two aurochs or bear), three fat; 45 kg; 3 seats and 90 kg of load; 1.7 m/s; rolls at a wave slope of 0.32; leaks after about three game days afloat and dries in about a day and a half out of the water.
      Claude's suggestion, not decided: keep until a playtest.
      **As built until a playtest (Block's rule, 2026-12-24).**
4908. **Should seeing far work on foot from a high place too?**
      Built: only from a boat does a live map mark out to its sea sight.
      Options: (a) as built; (b) also standing on a hilltop, sea cliff or tor; (c) also from a hilltop, but only for the coast and water.
      Claude's suggestion, not decided: (b), since landmarks seen from high ground are how people found their way on land too.
