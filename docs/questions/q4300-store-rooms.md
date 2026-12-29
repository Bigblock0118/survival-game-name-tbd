# Questions 4300 to 4309: store rooms and keeping food longer

Unanswered questions here are open as issue #1249: answer there.

Raised by Kyle's ask "food spoiling add store rooms and stuff to keep food longer" (2026-12-24; `docs/design/shelters-cellars-smokehouses.md`, "Store rooms" in `docs/roadmap/spoilage-and-preservation.md`).
Kyle was away when the first draft was built, so these are the choices it left open, each with a recommendation; Kyle answered 4300 to 4302 the same day, and 4303 to 4305 stay open.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

4300. **Should a fire make the food stored in its room spoil faster?**
      Built now: a fire or embers inside only stop the room counting as a store room, so food in a box beside your hearth keeps as it would in the shade outside, as before.
      Options: (a) food in storage in a heated room keeps at the room's warmth (the fire's added degrees, `Shelters.fire_c`), so a store next to the fire spoils faster, as it really does; (b) keep it as built.
      Recommended: (a), since a separate cold store is then a real choice instead of a small bonus, but it makes food in a lived-in hut keep worse than today, so it is a balance change for a playtest.
      **Answered by Kyle (2026-12-24): (a).**
      Built: a fire or embers in any closed room warm the food stored there by the degrees the fire adds to the room's air (`StoreRooms.fire_heat_c`, `heat_share` 1.0), and a store room with a fire in it is no store room; the target box says how much warmer.
4301. **Should stores be damp or dry, and should that matter to what keeps there?**
      Nothing tracks damp yet (question 2310's pass and the M4 bowls note both left it for weather).
      Options: (a) a small damp or dry property per place: cellars, unlined pits and storage open to rain are damp, the raised cache, sealed boxes and jars and above-ground store rooms are dry; dried, smoked and grain foods, flour and nuts spoil faster in damp (moulding), and roots, cheese and fresh meat keep a little better in damp cool (they don't dry out); (b) damp only hurts (dried food and grain in a damp place), nothing gains; (c) leave damp out.
      Recommended: (a), the root cellar against granary choice that real stores made, read in the target box like the temperature; it needs a food list in `data/items.json`.
      **Answered by Kyle (2026-12-24): (a).**
      Built (`DampStores`, lists and numbers in `data/survival.json` "spoilage" "damp"): cellars, caves, store rooms sunk 2.5 m or more and pits lined with grass, straw or eelgrass are damp (a birch bark lining keeps a pit dry), and storage under open sky is damp while it rains; a lidded jar, a pitch-sealed bark box and the raised cache keep their food dry anywhere.
      In the damp, dried and smoked food, flour, meal, nuts and bread spoil 1.6 times as fast, and cattail roots, cheese and raw meat 0.85 times; the target box says when a store is damp or rain is getting in.
      The food lists are a first draft (the list file is validated by `GameData`).
4302. **Should mice and rats get into store rooms?**
      Built now: shut walls and doors keep foxes and wolves out (raiders at `raid_mult`, 0.15).
      Options: (a) add small vermin that only sealed boxes and jars, a lined and covered pit and the raised cache keep out, taking a little grain, nuts and flour from open baskets anywhere; (b) not now.
      Recommended: (b), until a playtest shows food keeps too easily; vermin are a new raider with its own look and sounds.
      **Answered by Kyle (2026-12-24): (b), not now.**
4303. **Should snow or ice packed into a pit or cellar in winter keep it near freezing into summer?**
      Snow pits and later ice houses kept food and drink cold through the warm months.
      Options: (a) snow gathered in winter and packed into a store keeps it near 0 °C, melting away by the outside warmth over weeks; (b) later, with the Bronze Age or after a food playtest; (c) no.
      Recommended: (b), since lying snow is built but the melt over months is a new slow simulation.
      **Answered by Block (2026-12-28, on a card): (a), build it now ("Yes, build it now"): snow packed into a pit or cellar in winter keeps it near freezing, melting away over weeks with the outside warmth.** First draft on main (pull request 1080, `docs/design/snow-stores.md`).
4304. **Should a granary or store hut raised on posts come as its own building?**
      The raised food cache (a pole tripod) is built and raiders never reach it.
      Options: (a) a raised floor of planks on posts, walled and roofed, counting as a dry store room out of every raider's reach; (b) wait for question 4301's answer, since a granary's point is dryness; (c) no.
      Recommended: (b).
4305. **Keep the first-draft numbers until a food playtest?**
      A store room pulls its air toward the day's mean by 0.8 times its insulation; sunk into the ground it leans toward the deep ground's temperature by 0.8 of a cellar's share at the depth over 5 m; raiders get into it or a cellar 0.15 as often (`data/survival.json` "shelter" "store_room").
      Options: (a) keep them until a playtest; (b) change them now.
      Recommended: (a).
      **As built until a playtest (Block's rule, 2026-12-24).**
