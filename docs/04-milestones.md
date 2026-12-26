# 04 - Milestones

Estimates assume steady part-time AI-assisted work; adjust once we start. Each milestone ends with a playable build.

| # | Milestone | Goal | Exit criteria |
|---|---|---|---|
| M0 | Foundation | Repo, project skeleton, CI, conventions | Empty Godot project builds client and headless server in CI |
| M1 | Vertical slice (solo) | One player in a small map with the core loop | Walk, fight, loot, eat/drink, die, respawn; 20 zombies; ~30 min of fun |
| M2 | Survival depth | Full stats, inventory, crafting, gathering | Craft a tool from gathered resources; hunger/thirst/bleeding matter |
| M3 | Multiplayer core | Dedicated server, 2-8 players | Friends join over the internet; combat and loot sync, no desync in 30 min |
| M4 | Building and horde nights | Base building and horde events | Build a base, survive a horde night, structures persist across restart |
| M5 | Persistence and server admin | Saves, config, admin tools | Server restart loses nothing; rules configurable; basic admin commands |
| M6 | PvE/PvP modes and progression | Rule sets, skills, death/loot rules, tech tiers | PvE and PvP server presets playable; skills level by use |
| M7 | World and content | Full map, POIs, more zombies/items/weapons | 4 km map, 10+ POIs, 3+ zombie types, 40+ items |
| M8 | Polish and closed alpha | Audio, UI, performance, tutorial, bug bash | 20 external testers play a full session; crash-free rate > 95% |
| M9 | Launch prep | Distribution, docs, community server release | Public build on itch.io/Steam page, server docs, support channel |

## Gates
- **After M1**: engine go/no-go (Godot vs alternatives). Cheap to change here, expensive later.
- **After M3**: scope check. Cut features if multiplayer took longer than planned.
- **After M6**: decide on wipe cycles, monetisation and launch platform.

## Rough duration
M0 1 wk, M1 3-4 wk, M2 3 wk, M3 4 wk, M4 4 wk, M5 2 wk, M6 4 wk, M7 6 wk, M8 4 wk, M9 2 wk, about 33 weeks at a steady pace.
