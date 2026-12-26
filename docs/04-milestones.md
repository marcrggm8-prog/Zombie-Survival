# 04 - Milestones

Estimates assume steady part-time AI-assisted work; revise after M1. Each milestone ends with something playable. **Foundation systems come before content.**

| # | Milestone | Goal | Exit criteria |
|---|---|---|---|
| M0 | Foundation setup | UE5 project, modules, CI, conventions, data pipeline | Project builds client and dedicated server; plugin/module layout in place |
| M1 | Item foundation | Items, inventory, pickup/drop, containers, equip | Pick up, drop, store, carry, equip items; chests work; data-driven, tested |
| M2 | Crafting foundation | Recipes, stations, gathering, skills | Gather resources and craft items at hand/workbench from data only |
| M3 | Building foundation | Piece snapping, tiers, stability, doors, storage | Build a wooden shack, upgrade pieces, add a door and a chest |
| M4 | Survival vertical slice | Character, stats, day/night, zombies, combat, one small town | 30 minutes of fun solo: loot, fight, eat, build, survive a night |
| M5 | Multiplayer co-op | Dedicated server, 2-8 players, replication | Friends join over the internet; no major desyncs in a 30-minute session |
| M6 | Defence and hordes | Full building ladder, traps, turrets, horde nights, exploder zombies | Survive a horde night with a defended base on a dedicated server |
| M7 | Persistence and server admin | Saves, config, admin commands | Restart loses nothing; rules configurable; backups work |
| M8 | World generator and map | Large map, regions, roads, towns, wildlife | Drive between several towns; world generator tool produces the map |
| M9 | Vehicles and creatures | Left-hand-drive vehicles, wildlife, mutants | Ute and 4WD drive, refuel and carry cargo; roos, dingoes, mutants live |
| M10 | Character generator and progression | Character creator, skills, blueprints, optional PvP | Create a character, skills level by use, PvP toggle works |
| M11 | Content and polish | Graphics, audio, UI, tutorial, balance | Content-complete alpha; performance targets met |
| M12 | Closed alpha and launch prep | Testers, store page, server docs | 20 testers complete a session; release candidate |

## Gates
- **After M1-M3**: foundation review. If adding an item, recipe or piece needs code changes, fix the architecture before going on.
- **After M4**: engine and scope check on real Unreal performance.
- **After M5**: multiplayer cost check. Cut or defer features if over budget.
- **After M8**: map size and performance decision.

## Rough duration (at steady pace)
M0 2 wk, M1 3, M2 3, M3 4, M4 5, M5 5, M6 5, M7 3, M8 7, M9 5, M10 4, M11 8, M12 4, around 58 weeks. This is a big game; a smaller first release (M0-M7 plus one small map) can ship earlier as an early-access build.
