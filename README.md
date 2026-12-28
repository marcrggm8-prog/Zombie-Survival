# Zombie-Survival

A co-op PvE zombie survival game set in outback and regional Australia, built in Unreal Engine 5. Inspired by DayZ, 7 Days to Die and Rust. The repository holds the **game plan** and an **engine-agnostic gameplay design** (rules, numbers and data tables) that works for Unreal or Unity.

## Plan documents

| Doc | What it covers |
|---|---|
| [docs/01-vision.md](docs/01-vision.md) | Pitch, direction, pillars, scope, non-goals |
| [docs/02-core-mechanics.md](docs/02-core-mechanics.md) | Items, crafting, building, zombies, vehicles, world, multiplayer |
| [docs/03-tech-stack.md](docs/03-tech-stack.md) | Unreal 5 stack, networking, tooling, risks |
| [docs/04-milestones.md](docs/04-milestones.md) | Phased roadmap with exit criteria |
| [docs/05-task-breakdown.md](docs/05-task-breakdown.md) | Checkable tasks per milestone |
| [docs/06-open-questions.md](docs/06-open-questions.md) | Decisions made and what is still open |
| [docs/07-architecture.md](docs/07-architecture.md) | Modular architecture so systems can grow independently |
| [docs/08-setting-and-world.md](docs/08-setting-and-world.md) | Australian setting, regions, wildlife, world generator |
| [docs/HANDOVER_2026-12-28.md](docs/HANDOVER_2026-12-28.md) | **Start here in a new conversation:** current status, decisions, open questions, next steps |
| [GAME_PLAN.md](GAME_PLAN.md) | Everything above in a single file for download |

## Gameplay design (engine-agnostic)

| Where | What it covers |
|---|---|
| [design/README.md](design/README.md) | Index of the gameplay design: loops, survival, combat, building, crafting, vehicles, co-op, world, engine mapping |
| [data/](data) | CSV and JSON tables: 95 items, 48 recipes, zombies, wildlife, tiers, defences, vehicles, regions, server rules |
| [tools/](tools) | `validate_data.py` (cross-reference checks, runs in CI) and `balance_report.py` (kill counts, breach times, horde sizes) |

## References
- [DayZ (Wikipedia)](https://en.wikipedia.org/wiki/DayZ_(video_game)) / [Steam](https://store.steampowered.com/app/221100/DayZ/)
- [7 Days to Die](https://store.steampowered.com/app/251570/7_Days_to_Die/)
- [Rust](https://store.steampowered.com/app/252490/Rust/)
