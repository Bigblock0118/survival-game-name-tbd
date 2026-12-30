# Camp people beyond trade

First draft (pull request CPNUM), the last of the systems in [hand work beyond crafting](../roadmap/hand-work.md).
Block asked for it on a card (2026-12-29: "Learn by watching them work, hear what they need, earn a place at their fire, and have them come to you. No quests.") and picked "Build it as planned" for the short spec the same day (New York time).
The camps themselves, their goods and trade are in [settlements](settlements.md).

## What the player sees

| Part | How | What comes of it |
|---|---|---|
| Lessons | stand or sit within 6 m of someone at work and keep looking at them, about a minute in all | a journal line, some practice in that skill, the name of its guide page |
| What they lack | E on anyone | they name one kind of thing for the season; bringing it earns goodwill on top of the trade |
| Their fire | E on a camp's burning fire, once they are glad to see you (goodwill 4) | you sit, warm up and share a meal in the evening |
| Their beds | E on a bed under their lean-to, as a friend (goodwill 15) | nothing hunts you while you sleep |
| A warning | E on anyone, as a friend, once a day | wolves about, and the nearest ash-marked camp, marked on the maps you carry |
| A visit | be at home in winter while a camp nearby is hungry | someone walks to your fire and asks for food |

Nothing is locked behind any of it, and nothing is a task: no list, no reward text, no marker.
An angry camp (`TraderAnger`) gives none of it.
`CampLife` is the one door: `Settlements` asks it once a second, `GameAuthority.request_camp` answers the player.
Numbers and lines are in `data/camp_people.json`.

## At work (`CampLessons`, `CampJobs`)

- When someone sets off for another spot by day they may take up one of their role's jobs (`job` on the entity) and then stay 70 to 120 seconds.
  A smith's jobs are at the anvil and the furnace (`bench`).
- How a job looks is `data/motions.json` "camp_life" "jobs": a stance, the arms' angles, a stroke done over and over with a rest between, the tool in the right hand and the piece before them.
  `PeopleLife` lays it over the rig like stirring or tending; their eyes stay on the work and they look up between strokes.
- The host counts the seconds a player looks (`watched` on the player), from where they stand and look (`LookPitch`), within 14 degrees and with no block between (`VoxelRaycast`).
  A lesson is learned once, by each player alone; the journal keeps it as `lesson:JOB|NAME`.

## What they lack (`CampNeeds`)

- One kind a season, `lack` on the band's record, picked the first time anyone asks from what they want most then beyond their usual want.
- Goodwill for it is half its worth in hours, up to 8 hours' worth a season, and taking the thing back takes the goodwill back, so trading it to and fro earns nothing.

## By their fire and in their beds (`CampWelcome`)

- `seat` on the player holds the camp and the place.
  A step or a jump gets up (`player.gd`), and the host clears it when the player has moved, sleeps or is no longer welcome.
  The eye sits lower and other players see the body sit (`RemotePlayers`).
- The meal comes from the band's own stores, up to two portions of the first thing ready to eat; a hungry camp, or one with nothing ready, gives thin broth.
- `guest` on the player holds the camp whose bed they lie in.
  Animals and wolf packs pass over a sleeping guest (`Animals._nearest_player`, `WolfPacks`); bandits already keep clear of band camps.

## Visits (`CampVisits`)

- Home is the bed the player made camp on (`HomeCamp`).
  Each winter day, from 8 to 15, a camp within 2.5 km that is running out of food has an even chance to send someone to a player who is awake within 24 m of it; once a winter from each camp, and never from one that dislikes them.
- Running out: it holds little food (`BandRaids.hungry`), or it is the fifth day of winter or later and players have brought it less than half of what carries a camp through (`SettlementGrowth`, `supplied_h`).
  Camps start a winter with about 19 hours' worth of food, so holding little is rare by itself (4 of 296 winters tried).
  A camp that sends someone has eaten its food down (`_eat_down`), so what the visitor says is so.
- The visitor is a person of the band with `visit` on the entity, left alone by the camp's own coming and going, as raiders are.
  They need a straight walk over open ground to the fire, so a home closed in on every side gets none.
- The trade window opens without the camp's goods and with "Send them away".
  Two hours' worth of food is enough.
  It goes into the camp's stores, so it counts toward how the camp fares in winter.
- A camp that has sent someone doesn't raid stores for hunger that winter, whatever the answer (`BandRaids.cause`).
- Whoever sends them away answers for it (the other players for a quarter, as with all goodwill); left waiting, it is the player they came for.
- If every player leaves before an answer, the visitor is gone and nobody is blamed.

## Co-op

Each player has their own standing and learns alone.
Everyone sees the same people at the same jobs and the same visitor, and any player may answer.

## Saves

Everything new is an extra key that an older save simply lacks, so the save version stays.

## Not in this draft

Hired help, followers, quests or reward lists, people moving in, and children.
