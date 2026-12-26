# Zombie-Survival: Full Game Plan

# 01 - Vision

## Working title
Zombie-Survival (placeholder; see open questions).

## One-line pitch
You wake up in a ruined, infected region. Scavenge, build, and band together to survive the dead and the other survivors.

## What we take from each reference
- **DayZ**: Realistic scarcity, a large persistent map, tense player-vs-player encounters, deep inventory/medical/hunger simulation, permadeath-style consequence.
- **7 Days to Die**: Base building and defence against scheduled horde nights, a day/night cycle that drives danger, crafting and skill progression, destructible structures.
- **Rust**: Fast-moving server-wide progression (gather, craft, raid), offline-raid risk, territory and clan dynamics, wipe cycles.

## Design pillars
1. **Scarcity creates stories.** Food, water, medicine and ammo are always tight enough to force decisions.
2. **The night is dangerous.** Time of day changes the threat level. Zombies are a constant pressure, not just scenery.
3. **Build to survive, not to win.** Bases are shelters and workshops that can be defended, and can fall.
4. **Other survivors are the wildcard.** Trade, team up or ambush. Servers should support PvE-only and PvP rule sets.
5. **Small, finishable first.** Ship a fun co-op core before chasing a huge open world.

## Audience
Players of DayZ, 7DTD, Rust and similar survival games; friend groups of 2-8 who want to play together on a private or community server.

## Scope strategy
- **v0.1 (Prototype)**: single map chunk, one player, zombies, loot, basic survival. Proves the feel.
- **v0.5 (Co-op Alpha)**: 2-8 players on a dedicated server, building, crafting, horde nights.
- **v1.0 (Launch)**: PvE and PvP modes, full map, progression, persistent servers, polish.
- **Later**: modding, vehicles, more biomes, large PvP servers.

## Non-goals (for now)
- 100+ player servers, MMO-scale infrastructure.
- Photoreal graphics. Stylised low-poly keeps art cost low.
- Real-money monetisation or anti-cheat arms races at launch.
- Console ports.

## Success criteria
- A group of friends can survive 3+ in-game days together and want to start another run.
- Server runs stable with 8 players and 50+ zombies active at 30+ server tick rate.
- Save/load never loses a base or inventory.

---

# 02 - Core Mechanics

Each system lists its origin, a **MVP** version and **later** extensions.

## 1. Player survival stats (DayZ, 7DTD)
- Health, stamina, hunger, thirst, body temperature, plus status effects (bleeding, infection, broken leg).
- MVP: health, stamina, hunger, thirst, bleeding.
- Later: temperature and clothing insulation, sickness, blood type and transfusion.

## 2. Movement and combat (all)
- First-person (optional third-person toggle later). Sprint, crouch, jump, melee, ranged.
- Melee uses stamina. Guns are loud (attract zombies) and need ammo and maintenance.
- MVP: melee (bat, axe), one pistol, one rifle, one bow. Hit detection server-side.
- Later: weapon attachments, condition and jamming, ballistic drop.

## 3. Zombies (DayZ, 7DTD)
- Roaming, sight and sound detection, investigate noises, chase, lose interest.
- Types: walker, runner, brute, spitter, plus a night-time variant.
- Cheap AI: state machine (idle, wander, investigate, chase, attack) with navmesh, simple flow-field for hordes.
- MVP: walker and runner with sight/sound.
- Later: special infected, crowd pathing for 100+ horde.

## 4. Loot and items (DayZ)
- Items have slots, weight/size, condition and stack rules. Grid or slot inventory.
- World loot spawns by building type and region, respawns on a timer when no player is near.
- MVP: food, water, bandages, basic tools, weapons, ammo, building materials.
- Later: item degradation, containers, rarity tiers, military zones with better loot and higher risk.

## 5. Crafting and progression (7DTD, Rust)
- Recipes unlocked by blueprints found in the world or by skill level.
- Skills improve by use (melee, gathering, crafting, gunsmithing) rather than an XP slider.
- MVP: crafting menu with 20-30 recipes, simple skill levels.
- Later: workbench tiers, tech tree.

