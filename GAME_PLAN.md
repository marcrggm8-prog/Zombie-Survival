# Zombie-Survival: Full Game Plan

# 01 - Vision

## Working title
Zombie-Survival (placeholder; see open questions).

## One-line pitch
The dead are walking across the Australian outback. Scavenge, drive between outback towns, build a fortified base, and survive together with your mates.

## Direction (confirmed by Marc)
- **Engine:** Unreal Engine 5 for the real game. Godot may be used only for throwaway prototypes.
- **Mode:** **Co-op PvE is the core.** PvP is an optional server mode, never the focus.
- **Setting:** Outback and regional Australia, fictitious towns, Australian wildlife (including mutated animals), left-hand-side driving, Australian weapons and gear.
- **Look:** high-quality, realistic-leaning graphics (Nanite, Lumen), not placeholder art.
- **Foundation first:** modular systems so new content can be added without breaking the rest.

## What we take from each reference
- **DayZ**: scarcity, a large persistent map, deep inventory and medical simulation, loot hunting in towns.
- **7 Days to Die**: base building and defence, scheduled horde nights, day/night danger, crafting and skill progression, destructible structures.
- **Rust**: several distinct regions on one big map, gather-craft-build progression, strong base-building tiers, server rules and wipe cycles.

## Design pillars
1. **Co-op first.** Every system should be more fun with friends: shared bases, shared storage, roles (builder, driver, gunner, medic).
2. **Scarcity creates stories.** Food, water, fuel, medicine and ammo are tight.
3. **The night is dangerous.** Time of day, weather and horde nights drive the threat.
4. **Build to survive.** Bases climb from wood to titanium and can be defended with traps and turrets, and can fall.
5. **Distinctly Australian.** Outback roads, road trains, servos, pubs, farms, mines, bush and coast. Mutated roos, snakes, camels, crocs.
6. **Modular by design.** Items, crafting and building are separate systems with clean interfaces.

## Audience
Co-op groups of 2-8 who like DayZ, 7DTD and Rust but want a PvE-focused, Australian-flavoured game.

## Scope strategy
- **Prototype**: prove the loop and the foundation.
- **Co-op Alpha**: 2-8 players, dedicated server, building, crafting, driving, horde nights.
- **v1.0**: full map with several towns, full zombie roster, full building ladder, PvE and optional PvP, polish.
- **Later**: mod support, more regions, more vehicles, large servers.

## Non-goals (for now)
- 100+ player servers or MMO infrastructure.
- Console ports at launch.
- Real-money monetisation at launch.

## Success criteria
- A group of friends can survive many in-game days, drive between towns, and want another run.
- Stable dedicated server with 8 players, a large map, and horde nights at a playable frame rate.
- Save/load never loses a base, container or vehicle.
- A new item, recipe, building piece or zombie type can be added by data and content only, without engine rewrites.

---

# 02 - Core Mechanics

Systems are grouped into **three foundation pillars** (Items, Crafting, Building), plus World, Character, Creatures, Vehicles and Multiplayer. See [07-architecture.md](07-architecture.md) for how they plug together.

## Pillar A: Items, inventory and containers
- Everything you can touch is an **item** defined by data: id, name, mesh, weight, size, stack limit, durability, tags, and optional behaviours (food, weapon, tool, ammo, clothing, building piece, fuel).
- Actions: **pick up, drop, equip, use, split/merge stacks, store, carry, transfer, loot from corpses.**
- Inventory: grid or slot-weight hybrid, hotbar, equipment slots (head, torso, legs, feet, back, belt), carry weight limits and encumbrance.
- **Containers**: chests, lockers, fridges, car boots, backpacks, corpse bags, ute trays. Same container system everywhere. Lockable with keys or codes; shared with team permissions.
- World items: dropped items persist and despawn by rules. Loot spawns by region and building type.
- Item condition: durability, repair, spoilage for food, fuel for tools and generators.

## Pillar B: Crafting and progression
- Recipes are data: inputs, outputs, time, required station, required skill or blueprint.
- Stations: hand crafting, workbench, forge/furnace, campfire/stove, chemistry bench, gun bench, vehicle bench.
- Skills improve by use (melee, firearms, scavenging, building, mechanics, medicine, cooking).
- Gathering: trees, rocks, ore, scrap, wrecks, plants, water holes and bores, hunting and fishing.
- Crafting queue and a searchable recipe book. Recipes are discovered from blueprints, books and skill levels.

