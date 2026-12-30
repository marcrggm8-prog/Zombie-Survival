class_name Data
## Every item, recipe, building piece, weapon and zombie is a row in here.
## Change numbers in this file to rebalance the game.

const PORT := 27015
const DISCOVERY_PORT := 27016
const MAX_PLAYERS := 4
const CELL := 3.0          # building grid, metres
const NAV := 1.5           # zombie path grid, metres
const MAP_HALF := 102.0

const ITEMS := {
	"wood": {"name": "Wood", "drop": 10},
	"scrap": {"name": "Scrap metal", "drop": 10},
	"cloth": {"name": "Cloth", "drop": 5},
	"parts": {"name": "Electronics", "drop": 1},
	"ammo_9mm": {"name": "Pistol ammo", "drop": 10},
	"shells": {"name": "Shotgun shells", "drop": 6},
	"cells": {"name": "Zapper cells", "drop": 10},
	"bandage": {"name": "Bandage", "drop": 1, "use": {"hp": 35}},
	"food": {"name": "Tinned food", "drop": 1, "use": {"hunger": 35}},
	"water": {"name": "Water bottle", "drop": 1, "use": {"thirst": 40}},
	"stew": {"name": "Hot stew", "drop": 1, "use": {"hunger": 70, "thirst": 35, "hp": 20}},
	"hatchet": {"name": "Hatchet", "drop": 1, "weapon": true},
	"pistol": {"name": "Pistol", "drop": 1, "weapon": true},
	"shotgun": {"name": "Shotgun", "drop": 1, "weapon": true},
	"zapper": {"name": "Zapper", "drop": 1, "weapon": true},
}

const START_ITEMS := {"hatchet": 1, "pistol": 1, "ammo_9mm": 36, "bandage": 2, "food": 1, "water": 1, "wood": 10}
## What you always have after dying with "lose items" on, so nobody gets stuck.
const RESPAWN_ITEMS := {"hatchet": 1, "pistol": 1, "ammo_9mm": 12}

## wall = damage to town buildings, per pellet for guns.
const WEAPONS := ["hatchet", "pistol", "shotgun", "zapper"]
const WEAPON := {
	"hatchet": {"dmg": 35.0, "rate": 1.7, "range": 2.6, "melee": true, "noise": 6.0, "wall": 22.0},
	"pistol": {"dmg": 30.0, "rate": 4.0, "range": 70.0, "mag": 12, "reload": 1.5, "ammo": "ammo_9mm", "head": 3.0, "spread": 0.8, "pellets": 1, "noise": 45.0, "kick": 1.4, "wall": 3.0},
	"shotgun": {"dmg": 13.0, "rate": 1.1, "range": 28.0, "mag": 6, "reload": 2.6, "ammo": "shells", "head": 1.8, "spread": 4.2, "pellets": 9, "noise": 60.0, "kick": 5.0, "wall": 7.0},
	"zapper": {"dmg": 70.0, "rate": 2.2, "range": 45.0, "mag": 10, "reload": 1.8, "ammo": "cells", "head": 1.5, "spread": 0.2, "pellets": 1, "noise": 22.0, "kick": 1.0, "chain": 3, "wall": 30.0},
}

const RECIPES := [
	{"out": "bandage", "n": 1, "cost": {"cloth": 2}},
	{"out": "ammo_9mm", "n": 10, "cost": {"scrap": 2}},
	{"out": "stew", "n": 1, "cost": {"food": 1, "water": 1}, "near": "campfire"},
	{"out": "shells", "n": 6, "cost": {"scrap": 3}, "near": "workbench"},
	{"out": "shotgun", "n": 1, "cost": {"wood": 6, "scrap": 12, "parts": 1}, "near": "workbench"},
	{"out": "zapper", "n": 1, "cost": {"scrap": 12, "parts": 4, "cloth": 2}, "near": "workbench"},
	{"out": "cells", "n": 10, "cost": {"parts": 1, "scrap": 1}, "near": "workbench"},
]

## slot: f = floor or ceiling, w = wall edge, o = object standing in a cell
const PIECE_ORDER := ["floor", "wall", "door", "window", "stairs", "spikes", "campfire", "workbench", "bedroll", "lantern"]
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
}
const METAL_COST := {"scrap": 3}
const METAL_HP := 2.6
const REPAIR_COST := {"wood": 1}

const ZOMBIES := {
	"walker": {"hp": 80.0, "speed": 1.7, "dmg": 10.0, "rate": 1.3, "wall": 10.0, "scale": 1.0, "sight": 22.0},
	"runner": {"hp": 65.0, "speed": 4.5, "dmg": 8.0, "rate": 0.9, "wall": 7.0, "scale": 0.97, "sight": 28.0},
	"screamer": {"hp": 60.0, "speed": 2.4, "dmg": 6.0, "rate": 1.2, "wall": 5.0, "scale": 1.03, "sight": 30.0},
	"brute": {"hp": 420.0, "speed": 2.5, "dmg": 26.0, "rate": 1.9, "wall": 45.0, "scale": 1.32, "sight": 24.0},
}
const ZOMBIE_IDS := ["walker", "runner", "screamer", "brute"]

const LOOT := {
	"kitchen": [["food", 1, 2, 60], ["water", 1, 2, 60], ["cloth", 1, 2, 25]],
	"bedroom": [["cloth", 2, 4, 90], ["bandage", 1, 1, 30], ["ammo_9mm", 6, 12, 30]],
	"tools": [["scrap", 3, 6, 90], ["parts", 1, 1, 45], ["wood", 4, 8, 40]],
	"crate": [["ammo_9mm", 8, 16, 60], ["shells", 3, 6, 45], ["scrap", 2, 4, 50], ["bandage", 1, 2, 40]],
	"shop": [["food", 1, 3, 75], ["water", 1, 3, 75], ["bandage", 1, 1, 30]],
	"police": [["ammo_9mm", 14, 24, 100], ["shells", 6, 10, 80], ["shotgun", 1, 1, 35], ["bandage", 1, 2, 60]],
	"electronics": [["parts", 1, 3, 100], ["scrap", 1, 3, 60], ["cells", 5, 10, 15]],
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
