class_name Data
## Every item, recipe, building piece, weapon and zombie is a row in here.
## Change numbers in this file to rebalance the game.

const PORT := 27015
const DISCOVERY_PORT := 27016
const MAX_PLAYERS := 4
const CELL := 3.0          # building grid, metres
const NAV := 1.5           # zombie path grid, metres
const MAP_HALF := 228.0     # a multiple of 12, the size of a tile of diggable ground

const ITEMS := {
	"wood": {"name": "Wood", "drop": 10},
	"scrap": {"name": "Scrap metal", "drop": 10},
	"cloth": {"name": "Cloth", "drop": 5},
	"parts": {"name": "Electronics", "drop": 1},
	"ammo_9mm": {"name": "Pistol ammo", "drop": 10},
	"shells": {"name": "Shotgun shells", "drop": 6},
	"cells": {"name": "Zapper cells", "drop": 10},
	"rifle_ammo": {"name": "Rifle rounds", "drop": 5},
	"fuel": {"name": "Fuel can", "drop": 1},
	# out of the ground
	"dirt": {"name": "Dirt", "drop": 10},
	"clay": {"name": "Clay", "drop": 5},
	"stone": {"name": "Stone", "drop": 5},
	"coal": {"name": "Coal", "drop": 5},
	"iron_ore": {"name": "Iron ore", "drop": 5},
	"gold": {"name": "Gold nugget", "drop": 1},
	# made from it
	"iron": {"name": "Iron bar", "drop": 2},
	"brick": {"name": "Bricks", "drop": 5},
	"nails": {"name": "Nails", "drop": 20},
	"rope": {"name": "Rope", "drop": 1},
	"bandage": {"name": "Bandage", "drop": 1, "use": {"hp": 35}},
	"medkit": {"name": "First aid kit", "drop": 1, "use": {"hp": 100, "cure": 1}},
	"food": {"name": "Tinned food", "drop": 1, "use": {"hunger": 35}},
	"water": {"name": "Water bottle", "drop": 1, "use": {"thirst": 40}},
	"veg": {"name": "Fresh veggies", "drop": 1, "use": {"hunger": 25, "thirst": 10, "hp": 5}},
	"stew": {"name": "Hot stew", "drop": 1, "use": {"hunger": 70, "thirst": 35, "hp": 20, "warm": 40}},
	"hatchet": {"name": "Hatchet", "drop": 1, "weapon": true},
	"pistol": {"name": "Pistol", "drop": 1, "weapon": true},
	"shotgun": {"name": "Shotgun", "drop": 1, "weapon": true},
	"zapper": {"name": "Zapper", "drop": 1, "weapon": true},
	"bat": {"name": "Cricket bat", "drop": 1, "weapon": true},
	"shovel": {"name": "Shovel", "drop": 1, "weapon": true},
	"pickaxe": {"name": "Pickaxe", "drop": 1, "weapon": true},
	"spear": {"name": "Spear", "drop": 1, "weapon": true},
	"machete": {"name": "Machete", "drop": 1, "weapon": true},
	"axe": {"name": "Felling axe", "drop": 1, "weapon": true},
	"nailgun": {"name": "Nail gun", "drop": 1, "weapon": true},
	"rifle": {"name": "Hunting rifle", "drop": 1, "weapon": true},
	"molotov": {"name": "Fire bottle", "drop": 1},
	# the order here is only how the bag is listed, so new things can go anywhere
	"bomb": {"name": "Ticking bomb", "drop": 1},
	"crossbow": {"name": "Crossbow", "drop": 1, "weapon": true},
	"bolts": {"name": "Crossbow bolts", "drop": 4},
	"sledge": {"name": "Sledgehammer", "drop": 1, "weapon": true},
	"dirty_water": {"name": "Dirty water", "drop": 1, "use": {"thirst": 30, "sick": 0.55}},
	"berries": {"name": "Bush berries", "drop": 2, "use": {"hunger": 10, "thirst": 6}},
	"fish": {"name": "Raw fish", "drop": 1, "use": {"hunger": 14, "sick": 0.6}},
	"grilled_fish": {"name": "Grilled fish", "drop": 1, "use": {"hunger": 55, "hp": 12, "warm": 15}},
	"tea": {"name": "Berry tea", "drop": 1, "use": {"thirst": 45, "warm": 45, "cure": 1}},
	"soup": {"name": "Veggie soup", "drop": 1, "use": {"hunger": 50, "thirst": 30, "hp": 10, "warm": 35}},
	"jam": {"name": "Berry jam", "drop": 1, "use": {"hunger": 32, "hp": 6}},
	"damper": {"name": "Fish damper", "drop": 1, "use": {"hunger": 85, "hp": 20, "warm": 10}},
	"raw_meat": {"name": "Raw meat", "drop": 1, "use": {"hunger": 18, "sick": 0.65}},
	"steak": {"name": "Bush steak", "drop": 1, "use": {"hunger": 65, "hp": 15, "warm": 12}},
	"hide": {"name": "Hide", "drop": 1},
	"venom": {"name": "Snake venom", "drop": 1},
	"antivenom": {"name": "Antivenom", "drop": 1, "use": {"hp": 10, "cure": 1}},
	"gaiters": {"name": "Leather gaiters", "drop": 1, "one": true},
	"tonic": {"name": "Energy tonic", "drop": 1, "use": {"thirst": 15, "pep": 60}},
	"hardhat": {"name": "Hard hat", "drop": 1, "one": true},
	"gloves": {"name": "Work gloves", "drop": 1, "one": true},
	"rod": {"name": "Fishing rod", "drop": 1, "one": true},
	"coat": {"name": "Warm coat", "drop": 1, "one": true},
	"vest": {"name": "Padded vest", "drop": 1, "use": {"armour": 100}},
	"kit": {"name": "Repair kit", "drop": 1, "use": {"mend": 60}},
}

const START_ITEMS := {"hatchet": 1, "pistol": 1, "ammo_9mm": 36, "bandage": 2, "food": 1, "water": 1, "wood": 10, "shovel": 1}
## What you always have after dying with "lose items" on, so nobody gets stuck.
const RESPAWN_ITEMS := {"hatchet": 1, "pistol": 1, "ammo_9mm": 12, "shovel": 1}

