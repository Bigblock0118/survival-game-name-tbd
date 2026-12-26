# The night 3 run: a door, and a second run that has to stay alive (2026-12-26)

Block answered the two questions the scripted run to night 3 left open (pull request 880, `docs/report/2026-12-25-night3-run.md`), both on cards on 2026-12-26: "Add a door" (question 88002) and "Add a second run with them on" (question 88001).
Pull request PRNUM2. No game code, data or save version change: `tests/smoke_night3_run.gd` grows, and `tests/smoke_night3_survive.gd` is a new smoke step.

## The door (question 88002)

The first run (step `smoke_night3_run`, last in shard 3) now gathers at least 12 nettle stalks instead of 4, cuts at least 16 poles and 70 rods instead of 12 and 48, and after the wattle panels:

1. twists two more lengths of cordage;
2. weaves a hurdle door (22 rods on 4 poles, lashed with the cordage);
3. stands the hut as before, and checks the game calls it a Shelter with one opening;
4. hangs the door in the doorway from inside, checks both of its blocks are door blocks, opens and shuts it with E, and checks the room is then a Shelter with no opening.

So a merge that breaks making, hanging or working a hurdle door, or how a door counts for a room, now fails this step too.
With the door the run ends at 07:48 on day 2 instead of 06:39: 5.8 game hours of work and 4.6 of walking (4.3 and 3.6 before), with 13.4 waited by the fire.

## The second run (question 88001)

`tests/smoke_night3_survive.gd` (step `smoke_night3_survive`, found by `tests/step_finder.gd`, last in shard 2) calls the same road with the meters on (`play(t, true)` in `tests/smoke_night3_run.gd`), at another outcrop of the test world, so the two runs don't share a site.
What is different in it:

- Hunger, thirst, body heat, tiredness and health step as they do in the game (`survival_frozen` off), for the run's player alone: the other tests' players are taken out of the authority for the run and put back after it.
- The weather is the seed's own, not the tests' fixed clear sky (`Climate.set_fixed(false)`).
- The walking the test skips is counted as walking for the body too, so it tires and warms the player.
- Between two jobs the player does what the warnings on screen ask: warms up by the fire when a cold stage shows, walks to the nearest running water and drinks when a thirst stage shows, and looks for food when a hunger stage shows.
  It drinks only from flowing water (a stream or the river), never a still pond.
  It eats only what a new player can eat raw without risk: birds' eggs from nests, and cattail roots dug with the rough digging stick when no nest is left within 300 m.
- It does not wait for the evening to light the fire, and it builds the hut on day 1.
- At night it feeds the fire, lies down in the hut once it has been awake long enough, and wakes to feed the fire when it burns low.
  By day it cuts more dry timber when the camp has fewer than 8 lengths.
- It goes on to 21:00 on day 3, the hour the third night begins.

It checks everything the first run checks on the way, and at the end that the player never died, that no meter is past its first warning, and that it drank and slept at least twice.
A death's cause, hour and place are printed.

## What the second run counted

The step run alone and in its shard, on the test seed (the same both times):

| Reached | Game time | Body | Water | Food reserve |
| --- | --- | --- | --- | --- |
| Start, with nothing | Day 1, 08:00 | 37.0 | 85 | 3000 kcal |
| Flakes, hand axe and axe head | Day 1, 09:59 | 36.3 | 81 | 2903 kcal |
| Raw timber at the camp | Day 1, 12:07 | 37.0 | 75 | 2778 kcal |
| Poles, rods and boughs | Day 1, 15:36 | 37.0 | 68 | 2603 kcal |
| Fire lit, 14.5 h of wood on it | Day 1, 16:10 | 37.0 | 66 | 2575 kcal |
| Hut with its door | Day 1, 18:00 | 37.0 | 62 | 2478 kcal |
| Morning after the first night, fire still burning | Day 2, 07:17 | 37.0 | 83 | 1961 kcal |
| Second nightfall | Day 2, 21:00 | 37.0 | 61 | 1481 kcal |
| Third nightfall | Day 3, 21:00 | 37.0 | 75 | 1605 kcal |

Over the three days it drank 9 sips on 2 walks to the stream, ate 13 raw eggs and no cattail roots, cut 12 more lengths of wood, slept twice (12.2 hours in all) and was never woken by the cold.
The worst each meter reached: body 36.3 (while knapping on the cool first morning, before any fire), water 54 and 1184 kcal (each just past its first warning, which is what sends the player to drink and eat), 19 hours awake, health 100, never wet.
It ended Warm, Hydrated, Fed, Mildly exhausted and Healthy.
The time was 7.3 game hours of work, 6.8 of walking and 46.9 resting or asleep.

## What it is and is not

- It is a script that knows where the stream, the nests and the dead wood are, and never makes a mistake: it shows the opening can be survived, not that a person manages it.
  The uncoached playtest of the night-3 criterion is still to be held.
- It fails on purpose when a food, water, warmth or sleep number is tuned so that this player can no longer get through, so such a change either fixes the opening or updates this step and says so.
- The seed's weather stayed dry for these three days: the player was never wet, and a look at the first run's site showed no rain and air between 2 and 13 °C over them.
  So rain on the fire and a wet player were not met.
  The run has no step for relighting a fire the rain put out.
- It never cooked: nothing the player ate needed a fire.

## Seen while writing it

- A new player's safe raw food near this site was eggs: acorns and nettle tops are refused raw, shellfish and snails carry a risk raw, and mushrooms have look-alikes, so the run trusts only eggs and cattail roots.
  The 13 eggs gave 975 kcal against about 2,400 burnt, so the reserve fell from 3000 to 1605 kcal in three days: eggs from the nests near a camp don't keep pace, and the days after need trapping, fishing or cooked plants.
- E on a tree with a bracket fungus picks the fungus before it lops a bough, and with 8 hotbar slots and no basket a few odd stacks (a fungus, split bough stacks) fill the hands: a pick-up then does nothing.
  The first try of this run lit its fire on tinder alone that way, and the fire went out; the run now sets everything down before it lays the fire.
- With no fire the player still slept 6 hours in the closed hut on that first try, and woke at 33.5 (Mild hypothermia): the hut alone did not keep a sleeper warm on that cold night.
- Working keeps the body warm: once the wood cutting began the body was back at 37.0 with no fire, and the run never needed to stop and warm up.
