# Animals falling and herds driven over an edge (2026-12-23)

Block answered question 3293 on a card: animals take fall damage by the same table as players, and herds can be driven over an edge.
On 2026-12-23 he asked for it to be built ("begin work on each of those").
First draft on branch `claude/project-thread-zz0v0n`.

- New helper `AnimalFalls` (`scripts/gameplay/animal_falls.gd`), numbers in `data/animals.json` "falls", design in `docs/design/falls.md`.
- `Animals.flee_goal` takes a way over an edge as a clear run for a panicked animal, `Animals._flee` goes over it (`AnimalFalls.try_over`), and `Animals.step` steps a falling or swimming animal first; `Animals.scare` leaves an animal in the air falling.
- Harm: the players' table (`FallDamage.harm_for`) as a share of each species' health, water softening it the same way.
- A carcass killed in a fall says so (`Butchery.describe`), and counts as the driving player's kill.
- Field guide: a paragraph on the "Falls and sprains" page and "Driving a herd over an edge" on the "Hunting" page.
- No save version change: the new keys on animals and carcasses are optional.
- Tests: `tests/smoke_animal_falls.gd` (step `smoke_animal_falls`): a 14 m pit dug beside a flat site; a calm deer never goes over; a lone fleeing deer turns from the cliff but would leap a 2.5 m bank; a herd of three driven at the edge goes over and all three die at the foot; a 6 m fall takes about a quarter of a deer's health; 3 m of water takes an 11 m fall and the deer swims to a ledge; a pit of water with sheer sides has no bank.
- Open: questions 3680 to 3682 (lameness after a fall, lone animals going over, bruised meat).