## wall = damage to town buildings, per pellet for guns.
## New weapons go on the end: the place in this list is what gets sent to other PCs.
const WEAPONS := ["hatchet", "pistol", "shotgun", "zapper", "bat", "rifle", "crossbow", "sledge", "shovel", "pickaxe", "spear", "machete", "axe", "nailgun"]
## What the number keys pick. Press the same one again for the second weapon.
const SLOTS := [["hatchet", "axe", "bat", "machete", "spear", "sledge"], ["pistol", "nailgun"], ["shotgun", "rifle"], ["zapper", "crossbow"], ["shovel", "pickaxe"]]
const WEAPON := {
	"hatchet": {"dmg": 35.0, "rate": 1.7, "range": 2.6, "melee": true, "noise": 6.0, "wall": 22.0, "wear": 0.35},
	"pistol": {"dmg": 30.0, "rate": 4.0, "range": 70.0, "mag": 12, "reload": 1.5, "ammo": "ammo_9mm", "head": 3.0, "spread": 0.8, "pellets": 1, "noise": 45.0, "kick": 1.4, "wall": 3.0, "wear": 0.35},
	"shotgun": {"dmg": 13.0, "rate": 1.1, "range": 28.0, "mag": 6, "reload": 2.6, "ammo": "shells", "head": 1.8, "spread": 4.2, "pellets": 9, "noise": 60.0, "kick": 5.0, "wall": 7.0, "wear": 0.9},
	"bat": {"dmg": 52.0, "rate": 1.35, "range": 2.7, "melee": true, "noise": 6.0, "wall": 12.0, "push": 2.2, "wear": 0.5},
	"rifle": {"dmg": 95.0, "rate": 0.85, "range": 140.0, "mag": 5, "reload": 2.4, "ammo": "rifle_ammo", "head": 3.5, "spread": 0.35, "pellets": 1, "noise": 75.0, "kick": 4.0, "wall": 12.0, "zoom": 26.0, "pierce": true, "wear": 0.8},
	"zapper": {"dmg": 70.0, "rate": 2.2, "range": 45.0, "mag": 10, "reload": 1.8, "ammo": "cells", "head": 1.5, "spread": 0.2, "pellets": 1, "noise": 22.0, "kick": 1.0, "chain": 3, "wall": 30.0, "wear": 0.7},
	# nobody hears it, and most bolts can be picked up again
	"crossbow": {"dmg": 105.0, "rate": 1.5, "range": 75.0, "mag": 1, "reload": 1.7, "ammo": "bolts", "head": 3.0, "spread": 0.25, "pellets": 1, "noise": 5.0, "kick": 0.8, "wall": 5.0, "wear": 0.6},
	# dig = swings it takes to get through each kind of ground
	"shovel": {"dmg": 32.0, "rate": 1.55, "range": 3.2, "melee": true, "noise": 5.0, "wall": 10.0, "push": 1.5, "wear": 0.12, "dig": {"dirt": 1, "clay": 2, "stone": 6, "coal": 5, "iron_ore": 7, "gold": 7}},
	"pickaxe": {"dmg": 48.0, "rate": 1.3, "range": 3.2, "melee": true, "noise": 9.0, "wall": 48.0, "push": 1.2, "wear": 0.15, "dig": {"dirt": 2, "clay": 2, "stone": 2, "coal": 2, "iron_ore": 2, "gold": 2}},
	"spear": {"dmg": 58.0, "rate": 1.25, "range": 4.1, "melee": true, "noise": 4.0, "wall": 6.0, "push": 1.6, "wear": 0.6},
	"machete": {"dmg": 46.0, "rate": 2.2, "range": 2.6, "melee": true, "noise": 4.0, "wall": 8.0, "wear": 0.45},
	"axe": {"dmg": 62.0, "rate": 1.35, "range": 2.8, "melee": true, "noise": 8.0, "wall": 40.0, "push": 1.4, "wear": 0.3, "chop": 2},
	"nailgun": {"dmg": 17.0, "rate": 9.0, "range": 34.0, "mag": 40, "reload": 2.0, "ammo": "nails", "head": 2.2, "spread": 1.8, "pellets": 1, "noise": 18.0, "kick": 0.45, "wall": 1.5, "wear": 0.12, "auto": true},
	# slow, but walls, furniture and wrecks give way fast
	"sledge": {"dmg": 78.0, "rate": 0.85, "range": 2.8, "melee": true, "noise": 14.0, "wall": 62.0, "push": 3.0, "wear": 0.5},
}

## Made at a workbench and kept for good. `set` replaces a number, `mul` multiplies it.
const MODS := {
	"hatchet_edge": {"for": "hatchet", "name": "Honed edge", "text": "Hatchet hits a third harder", "cost": {"scrap": 5, "cloth": 1}, "mul": {"dmg": 1.35, "wall": 1.3}},
	"bat_wire": {"for": "bat", "name": "Wrapped in wire", "text": "Bat hits a third harder", "cost": {"scrap": 6}, "mul": {"dmg": 1.33}},
	"pistol_mag": {"for": "pistol", "name": "Long magazine", "text": "18 rounds instead of 12", "cost": {"scrap": 8, "parts": 1}, "set": {"mag": 18}},
	"pistol_quiet": {"for": "pistol", "name": "Silencer", "text": "Far fewer of them hear the pistol", "cost": {"scrap": 6, "cloth": 2}, "mul": {"noise": 0.3}},
	"shotgun_tube": {"for": "shotgun", "name": "Longer tube", "text": "9 shells instead of 6", "cost": {"scrap": 10, "parts": 1}, "set": {"mag": 9}},
	"shotgun_choke": {"for": "shotgun", "name": "Choke", "text": "The shot stays together further out", "cost": {"scrap": 8}, "mul": {"spread": 0.6}},
	"rifle_bolt": {"for": "rifle", "name": "Polished bolt", "text": "Shoots and reloads faster", "cost": {"scrap": 10, "parts": 1}, "mul": {"rate": 1.4, "reload": 0.7}},
	"zapper_coil": {"for": "zapper", "name": "Bigger coil", "text": "Hits harder, and 16 cells in it", "cost": {"scrap": 8, "parts": 3}, "mul": {"dmg": 1.3}, "set": {"mag": 16}},
	"crossbow_crank": {"for": "crossbow", "name": "Crank", "text": "Much quicker to load", "cost": {"scrap": 6, "wood": 4}, "mul": {"reload": 0.55}},
	"shovel_edge": {"for": "shovel", "name": "Iron blade", "text": "Bigger scoops", "cost": {"iron": 2, "wood": 2}, "mul": {"dmg": 1.25}, "set": {"big": true}},
	"pickaxe_edge": {"for": "pickaxe", "name": "Hardened points", "text": "Through stone and ore in one swing", "cost": {"iron": 3, "coal": 2}, "set": {"dig": {"dirt": 2, "clay": 1, "stone": 1, "coal": 1, "iron_ore": 1, "gold": 1}}},
	"spear_tip": {"for": "spear", "name": "Barbed tip", "text": "Spear hits 40% harder", "cost": {"iron": 1, "rope": 1}, "mul": {"dmg": 1.4}},
	"machete_edge": {"for": "machete", "name": "Razor edge", "text": "Machete hits 30% harder", "cost": {"iron": 1, "stone": 2}, "mul": {"dmg": 1.3}},
	"nailgun_drum": {"for": "nailgun", "name": "Drum of nails", "text": "90 nails instead of 40", "cost": {"scrap": 8, "iron": 1}, "set": {"mag": 90}},
	"rifle_heavy": {"for": "rifle", "name": "Heavy barrel", "text": "Rifle hits 25% harder", "cost": {"iron": 3, "scrap": 6}, "mul": {"dmg": 1.25}},
	"sledge_grip": {"for": "sledge", "name": "Balanced grip", "text": "Swings faster", "cost": {"cloth": 3, "scrap": 4}, "mul": {"rate": 1.35}},
}
const FIX_COST := {"scrap": 2}      # a weapon put right at the workbench

