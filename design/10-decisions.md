# 10 - Defaults chosen, and what Marc may want to change

These are the choices that made the numbers possible. Each has a default so work continues; any can be flipped by editing a data value, not code.

| # | Decision | Default used | Easy to change? |
|---|---|---|---|
| 1 | Engine | **Not locked.** Unreal 5 is the likely target; Unity is supported by the same data and rules ([09](09-engine-mapping.md)) | n/a |
| 2 | Day length | 48 real minutes (1 real second = 30 game seconds) | `survival.json`, server rule |
| 3 | Horde night | Every 7th day, 21:00 to 05:00, three waves | `horde.json` |
| 4 | Players | 8 per server and team | server rule |
| 5 | Death | Drop backpack and coat, keep basic clothing; corpse bag 30 min; downed state 60 s with revive | `server_rules.json` presets |
| 6 | Zombies damage structures | On, toggle in config | server rule |
| 7 | Map | 10 x 10 km, five regions tile it; starter region is the Wheatbelt | `regions.json` |
| 8 | Vehicle fuel scale | Real consumption x5 so a ute tank is about 108 km | server rule `vehicle_fuel_use_mult` |
| 9 | PvP | Off; one optional preset | server rule |
| 10 | Friendly fire | Off | server rule |
| 11 | Titanium access | Desert mine ore + `book_engineering` | recipes and loot |
| 12 | Skill cap | 20 per skill; building tier gates at 4, 8, 12, 16 | `skills.json`, `build_tiers.json` |

## Where playtesting will change numbers
- Hunger 2 days, thirst 1.2 days per full bar: may be too punishing for casual play (use `pve_relaxed`).
- Brute HP 600 with 30% armour needs 7 to 10 .308 shots: consider 450 if brutes feel like walls.
- Wood walls fall in about 20 s to 40 zombies: the first horde (28 zombies for 4 players) is meant to hurt a wood base and be easy for a stone one.
- Shotgun one-shots most zombies at point blank; falloff and ammo scarcity are the balancing levers.
- Loot density by region and the building-skill XP curve (about 13,300 XP to level 10) are untested guesses.

## Things deliberately left for later
Boss fights (Juggernaut, mutant croc), screamer zombie, shields, suppressors, train, tamed animals, water purification tech, seasons, NPC survivors. They have `later` status rows or are noted in the docs; none block the first playable.

## Questions only Marc can answer (none block progress)
1. **Engine:** Unreal 5 (best graphics and networking) or Unity (faster iteration)? The data and rules do not change.
2. **Death penalty:** keep the default (drop pack, keep basics) or something harsher?
3. **Realism of survival:** current defaults are "DayZ-lite". Want it more casual (use `pve_relaxed` as default) or harsher?
