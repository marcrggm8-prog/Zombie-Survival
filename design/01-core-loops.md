# 01 - Core Loops

## Loop 1: Moment to moment (seconds to minutes)
**Scan, move, loot, fight or avoid, retreat.**
1. Approach a building. Noise and light are the cost of speed (see noise radii in [03](03-combat-and-creatures.md)).
2. Search containers (1.5 to 4 s each, scavenging skill shortens it). Each search rolls a loot table.
3. Zombies notice by sight, sound or smell. Choose: fight (melee is quiet, guns are loud), sneak, or lure and leave.
4. Fill backpack up to carry limit, then go home or to the vehicle.

Design intent: every loud action has a cost. Gunfire at 90 to 180 m radius pulls the whole street, so players mix melee, bows and slingshots with the odd rifle shot.

## Loop 2: One game day (48 real minutes)
| Game time | Real min | Typical play |
|---|---|---|
| 06:00 to 12:00 | 0 to 12 | Mild; best time to travel and loot towns |
| 12:00 to 19:30 | 12 to 28 | Hot in the Red Centre and desert (28 to 46 C), drink more |
| 19:30 to 20:00 | 28 to 29 | Dusk; head home, light fires and floodlamps |
| 20:00 to 05:30 | 29 to 44 | Dark. Zombie sight halves, night ferals appear after horde 6, lights attract. Craft, repair, sleep |
| 05:30 to 06:00 | 44 to 48 | Dawn; leftover zombies thin out |

Per day a solo player needs roughly: **0.5 day of hunger** (about 50 food points) and **0.83 day of thirst** (about 83 thirst points). That is about 2 cans plus 2 clean bottles per game day, so a farm town house (2 to 4 rolls) covers about half a day. Players must keep moving to new buildings, which creates the drive-between-towns pressure.

## Loop 3: Seven-day horde cycle
- **Day 1 to 6:** loot, gather, build, upgrade. Daily threat rises with region and night.
- **Day 6 evening:** announcement 6 game hours before, siren 1 hour before (see `horde.json`).
- **Day 7 night (21:00 to 05:00):** three waves at 21:00 (30%), 23:30 (40%) and 02:00 (30%). The director picks the highest "heat" base in 1.5 km and walks the horde to it.
- **Morning after:** repair (25% of piece cost restores full HP), restock ammo, loot drops from the horde, then expand.
Horde size scales with players, horde number and region (see `balance_report.py` output: a 4-player team faces 28 zombies on day 7 and 52 on day 56).

## Loop 4: Long-term progression
```
Day 1 to 3    hand craft, wood base, melee, scavenge a town, find first water bore
Day 4 to 10   workbench, forge, stone tier, bow/.22, first vehicle (ute)
Day 10 to 25  concrete tier, shotgun/lever rifle, generator, manual turret, range trips to a second region
Day 25 to 50  reinforced concrete, chem bench, antibiotics, auto turrets (.22 then shotgun), 4WD
Day 50+       titanium (desert mine + books), .308 turret, army depot run, boss content (later)
```
Gates that pace this: building skill unlocks tiers (stone 4, concrete 8, reinforced 12, titanium 16), recipe books (engineering, gunsmithing, electrics) are rare loot in hospitals, depots and workshops, and each region has a risk/reward step (threat 1 to 5).

## Pacing targets for the first playable
| Target | Value |
|---|---|
| Time to first wooden shelter | 10 to 15 real min |
| First horde night with a stone base survivable | day 7, 2 players |
| Time to level building to 4 (stone) | 60 to 90 real min |
| Fresh player death rate in the first night | 20 to 30% |
These are playtest goals; the numbers in `data/` are the knobs to hit them.

## Loop-to-system map
| Loop element | System | Data |
|---|---|---|
| Search and loot | Loot, containers | `loot_tables.json` |
| Noise and detection | AI senses | `zombies.csv`, `weapons.csv` noise column |
| Eat, drink, warm | Survival stats | `survival.json` |
| Craft | Crafting | `recipes.csv` |
| Build and defend | Building, defence | `build_*.csv`, `defences.csv` |
| Horde night | Horde director | `horde.json` |
| Travel | Vehicles, regions | `vehicles.csv`, `regions.json` |