## kind = the tab it is listed under. near = what you have to stand at.
const KINDS := ["Basics", "Weapons", "Ammo", "Food", "Gear", "Furnace"]
const STATIONS := {"workbench": "a workbench", "campfire": "a lit campfire or stove", "furnace": "a lit furnace"}
const RECIPES := [
	{"kind": "Basics", "out": "bandage", "n": 1, "cost": {"cloth": 2}},
	{"kind": "Basics", "out": "rope", "n": 1, "cost": {"cloth": 3}},
	{"kind": "Basics", "out": "nails", "n": 15, "cost": {"scrap": 2}},
	{"kind": "Basics", "out": "shovel", "n": 1, "cost": {"wood": 4, "scrap": 3}},
	{"kind": "Basics", "out": "pickaxe", "n": 1, "cost": {"wood": 5, "scrap": 6}},
	{"kind": "Basics", "out": "kit", "n": 1, "cost": {"scrap": 3, "cloth": 1}},
	{"kind": "Basics", "out": "molotov", "n": 3, "cost": {"cloth": 2, "fuel": 1}},
	{"kind": "Basics", "out": "bomb", "n": 2, "cost": {"scrap": 5, "parts": 1, "fuel": 1}, "near": "workbench"},
	{"kind": "Basics", "out": "bomb", "n": 1, "cost": {"scrap": 3, "coal": 4, "rope": 1}, "near": "workbench"},
	{"kind": "Basics", "out": "medkit", "n": 1, "cost": {"bandage": 2, "cloth": 2}, "near": "workbench"},
	{"kind": "Basics", "out": "fuel", "n": 1, "cost": {"coal": 6}, "near": "workbench"},
	{"kind": "Basics", "out": "parts", "n": 3, "cost": {"gold": 1, "scrap": 2}, "near": "workbench"},
	{"kind": "Weapons", "out": "bat", "n": 1, "cost": {"wood": 6, "scrap": 2, "cloth": 1}},
	{"kind": "Weapons", "out": "spear", "n": 1, "cost": {"wood": 5, "scrap": 3, "rope": 1}},
	{"kind": "Weapons", "out": "machete", "n": 1, "cost": {"scrap": 8, "cloth": 1}, "near": "workbench"},
	{"kind": "Weapons", "out": "axe", "n": 1, "cost": {"wood": 4, "iron": 2}, "near": "workbench"},
	{"kind": "Weapons", "out": "sledge", "n": 1, "cost": {"wood": 4, "scrap": 10}, "near": "workbench"},
	{"kind": "Weapons", "out": "crossbow", "n": 1, "cost": {"wood": 8, "scrap": 6, "cloth": 2}, "near": "workbench"},
	{"kind": "Weapons", "out": "nailgun", "n": 1, "cost": {"scrap": 10, "iron": 2, "parts": 2}, "near": "workbench"},
	{"kind": "Weapons", "out": "shotgun", "n": 1, "cost": {"wood": 6, "scrap": 12, "parts": 1}, "near": "workbench"},
	{"kind": "Weapons", "out": "rifle", "n": 1, "cost": {"wood": 8, "scrap": 16, "parts": 2}, "near": "workbench"},
	{"kind": "Weapons", "out": "zapper", "n": 1, "cost": {"scrap": 12, "parts": 4, "cloth": 2}, "near": "workbench"},
	{"kind": "Ammo", "out": "ammo_9mm", "n": 10, "cost": {"scrap": 2}},
	{"kind": "Ammo", "out": "bolts", "n": 6, "cost": {"wood": 2, "scrap": 1}},
	{"kind": "Ammo", "out": "shells", "n": 6, "cost": {"scrap": 3}, "near": "workbench"},
	{"kind": "Ammo", "out": "rifle_ammo", "n": 5, "cost": {"scrap": 3}, "near": "workbench"},
	{"kind": "Ammo", "out": "cells", "n": 10, "cost": {"parts": 1, "scrap": 1}, "near": "workbench"},
	{"kind": "Ammo", "out": "ammo_9mm", "n": 40, "cost": {"iron": 1, "coal": 2}, "near": "workbench"},
	{"kind": "Ammo", "out": "nails", "n": 50, "cost": {"iron": 1}, "near": "workbench"},
	{"kind": "Food", "out": "stew", "n": 1, "cost": {"food": 1, "water": 1}, "near": "campfire"},
	{"kind": "Food", "out": "stew", "n": 1, "cost": {"veg": 2, "water": 1}, "near": "campfire"},
	{"kind": "Food", "out": "soup", "n": 2, "cost": {"veg": 2, "berries": 2, "water": 1}, "near": "campfire"},
	{"kind": "Food", "out": "water", "n": 1, "cost": {"dirty_water": 1}, "near": "campfire"},
	{"kind": "Food", "out": "water", "n": 4, "cost": {"dirty_water": 4}, "near": "campfire"},
	{"kind": "Food", "out": "grilled_fish", "n": 1, "cost": {"fish": 1}, "near": "campfire"},
	{"kind": "Food", "out": "damper", "n": 1, "cost": {"fish": 1, "veg": 1}, "near": "campfire"},
	{"kind": "Food", "out": "tea", "n": 1, "cost": {"berries": 2, "water": 1}, "near": "campfire"},
	{"kind": "Food", "out": "jam", "n": 2, "cost": {"berries": 5}, "near": "campfire"},
	{"kind": "Food", "out": "tonic", "n": 1, "cost": {"berries": 3, "coal": 1, "water": 1}, "near": "campfire"},
	{"kind": "Food", "out": "steak", "n": 1, "cost": {"raw_meat": 1}, "near": "campfire"},
	{"kind": "Food", "out": "stew", "n": 2, "cost": {"raw_meat": 1, "veg": 1, "water": 1}, "near": "campfire"},
	{"kind": "Gear", "out": "antivenom", "n": 1, "cost": {"venom": 1, "water": 1}, "near": "campfire"},
	{"kind": "Gear", "out": "gaiters", "n": 1, "cost": {"hide": 3}},
	{"kind": "Gear", "out": "coat", "n": 1, "cost": {"hide": 4, "rope": 1}},
	{"kind": "Gear", "out": "vest", "n": 1, "cost": {"hide": 5, "scrap": 2}, "near": "workbench"},
	{"kind": "Gear", "out": "rope", "n": 2, "cost": {"hide": 1}},
	{"kind": "Gear", "out": "rod", "n": 1, "cost": {"wood": 3, "cloth": 1, "scrap": 1}},
	{"kind": "Gear", "out": "coat", "n": 1, "cost": {"cloth": 8}},
	{"kind": "Gear", "out": "gloves", "n": 1, "cost": {"cloth": 4, "rope": 1}},
	{"kind": "Gear", "out": "hardhat", "n": 1, "cost": {"scrap": 8, "cloth": 2}, "near": "workbench"},
	{"kind": "Gear", "out": "vest", "n": 1, "cost": {"cloth": 5, "scrap": 4}, "near": "workbench"},
	{"kind": "Gear", "out": "vest", "n": 2, "cost": {"cloth": 4, "iron": 2}, "near": "workbench"},
	{"kind": "Furnace", "out": "iron", "n": 1, "cost": {"iron_ore": 2, "coal": 1}, "near": "furnace"},
	{"kind": "Furnace", "out": "iron", "n": 1, "cost": {"scrap": 6}, "near": "furnace"},
	{"kind": "Furnace", "out": "brick", "n": 4, "cost": {"clay": 4}, "near": "furnace"},
	{"kind": "Furnace", "out": "coal", "n": 2, "cost": {"wood": 5}, "near": "furnace"},
]

