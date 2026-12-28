# 05 - Crafting, Gathering and Loot

Data: `recipes.csv`, `loot_tables.json`, `items.csv`.

## Crafting
Recipe columns: `inputs` (item:qty list), `station`, optional `tool` (must be in inventory, not consumed), `time_s`, `skill` + `skill_level`, `unlock` (`start` or a book item id).
```
function can_craft(player, recipe, station):
    return recipe.unlock == "start" or player.has_read(recipe.unlock)
       and player.skill(recipe.skill) >= recipe.skill_level
       and (recipe.station == "hand" or station.tag == recipe.station) and station.in_range(player, 3m)
       and (recipe.tool == "" or player.inventory.has(recipe.tool))
       and inputs available in player inventory + the station's linked container (within 5 m)
function start_craft(player, recipe):                      # server request
    reserve inputs (removed immediately, refunded on cancel)
    queue.push(recipe, finish_at = now + recipe.time_s * craft_speed_mult(player))
on finish: add outputs (or drop at the station if full); grant skill xp (skills.json item_crafted)
```
Queue length 5; crafting continues while the player is away from the station only for station recipes (forge, campfire) which need the station fuelled (campfire 1 log per 10 min, forge 1 charcoal per 5 min). Hand recipes pause if the player leaves.

### Stations
`hand`, `campfire`, `workbench`, `forge`, `gun_bench`, `chem_bench`, `vehicle_bench`. Stations are build pieces (`functional_pieces.csv`) and containers: their input slots use the same container system as chests.

### Discovery
Recipes marked `start` are visible from the beginning. Book recipes unlock permanently when the book is read (`book_engineering`: titanium ingot, engine parts; `book_gunsmithing`: all ammo; `book_electrics`: copper wire, circuit board, solar cell). Books are rare loot (hospital, workshop, depot, research outpost). Books are consumed on use; the recipe is saved to the character.

### Progression chains (items)
```
Wood:      wood_log --hatchet--> wood_plank (x4)  --+ nails (scrap)--> wooden base
Stone:     stone (rock node, pickaxe)             --> stone tier base (skill 4)
Concrete:  stone + charcoal --forge--> cement_bag ; sand (sand pit) ; cement + sand --> concrete (skill 8)
Reinforced: scrap -> steel_ingot (forge) -> rebar (x2) ; cement + sand + rebar (skill 12)
Titanium:  titanium_ore (desert mine node, mechanics 8) + charcoal x2 --forge--> titanium_ingot (needs book_engineering)
Ammo:      charcoal + saltpetre --chem--> gunpowder ; scrap + gunpowder --gun bench (book)--> ammo
Medicine:  eucalyptus --chem--> antiseptic -> painkillers ; antiseptic + mutant_gland -> antibiotics (medicine 10)
Power:     electronics scrap -> copper wire -> circuit board -> solar cell / turrets
```

## Gathering
Nodes (`node_*` in `loot_tables.json`): gum tree (3 to 5 logs, 6 hits, hatchet, respawn 7 game days), rock (3 to 6 stone, 8 hits, pickaxe), scrap pile (hits 3), titanium ore (14 hits, pickaxe, mechanics 8, desert mine), sand pit, fibre bush, eucalyptus (antiseptic base), saltpetre crust, water bore (3 dirty bottles; boil at a campfire). Each hit yields `hits`-th of the node; a final hit rolls the table. Survival skill raises yield (x1.15 at L3, x1.3 at L14).

## Loot
```
function search_container(player, container):
    if not container.rolled:
        if rand() < loot_rules.empty_container_chance: container.contents = []
        else:
            table = tables[container.table_id]
            rolls = randint(table.rolls) * region.loot_multiplier * server.loot_mult * scavenging_mult(player)   # rounded stochastically
            for i in range(rolls):
                e = weighted_pick(table.entries by weight)
                qty = randint(e.min, e.max)
                item = new_item(e.item, qty, durability = table.condition range random)
                container.add(item)
        container.rolled = true; container.rolled_at = game_day
    open ui
respawn: every container resets after 3 game days if no player is within 100 m (loot_rules)
```
- **Tables** (building types): house, farm shed, servo, pub, general store, hospital, workshop, mine, school hall, caravan park, army depot, research outpost, vehicle wreck, fisher shack. Which table a building uses comes from the region's `building_tables` map, so region flavour is data only.
- **Region bias:** `loot_multiplier` 1.0 wheatbelt, 0.9 bushland, 1.0 coastal, 1.15 red centre, 1.3 desert (higher risk, higher reward).
- **Rarity** is the weight: books 0.8 to 4, military ammo 12, medicine 3 to 14. Tools and rifles are 1.5 to 5.
- **Condition:** found gear is 10 to 100% durable depending on the table (military near new).
- **Zombie drops:** `zombie_common` has a 60% chance to give 0 to 2 rolls (cloth, scrap, a bandage, a few rounds); spitters drop acid sacs.
- **Anti-flood:** max 150 ground items per 100 m cell; dropped items despawn after 15 min; corpse bags last 30 min (server rule).
- **Keycard doors:** depot and research outpost inner doors need `depot_keycard` (found at the research outpost; one per server restart via the research outpost table).

## Economy sanity (starter balance)
A solo player surviving 7 days needs about 12 cans, 14 clean bottles, 6 bandages and 120 planks for a first shack. A farm town (about 20 buildings, 2 to 4 rolls each) yields roughly 25 to 40 food items. One region is rich enough for 1 to 2 players for the first horde; players must travel for guns and medicine from day 10, which is when vehicles come online.
