# Bronze step 5: pot bellows (2026-12-24)

Asked for by Block ("Begin aging bronze to the world", 2026-12-23), with the blower's form chosen on cards (questions 3970 to 3972).

- Pot bellows (`pot_bellows`): two fired clay pots under leather, a stick on each cover, a fireclay pipe from each into one nozzle.
- Set down beside a fire or furnace, pipes to it; holding E pumps them every half second, and each pump keeps the blast a little over two seconds ahead, so a steady pump never lets it lapse.
- Their blast runs 100 °C hotter than the hand bellows', and a shaft furnace smelts its charge in three quarters of the time; the hand bellows are unchanged.
- Hold E picks them up once nothing burns in front of them.
- New registry hooks `hold_e` and `take_up_if`, a new forwarded call `request_hold_e`, co-op protocol 7.
- Tested: `smoke_pot_bellows` (new), `smoke_systems`, `smoke_no_free_items` and `smoke_copper_tools` pass locally (287 checks, 0 failed).
- Question 3973 answered by Block: the mill bellows stay as they are.
- Question 4060 answered by Block: a bronze tool on a plain fire anneals like copper; the message now names the tool and its metal (`ColdWork.anneal`), checked in `smoke_pot_bellows`. Block OK'd the art (2026-12-24: "good").
