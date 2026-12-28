# Bandits and fighting people (asked for by Kyle, 2026-12-28)

Kyle asked for enemies to make the game hard (2026-12-28: "we need some type of enemy's to make the game hard", "maybe bandits").
On a card the same day he chose to build bandits on top of Block's plan for people who can be hurt and fight back (Block, questions 2265 and 2270 to 2275, in `docs/roadmap/settlements-and-trade.md`), so both share one way of fighting.
Owner: Kyle.

Status: first draft on branch `claude/project-thread-0youec` (draft pull request 1034): all three steps below are built, with smoke checks (`tests/smoke_fighting.gd`) and the field guide pages "Quarrels with a band" and "The ash-marked (bandits)".
Its design is in `docs/design/fighting-and-bandits.md`; its questions are 103401 to 103406 (`docs/questions/q103400-bandits.md`).
Next: Kyle's preview of the bandits' look (the ash on their faces), then a co-op try and Kyle's playtest.

## Order of work (decided by Kyle, 2026-12-28, on a card: "Bandits on top of Block's raids")

1. **People can be struck, get hurt, fight back and flee** (Block's answers to questions 2265 and 2271): a strike along the look line, a throw or a shot can hit one of a band's people; they fight with the weapons of their age, about as strong as a player, and break off and flee when badly hurt.
2. **Bandits:** small groups of the ash-marked (the lore below) who follow a player out in the wilds and then attack for their goods.
3. **Band raids** on a player's camp (Block's answers to questions 2270, 2272 and 2273): only after low standing or in a hungry season with a full camp nearby, warned first, at most once a season, only while a player is near.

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

## Not built yet

- The ash on the bandits' faces and any look of their own beyond hides and a wolf-fur cloak: shown to Kyle as a preview first.
- Hidden camps of the ash-marked, and their small fires.
- Bands thanking a player who drives the ash-marked off (question 103406).
- Players raiding a band (Block's answer to question 2274): a band's stores are records, not placed storage, so there is nothing to take yet.
- Later ages: bows and copper in people's hands (question 2271 names them; only clubs, spears and throwing sticks now).
