# What stacks together, and what ages while carried

Decided by Block, 2026-12-28, from the outside code review (plan: [code-review-fixes](../roadmap/code-review-fixes.md)).

## Joining stacks and piles (`StackState`)

- `Inventory.same_kind` decides whether two stacks may share a slot, a pile on the ground, a mill or a band's stores.
  It compares the item, quality tier and materials, then asks `StackState.same` about everything else the stacks carry.
- Every key on a stack is in one of four groups:
  - **Holds** (`HOLDS`): contents, things hung on a belt, liquid, metal, wear, burnt hours, map marks, the half-made piece it is (a haft being joined, iron lifted out of the forge).
    Such a thing never joins another, even an equal one.
  - **Progress** (`PROGRESS`): hours or shares of something slow, such as drying, tanning, liming, brining, smoking, spoiling and seasoning.
    Joining averages it, each side weighted by its count, and a stack without the key counts as 0.
    Smoke quality is weighted by the hours smoked.
  - **Ruled** (`RULED`): keys with a rule of their own in `Inventory.same_kind`, such as dye, salt, fish species and tin share.
  - **The rest**: flags and numbers that must be equal on both, such as `plies`, `limed`, `fire_soft` and `fire_hard`.
    A missing key equals false, 0, "" or empty.
- A new key needs no line anywhere to be safe: it falls in "the rest", and stacks that differ in it stay apart.
  Add it to `PROGRESS` only if it is a share or a number of hours that makes sense averaged, and to `HOLDS` if it is an amount inside one thing.
- A thing with a stack limit of 1 (an empty pot, an unlit torch) still piles up to 4 on one ground spot, as long as it has no state of its own.
  Part-done progress counts as state for these, except seasoning and freshness, which every raw thing has.

## Containers inside containers

- A belt with anything hung on it, a tool as much as a pouch, doesn't go in a basket or in placed storage until it is off (`Belt.hung_word` names what hangs there; tools too since the second pass of audits, 2026-12-28).
- A belt with anything on it doesn't go in a pouch, and a pouch weighs a thing with what is in it.

## Full things are not stock

- `StackState.filled` says a stack holds something: liquid, contents, metal, or things hung on it.
- `Inventory.count_free` leaves those out, and it is the count that recipes, `RecipeRequirements.carried` and `take` go by, so a pot of water is never broken for sherds or built into a pot bellows with the water in it.
- Laid down or joined in the hands, a filled thing is refused and named: "Empty the clay pot first: what is in it would be lost." (`Workpieces.full_refusal`).

## What ages while carried (`CarriedStacks`)

- `Inventory.stacks` lists the slots crafting and counting may use, which leaves out the other hand, the map slot, belts that aren't worn, and what is in a basket held in the hotbar.
- Anything that passes with time goes through `CarriedStacks` instead, which reaches everything on the player: spoiling, seasoning, clay drying and slumping, leaking, souring and fermenting.
- Food in a carried container keeps at that container's rate (`Storage.spoil_mult`), so a sealed jar seals in the hotbar, in both arms (`Lifting.held_food`) and riding on a sledge, cart or boat (`Storage.step`).
  Pickling and brining go on in a jar carried in both arms or riding on something.

## Nothing lost on the way out

- A piece whose recipe an update has removed gives back its stock and everything added to it (`Workpieces.drop_unknown`), as an abandoned one does.
- A coil pot that slumps gives back its clay; the grit kneaded into it is lost, and the message says so ([pottery](pottery.md)).
- `Pottery.hand_over` gives a firing's pieces as far as they fit and sets the rest at the player's feet; with no room at all nothing is taken out.
- A furnace shaft lifted off with metal still clinging in it keeps that metal and which metal it is.
- People don't take a filled vessel, basket or crucible in trade: they trade for the vessel, so the player empties it first (`Settlements.given`).
