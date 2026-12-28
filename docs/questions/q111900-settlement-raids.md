# Questions 111900 to 111902

Raised by pull request 1119 (settlement raids both ways, `SettlementRaids`, building Block's answers to questions 2265 and 2270 to 2275).
These are suggestions, not decisions: each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

111900. **Raid tuning numbers (`data/trade.json` `"raids"`).**
        - Combat: `person_hp` 100.0, `flee_ratio` 0.25, `weapon_q` 50.0, `stone_weapons` `["club", "wooden_spear", "stone_tipped_spear"]`, `copper_weapons` `["copper_knife", "copper_blade"]`, `copper_damage` 22.0, `copper_swing_s` 0.8, `attack_reach_m` 2.4, `run_mps` 3.8, `flee_despawn_m` 42.0.
        - Standing: `hit_goodwill_loss` 4.0, `kill_goodwill_loss` 16.0, `low_standing_h` -8.0.
        - Triggers and warning: `hungry_seasons` `["winter", "spring"]`, `camp_search_m` 120.0, `camp_rich_h` 10.0, `appease_h` 4.0, `warn_h` 6.0, `player_near_m` 48.0.
        - Looting and driving off: `carry_cap_h` 8.0, `store_search_m` 18.0, `loot_reach_m` 2.2, `raider_count` `[2, 3]`, `drive_off_hp` 30.0, `keep_fighting_h` 0.5.
        - Rallying bandmates on hit: 16.0 m; fighting defender gives up if target moves beyond 28.0 m.
        **As built until a playtest (Block's rule, 2026-12-24).**

111901. **Should killing a band person halve the band's trade stores on every kill or only once per season raid?**
        Options: (a) **once per season raid (`raid_hit_season`), as built** (recommended: killing two defenders during one fight does not wipe three-quarters of their trade stock at once); (b) halve on every kill; (c) never halve trade stores on a kill, only when placed storage is emptied.
        Open (built to recommendation (a)).

111902. **Can players attack walking traders (`Traders.TYPE`) too, or only band people (`Settlements.TYPE`)?**
        Options: (a) **only band people for now, as built** (recommended: traders walk a multi-region route and have no home camp to raid or abandon); (b) traders can also be attacked and robbed using the same path.
        Open (built to recommendation (a)).