## slot: f = floor or ceiling, w = wall edge, o = object standing in a cell
## What the build menu shows, tab by tab (T goes to the next).
const TABS := ["Walls", "Floors and ways up", "Home", "Traps", "Power"]
const TAB_PIECES := [
	["wall", "door", "window", "lowwall", "arch", "bars", "fence", "gate", "rail"],
	["floor", "stairs", "roof", "hatch", "ladder", "pillar"],
	["campfire", "workbench", "furnace", "stove", "bedroll", "bed", "chest", "locker", "lantern", "tank", "garden", "bell"],
	["spikes", "wire", "punji", "mine", "shotgun_trap", "decoy", "turret"],
	["generator", "lamp", "flood", "efence", "pump", "flame_trap"],
]
const PIECE_ORDER := ["floor", "wall", "door", "window", "stairs", "spikes", "campfire", "workbench", "bedroll", "lantern",
	"chest", "wire", "turret", "tank", "garden", "flood", "lowwall", "stove", "bed", "mine",
	"arch", "bars", "fence", "gate", "rail", "roof", "hatch", "ladder", "pillar", "furnace", "locker", "bell", "punji", "shotgun_trap", "decoy",
	"generator", "lamp", "efence", "pump", "flame_trap"]
const PIECES := {
	"floor": {"name": "Floor / ceiling", "slot": "f", "hp": 250, "cost": {"wood": 2}, "nav": 0.0},
	"wall": {"name": "Wall", "slot": "w", "hp": 300, "cost": {"wood": 3}, "nav": 14.0},
	"door": {"name": "Door", "slot": "w", "hp": 260, "cost": {"wood": 4, "scrap": 1}, "nav": 11.0},
	"window": {"name": "Window wall", "slot": "w", "hp": 260, "cost": {"wood": 3}, "nav": 12.0},
	"stairs": {"name": "Stairs", "slot": "o", "hp": 250, "cost": {"wood": 4}, "nav": 6.0},
	"spikes": {"name": "Spike trap", "slot": "o", "hp": 160, "cost": {"wood": 4}, "nav": 0.0},
	"campfire": {"name": "Campfire", "slot": "o", "hp": 80, "cost": {"wood": 4}, "nav": 2.0},
	"workbench": {"name": "Workbench", "slot": "o", "hp": 200, "cost": {"wood": 8, "scrap": 4}, "nav": 8.0},
	"bedroll": {"name": "Bedroll (respawn point)", "slot": "o", "hp": 80, "cost": {"cloth": 4}, "nav": 0.0},
	"lantern": {"name": "Lantern", "slot": "o", "hp": 60, "cost": {"scrap": 2, "cloth": 1}, "nav": 0.0},
	"chest": {"name": "Storage chest", "slot": "o", "hp": 260, "cost": {"wood": 8, "scrap": 2}, "nav": 8.0},
	"wire": {"name": "Barbed wire", "slot": "o", "hp": 180, "cost": {"scrap": 4, "wood": 1}, "nav": 3.0},
	"turret": {"name": "Auto turret (pistol ammo)", "slot": "o", "hp": 180, "cost": {"scrap": 18, "parts": 3}, "nav": 8.0},
	"tank": {"name": "Rain tank", "slot": "o", "hp": 200, "cost": {"scrap": 8, "wood": 2}, "nav": 8.0},
	"garden": {"name": "Veggie garden", "slot": "o", "hp": 60, "cost": {"wood": 4, "water": 1}, "nav": 1.5},
	"flood": {"name": "Floodlight", "slot": "o", "hp": 90, "cost": {"scrap": 6, "parts": 1}, "nav": 4.0},
	"lowwall": {"name": "Low wall", "slot": "w", "hp": 220, "cost": {"wood": 2, "cloth": 1}, "nav": 8.0},
	"stove": {"name": "Wood stove", "slot": "o", "hp": 240, "cost": {"scrap": 10, "wood": 2}, "nav": 6.0},
	"bed": {"name": "Bed (respawn, sleep)", "slot": "o", "hp": 120, "cost": {"wood": 6, "cloth": 6}, "nav": 4.0},
	"mine": {"name": "Boom trap", "slot": "o", "hp": 40, "cost": {"scrap": 4, "fuel": 1}, "nav": 0.0},
	"arch": {"name": "Archway", "slot": "w", "hp": 260, "cost": {"wood": 3}, "nav": 1.0},
	"bars": {"name": "Barred window (shoot through it)", "slot": "w", "hp": 420, "cost": {"wood": 2, "iron": 1}, "nav": 15.0},
	"fence": {"name": "Palisade", "slot": "w", "hp": 380, "cost": {"wood": 4, "rope": 1}, "nav": 14.0},
	"gate": {"name": "Wide gate (fits the ute)", "slot": "w", "hp": 420, "cost": {"wood": 8, "scrap": 4}, "nav": 13.0},
	"rail": {"name": "Railing", "slot": "w", "hp": 90, "cost": {"wood": 1}, "nav": 5.0},
	"roof": {"name": "Sloping roof", "slot": "f", "hp": 220, "cost": {"wood": 3}, "nav": 0.0},
	"hatch": {"name": "Trapdoor", "slot": "f", "hp": 260, "cost": {"wood": 4, "scrap": 1}, "nav": 0.0},
	"ladder": {"name": "Ladder", "slot": "o", "hp": 120, "cost": {"wood": 3}, "nav": 2.0},
	"pillar": {"name": "Support post", "slot": "o", "hp": 500, "cost": {"wood": 3}, "nav": 3.0},
	"furnace": {"name": "Furnace", "slot": "o", "hp": 400, "cost": {"stone": 12, "clay": 6}, "nav": 8.0},
	"locker": {"name": "Steel locker (hard to break open)", "slot": "o", "hp": 600, "cost": {"scrap": 10, "iron": 1}, "nav": 8.0},
	"bell": {"name": "Alarm bell", "slot": "o", "hp": 90, "cost": {"scrap": 4, "rope": 1, "wood": 2}, "nav": 2.0},
	"punji": {"name": "Pit spikes (best in a hole)", "slot": "o", "hp": 300, "cost": {"wood": 6}, "nav": 0.0},
	"shotgun_trap": {"name": "Shotgun trap (shells)", "slot": "o", "hp": 140, "cost": {"wood": 4, "scrap": 8, "rope": 1}, "nav": 4.0},
	"decoy": {"name": "Scarecrow (draws them in)", "slot": "o", "hp": 260, "cost": {"wood": 3, "cloth": 4}, "nav": 3.0},
	"generator": {"name": "Generator (fuel)", "slot": "o", "hp": 260, "cost": {"scrap": 14, "parts": 2, "iron": 1}, "nav": 6.0},
	"lamp": {"name": "Electric lamp", "slot": "o", "hp": 50, "cost": {"scrap": 2, "parts": 1}, "nav": 0.0},
	"efence": {"name": "Electric fence", "slot": "o", "hp": 240, "cost": {"scrap": 6, "parts": 1, "wood": 2}, "nav": 4.0},
	"pump": {"name": "Water bore", "slot": "o", "hp": 240, "cost": {"scrap": 10, "parts": 1, "iron": 1}, "nav": 6.0},
	"flame_trap": {"name": "Flame trap", "slot": "o", "hp": 200, "cost": {"scrap": 10, "parts": 1, "iron": 1}, "nav": 2.0},
}
const FIRES := ["campfire", "stove", "furnace"]
const DOORS := ["door", "gate", "hatch"]
const CHESTS := ["chest", "locker"]
const FLAT := ["spikes", "bedroll", "lantern", "wire", "garden", "mine", "punji", "efence", "flame_trap", "lamp", "ladder"]      # can be put down where someone stands
const POWERED := ["lamp", "efence", "pump", "flame_trap"]
## What a can of fuel gives in hours, the most it holds, and how far its cables reach.
const GENERATOR := {"can": 14.0, "holds": 40.0, "reach": 24.0}
const SHOT_TRAP := {"holds": 12, "range": 7.0, "dmg": 95.0}
const PUMP_HOLDS := 12.0
const LADDER_SPEED := 3.1
## Hours a fire burns on one wood, how much it starts with, and the most it takes.
const FIRE := {"wood": 3.0, "start": 10.0, "most": 24.0, "rain": 2.5, "stove": 0.4, "furnace": 1.4, "coal": 8.0}
const BLAST := {"gas": [4.2, 150.0], "fuel_drum": [5.2, 210.0], "bomb": [5.5, 260.0], "mine": [4.0, 200.0]}      # reach, most damage

