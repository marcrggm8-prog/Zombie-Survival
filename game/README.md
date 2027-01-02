# Playable concept demo (Godot 4.7)

First-person co-op zombie survival in a generated outback about 3 km across, with towns, things to drive and animals, for 1 to 4 players. See [HOW_TO_PLAY.md](HOW_TO_PLAY.md).

## Open it in Godot
Get the free [Godot 4.7](https://godotengine.org/download) (standard version, no install needed), choose **Import**, and pick `game/project.godot`. Press F5 to play.

## Get a Windows build
The **Build Windows demo** workflow (Actions tab) makes one for every change. Open a run and download `ZombieSurvival-Windows`. To make one yourself, use **Project > Export > Windows** in Godot.

## Where things are
| File | What it holds |
|---|---|
| `scripts/data.gd` | Every number: items, recipes, building pieces, weapons, zombies, loot, day length. Start here to rebalance |
| `scripts/world.gd` | The running game: host rules, networking, spawning, building, loot, sky |
| `scripts/player.gd`, `scripts/zombie.gd` | The player, and zombie behaviour |
| `scripts/town_map.gd` | The town, built in code from a fixed seed |
| `scripts/outskirts.gd` | The places further out: clinic, hardware yard, caravan park, oval, corn, crash site, army camp, and who waits there |
| `scripts/frontier.gd` | The places at the edge of the map: quarry, diggings, church, motel, rail siding, sawmill, lookout, bunker |
| `scripts/dig.gd` | The ground as voxels: digging, filling, what it is made of, and its mesh. Only the 12 m tiles someone has dug in are kept in memory and in the save |
| `scripts/land.gd` | The generated country as sums only: towns, roads, hills, billabongs, all out of one number. No nodes, so threads can use it |
| `scripts/outback.gd` | Turns `land.gd` into ground you can stand on, and loads and drops it, towns included, around the players |
| `scripts/settlement.gd` | A generated town, station, roadhouse or camp, built with the same pieces as `town_map.gd` |
| `scripts/beast.gd`, `beast_art.gd`, `wildlife.gd` | Animals: how each kind thinks, how it looks and moves, and who turns up where |
| `scripts/lowpoly.gd` | The model maker: every shape in the game is built with it, and it lists the materials |
| `scripts/body_art.gd`, `humanoid.gd` | Zombies and friends: faces, hair, hats, clothes and hands, and how they move |
| `scripts/weapon_art.gd`, `piece.gd`, `piece_art.gd` | Weapons and gloved hands, and player-built pieces |
| `scripts/dressing.gd` | Everything that makes the town look lived in: furniture, yards, roadblock, landmarks, street lamps, fires, smoke, crows |
| `scripts/gfx.gd` | Every graphics switch, the Low to Ultra presets, and saving them |
| `scripts/sky_rig.gd`, `shaders/sky.gdshader`, `shaders/rain.gdshader` | Sun, moon, stars, clouds, weather, haze, colour styles. Weather is worked out from the game clock, so every player sees the same |
| `scripts/tour.gd` | "Test my PC": the tour that times every scene and suggests a graphics setting |
| `scripts/motion_blur.gd` | Motion blur |
| `scripts/nature.gd`, `dam_water.gd`, `shaders/ground`, `plants`, `water` | Ground, hills, grass, rocks, the farm dam and its reflection |
| `shaders/surface.gdshaderinc` | One material shader for everything else: paint, wood, metal, tin, rust, concrete... |
| `scripts/house.gd`, `town_wall.gd`, `debris.gd` | Breakable town buildings |
| `scripts/car_art.gd`, `hose.gd` | Wrecked cars in separate parts, and the petrol pump hoses |
| `scripts/ute.gd`, `ride_art.gd` | Everything you can drive or ride, and how it looks. The numbers are `RIDES` in `data.gd` |
| `scripts/lob.gd`, `hazard.gd`, `supply_drop.gd` | Fire bottles and spitter goo, burning or stinging ground, and supply drops |
| `scripts/save_game.gd` | The three save slots. What goes in them is `state()` in `world.gd` and `pack()` in `player.gd` |
| `scripts/prop.gd` | One breakable thing: its parts, and how they come off. What each kind is worth is `PROPS` in `data.gd` |
| `scripts/heli_art.gd` | The crashed firefighting helicopter, in 12 separate breakable parts |
| `scripts/marks.gd`, `shaders/marks`, `fireball`, `flame`, `lens` | Bullet holes, scorch marks, splashes, muzzle flashes, explosions, flames, and raindrops on the view |
| `scripts/hud.gd`, `main.gd`, `ui_kit.gd` | On-screen display and menus |
| `tests/viewer.tscn`, `tests/shots.tscn` | Pictures of single models, and of set scenes in town |
| `tools/make_sounds.py` | Makes all the sounds |
| `tools/make_textures.py` | Makes the noise, surface and star pictures in `art/`. Only needed if you change them |

All art and sound is made by this code. The one outside source is the star positions, which come from the d3-celestial catalogue; its notice is in [art/STAR_MAP_LICENCE.md](art/STAR_MAP_LICENCE.md) and has to ship with the game.

The host's PC decides what happens to zombies, buildings and loot. Each player's own PC decides that player's movement, health and bag, which suits family and friends but not public servers.

## Tests
```
godot --headless --path game --import
godot --headless --fixed-fps 60 --path game res://tests/test_solo.tscn
godot --headless --fixed-fps 60 --path game res://tests/test_v05.tscn
godot --headless --fixed-fps 60 --path game res://tests/test_v07.tscn
godot --headless --fixed-fps 60 --path game res://tests/test_tour.tscn
godot --headless --path game res://tests/test_net.tscn -- host    # run these two
godot --headless --path game res://tests/test_net.tscn -- join    # at the same time
godot --path game res://tests/test_input.tscn                     # needs a window
```

Pictures of set scenes, for checking looks (add shot names to take only those, and `GFX=low`, `medium`, `high` or `ultra` in front):
```
godot --path game res://tests/shots.tscn -- <output folder>
```