## 6. Resource gathering (Rust, 7DTD)
- Trees, rocks, ore nodes, scrap piles, animals to hunt, wells and water sources.
- Gathering is noisy and takes time. Tools have tiers.

## 7. Base building (7DTD, Rust)
- Grid-snapped building: foundation, wall, door, window, floor, roof, with wood, then metal, then reinforced tiers.
- Structural integrity: unsupported blocks collapse (7DTD flavour). MVP can simplify to a stability value per piece.
- Doors with locks and codes, storage, workbenches, campfire, furnace, sleeping bag (respawn).
- Damage model: zombies and players damage pieces. Upkeep decay on private servers optional.
- Later: traps, turrets, electricity, terrain deformation.

## 8. Horde nights (7DTD)
- Every N in-game days, a scaled horde targets the biggest player base or a random player.
- Scales with player count, gear and day number. Gives a goal and a rhythm.
- Server option: disable, soft (smaller), or hard.

## 9. Day/night, weather, world (all)
- 24 min real = 1 in-game day by default (configurable). Night is darker and more dangerous.
- Weather affects visibility, temperature and noise.
- World: procedural or hand-authored towns, roads, forests, military base, power plant. MVP is one hand-authored 2 km x 2 km map.

## 10. Multiplayer and PvP (DayZ, Rust)
- Server-authoritative. Server rule sets: **PvE** (no player damage), **Hardcore PvP** (full loot on death), **Wipe cycle** (map and bases reset every X weeks).
- Death: drop inventory in a lootable corpse bag. Respawn at sleeping bag or random coast spawn.
- Social: proximity voice and text, friends list, team/clan with shared base access.
- Trading: player trade window, later safe-zone traders.

## 11. Persistence
- Server saves world state (structures, containers, dropped items, zombie population seeds, time) every few minutes and on shutdown.
- Player profile: position, inventory, stats, skills, stored per player id.

## 12. UI and feel
- Minimal HUD, inventory screen, crafting screen, map with fog of war, compass.
- Audio is key: footsteps, distant groans, gunshot echoes, ambient night sounds.

## 13. Server and moddability
- Config files for rules (loot rate, zombie density, horde frequency, PvP, wipe).
- Mod hooks via data-driven items and recipes (JSON/resource files) so content can be added without engine changes.

---

# 03 - Tech Stack Recommendation

## Guiding constraints
- Built mostly via AI-assisted coding in text files, so the engine should have **text-based, diff-friendly project files** and a scripting language that is easy to generate and review.
- Needs a **dedicated headless server** for persistent worlds.
- Solo or tiny team, limited budget, so **free to use, no royalties** is a strong advantage.

## Engine options

| Engine | Pros | Cons |
|---|---|---|
| **Godot 4.x** (recommended) | Free, MIT licence, text scenes (`.tscn`) and scripts, lightweight, built-in high-level multiplayer (ENet/WebSocket, RPCs, spawner/synchroniser), headless server export, fast iteration | Smaller 3D toolset than Unity/Unreal, weaker out-of-box terrain and large-world streaming, fewer ready-made survival assets |
| Unity | Huge asset store, mature terrain, many netcode packages | Licence and pricing risk, binary-heavy scenes, more setup friction for AI-driven workflow |
| Unreal Engine 5 | Best visuals, strong multiplayer framework, world partition | Heavy, C++/Blueprint workflow is harder to build via text, large team assumption |

**Recommendation: Godot 4.x** with **GDScript** for gameplay and **C#/GDExtension only if profiling demands it**. Re-evaluate at the end of Milestone 1 if 3D world streaming proves too limiting. The vertical slice is the decision gate.

## Architecture
- **Server-authoritative simulation.** Clients send inputs; the server validates movement, combat, crafting and building and replicates state.
- Same codebase, two export targets: `client` and `dedicated-server` (headless).
- **Data-driven content**: items, recipes, loot tables, zombie types and building pieces live in JSON/`.tres` resources under `data/`.
- Entity layers: Player, Zombie, Item, Structure, WorldObject, each with a replication policy.
- Interest management: only replicate entities within ~150 m of each player.