## Things in town that can be smashed. made = what it sounds like, give = what you get.
const PROPS := {
	"sofa": {"name": "Sofa", "hp": 90, "made": "soft", "give": {"cloth": 3, "wood": 2}},
	"tv": {"name": "Television", "hp": 60, "made": "glass", "give": {"parts": 1, "wood": 1}},
	"books": {"name": "Bookcase", "hp": 80, "made": "wood", "give": {"wood": 4}},
	"wardrobe": {"name": "Wardrobe", "hp": 100, "made": "wood", "give": {"wood": 4, "cloth": 2}},
	"kitchen": {"name": "Kitchen bench", "hp": 120, "made": "wood", "give": {"wood": 4, "scrap": 2}},
	"lamp": {"name": "Floor lamp", "hp": 18, "made": "glass", "give": {"scrap": 1}},
	"bed": {"name": "Bed", "hp": 80, "made": "soft", "give": {"cloth": 3, "wood": 2}},
	"table": {"name": "Table", "hp": 60, "made": "wood", "give": {"wood": 3}},
	"chair": {"name": "Chair", "hp": 25, "made": "wood", "give": {"wood": 1}},
	"counter": {"name": "Counter", "hp": 130, "made": "wood", "give": {"wood": 5, "scrap": 1}},
	"rack": {"name": "Shelving", "hp": 90, "made": "metal", "give": {"scrap": 3}},
	"desk": {"name": "Desk", "hp": 70, "made": "wood", "give": {"wood": 3, "scrap": 1}},
	"cabinet": {"name": "Filing cabinet", "hp": 90, "made": "metal", "give": {"scrap": 3}},
	"workshop": {"name": "Workshop bench", "hp": 140, "made": "wood", "give": {"wood": 4, "scrap": 4}},
	"tyres": {"name": "Stack of tyres", "hp": 60, "made": "soft", "give": {"scrap": 1}},
	"drum": {"name": "Empty drum", "hp": 60, "made": "metal", "give": {"scrap": 2}},
	"fuel_drum": {"name": "Fuel drum (it will blow up!)", "hp": 40, "made": "metal", "give": {}},
	"gas": {"name": "Gas bottle (it will blow up!)", "hp": 30, "made": "metal", "give": {}},
	"bin": {"name": "Wheelie bin", "hp": 40, "made": "soft", "loot": "bin"},
	"bag": {"name": "Rubbish bag", "hp": 12, "made": "soft", "loot": "bag"},
	"suitcase": {"name": "Suitcase", "hp": 20, "made": "soft", "loot": "suitcase"},
	"rain_tank": {"name": "Rainwater tank", "hp": 170, "made": "metal", "give": {"scrap": 5, "water": 2}},
	"washing": {"name": "Clothes line", "hp": 45, "made": "metal", "give": {"cloth": 3, "scrap": 1}},
	"pickets": {"name": "Picket fence", "hp": 30, "made": "wood", "give": {"wood": 1}},
	"fence": {"name": "Fence", "hp": 45, "made": "wood", "give": {"wood": 2}},
	"letterbox": {"name": "Letterbox", "hp": 22, "made": "metal", "give": {"scrap": 1}},
	"pot": {"name": "Flower pot", "hp": 8, "made": "glass", "give": {}},
	"trolley": {"name": "Shopping trolley", "hp": 50, "made": "metal", "give": {"scrap": 2}},
	"cone": {"name": "Traffic cone", "hp": 14, "made": "soft", "give": {}},
	"hay": {"name": "Hay bales", "hp": 70, "made": "soft", "give": {"cloth": 1}},
	"seat": {"name": "Bench", "hp": 60, "made": "wood", "give": {"wood": 3}},
	"sandbags": {"name": "Sandbags", "hp": 220, "made": "soft", "give": {"cloth": 2}},
	"barricade": {"name": "Barricade", "hp": 200, "made": "wood", "give": {"wood": 8, "scrap": 2, "cloth": 1}},
	"crate": {"name": "Army crate", "hp": 60, "made": "wood", "loot": "crate"},
	"icebox": {"name": "Ice box", "hp": 90, "made": "metal", "give": {"scrap": 3, "water": 1}},
	"pew": {"name": "Pew", "hp": 60, "made": "wood", "give": {"wood": 3}},
	"headstone": {"name": "Headstone", "hp": 120, "made": "wood", "give": {"stone": 2}},
	"logs": {"name": "Stack of logs", "hp": 160, "made": "wood", "give": {"wood": 14}},
	"phone": {"name": "Phone box", "hp": 130, "made": "glass", "give": {"scrap": 3, "parts": 1}},
	"hospital_bed": {"name": "Hospital bed", "hp": 80, "made": "metal", "give": {"scrap": 2, "cloth": 2}},
	"camp_table": {"name": "Folding table", "hp": 25, "made": "soft", "give": {"scrap": 1}},
	# the helicopter: every panel, blade and hose comes off by itself
	"heli_body": {"name": "Helicopter", "hp": 700, "made": "metal", "give": {"scrap": 12, "parts": 3}},
	"heli_engine": {"name": "Helicopter engine", "hp": 220, "made": "metal", "give": {"scrap": 6, "parts": 2, "fuel": 1}},
	"heli_blade": {"name": "Rotor blade", "hp": 90, "made": "metal", "give": {"scrap": 3}},
	"heli_door": {"name": "Helicopter door", "hp": 70, "made": "glass", "give": {"scrap": 2}},
	"heli_tail": {"name": "Tail boom", "hp": 200, "made": "metal", "give": {"scrap": 6, "parts": 1}},
	"heli_seat": {"name": "Helicopter seat", "hp": 40, "made": "soft", "give": {"cloth": 2, "scrap": 1}},
	"heli_skid": {"name": "Landing skid", "hp": 110, "made": "metal", "give": {"scrap": 3}},
	"heli_tank": {"name": "Water belly tank", "hp": 150, "made": "metal", "give": {"scrap": 5, "water": 3}},
	"heli_winch": {"name": "Rescue winch", "hp": 80, "made": "metal", "give": {"scrap": 3, "parts": 1}},
	"heli_camera": {"name": "Camera ball", "hp": 50, "made": "glass", "give": {"parts": 2}},
}
const TANK_HOLDS := 6.0
const TANK_HOUR := 0.35       # bottles an hour from dew and drips; rain fills it far faster
const GARDEN_HOURS := 14.0    # from planting to picking
const TURRET := {"range": 17.0, "rate": 4.0, "dmg": 17.0, "holds": 90, "load": 15}

