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
