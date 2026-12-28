# Weapons, shields and armour (asked for by Kyle, 2026-12-28)

Part of the plan in `ROADMAP.md`. Record decisions, status and partly built work for this part of the plan here.

## Status

- First draft of all nine on branch `claude/project-thread-3nlgfy` (pull request 1084); Kyle looked at the art and said it looks good (2026-12-28), with the halberd turned to face forward; next step: a playtest of the numbers.
- How it works: `docs/design/weapons.md`. Questions: `docs/questions/q108400-weapons.md`.

## Decided by Kyle (2026-12-28)

- Kyle: the bandit fight is "okay for now" until there are more things such as weapons, so the fight is tuned again after these are in (`bandits.md`, pull request 1034).
- Kyle picked all nine from a list, by number ("1234", then "56789"); 1 to 4 are built first so they can be tried sooner:
  1. **War club:** a heavy two-handed club, slow, that staggers whoever it hits.
  2. **Real attacks for axes and knives:** axes hit hard but slowly at short range, knives fast and weak, and better metal hits harder.
     Before this they only made the rough blow any held thing makes.
  3. **Shield:** of wood or of hide, held in the off hand; it stops blows and arrows from the front and wears out doing it.
     Spears and bows take both hands, so it is reach or protection.
  4. **Copper and bronze spears:** a spear's long reach, hitting harder than stone and lasting longer.
  5. **Dagger:** copper or bronze, very fast, very short reach; goes well with a shield.
  6. **Sling:** cheap, with river stones to throw; slower and harder to aim than a bow.
  7. **Halberd:** a metal blade set sideways on a long pole, for big slow overhead blows.
  8. **Bronze sword:** the best one-handed weapon, taking a lot of bronze, so it comes late.
  9. **Hide or padded armour:** softens blows, heavy and warm.
- New models are shown to Kyle as previews before they go in.

## Left for later

- Iron versions of the metal weapons, forged at the smith's forge.
- Whether bandits and band people carry the new weapons is an open question (108401).
- Pull request 1034's bandit blows go through `Guard.take`, so shields and armour stop them, in whichever of the two merges second.
