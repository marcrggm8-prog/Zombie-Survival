# Gameplay Design (engine-agnostic)

This folder turns the game plan (`docs/`) into **concrete rules, numbers and pseudocode** that work in Unreal Engine 5 *or* Unity. Nothing here depends on an engine. When the engine is chosen, the data files in [`../data/`](../data) are imported as-is and the pseudocode is ported system by system.

## How it is organised
| File | What it covers |
|---|---|
| [01-core-loops.md](01-core-loops.md) | Moment-to-moment, daily, weekly (horde night) and long-term loops; progression pacing |
| [02-survival-and-character.md](02-survival-and-character.md) | Stats, temperature, status effects, inventory, carry weight, skills |
| [03-combat-and-creatures.md](03-combat-and-creatures.md) | Damage model, weapons, zombie types and AI, wildlife, mutants, hordes |
| [04-building-and-defences.md](04-building-and-defences.md) | Pieces, five tiers (wood to titanium), stability, ownership, traps and turrets, power |
| [05-crafting-and-loot.md](05-crafting-and-loot.md) | Stations, recipes, gathering, loot tables, respawn rules, spoilage |
| [06-vehicles.md](06-vehicles.md) | Vehicle roster, left-hand driving, fuel, damage, ramming, noise |
| [07-coop-and-death.md](07-coop-and-death.md) | Teams, permissions, downed and revive, death rules, server presets |
| [08-world-and-regions.md](08-world-and-regions.md) | Time, weather, the five outback regions, roads, POIs |
| [09-engine-mapping.md](09-engine-mapping.md) | Data import, tick budgets, Unreal vs Unity differences, build order |
| [10-decisions.md](10-decisions.md) | Defaults chosen here, and the few things Marc may want to change |

## Data files (`../data/`)
| File | Content |
|---|---|
| `items.csv`, `clothing.csv`, `weapons.csv` | Every item, wearable and weapon (95 items) |
| `recipes.csv` | 48 crafting recipes with station, tool, skill and unlock |
| `loot_tables.json` | 14 building tables, creature drops, gather nodes, loot rules |
| `zombies.csv`, `wildlife.csv`, `horde.json` | Creature stats and the horde director |
| `build_tiers.json`, `build_pieces.csv`, `functional_pieces.csv`, `defences.csv` | Base building and defence |
| `vehicles.csv` | Vehicle stats |
| `survival.json`, `skills.json` | Stats, status effects, consumables, XP, perks |
| `regions.json` | The five regions on the 10 x 10 km map, roads |
| `server_rules.json` | Rule keys, presets, death modes, respawn, permissions |

## Tools (`../tools/`)
- `python3 tools/validate_data.py` checks every cross-reference (items in recipes and loot, stations, skills, region tiling, horde unlocks). It runs in CI.
- `python3 tools/balance_report.py` prints survival clocks, time-to-kill tables, wall breach times and horde sizes, so a change to a number shows its effect immediately.

## Conventions
- **Units:** metres, seconds (real time), HP, kilograms, litres, watts. Z is up. Engines convert on import (Unreal uses cm, Unity metres).
- **Time:** 1 real second = 30 game seconds. One game day = 48 real minutes.
- **IDs:** `snake_case`, stable forever (saves refer to them). Display names live in the data and can change.
- **Everything is data.** A new item, recipe, zombie, piece or region is a row or JSON entry, not code.
- **Server-authoritative.** Pseudocode runs on the server; clients predict only their own movement and cosmetic effects.
- **Status columns** (`core` / `later`) mark content planned but not needed for the first playable.