## Pillar C: Base building and defence
- Piece-based building with snapping: foundation, wall, doorway, window, floor, ceiling, roof, stairs, fences, gates.
- **Tier ladder:** wood, then stone, then concrete, then reinforced concrete, then titanium. Each tier has more health, cost, and resistance to zombie types and explosions.
- Structural stability: unsupported pieces collapse.
- Upgrade in place, repair, and demolish with refunds.
- Functional pieces: doors with locks, storage, workbenches, beds and sleeping bags (respawn), water tanks, solar and generators, lights.
- **Defences:**
  - Barbed wire, spike and tank traps, electric fences, pit traps, landmines.
  - **Manual turrets** (player-operated mounts).
  - **Automated turrets** (power and ammo; target priority; friend/foe by team).
  - Reinforced gates and gate-houses, watchtowers.
- Zombies and hordes damage structures. Explosive zombies breach lower tiers.
- Base ownership: shared by a team with permission levels.

## Zombies and creatures
- **Zombie types:** walker (slow), runner (fast), crawler (legless, low hitbox), brute (tanky), **exploder** (bloated, detonates on death and damages structures), spitter, night-feral variant. Plus a boss or two later.
- Senses: sight, sound, smell (blood), with investigate, chase and give-up states.
- Hordes: scheduled **horde nights** that scale with day number, players and base strength; they path toward the biggest base or a target.
- Performance: Mass Entity style crowd simulation for far/large groups, full AI only near players.
- **Australian wildlife:** kangaroos, emus, wild camels, dingoes, feral pigs, snakes, crocodiles (north), spiders. Passive, huntable, or hostile. **Mutated** variants (e.g. mutated roos) as dangerous encounters.

## World
- Large map made of several **regions** with different towns and flavour: dry outback, red-dirt mining town, farming/regional town, coastal town, desert salt flats, bush and creek country.
- Roads, dirt tracks, outback highway, rail line, farms, stations, servos, pubs, caravan parks, mines, water towers, airstrips.
- Day/night, weather (heat, dust storms, rain), temperature that matters (heat and cold).
- Points of interest with better loot and higher risk (army depot, hospital, mine, research facility).

## Character
- **Character generator**: body type, face, skin tone, hair, scars, age, voice; clothing and gear are separate layers so they show on the body.
- Survival stats: health, stamina, hunger, thirst, body temperature, bleeding, infection, broken bones, radiation/toxin if used.
- First-person with third-person view toggle.

## Weapons and gear (Australian flavour)
- Melee: cricket bat, machete, axe, shovel, crowbar, tomahawk, star picket.
- Ranged: slingshot, bow, .22 rifle, pump shotgun, bolt-action hunting rifle, lever action, SKS-style rifles, pistols, flare gun.
- Tools: jerry cans, fencing wire, chainsaw, welder, torches, CB radio, water bladders, swags.
- Weapon conditions, ammo types, suppressors, and attachments later.

## Vehicles
- Drive on the **left-hand side of the road**, right-hand-drive cars (ute, 4WD, sedan, motorbike, quad, later road train and tractor).
- Fuel, repair, storage in boot, headlights and horn that attract zombies, bull bars, roof racks.
- Outback distance makes vehicles essential, so fuel and mechanics matter.

## Multiplayer and modes
- Dedicated servers, 2-8 players at launch, server-authoritative.
- **Modes:** Co-op PvE (default). Optional PvP toggle and raiding rules for servers that want it. Wipe cycles optional.
- Death: drop gear in a corpse bag, respawn at bed or random spawn.
- Team, shared bases, shared map pins, text and proximity voice.

## Persistence
- Server saves world state (structures, containers, items, vehicles, time, horde progress) and per-player profiles.
- Autosave plus save-on-shutdown, with backups.

## Presentation
- High-quality visuals: Nanite, Lumen, volumetric clouds, proper outback lighting, quality audio.
- Clean UI: inventory, crafting, building wheel, map, vehicle HUD.

## Server and modding
- Config for rules (loot, zombie density, horde frequency, PvP on/off, wipe).
- Content added through data assets and Game Feature plugins.

---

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

---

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

---

# 05 - Task Breakdown

Tick items off as done. Sizes: S (under a day), M (1-3 days), L (3-7 days), XL (more than a week, split before starting).
Items marked **[Editor]** need the Unreal editor on Marc's PC.

