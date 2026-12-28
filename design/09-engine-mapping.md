# 09 - Engine Mapping: Unreal 5 or Unity

The design is written so the engine choice only changes the *glue*, not the rules. Unreal remains the likely target (see `docs/03-tech-stack.md`), but nothing here depends on it.

## 1. Data import
`data/*.csv` and `data/*.json` stay the **source of truth** in git (text, diffable, validated in CI). The engine imports them:
| | Unreal 5 | Unity |
|---|---|---|
| Items, weapons, zombies, recipes | CSV import into **DataTables** (one `FTableRowBase` struct per file) or a small editor tool that creates `UPrimaryDataAsset`s | Editor importer that creates **ScriptableObjects** (or load the files from `StreamingAssets` and parse at startup; fine for a first playable) |
| Loot tables, regions, horde, server rules | JSON parsed into `USTRUCT`s (JsonObjectConverter) | `JsonUtility` / Newtonsoft into plain C# classes |
| Item IDs | `FName` + `FGameplayTag` for categories (`Item.Weapon.Melee`) | `string` ID in a registry; tags as a `[Flags]` enum or string set |
| Asset links (mesh, icon, sound) | Soft references by item ID through an asset manager (Primary Asset IDs, Game Feature plugins) | Addressables keyed by item ID |
Rule: **meshes, icons and sounds are looked up by ID**, never stored in the data tables. Missing art falls back to a placeholder, so design data can be tested before art exists.

## 2. Keep rules out of engine types
Write each system as a plain class with no engine inheritance, and a thin engine wrapper:
```
SimCore (plain C++ / C#):  StatsSim, InventorySim, ContainerSim, CraftingSim, BuildingGraph (stability),
                           DamageResolver, LootRoller, HordeDirector, PowerGrid, TemperatureModel, DeathRules
EngineGlue:                Components/Actors (Unreal) or MonoBehaviours/ECS systems (Unity) that call SimCore,
                           own the replication, physics, animation, audio and UI
```
Benefits: the pseudocode in this folder maps one to one, systems get unit tests without opening the editor (important because cloud sessions cannot run either editor), and swapping engine means rewriting glue, not rules. In Unreal, SimCore is a plain C++ module (no `UObject`). In Unity, it is a plain C# assembly (`.asmdef`, no `UnityEngine`) tested with NUnit.

## 3. Server actions (the network contract)
Every player action is a **validated server request**; the same list works with Unreal RPCs or Unity netcode.
```
Move(input) | Look | Sprint(on/off) | Jump | Interact(target) | PickUp(world_item) | Drop(slot, qty)
MoveItem(from_container, slot, to_container, slot, qty) | Equip(slot) | UseItem(slot) | Consume(slot)
SearchContainer(c) | CraftStart(recipe, station) | CraftCancel(i) | ReadBook(slot)
Attack(weapon, aim) | Reload | ToggleMount(turret)
PlacePiece(piece_id, tier, transform) | UpgradePiece(id, tier) | RepairPiece(id) | DemolishPiece(id)
SetLock(door, code) | EnterVehicle(v, seat) | VehicleInput(throttle, steer, brake) | Refuel(v, can)
Revive(player) | TeamInvite(player) | Respawn
```
Validation examples: distance to target (< 3 m), has the item, has permission, skill level, stack counts, cost resources, placement legality (overlap, stability), rate limit (max 20 actions/s), cooldowns. Clients never decide damage, loot, or stats.

## 4. Replication and tick budget
| System | Rate | Notes |
|---|---|---|
| Player movement | 30 Hz send, client prediction + server reconciliation | Engine character controller |
| Vehicles | 20 Hz, server authoritative with client smoothing | Hardest netcode item; cap 4 seats |
| Zombie AI (near) | 10 Hz brain, 30 Hz move | Perception 5 Hz; see LOD in [03](03-combat-and-creatures.md) |
| Zombie AI (mid/far) | 2 Hz / position only | Mass Entity (Unreal) or DOTS (Unity) |
| Stats (hunger etc.) | 1 Hz server tick, replicate on change by 1 unit | Owner-only replication |
| Building | On change; **dormant** otherwise | Pieces are static replicated actors/network objects with HP only |
| Containers | On open, delta | Owner-only to the viewer(s) |
| Horde director, weather, time | 1 Hz server, time synced by seed + start time | Clients render weather locally from the seed |
| Save | Autosave every 5 min on a background thread, backups kept 12 | Versioned format below |
Bandwidth budget per player: under 40 KB/s average with 8 players and 150 zombies in the sim (relevancy radius 150 m for AI, 400 m for vehicles).

