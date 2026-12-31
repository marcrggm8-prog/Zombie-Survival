class_name Data
## Every item, recipe, building piece, weapon and zombie is a row in here.
## Change numbers in this file to rebalance the game.

const PORT := 27015
const DISCOVERY_PORT := 27016
const MAX_PLAYERS := 4
const CELL := 3.0          # building grid, metres
const NAV := 1.5           # zombie path grid, metres
const MAP_HALF := 150.0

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
	"bandage": {"name": "Bandage", "drop": 1, "use": {"hp": 35}},
	"medkit": {"name": "First aid kit", "drop": 1, "use": {"hp": 100}},
	"food": {"name": "Tinned food", "drop": 1, "use": {"hunger": 35}},
	"water": {"name": "Water bottle", "drop": 1, "use": {"thirst": 40}},
	"veg": {"name": "Fresh veggies", "drop": 1, "use": {"hunger": 25, "thirst": 10, "hp": 5}},
	"stew": {"name": "Hot stew", "drop": 1, "use": {"hunger": 70, "thirst": 35, "hp": 20}},
	"hatchet": {"name": "Hatchet", "drop": 1, "weapon": true},
	"pistol": {"name": "Pistol", "drop": 1, "weapon": true},
	"shotgun": {"name": "Shotgun", "drop": 1, "weapon": true},
	"zapper": {"name": "Zapper", "drop": 1, "weapon": true},
	"bat": {"name": "Cricket bat", "drop": 1, "weapon": true},
	"rifle": {"name": "Hunting rifle", "drop": 1, "weapon": true},
	"molotov": {"name": "Fire bottle", "drop": 1},
}

const START_ITEMS := {"hatchet": 1, "pistol": 1, "ammo_9mm": 36, "bandage": 2, "food": 1, "water": 1, "wood": 10}
## What you always have after dying with "lose items" on, so nobody gets stuck.
const RESPAWN_ITEMS := {"hatchet": 1, "pistol": 1, "ammo_9mm": 12}

## wall = damage to town buildings, per pellet for guns.
## New weapons go on the end: the place in this list is what gets sent to other PCs.
const WEAPONS := ["hatchet", "pistol", "shotgun", "zapper", "bat", "rifle"]
## What the number keys pick. Press the same one again for the second weapon.
const SLOTS := [["hatchet", "bat"], ["pistol"], ["shotgun", "rifle"], ["zapper"]]
const WEAPON := {
	"hatchet": {"dmg": 35.0, "rate": 1.7, "range": 2.6, "melee": true, "noise": 6.0, "wall": 22.0},
	"pistol": {"dmg": 30.0, "rate": 4.0, "range": 70.0, "mag": 12, "reload": 1.5, "ammo": "ammo_9mm", "head": 3.0, "spread": 0.8, "pellets": 1, "noise": 45.0, "kick": 1.4, "wall": 3.0},
	"shotgun": {"dmg": 13.0, "rate": 1.1, "range": 28.0, "mag": 6, "reload": 2.6, "ammo": "shells", "head": 1.8, "spread": 4.2, "pellets": 9, "noise": 60.0, "kick": 5.0, "wall": 7.0},
	"bat": {"dmg": 52.0, "rate": 1.35, "range": 2.7, "melee": true, "noise": 6.0, "wall": 12.0, "push": 2.2},
	"rifle": {"dmg": 95.0, "rate": 0.85, "range": 140.0, "mag": 5, "reload": 2.4, "ammo": "rifle_ammo", "head": 3.5, "spread": 0.35, "pellets": 1, "noise": 75.0, "kick": 4.0, "wall": 12.0, "zoom": 26.0, "pierce": true},
	"zapper": {"dmg": 70.0, "rate": 2.2, "range": 45.0, "mag": 10, "reload": 1.8, "ammo": "cells", "head": 1.5, "spread": 0.2, "pellets": 1, "noise": 22.0, "kick": 1.0, "chain": 3, "wall": 30.0},
}

const RECIPES := [
	{"out": "bandage", "n": 1, "cost": {"cloth": 2}},
	{"out": "ammo_9mm", "n": 10, "cost": {"scrap": 2}},
	{"out": "stew", "n": 1, "cost": {"food": 1, "water": 1}, "near": "campfire"},
	{"out": "stew", "n": 1, "cost": {"veg": 2, "water": 1}, "near": "campfire"},
	{"out": "bat", "n": 1, "cost": {"wood": 6, "scrap": 2, "cloth": 1}},
	{"out": "molotov", "n": 3, "cost": {"cloth": 2, "fuel": 1}},
	{"out": "shells", "n": 6, "cost": {"scrap": 3}, "near": "workbench"},
	{"out": "shotgun", "n": 1, "cost": {"wood": 6, "scrap": 12, "parts": 1}, "near": "workbench"},
	{"out": "zapper", "n": 1, "cost": {"scrap": 12, "parts": 4, "cloth": 2}, "near": "workbench"},
	{"out": "cells", "n": 10, "cost": {"parts": 1, "scrap": 1}, "near": "workbench"},
	{"out": "rifle", "n": 1, "cost": {"wood": 8, "scrap": 16, "parts": 2}, "near": "workbench"},
	{"out": "rifle_ammo", "n": 5, "cost": {"scrap": 3}, "near": "workbench"},
	{"out": "medkit", "n": 1, "cost": {"bandage": 2, "cloth": 2}, "near": "workbench"},
]

