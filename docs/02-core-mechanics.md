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