## 5. Save format (versioned)
```json
{ "version": 1, "seed": 12345, "game_time": {"day": 12, "hour": 14.5},
  "players": [{"id": "...", "team": 3, "pos": [..], "stats": {..}, "skills": {"melee": 5}, "inventory": [{"id":"bandage","qty":4,"dur":0}], "recipes_read": ["book_engineering"]}],
  "pieces": [{"id": "wall", "tier": "stone", "cell": [12,7,0], "hp": 1500, "team": 3}],
  "containers": [{"uid": 991, "contents": [..]}], "vehicles": [{"id": "ute", "pos": [..], "fuel": 41.5, "parts": {"engine": 0.9}}],
  "horde": {"next_day": 14}, "loot_state": {"rolled_cells": [..]} }
```
New fields never break old saves: every loader reads by key with defaults, and a migration function runs for each `version` bump.

## 6. Where Unreal and Unity actually differ
| Area | Unreal 5 | Unity | Impact on the design |
|---|---|---|---|
| **Units and axes** | cm, left-handed Z-up | m, left-handed Y-up | Data is in metres, Z-up. Importers convert (x100 and axis swap for Unity). |
| **Terrain, big world** | Landscape + World Partition, PCG, HLOD | Terrain + Sub Scenes/Addressables; large worlds need more custom streaming | 10 x 10 km is comfortable in Unreal and workable in Unity with chunking |
| **Visual ceiling** | Nanite, Lumen, volumetric clouds out of the box | URP/HDRP; HDRP is close but needs more tuning, no Nanite equivalent | "Realistic-leaning graphics" is cheaper in Unreal |
| **Networking** | Built-in replication (Iris), dedicated server target, prediction in Character Movement | Netcode for GameObjects, Netcode for Entities, Mirror or Fish-Net (choose one; ecosystem is more fragmented) | The server-action list is the same; Unreal has more built in for 8 players |
| **Crowds** | Mass Entity (new, API still evolving) | DOTS/ECS (stable but a different programming style) | Both fit the LOD scheme; Unity DOTS has more community code |
| **AI** | StateTree or Behaviour Trees, EQS, built-in nav mesh | Behaviour packages or custom FSM, NavMesh components | The FSM in [03](03-combat-and-creatures.md) ports directly |
| **Vehicles** | Chaos Wheeled Vehicles (improving, needs tuning) | WheelCollider (basic) or paid packages | Use the physics numbers in [06](06-vehicles.md) as starting points; expect tuning time either way |
| **Destruction** | Chaos Destruction (optional); piece HP system is independent | No built-in; use pooled debris | Gameplay uses HP and collapse rules only; visuals are optional |
| **Building snapping** | Socket components on piece actors | Anchor child transforms | Same grid (3 m), same data |
| **Gameplay framework** | Gameplay Ability System optional (status effects fit it but plain components work) | No equivalent; plain components | Status effects are specified as data and simple rules, no GAS dependency |
| **Language and tooling** | C++ (slow compile) and Blueprints, binary `.uasset` | C#, fast iteration, text-friendly scenes with YAML | Claude can write either; Unity iterates faster, Unreal ships heavier graphics |
| **Cloud-session limits** | Cannot run the editor here; C++ cannot be compiled without the engine | Same limit, but plain C# libraries compile and test with `dotnet` | SimCore as plain C#/C++ means more can be tested in the cloud |
| **Licensing** | Royalty above a revenue threshold (check current terms) | Per-seat/subscription terms that have changed before (check current terms) | Check before launch |
| **Dedicated server** | First-class | Supported (headless build) | Both fine |
Honest read: **Unreal gives the best graphics and networking per hour of work; Unity gives faster iteration.** The data and rules here do not need to change for either.

## 7. Build order once the engine is picked
| Step | Engine-side work | Design inputs ready |
|---|---|---|
| 1 | Project, modules, importer for the data files, registry and ID lookups | All of `data/` |
| 2 | ItemSim, ContainerSim, inventory UI, loot rolling | `items.csv`, `loot_tables.json`, [02](02-survival-and-character.md), [05](05-crafting-and-loot.md) |
| 3 | CraftingSim and stations | `recipes.csv`, `functional_pieces.csv` |
| 4 | Building graph, tiers, stability, permissions | `build_tiers.json`, `build_pieces.csv`, [04](04-building-and-defences.md) |
| 5 | Stats, temperature, status effects, day/night | `survival.json`, [02](02-survival-and-character.md), [08](08-world-and-regions.md) |
| 6 | Damage resolver, weapons, zombie FSM, senses | `weapons.csv`, `zombies.csv`, [03](03-combat-and-creatures.md) |
| 7 | Dedicated server and replication of steps 2 to 6 | Section 3 and 4 above |
| 8 | Horde director, traps, turrets, power | `horde.json`, `defences.csv` |
| 9 | Vehicles and wildlife | `vehicles.csv`, `wildlife.csv`, [06](06-vehicles.md) |
| 10 | World generator and regions, persistence and presets | `regions.json`, `server_rules.json`, [07](07-coop-and-death.md) |
This matches the existing milestones M0 to M10 in `docs/04-milestones.md`; nothing needs re-planning if the engine changes.