## M0 Foundation setup
- [ ] S Install UE5 (latest stable), create C++ project, set up folder layout and modules
- [ ] S Unreal `.gitignore`, Git LFS rules, `.gitattributes`
- [ ] M Module/plugin skeleton: Core, ItemSystem, CraftingSystem, BuildingSystem, CharacterSystem, CreatureSystem, WorldSystem, VehicleSystem, SurvivalMode
- [ ] M Gameplay Tags setup and naming conventions
- [ ] M Data asset pipeline: definitions, registry, validation tool
- [ ] S `CLAUDE.md` with coding and naming conventions
- [ ] M CI: static checks and data validation; plan for build runner
- [ ] S Issue and PR templates

## M1 Item foundation
- [ ] M ItemDefinition / ItemInstance types and registry
- [ ] M Fragments: Edible, Equippable, Weapon, Fuel, Placeable
- [ ] L Inventory component: slots/grid, weight, stack split/merge
- [ ] M ContainerComponent shared by chests, backpacks, corpses, vehicles
- [ ] M World pickups, drop, interact trace and prompt
- [ ] M Equipment slots and hotbar
- [ ] M Inventory UI (Common UI) and container UI
- [ ] M Loot tables and spawn manager
- [ ] M Save/load of items and containers
- [ ] M Automation tests for inventory and containers
- [ ] S Debug console: give item, clear inventory

## M2 Crafting foundation
- [ ] M RecipeDefinition and recipe registry
- [ ] M Crafting component with queue, timers, cancel/refund
- [ ] M Crafting stations (hand, workbench, forge, campfire) as interactable containers
- [ ] M Gatherable resource nodes (trees, rocks, scrap) and tools
- [ ] M Skill system: XP by use, unlocks
- [ ] M Blueprint/book discovery
- [ ] M Recipe book UI
- [ ] M Tests for recipe resolution

## M3 Building foundation
- [ ] L BuildPieceDefinition and snapping socket system
- [ ] L Placement ghost, validity checks, build mode UI (building wheel)
- [ ] M Tier definitions: wood, stone, concrete, reinforced concrete, titanium
- [ ] M Upgrade in place, repair, demolish with refund
- [ ] L Stability / structural integrity
- [ ] M Doors, windows, gates, locks and codes
- [ ] M Ownership and team permissions
- [ ] M Structure damage and destruction
- [ ] M Save/load of structures

## M4 Survival vertical slice
- [ ] M First-person character, movement, stamina; third-person toggle
- [ ] M Stats: health, hunger, thirst, temperature, bleeding
- [ ] M Status effects (GAS or custom): infection, broken leg, painkillers
- [ ] M Day/night cycle, outback lighting, basic weather
- [ ] L Zombie AI (walker, runner, crawler) with sight and hearing
- [ ] M Melee and one ranged weapon
- [ ] M Small test town (hand-built, Australian style) with loot
- [ ] M HUD, death, respawn, sleeping bag
- [ ] S Playtest write-up

## M5 Multiplayer co-op
- [ ] L Dedicated server build and join flow
- [ ] L Replication for inventory, containers, building, creatures
- [ ] M Server validation of all actions
- [ ] M Relevancy, dormancy and bandwidth budget
- [ ] M Lobby / direct connect, EOS or Steam sessions
- [ ] M Text chat and proximity voice
- [ ] M 8-bot soak test

## M6 Defence and hordes
- [ ] M Traps: barbed wire, spikes, landmines, pit traps
- [ ] L Manual turrets
- [ ] L Automated turrets with power, ammo, targeting rules
- [ ] M Power system: generators, solar, wiring
- [ ] M Exploder, brute and spitter zombie types
- [ ] L Horde director: schedule, scaling, targeting
- [ ] M Structure damage from explosions

## M7 Persistence and admin
- [ ] L Full world save/load with versioned format and migration
- [ ] M Player profile persistence
- [ ] M Server config and rule presets (PvE default, PvP toggle)
- [ ] M Admin commands and logging
- [ ] S Backups and crash recovery tests
- [ ] S Docker image for Linux server

