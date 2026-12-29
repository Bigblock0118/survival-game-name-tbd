# Bandits and fighting people (asked for by Kyle, 2026-12-28)

Kyle asked for enemies to make the game hard (2026-12-28: "we need some type of enemy's to make the game hard", "maybe bandits").
On a card the same day he chose to build bandits on top of Block's plan for people who can be hurt and fight back (Block, questions 2265 and 2270 to 2275, in `docs/roadmap/settlements-and-trade.md`), so both share one way of fighting.
Owner: Kyle.

Status: first draft on main (pull request 1034): all three steps below are built, with smoke checks (`tests/smoke_fighting.gd`) and the field guide pages "Quarrels with a band" and "The ash-marked (bandits)", each with a first-time tip (`data/tips/bandits.json`, Block's rule of 2026-12-28) shown the first time a bandit or one of a band's people is looked at.
Its design is in `docs/design/fighting-and-bandits.md`; its questions are 103401 to 103408 (`docs/questions/q103400-bandits.md`).
Rare camps of the ash-marked were added on the same branch (below).
Next: Kyle's preview of the bandits' look (the ash on their faces), then a co-op try and Kyle's playtest.

## Order of work (decided by Kyle, 2026-12-28, on a card: "Bandits on top of Block's raids")

1. **People can be struck, get hurt, fight back and flee** (Block's answers to questions 2265 and 2271): a strike along the look line, a throw or a shot can hit one of a band's people; they fight with the weapons of their age, about as strong as a player, and break off and flee when badly hurt.
2. **Bandits:** small groups of the ash-marked (the lore below) who follow a player out in the wilds and then attack for their goods.
3. **Band raids** on a player's camp (Block's answers to questions 2270, 2272 and 2273): only after low standing or in a hungry season with a full camp nearby, warned first, at most once a season, only while a player is near.

## Camps of the ash-marked (asked for by Kyle, 2026-12-28)

- Kyle asked for them (2026-12-28: "we need to add rare bandit camps around", "make them have potentially good loot there"): rare camps of the ash-marked placed about the world, to come across.
- What happens at one (the coordinator's default, 2026-12-28, which Kyle can change; question 103408): two or three of the ash-marked keep a cold fire with a stash of stolen goods beside it, set on anyone who comes close, and once every guard is killed or driven off the camp stays empty and its stash is the player's.
  The other two choices Kyle can still pick: a new group moves into an emptied camp after a season, or the roaming groups come from the nearest camp and clearing the camps near you stops them there.
- Rare (Kyle, 2026-12-28: "make sure bandit camps are rare"): about one 512 m square in ten.
- Some camps keep watch over river crossings, so a river is a quick road but a risky one (Kyle, 2026-12-28, picking it with two other ideas: "all3 but make sure bandit camps are rare please"); they come out of the same one in ten, not on top of it.
- F6 can jump to the nearest camp, landing outside the guards' watch (Kyle, 2026-12-28: "make a button to tp to bandit camps in the f6").
- Better camps than the bands' (Kyle, 2026-12-28: "make better bandits camps then the bands", then "both" for the look, a bigger camp and better loot; on a card he kept them to "Same 2-3 people, a richer camp"): a ring of brush-and-stake fence with a gap toward a lookout posted out on the path, a lean-to, bracken beds, a raised cache holding the best of the loot, a tool rack of stolen weapons, a clothes rack of stolen clothes, and goods lying about, all from pieces the game already has; pictures shown to Kyle before it goes in.
- The stash always holds a few common things (dried food, cordage, flint, furs), often something good (a stone axe or knife, a bow and arrows, a fur cloak, salt, honeycomb, obsidian) and now and then something rare (copper tools, beads or copper itself).
- Status: first draft on main (pull request 1034), with `tests/smoke_bandit_camps.gd`, an F6 button that lays one out near the player, and a section on the "The ash-marked (bandits)" guide page.

## The lore: the ash-marked (written for Kyle and approved by him on a card, 2026-12-28: "Yes, use it as written")

- A band has few hard rules, and the worst it can do to someone who breaks one (killing kin, stealing from the winter store, hoarding while others starve) is cast them out.
  The elder smears the outcast's face with cold ash from the hearth they are losing, and from then on no band's fire will take them in.
  Most of the cast-out die alone in their first winter.
- The ones who live find each other.
  They go in twos and threes, keep the ash on their faces as a sign of what they are, and live on what other people make: food from stores, tools from camps, furs off a stranger's back.
  They light only small hidden fires, so no smoke gives them away.
- How that shows in play:
  - They keep away from band camps, since a band outnumbers them, and prey on lone travellers and camps out in the wilds.
  - They follow a player before they strike (figures at the edge of sight, a whistle in the trees): the warning to get ready or get away.
  - They are after goods, not lives: once a player is beaten down they take what they want and go; a player who keeps fighting can be killed; badly hurt, they run.
  - They are hungrier and bolder in winter.
  - The bands hate them (how that might tie into goodwill is an open question).
- The field guide page is written as what a band's elder tells the player about them.
- Never a fantasy race or a real people: they are the same Stone Age people as the bands, drawn on the player body.
  Their look (the ash on their faces, their gear) is shown to Kyle as a preview before it goes in.

## Kyle's try (2026-12-28)

- Kyle fought the ash-marked on his PC (test copy 17) and said the fight is "okay for now untill we add more stuff to the game like wopeons": the fight stays as built, and gets another look once more weapons are in the game.

## With the weapons pack (pull request 1084, on main)

- Every blow a fighter (a band's person or a bandit) lands on a player goes through `Guard.take(a, pid, dmg, from)`, so a raised shield and worn armour count, and the message says when the shield took it.
- A player's blow on a fighter is multiplied by `Weapons.edge_mult` like any strike; a heavy weapon does not stagger a person yet (`Weapons.stagger` is for animals, keyed by species).
- Kyle said the bandit fight is "okay for now" until weapons are in; tuning it again waits for Kyle's word.
- Whether bandits carry the new weapons (question 108401): Kyle answered on 2026-12-29, below.

## Keeping pace with the player (asked for by Kyle, 2026-12-29)

- Kyle, 2026-12-29: "We want the enemy's to progress at the same speed as you", then "Both" to the bandits' gear rising as the player's does and their camps growing as the player builds.
- How progress is measured is the coordinator's default (2026-12-29), which Kyle can change (question 133001): the best gear the player has made, in steps stone, better stone, copper and bronze.
- Roaming bandits take the step of the player they come for, each at that step or one below, never ahead: that step's weapons, armour (worn and drawn, softening the player's blows) and weapon quality.
- A camp keeps the step it was laid out at and grows when it wakes with a higher-step player near (co-op: the highest step near it, question 133002): one more basket of that step's goods by the fire for each step it climbs, set out once, and its guards come out at the new step.
- Status: partly built on branch claude/project-thread-0youec (pull request 1330), with `tests/smoke_bandit_pace.gd`; next step: its review and merge. Numbers are question 133003.

## Not built yet

- The ash on the bandits' faces and any look of their own beyond hides and a wolf-fur cloak: shown to Kyle as a preview first.
- A lit fire, a bed or a shelter at a camp of the ash-marked (it is a cold fire pit and a stash for now), and a mark for them on maps.
- Bands thanking a player who drives the ash-marked off (question 103406).
- Players raiding a band (Block's answer to question 2274): a band's stores are records, not placed storage, so there is nothing to take yet.
- Later ages: bows and copper in people's hands (question 2271 names them; only clubs, spears and throwing sticks now).