## The ute by the servo. Amounts are fuel in a 100 tank.
## The animals. `mind` is how they think (see Beast), `size` the box you hit, `shy` how close
## you get before they bolt, `near` how close before the ones that fight take offence.
## `night`/`day` say when they are about, `from` the first day near Pinebrook.
const BEASTS := {
	"roo": {"name": "Kangaroo", "mind": "graze", "hp": 60.0, "speed": 9.5, "walk": 1.3, "dmg": 0.0, "shy": 17.0, "size": Vector3(0.5, 1.5, 0.9), "xp": 6, "herd": [3, 7], "gives": {"raw_meat": 2, "hide": 1}, "lie": 0.22},
	"boomer": {"name": "Big red kangaroo", "mind": "boxer", "hp": 190.0, "speed": 8.0, "walk": 1.2, "dmg": 16.0, "rate": 1.8, "reach": 2.0, "near": 7.0, "warn": 2.2, "size": Vector3(0.65, 1.95, 1.1), "xp": 24, "herd": [1, 1], "gives": {"raw_meat": 4, "hide": 2}, "voice": "growl", "lie": 0.28},
	"emu": {"name": "Emu", "mind": "graze", "hp": 75.0, "speed": 10.5, "walk": 1.4, "dmg": 5.0, "rate": 1.2, "reach": 1.3, "shy": 13.0, "size": Vector3(0.6, 1.7, 1.0), "xp": 8, "herd": [1, 4], "gives": {"raw_meat": 2, "hide": 1}, "voice": "boom_bird", "lie": 0.20},
	"cassowary": {"name": "Cassowary", "mind": "boxer", "hp": 140.0, "speed": 8.4, "walk": 1.1, "dmg": 26.0, "rate": 1.3, "reach": 1.9, "near": 9.0, "warn": 1.0, "size": Vector3(0.65, 1.7, 1.0), "xp": 26, "herd": [1, 1], "gives": {"raw_meat": 3, "hide": 1}, "voice": "boom_bird", "lie": 0.20},
	"dingo": {"name": "Dingo", "mind": "pack", "hp": 50.0, "speed": 7.6, "walk": 1.5, "dmg": 10.0, "rate": 1.3, "reach": 1.3, "near": 30.0, "warn": 0.0, "size": Vector3(0.45, 0.8, 1.2), "xp": 12, "herd": [2, 4], "gives": {"raw_meat": 1, "hide": 1}, "voice": "growl", "lie": 0.10, "from": 2},
	"boar": {"name": "Feral pig", "mind": "charge", "hp": 130.0, "speed": 8.8, "walk": 1.0, "dmg": 20.0, "rate": 2.4, "reach": 1.35, "near": 9.5, "warn": 0.9, "size": Vector3(0.55, 0.85, 1.4), "xp": 18, "herd": [1, 3], "gives": {"raw_meat": 4, "hide": 1}, "voice": "snort", "lie": 0.15, "from": 2},
	"croc": {"name": "Saltwater crocodile", "mind": "croc", "hp": 340.0, "speed": 7.4, "walk": 0.8, "dmg": 42.0, "rate": 2.2, "reach": 2.5, "near": 8.5, "warn": 0.0, "size": Vector3(0.95, 0.65, 3.4), "xp": 45, "herd": [1, 1], "gives": {"raw_meat": 5, "hide": 4}, "voice": "croc", "roll": 0.25, "lie": -0.04},
	"snake": {"name": "Eastern brown snake", "mind": "snake", "hp": 14.0, "speed": 3.4, "walk": 0.7, "dmg": 7.0, "venom": 40.0, "rate": 2.6, "reach": 1.75, "near": 5.0, "warn": 1.1, "size": Vector3(0.7, 0.35, 1.1), "xp": 8, "herd": [1, 1], "gives": {"venom": 1}, "voice": "hiss", "roll": 3.0, "lie": 0.06},
	"redback": {"name": "Redback spider", "mind": "spider", "hp": 2.0, "speed": 1.0, "walk": 0.25, "dmg": 2.0, "venom": 20.0, "rate": 5.0, "reach": 0.85, "near": 1.2, "warn": 0.0, "size": Vector3(0.38, 0.22, 0.38), "xp": 3, "herd": [1, 2], "gives": {}, "roll": 3.1, "lie": 0.12},
	"huntsman": {"name": "Huntsman spider", "mind": "graze", "hp": 2.0, "speed": 3.2, "walk": 0.5, "dmg": 0.0, "shy": 2.6, "size": Vector3(0.45, 0.22, 0.45), "xp": 2, "herd": [1, 1], "gives": {}, "roll": 3.1, "lie": 0.12},
	"magpie": {"name": "Magpie", "mind": "swoop", "hp": 8.0, "speed": 12.0, "walk": 1.0, "dmg": 4.0, "rate": 3.5, "reach": 0.9, "near": 17.0, "warn": 0.0, "size": Vector3(0.5, 0.4, 0.5), "xp": 6, "herd": [1, 2], "gives": {}, "voice": "magpie", "roll": 2.9, "lie": 0.06},
	"dropbear": {"name": "Drop bear", "mind": "drop", "hp": 95.0, "speed": 6.0, "walk": 1.0, "dmg": 18.0, "rate": 1.3, "reach": 1.45, "near": 3.4, "warn": 0.0, "size": Vector3(0.6, 0.85, 0.95), "xp": 30, "herd": [1, 1], "gives": {"hide": 2}, "voice": "growl", "lie": 0.18},
}
## Who turns up where: kind -> how likely, by day and by night.
const BUSH := {"roo": [30, 16], "boomer": [8, 5], "emu": [18, 4], "dingo": [5, 20], "boar": [9, 12], "cassowary": [5, 2], "snake": [15, 5], "magpie": [10, 0], "dropbear": [0, 14]}
const STREETS := {"roo": [10, 12], "snake": [16, 6], "redback": [22, 26], "huntsman": [16, 18], "magpie": [14, 0], "dingo": [0, 12], "emu": [6, 0]}

