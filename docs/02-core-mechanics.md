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