## M8 World generator and map
- [ ] XL World generator tool: regions, towns, roads, POIs, loot density
- [ ] L Landscape and World Partition setup for the large map
- [ ] L PCG vegetation and rural prop scattering
- [ ] L Hero towns: mining town, farm town, coastal town, bush town
- [ ] M Roads, fuel stops, signs, left-hand road layout
- [ ] M Map UI with compass and fog of war
- [ ] M Wildlife spawn system

## M9 Vehicles and creatures
- [ ] L Chaos vehicle base, right-hand-drive layout
- [ ] M Ute, 4WD, motorbike, quad
- [ ] M Fuel, repair, vehicle storage, damage
- [ ] M Wildlife roster: kangaroo, emu, camel, dingo, pig, snake
- [ ] L Mutated animals and boss creature
- [ ] M Hunting, butchering and animal loot

## M10 Character generator and progression
- [ ] L Character creator: body, face, skin, hair, voice
- [ ] M Clothing layers on character
- [ ] M Skill trees and tech unlocks
- [ ] M Optional PvP mode and raiding rules
- [ ] M Wipe tools

## M11 Content and polish
- [ ] L Weapon roster and Australian gear
- [ ] L Audio design and music
- [ ] L Art pass and hero assets
- [ ] M UI/UX pass and settings
- [ ] M Tutorial and onboarding
- [ ] L Performance optimisation
- [ ] M Balance pass (loot, hordes, costs)

## M12 Closed alpha and launch prep
- [ ] M Closed alpha with testers, feedback triage
- [ ] M Crash and telemetry reporting
- [ ] M Store page, trailer, screenshots
- [ ] M Server hosting docs
- [ ] S Release checklist

---

# 06 - Decisions and Open Questions

## Decided (Marc, 26 Dec 2026)
| Topic | Decision |
|---|---|
| Final engine | Unreal Engine 5 (Godot only for throwaway prototypes) |
| Core mode | Co-op PvE. PvP is an optional mode, not the focus |
| Setting | Outback and regional Australia, fictitious towns, left-hand driving |
| Map | Large, several regions and towns, travel between them (Rust-style areas) |
| Creatures | Australian wildlife plus mutated animals |
| Zombies | Slow, fast, crawling and exploding types, and more |
| Building | Wood, stone, concrete, reinforced concrete, titanium |
| Defences | Barbed wire, traps, manual and automated turrets, reinforced gates |
| Structure | Modular: items, crafting and building as separate systems; world and character generators |
| Graphics | High quality |

## Still open (defaults let work continue)
| # | Question | Default |
|---|---|---|
| 1 | Which Unreal version, and are you on Windows? What PC specs (GPU, RAM)? | Latest stable UE5, Windows |
| 2 | Players per server at launch | 8 |
| 3 | Realism of graphics: photoreal or slightly stylised? | Realistic-leaning |
| 4 | Name of the game | Placeholder "Zombie-Survival" |
| 5 | Free or paid, Steam or other? | Steam, decide later |
| 6 | Team: just you and Claude, or others for art, audio, code? | You and Claude |
| 7 | Budget for marketplace assets, hosting, tools? | Free and low-cost assets first |
| 8 | Respawn/death penalty for co-op: drop all, drop some, keep gear? | Drop backpack contents, keep equipped basics |
| 9 | Do zombies damage structures on all servers, or can that be toggled? | On, toggle in config |
| 10 | Keep the repo public or switch to private when code starts? | Public for the plan, private later |
| 11 | Do you want me to prototype in Godot first for feel, or go straight to Unreal? | Straight to Unreal for foundation |
| 12 | Which build is the first playable target (M4 vertical slice)? | One test town, solo |

## Practical note
The Unreal editor can't run in this cloud session. I can write C++ modules, data definitions and docs here, but compiling and playtesting happens on Marc's PC.

---

# 07 - Modular Architecture

The goal: three big systems (Items, Crafting, Building) plus World, Character, Creatures and Vehicles that can each grow without breaking the others.

## Layers
1. **Core**: shared types, Gameplay Tags, interfaces, save/load, replication helpers, data registry.
2. **Foundation systems** (each a separate module or Game Feature plugin):
   - `ItemSystem` (definitions, instances, stacks, pickups, containers, inventory component)
   - `CraftingSystem` (recipes, stations, queues, blueprints)
   - `BuildingSystem` (pieces, snapping, tiers, stability, ownership, defences)
   - `CharacterSystem` (stats, status effects, equipment, character generator)
   - `CreatureSystem` (zombies, wildlife, AI, hordes)
   - `WorldSystem` (world generator, regions, loot spawning, time and weather)
   - `VehicleSystem`
   - `SurvivalMode` (game mode, rules, persistence, server config)
