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