## slot: f = floor or ceiling, w = wall edge, o = object standing in a cell
const PIECE_ORDER := ["floor", "wall", "door", "window", "stairs", "spikes", "campfire", "workbench", "bedroll", "lantern",
	"chest", "wire", "turret", "tank", "garden", "flood"]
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
}
const TANK_HOLDS := 6.0
const TANK_HOUR := 0.35       # bottles an hour from dew and drips; rain fills it far faster
const GARDEN_HOURS := 14.0    # from planting to picking
const TURRET := {"range": 17.0, "rate": 4.0, "dmg": 17.0, "holds": 90, "load": 15}

## The ute by the servo. Amounts are fuel in a 100 tank.
const UTE := {"fix": {"parts": 2, "scrap": 6}, "start_fuel": 30.0, "can": 45.0, "burn": 0.035, "top": 17.0}

## Up to 3 levels each. `step` is what one level gives.
const SKILLS := {
	"tough": {"name": "Tough", "text": "+20 health", "step": 20.0},
	"fit": {"name": "Fit", "text": "Sprint for longer, and a bit faster", "step": 0.22},
	"hands": {"name": "Quick hands", "text": "Reload and swing faster", "step": 0.18},
	"steady": {"name": "Steady aim", "text": "Tighter shots, less kick, harder headshots", "step": 0.2},
	"scav": {"name": "Scavenger", "text": "Find and gather more", "step": 0.35},
	"medic": {"name": "First aider", "text": "Heal more, help friends up faster, less hungry", "step": 0.3},
}
const XP := {"walker": 10, "runner": 14, "crawler": 12, "screamer": 16, "spitter": 20, "bloater": 22, "riot": 28, "brute": 45}

static func xp_for(level: int) -> int:      # to get from this level to the next
	return 60 + 45 * level
const METAL_COST := {"scrap": 3}
const METAL_HP := 2.6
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

const LOOT := {
	"kitchen": [["food", 1, 2, 60], ["water", 1, 2, 60], ["cloth", 1, 2, 25]],
	"bedroom": [["cloth", 2, 4, 90], ["bandage", 1, 1, 30], ["ammo_9mm", 6, 12, 30]],
	"tools": [["scrap", 3, 6, 90], ["parts", 1, 1, 45], ["wood", 4, 8, 40], ["fuel", 1, 1, 22]],
	"crate": [["ammo_9mm", 8, 16, 60], ["shells", 3, 6, 45], ["scrap", 2, 4, 50], ["bandage", 1, 2, 40]],
	"shop": [["food", 1, 3, 75], ["water", 1, 3, 75], ["bandage", 1, 1, 30]],
	"police": [["ammo_9mm", 14, 24, 100], ["shells", 6, 10, 80], ["shotgun", 1, 1, 35], ["bandage", 1, 2, 60]],
	"electronics": [["parts", 1, 3, 100], ["scrap", 1, 3, 60], ["cells", 5, 10, 15]],
	"medical": [["bandage", 1, 3, 95], ["medkit", 1, 1, 45], ["water", 1, 2, 50], ["cloth", 2, 4, 60]],
	"hardware": [["wood", 8, 16, 80], ["scrap", 5, 10, 85], ["parts", 1, 2, 50], ["fuel", 1, 1, 25], ["bat", 1, 1, 8]],
	"camp": [["food", 1, 2, 65], ["water", 1, 2, 60], ["fuel", 1, 1, 30], ["cloth", 1, 3, 50], ["rifle_ammo", 2, 5, 25]],
	"army": [["ammo_9mm", 16, 30, 90], ["rifle_ammo", 5, 10, 75], ["shells", 6, 10, 60], ["rifle", 1, 1, 30], ["medkit", 1, 1, 45], ["molotov", 1, 2, 30]],
	"club": [["food", 1, 3, 70], ["water", 2, 3, 80], ["bat", 1, 1, 60], ["bandage", 1, 2, 50]],
	"fuel": [["fuel", 1, 2, 100], ["scrap", 1, 3, 40]],
	"drop": [["ammo_9mm", 24, 40, 100], ["shells", 8, 14, 100], ["rifle_ammo", 8, 14, 100], ["cells", 10, 20, 60], ["medkit", 1, 2, 100], ["parts", 2, 4, 100], ["rifle", 1, 1, 50], ["molotov", 2, 3, 70], ["food", 2, 4, 100]],
}

const HARVEST := {
	"tree": {"item": "wood", "per_hit": 3, "hits": 6},
	"wreck": {"item": "scrap", "per_hit": 2, "hits": 6},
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

static func cost_text(cost: Dictionary) -> String:
	var out := PackedStringArray()
	for k in cost:
		out.append("%d %s" % [cost[k], String(ITEMS[k].name).to_lower()])
	return ", ".join(out)