3. **Content**: data assets, meshes, sounds. Added without touching code.

## Rules that keep it modular
- **Dependencies point downward only.** Foundation modules depend on Core, never on each other directly. Cross-system calls go through interfaces (`IInteractable`, `IContainer`, `IDamageable`, `ISaveable`, `IPowered`) and events.
- **Everything is data.** An item, recipe, building piece, zombie, loot table, or region is a Data Asset. Adding one never requires a code change.
- **Gameplay Tags** describe capabilities (e.g. `Item.Weapon.Melee`, `Building.Tier.Concrete`, `Zombie.Explosive`). Systems query tags, not types.
- **Fragments/components over inheritance.** An item gets behaviours via small fragments (Edible, Equippable, Weapon, Fuel, BuildingPlaceable).
- **One container system.** Chests, backpacks, vehicles, corpses and workbench inputs all use the same container component.
- **Server-authoritative.** Every action (pickup, drop, craft, place, upgrade, damage) is a validated server request.
- **Save format is versioned** with migration, so new fields never break old saves.

## Key contracts (sketch)
- `ItemDefinition` (data): id, tags, weight, size, stack, fragments.
- `ItemInstance` (runtime): definition, count, durability, custom state.
- `ContainerComponent`: slots/grid, filters, permissions, replication.
- `RecipeDefinition`: inputs, outputs, station tag, time, skill requirement.
- `BuildPieceDefinition`: mesh, snap sockets, tier, health, cost, upgrade path.
- `CreatureDefinition`: stats, senses, abilities, drops, spawn rules.
- `WorldRegionDefinition`: biome, towns, loot tables, creature tables.

## Tools to build early (to make content fast)
- Item/recipe/building-piece validation tool (editor utility).
- Debug console: give item, spawn zombie, set time, teleport, godmode.
- World generator editor tool and a loot-table previewer.
- Character creator preview scene.

## Testing
- Unit tests for data validation, container rules, crafting resolution and save/load (Unreal Automation tests).
- Soak tests with bot clients on a dedicated server.

---

# 08 - Setting and World Design

## Setting
Present-day outback and regional Australia during an outbreak. Dry, hot, remote, with long drives between small settlements. Driving is on the **left**. Fictional towns, with real-feeling culture: pubs, servos, footy ovals, RSL clubs, milk bars, caravan parks, silos and windmills.

## Map concept (large, several distinct regions)
Roughly 10 km x 10 km to start (tune after performance tests), with drivable roads between regions.

| Region | Feel | Key places (all fictional) |
|---|---|---|
| Red Centre | Red dirt, spinifex, ranges | Mining town, roadhouse, airstrip, water bore |
| Wheatbelt / farmland | Paddocks, silos, sheds | Regional town with hospital, farm stations, rail siding |
| Coastal | Beaches, surf club, fishing | Seaside town, caravan park, jetty, lighthouse |
| Bushland / river country | Gum forests, creeks | Small bush town, sawmill, national park campground |
| Desert / salt flats | Hard, empty, dangerous | Abandoned mine, research outpost, army depot |

Each region: its own loot flavour, wildlife and mutation tables, threat level, and a "hub" town where players can base.

## Example fictional towns (placeholders)
Dusty Creek, Red Gum Ridge, Coolabah Flats, Port Wallaby, Mount Brindle, Salt Lake Junction.

## Wildlife
Kangaroos, wallabies, emus, camels, dingoes, feral pigs, snakes, spiders, crocs (north), plus **mutated** versions (e.g. a hulking infected roo) as rare, dangerous encounters. Hunting gives food and materials.

## Roads and travel
Highway, dirt tracks, bridges, roadhouses for fuel, wrecks and roadblocks, rail line. Road trains and cars as hazards and loot.

## World generator (tool)
Config-driven: region layout, town templates, road splines, loot density, vegetation (PCG), POIs. Output: a streaming World Partition level. Lets us make a second map later without starting over.

## Tone and content notes
Gritty but dark-humoured Australian character. Keep violence in the zombie-genre norm. Animal and Indigenous cultural content should be handled respectfully; avoid using sacred sites or stereotypes and consult before adding cultural references.

---