## Everything you can drive or ride. `seats` are where feet go, driver first; `sit` is how
## many of them sit down. `off` is how much speed is left off the road, `noise` how far
## away it is heard, `ram` how hard it hits, `open` means you are thrown about in a crash.
const RIDES := {
	"ute": {"name": "The ute", "box": [Vector3(0, 0.80, 0), Vector3(1.75, 0.9, 4.4)], "seats": [Vector3(0.38, -0.44, 0.06), Vector3(-0.38, -0.44, 0.06), Vector3(-0.38, 0.64, 1.15), Vector3(0.38, 0.64, 1.75)], "sit": 2, "base": 2.8, "track": 1.5,
		"top": 17.0, "pull": 7.5, "turn": 0.19, "off": 0.75, "burn": 0.035, "ram": 11.0, "noise": 24.0, "pitch": 1.0, "fix": {"parts": 2, "scrap": 6}},
	"wagon": {"name": "The station wagon", "box": [Vector3(0, 0.80, 0), Vector3(1.75, 0.9, 4.4)], "seats": [Vector3(0.38, -0.44, -0.02), Vector3(-0.38, -0.44, -0.02), Vector3(-0.38, -0.44, 0.76), Vector3(0.38, -0.44, 0.76)], "sit": 4, "base": 2.8, "track": 1.5,
		"top": 19.0, "pull": 8.0, "turn": 0.19, "off": 0.6, "burn": 0.03, "ram": 10.0, "noise": 20.0, "pitch": 1.12, "fix": {"parts": 2, "scrap": 5}},
	"fourby": {"name": "The four-wheel drive", "box": [Vector3(0, 1.0, 0), Vector3(1.85, 1.1, 4.5)], "seats": [Vector3(0.40, -0.12, -0.12), Vector3(-0.40, -0.12, -0.12), Vector3(-0.40, -0.12, 0.80), Vector3(0.40, -0.12, 0.80)], "sit": 4, "base": 2.75, "track": 1.55,
		"top": 17.5, "pull": 7.0, "turn": 0.18, "off": 0.95, "burn": 0.045, "ram": 14.0, "noise": 28.0, "pitch": 0.82, "fix": {"parts": 3, "scrap": 8}},
	"dirtbike": {"name": "The dirt bike", "box": [Vector3(0, 0.78, 0), Vector3(0.55, 0.75, 1.9)], "seats": [Vector3(0, -0.04, 0.22), Vector3(0, 0.04, 0.60)], "sit": 2, "base": 1.44, "track": 0.0,
		"top": 21.0, "pull": 11.0, "turn": 0.25, "off": 0.9, "burn": 0.014, "ram": 5.0, "noise": 34.0, "pitch": 1.65, "open": true, "fix": {"parts": 1, "scrap": 3}},
	"quad": {"name": "The quad bike", "box": [Vector3(0, 0.75, 0), Vector3(1.05, 0.7, 1.8)], "seats": [Vector3(0, -0.06, 0.20), Vector3(0, 0.04, 0.62)], "sit": 2, "base": 1.24, "track": 0.84,
		"top": 15.0, "pull": 9.0, "turn": 0.24, "off": 0.97, "burn": 0.018, "ram": 6.5, "noise": 26.0, "pitch": 1.35, "open": true, "fix": {"parts": 1, "scrap": 4}},
	"tractor": {"name": "The tractor", "box": [Vector3(0, 1.0, -0.2), Vector3(1.7, 1.1, 3.2)], "seats": [Vector3(0, 0.45, 0.62), Vector3(0.52, 0.42, 1.0)], "sit": 1, "base": 1.95, "track": 1.4,
		"top": 9.0, "pull": 4.0, "turn": 0.34, "off": 1.0, "burn": 0.03, "ram": 26.0, "noise": 30.0, "pitch": 0.6, "open": true, "fix": {"parts": 2, "scrap": 4}},
	"pushbike": {"name": "The pushbike", "box": [Vector3(0, 0.78, 0), Vector3(0.45, 0.75, 1.6)], "seats": [Vector3(0, 0.0, 0.30)], "sit": 1, "base": 1.06, "track": 0.0,
		"top": 6.6, "pull": 4.0, "turn": 0.30, "off": 0.8, "burn": 0.0, "ram": 2.0, "noise": 0.0, "pitch": 0.0, "open": true, "fix": {}},
}
const UTE := {"fix": {"parts": 2, "scrap": 6}, "start_fuel": 30.0, "can": 45.0, "burn": 0.035, "top": 17.0}

## Up to 3 levels each. `step` is what one level gives.
const SKILLS := {
	"tough": {"name": "Tough", "text": "+20 health", "step": 20.0},
	"fit": {"name": "Fit", "text": "Sprint for longer, and a bit faster", "step": 0.22},
	"hands": {"name": "Quick hands", "text": "Reload and swing faster", "step": 0.18},
	"steady": {"name": "Steady aim", "text": "Tighter shots, less kick, harder headshots", "step": 0.2},
	"scav": {"name": "Scavenger", "text": "Find and gather more", "step": 0.35},
	"medic": {"name": "First aider", "text": "Heal more, help friends up faster, less hungry, less often ill", "step": 0.3},
}
const XP := {"walker": 10, "runner": 14, "crawler": 12, "screamer": 16, "spitter": 20, "bloater": 22, "riot": 28, "brute": 45}

static func xp_for(level: int) -> int:      # to get from this level to the next
	return 60 + 45 * level
## Walls, floors and doors can be made stronger twice over: wood, metal, then reinforced concrete.
const METAL_COST := {"scrap": 3}
const GRADES := [{"name": "wood", "hp": 1.0}, {"name": "metal", "hp": 2.6, "cost": METAL_COST}, {"name": "concrete", "hp": 5.5, "cost": {"stone": 4, "brick": 2, "iron": 1}}]
const GRADED := ["wall", "door", "window", "floor", "stairs", "arch", "bars", "gate", "roof", "hatch", "pillar", "fence"]
const REPAIR_COST := {"wood": 1}

const ZOMBIES := {
	"walker": {"hp": 80.0, "speed": 1.7, "dmg": 10.0, "rate": 1.3, "wall": 10.0, "scale": 1.0, "sight": 22.0},
	"runner": {"hp": 65.0, "speed": 4.5, "dmg": 8.0, "rate": 0.9, "wall": 7.0, "scale": 0.97, "sight": 28.0},
	"screamer": {"hp": 60.0, "speed": 2.4, "dmg": 6.0, "rate": 1.2, "wall": 5.0, "scale": 1.03, "sight": 30.0},
	"brute": {"hp": 420.0, "speed": 2.5, "dmg": 26.0, "rate": 1.9, "wall": 45.0, "scale": 1.32, "sight": 24.0},
	# low and quiet, easy to miss in long grass
	"crawler": {"hp": 50.0, "speed": 2.1, "dmg": 9.0, "rate": 1.1, "wall": 6.0, "scale": 1.0, "sight": 15.0, "tall": 0.62},
	# hangs back and lobs goo that keeps stinging where it lands
	"spitter": {"hp": 75.0, "speed": 2.2, "dmg": 8.0, "rate": 1.4, "wall": 6.0, "scale": 1.05, "sight": 30.0, "spit": 15.0},
	# bursts when it dies, and hurts everything near it
	"bloater": {"hp": 170.0, "speed": 1.35, "dmg": 14.0, "rate": 1.7, "wall": 16.0, "scale": 1.12, "sight": 20.0, "burst": 3.8},
	# riot gear: go for the head twice, or use fire, the Zapper or a bat
	"riot": {"hp": 130.0, "speed": 1.9, "dmg": 14.0, "rate": 1.3, "wall": 16.0, "scale": 1.05, "sight": 24.0, "vest": 0.35, "helmet": 70.0},
}

