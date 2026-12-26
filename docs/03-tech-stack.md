# 03 - Tech Stack Recommendation

## Decision
**Unreal Engine 5.x** is the final engine (Marc's choice). Godot is only for optional quick throwaway prototypes to test ideas; nothing from them carries over.

## Why Unreal fits this game
- Top-end graphics out of the box: **Nanite**, **Lumen**, virtual shadow maps, volumetric clouds, good for dramatic outback lighting.
- **World Partition** and **Landscape** for a large streamed map; **PCG framework** for scattering trees, rocks, fences and props.
- Mature **dedicated-server** and replication framework (Iris), well suited to co-op.
- **Mass Entity** for large zombie crowds.
- **Chaos Vehicles** for driving; **Chaos Destruction** for breakable structures.
- Character tooling: **MetaHuman** for high-quality bodies, plus modular clothing and a custom character creator.
- Licence: free to use, with a royalty above a revenue threshold. Check current Epic terms before launch.

## Honest trade-offs
- Heavier project, long compile and shader times, and large repo (use Git LFS or Perforce).
- Much of the work is C++ and Blueprints plus binary assets (`.uasset`), which are not diff-friendly. Mitigation: keep **logic in C++**, use **data assets and DataTables** for content, and keep Blueprint use to thin content layers.
- Needs a capable PC to develop and test.
- A cloud container like this one can't run the Unreal editor. Code gets written and reviewed here, but **editor work and playtests must happen on Marc's machine**.

## Languages and tools
- **C++** for core systems (inventory, crafting, building, replication, AI), **Blueprints** for content and quick tuning.
- **Enhanced Input**, **Gameplay Tags**, **Gameplay Ability System** (optional, for combat/status effects), **StateTree** or Behavior Trees for AI, **Common UI** for menus.
- **Game Feature Plugins** and modules to keep systems separate.
- Version control: Git with Git LFS, or Perforce if the team grows. `.gitignore` for Unreal (Binaries, Intermediate, Saved, DerivedDataCache).

## Networking
- Dedicated server, server-authoritative gameplay, client prediction for movement (Character Movement Component) and vehicles.
- Relevancy and replication graph/Iris to limit traffic. Dormancy for static structures.
- Target at launch: 8 players, a large map, hundreds of zombies via LOD'd AI.
- Online services: Steam via Online Subsystem, or **Epic Online Services** (free) for lobbies and voice.

## Persistence and backend
- Start with **SaveGame/serialized files** and a database such as SQLite on the server.
- Later: Postgres and a small backend for accounts and shared services if we want persistent cross-server profiles.

## World generation
- Hand-authored hero towns and POIs, plus a **procedural/semi-procedural pipeline** using Landscape heightmaps (World Machine or Gaea or Houdini), PCG for vegetation and rural props, and a road/spline tool.
- A "world generator" tool that places towns, roads and loot spawns from a config, so future maps are quicker to make.

## Art and audio
- Quixel/Fab assets and marketplace packs for early content; custom hero assets over time.
- Outback environment kit: red dirt, spinifex, gum trees, corrugated iron, fibro houses, windmills, road trains.
- Audio: Unreal MetaSounds, ambient bush audio, proper weapon sound design.

## Build and CI
- GitHub Actions for lint and static checks on C++ and data (JSON/CSV validation).
- Full Unreal builds need a self-hosted Windows runner or a build machine; plan for it at M0.
- Dedicated-server builds for Linux, packaged in Docker.

## Distribution
- Steam (primary target), itch.io for early tests. Dedicated server binary and Docker image for community hosting.

## Risks
| Risk | Mitigation |
|---|---|
| Scope is huge | Foundation first, strict milestone exit criteria, vertical slice gate |
| Large-world performance | World Partition, HLOD, Nanite, streaming budgets, early perf testing |
| Zombie crowd cost | Mass Entity, AI LOD, only fully simulate near players |
| Replication complexity | Server-authoritative from day one, data-driven items, dormancy |
| Binary assets and merges | Git LFS, file locking, small focused commits, data in text where possible |
| Cannot run editor in this cloud session | Marc runs and tests on his PC, Claude writes C++, data and docs |
| Art cost and quality bar | Marketplace assets first, hero assets later |