## Networking
- Godot High-Level Multiplayer API over ENet (UDP), 20-30 Hz server tick, client-side prediction for the local player, interpolation for remote entities.
- Lag-compensated hit detection for ranged weapons (basic rewind in M3).
- Target: 8 players, 50-100 active zombies at launch. Scale later.

## Persistence and backend
- **MVP**: SQLite file on the server (via a Godot SQLite plugin) or JSON snapshots. Simple and zero-ops.
- **Later**: Postgres for multi-server shared accounts, with a small REST service for auth/profile (Supabase is a fine option).
- Accounts: Steam ID or platform-neutral token. Decision in open questions.

## World and art
- Terrain: Godot `Terrain3D` addon or heightmap meshes with chunk streaming. Map authored in Blender/heightmap tools.
- Art style: stylised low-poly using free/CC0 packs (Kenney, Quaternius) to start, custom later.
- Audio: freesound/CC0 to start, with a proper pass later.
- Navigation: Godot NavigationServer with baked regions per chunk.

## Tooling
- Git + GitHub, GitHub Actions for lint (`gdlint`/`gdformat`), unit tests ([GUT](https://github.com/bitwes/Gut)), and exporting server/client builds.
- Issue tracking: GitHub Issues generated from `docs/05-task-breakdown.md`.
- Branching: trunk-based with short-lived branches and PRs.

## Distribution
- Itch.io or direct download for early alpha, Steam later (needs Steamworks SDK, GodotSteam).
- Dedicated server as downloadable Linux binary plus Docker image.

## Risks
| Risk | Mitigation |
|---|---|
| Large-world performance in Godot | Small map first, chunking, profile early at M1 |
| Netcode complexity | Server-authoritative from day one, keep sync data small |
| Zombie count and AI cost | Cheap LOD AI, only simulate near players, flow-field for hordes |
| Scope creep | Hard milestone exit criteria, non-goals list |
| Art cost | Stylised low-poly, asset packs |

---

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

---

# 05 - Task Breakdown

Tick items off as they are done. Sizes: S (under a day), M (1-3 days), L (3-7 days).

## M0 Foundation
- [ ] S Create Godot 4 project, folder layout (`game/`, `server/`, `data/`, `assets/`, `tests/`)
- [ ] S Add `.gitignore`, `.gitattributes` (Git LFS for large assets), LICENSE
- [ ] S Coding conventions and `CLAUDE.md` for AI-assisted work
- [ ] M GitHub Actions: lint, GUT tests, export client + headless server
- [ ] S Issue and PR templates

## M1 Vertical slice (solo)
- [ ] M First-person controller: walk, sprint, crouch, jump, stamina
- [ ] M Test map: terrain, a small town of 6-10 buildings, forest, road
- [ ] M Day/night cycle with lighting
- [ ] L Zombie AI: state machine, navmesh, sight and hearing, attack
- [ ] M Melee combat (bat/axe) with hit detection and damage
- [ ] M Ranged weapon: pistol, ammo, noise that attracts zombies
- [ ] M Health, hunger, thirst, bleeding and bandages
- [ ] M Basic inventory (slots + hotbar) and item data format
- [ ] M Loot spawning in buildings by table
- [ ] S Death and respawn flow
- [ ] M Minimal HUD and sound pass (footsteps, zombie groans, ambience)
- [ ] S Playtest write-up and engine go/no-go decision

## M2 Survival depth
- [ ] M Full item system: weight, condition, stacking, containers
- [ ] M Clothing slots and temperature
- [ ] M Gathering: trees, rocks, scrap; tool tiers
- [ ] M Crafting system and 20-30 recipes (data-driven)
- [ ] M Cooking, campfire, water purification
- [ ] M Animals to hunt
- [ ] M Skills that level by use
- [ ] M Status effects: infection, broken bones, painkillers, splints
- [ ] M Map UI with compass and fog of war

## M3 Multiplayer core
- [ ] L Dedicated server build (headless) and client join flow
- [ ] L Server-authoritative movement with prediction and reconciliation
- [ ] M Replicate players, zombies, items, containers; interest management
- [ ] M Server-side combat validation and basic lag compensation
- [ ] M Inventory and crafting RPCs with validation
- [ ] M Lobby/server browser or direct connect by IP
- [ ] M Text chat and proximity voice (stretch)
- [ ] M Soak test with 8 bots for 30 min

## M4 Building and horde nights
- [ ] L Building piece system with snapping grid
- [ ] M Stability/structural integrity rules
- [ ] M Doors, locks, codes, storage chests, workbenches
- [ ] M Structure damage from zombies and players
- [ ] L Horde event director: schedule, scaling, targeting
- [ ] M Sleeping bag and bed respawn
- [ ] M Traps (spikes, barbed wire) as first defences

## M5 Persistence and admin
- [ ] L World save/load (structures, containers, dropped items, time)
- [ ] M Player profile persistence
- [ ] M Server config file and rule presets
- [ ] M Admin commands: kick, ban, teleport, give, time, wipe
- [ ] S Autosave and crash recovery tests
- [ ] S Docker image for the server

## M6 Modes and progression
- [ ] M PvE preset (no player damage) and PvP preset (full loot)
- [ ] M Corpse bag and loot-on-death rules
- [ ] M Team/clan system with shared building access
- [ ] M Blueprint/tech tier unlocks
- [ ] M Offline raid protection option
- [ ] M Wipe cycle tooling

## M7 World and content
- [ ] L Full 4 km map with towns, military base, power plant, roads
- [ ] M Loot tables per region with rarity tiers
- [ ] L Additional zombie types (brute, spitter, night variant)
- [ ] M More weapons, attachments, ammo types
- [ ] M Weather system
- [ ] L Vehicles (stretch: bike/car)

## M8 Polish and closed alpha
- [ ] L Audio mix and music
- [ ] M UI/UX pass, settings menu, key rebinding
- [ ] M Tutorial and first-run experience
- [ ] M Performance profiling and optimisation (zombies, rendering, netcode)
- [ ] M Telemetry and crash reporting (opt-in)
- [ ] M Closed alpha with 20 testers, feedback triage

## M9 Launch prep
- [ ] M Store page / itch.io page, trailer, screenshots
- [ ] M Server hosting guide and community docs
- [ ] M Anti-cheat basics (server validation, rate limits, logging)
- [ ] S Release checklist and versioning scheme

---

# 06 - Open Questions for Marc

Each has a default so work can start without waiting. Change any of these and the plan adapts.

| # | Question | Default |
|---|---|---|
| 1 | Engine: happy with Godot 4 (free, text-friendly), or do you prefer Unity/Unreal? | Godot 4 |
| 2 | Perspective: first-person only, or also third-person? | First-person, third-person toggle later |
| 3 | Platform: PC only (Windows/Linux)? | PC only |
| 4 | Primary mode: co-op PvE first, or PvP like DayZ/Rust first? | Co-op PvE first, PvP in M6 |
| 5 | Players per server at launch? | 8 |
| 6 | Art style: realistic or stylised low-poly? | Stylised low-poly |
| 7 | Setting and tone: real-world-like (DayZ), post-apocalyptic America (7DTD), or something original, e.g. Australian outback? | Original rural setting, name TBD |
| 8 | Name: keep "Zombie-Survival" or pick a title? | Placeholder |
| 9 | Free or paid release, and Steam or itch.io? | Decide after M6 |
| 10 | Team: just you and Claude, or will other people contribute art/code? | You and Claude |
| 11 | Budget for assets, hosting and tools? | Free assets only |
| 12 | Comfortable with an open-source repo? The repo is currently public. | Keep public for the plan, switch to private when code starts if you prefer |

---