## Odd ones out. Any of them can turn up with one or two of these. share = how likely next to
## the others, day = not before then, xp = extra for dealing with it. The rest multiplies.
const TRAITS := {
	"limping": {"share": 14, "day": 1, "xp": 0, "speed": 0.65},
	"quick": {"share": 12, "day": 1, "xp": 4, "speed": 1.4, "hp": 0.85},
	"tough": {"share": 10, "day": 2, "xp": 8, "hp": 1.7, "scale": 1.06},
	"scrawny": {"share": 10, "day": 1, "xp": 0, "hp": 0.7, "speed": 1.12, "scale": 0.95},
	"huge": {"share": 4, "day": 3, "xp": 20, "hp": 2.4, "scale": 1.16, "dmg": 1.4, "speed": 0.9, "wall": 1.8},
	"sharp": {"share": 9, "day": 2, "xp": 4, "sight": 1.7},
	"sleepy": {"share": 10, "day": 1, "xp": 0, "sight": 0.45},
	"armoured": {"share": 7, "day": 3, "xp": 10, "vest": 0.5, "speed": 0.92},
	"digger": {"share": 8, "day": 2, "xp": 8, "claw": 4.0, "wall": 1.4},
	"glowing": {"share": 5, "day": 3, "xp": 12, "hp": 1.3, "glow": Color("7dff5a")},
	"burning": {"share": 3, "day": 4, "xp": 14, "speed": 1.2, "glow": Color("ff8a30")},
	"raging": {"share": 7, "day": 2, "xp": 6, "rage": 1.7},
	"mending": {"share": 5, "day": 3, "xp": 8, "mend": 6.0},
	"loaded": {"share": 8, "day": 1, "xp": 2, "drops": "pockets"},
}
## What a horde or a wandering pack is made of. kinds = chance of each, trait = most of them have it.
const THEMES := [
	{"name": "", "day": 1},
	{"name": "The fast ones", "day": 2, "kinds": {"runner": 70, "walker": 20, "crawler": 10}},
	{"name": "On their bellies", "day": 2, "kinds": {"crawler": 75, "walker": 25}},
	{"name": "The diggers", "day": 3, "kinds": {"walker": 70, "runner": 20, "brute": 10}, "trait": "digger"},
	{"name": "Riot squad", "day": 3, "kinds": {"riot": 65, "walker": 35}},
	{"name": "The big ones", "day": 4, "kinds": {"brute": 35, "bloater": 30, "walker": 35}},
	{"name": "Something in the water", "day": 3, "kinds": {"spitter": 40, "bloater": 25, "walker": 35}, "trait": "glowing"},
	{"name": "Howling", "day": 2, "kinds": {"screamer": 15, "runner": 45, "walker": 40}, "trait": "raging"},
]

const LOOT := {
	"pockets": [["ammo_9mm", 4, 10, 45], ["cloth", 1, 2, 50], ["food", 1, 1, 25], ["scrap", 1, 3, 40], ["nails", 8, 20, 25], ["bandage", 1, 1, 25], ["parts", 1, 1, 15], ["gold", 1, 1, 6]],
	"bin": [["cloth", 1, 2, 50], ["scrap", 1, 2, 50], ["food", 1, 1, 16], ["dirty_water", 1, 1, 25], ["parts", 1, 1, 10]],
	"bag": [["cloth", 1, 1, 45], ["scrap", 1, 1, 40], ["food", 1, 1, 8]],
	"suitcase": [["cloth", 2, 4, 100], ["bandage", 1, 1, 25], ["coat", 1, 1, 12], ["water", 1, 1, 20]],
	"kitchen": [["food", 1, 2, 60], ["water", 1, 2, 60], ["cloth", 1, 2, 25]],
	"bedroom": [["cloth", 2, 4, 90], ["bandage", 1, 1, 30], ["ammo_9mm", 6, 12, 30], ["coat", 1, 1, 10]],
	"tools": [["scrap", 3, 6, 90], ["parts", 1, 1, 45], ["wood", 4, 8, 40], ["fuel", 1, 1, 22], ["kit", 1, 1, 25], ["nails", 10, 25, 50], ["rope", 1, 1, 35], ["pickaxe", 1, 1, 12], ["gloves", 1, 1, 10]],
	"crate": [["ammo_9mm", 8, 16, 60], ["shells", 3, 6, 45], ["scrap", 2, 4, 50], ["bandage", 1, 2, 40]],
	"shop": [["food", 1, 3, 75], ["water", 1, 3, 75], ["bandage", 1, 1, 30]],
	"police": [["ammo_9mm", 14, 24, 100], ["shells", 6, 10, 80], ["shotgun", 1, 1, 35], ["bandage", 1, 2, 60], ["vest", 1, 1, 35]],
	"electronics": [["parts", 1, 3, 100], ["scrap", 1, 3, 60], ["cells", 5, 10, 15]],
	"medical": [["bandage", 1, 3, 95], ["medkit", 1, 1, 45], ["water", 1, 2, 50], ["cloth", 2, 4, 60], ["antivenom", 1, 1, 35]],
	"hardware": [["wood", 8, 16, 80], ["scrap", 5, 10, 85], ["parts", 1, 2, 50], ["fuel", 1, 1, 25], ["bat", 1, 1, 8], ["sledge", 1, 1, 15], ["kit", 1, 1, 35], ["nails", 20, 50, 80], ["rope", 1, 2, 60], ["pickaxe", 1, 1, 35], ["hardhat", 1, 1, 30], ["brick", 4, 10, 45], ["axe", 1, 1, 12]],
	"camp": [["food", 1, 2, 65], ["water", 1, 2, 60], ["fuel", 1, 1, 30], ["cloth", 1, 3, 50], ["rifle_ammo", 2, 5, 25], ["rod", 1, 1, 25], ["bolts", 2, 5, 30], ["rope", 1, 1, 50], ["machete", 1, 1, 12]],
	"army": [["ammo_9mm", 16, 30, 90], ["rifle_ammo", 5, 10, 75], ["shells", 6, 10, 60], ["rifle", 1, 1, 30], ["medkit", 1, 1, 45], ["molotov", 1, 2, 30], ["vest", 1, 1, 40], ["bomb", 1, 1, 30]],
	"club": [["food", 1, 3, 70], ["water", 2, 3, 80], ["bat", 1, 1, 60], ["bandage", 1, 2, 50]],
	"fuel": [["fuel", 1, 2, 100], ["scrap", 1, 3, 40]],
	"drop": [["ammo_9mm", 24, 40, 100], ["shells", 8, 14, 100], ["rifle_ammo", 8, 14, 100], ["cells", 10, 20, 60], ["medkit", 1, 2, 100], ["parts", 2, 4, 100], ["rifle", 1, 1, 50], ["molotov", 2, 3, 70], ["food", 2, 4, 100], ["bomb", 1, 2, 60], ["vest", 1, 1, 60], ["kit", 1, 2, 70]],
}

const HARVEST := {
	"tree": {"item": "wood", "per_hit": 3, "hits": 6},
	"wreck": {"item": "scrap", "per_hit": 2, "hits": 6},
	"berries": {"item": "berries", "per_hit": 3, "hits": 1},
	"boulder": {"item": "stone", "per_hit": 2, "hits": 5},
	"mound": {"item": "clay", "per_hit": 2, "hits": 3},
}

const HOUR_DAY := 0.031     # game hours per real second, about 7.5 minutes of daylight
const HOUR_NIGHT := 0.042   # about 4 minutes of night
const DAWN := 6.0
const DUSK := 20.0

static func is_night(clock: float) -> bool:
	return clock >= DUSK or clock < DAWN

## Hordes come on night 1, then every second night.
static func is_horde_night(day: int) -> bool:
	return day % 2 == 1

static func single(id: String) -> bool:      # things you only ever carry one of
	return ITEMS[id].has("weapon") or ITEMS[id].has("one")

static func cost_text(cost: Dictionary) -> String:
	var out := PackedStringArray()
	for k in cost:
		out.append("%d %s" % [cost[k], String(ITEMS[k].name).to_lower()])
	return ", ".join(out)
