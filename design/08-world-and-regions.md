# 08 - World, Time, Weather and the Five Regions

Data: `regions.json`, `survival.json` (time), `horde.json`.

## Map
10 km x 10 km, origin south-west, x east, y north. Regions tile the map exactly (checked by `validate_data.py`).
```
 y=10  +-----------------------+-----------------------+
       |  WHEATBELT  (0-5,5-10)|  BUSHLAND  (5-10,5-10)|
       |  Coolabah Flats       |  Red Gum Ridge        |
 y=5   +-----------+-----------+-----------+-----------+
       |  DESERT   | RED CENTRE (3-7,0-5)  |  COASTAL  |
       | (0-3,0-5) | Dusty Creek           | (7-10,0-5)|
 y=0   +-----------+-----------+-----------+-----------+
      x=0         x=3         x=7         x=10
```
Hubs (Coolabah Flats, Red Gum Ridge, Port Wallaby, Dusty Creek, Salt Lake Junction) are connected by sealed highway ([06](06-vehicles.md)); the highway between hubs is about 6 to 9 km. A Coolabah Flats to Dusty Creek drive is roughly 4 to 6 minutes real time in a ute.

## Regions at a glance
| Region | Threat | Starter? | Temp day (C) | Zombies / km2 | Loot x | Mutant % | Notable POIs |
|---|---|---|---|---|---|---|---|
| Wheatbelt | 1 | **yes** | 22 to 34 | 6 | 1.0 | 1 | Hospital, silos, rail siding, school |
| Bushland and River | 2 | | 16 to 28 | 8 | 0.9 | 2 | Sawmill, campground, ranger station, crocs in rivers |
| Coastal | 3 | | 20 to 27 | 14 | 1.0 | 3 | Surf club, jetty, lighthouse, caravan park |
| Red Centre | 4 | | 28 to 42 | 10 | 1.15 | 5 | Mine (titanium ore, cement inputs), roadhouse, airstrip |
| Desert and Salt Flats | 5 | | 32 to 46 | 7 | 1.3 | 10 | Army depot, research outpost, abandoned mine |
Hordes in tougher regions are bigger (x1.0, 1.0, 1.1, 1.15, 1.25). **Hub towns** have a 40 m no-build centre, a servo, a general store and a safe respawn edge. Bases can be built anywhere else.

### Region identities (how each plays differently)
- **Wheatbelt:** gentle learning curve. Plenty of farm sheds (tools, scrap, fence wire, shotgun/lever rifle, saltpetre), a hospital for medicine. Wildlife: roos, emus, pigs, snakes. Long sight lines.
- **Bushland:** dense scrub (sight 20 m), water and wood in abundance, logs and sawmill. Crocs in rivers, snakes. Easy to build, easy to ambush.
- **Coastal:** densest zombies, fishing gear, rope and fuel, caravan parks, tidal rivers with crocs. Storms (lightning at night).
- **Red Centre:** extreme heat by day, cold nights, scarce water, dust storms, camels. Mine nodes give stone, cement, sand, gunpowder inputs and titanium ore access.
- **Desert and salt flats:** the endgame. Army depot (keycard doors, .308, vests), research outpost (circuits, glands, books), freezing nights, 10% mutants. Almost no water.

## Time and light
Day length 48 real minutes. Sunrise 06:00, sunset 19:30, night 20:00 to 05:30. Light follows a smooth curve; dusk and dawn are 30-minute blends. Sight: zombies see about half as far at night (`sight_night_m`) except ferals. Players can use flashlights (battery) and fire; light attracts within the cone range. The day counter advances at 00:00; horde nights follow `horde.json`.

## Weather
Each region has a weighted weather table (`weather` in `regions.json`), rolled every 4 game hours with persistence (60% chance to stay):
| Weather | Effect |
|---|---|
| Clear | Baseline |
| Overcast | -3 C effective, shorter sight on distance |
| Rain | -5 C wet, fills water tanks (2 L/min), +50% noise masking, vehicles grip x0.7 |
| Heatwave | +6 C ambient, thirst x1.2 |
| Dust storm | Sight 15 m for zombies and players, noise radius -50%, vehicles grip x0.8 |
| Storm | Rain plus lightning (rare structure fires on wood), wind noise |
| Bushfire smoke | Sight -50% |
Wood structures take fire damage x1.5, stone and above ignore it.

## Roads and travel
- Highways (110 km/h), dirt tracks (60 km/h), bridges over creeks, rail line (decor and a route for later trains).
- Wrecks every 1.5 km on roads, a roadblock at hub borders, a few left-lane pile-ups with loot (`vehicle_wreck`).
- Fuel stops: every hub servo and the Mount Brindle roadhouse and Salt Lake Junction; mostly dry, loot-based.

## Points of interest
| POI | Region | Loot table | Notes |
|---|---|---|---|
| Hospital | Wheatbelt | hospital | Medicine, first aid kits, rare book |
| Mine site | Red Centre, Desert | mine_site | Titanium ore, cement, sand, gunpowder |
| Army depot | Desert | army_depot | Keycard door; boss spawn later |
| Research outpost | Desert | research_outpost | Circuit boards, glands, keycard |
| Sawmill | Bushland | workshop | Planks and tools |
| Surf club / jetty | Coastal | fisher_shack, caravan_park | Rope, food, flares |
| Roadhouse | Red Centre | servo | Fuel and drinks |

## Tone note
Gritty, dark-humoured Australian setting; fictional towns only. Avoid sacred sites and Indigenous cultural imagery without consultation (from `docs/08-setting-and-world.md`).
