#!/usr/bin/env python3
"""Cross-reference validator for data/. Exit code 1 on any error. Standard library only."""
import csv, json, sys, pathlib

D = pathlib.Path(__file__).resolve().parent.parent / "data"
errors = []

def err(msg): errors.append(msg)

def read_csv(name):
    with open(D / name, newline="", encoding="utf-8") as f:
        rows = list(csv.reader(f))
    head, body = rows[0], rows[1:]
    out = []
    for i, r in enumerate(body, start=2):
        if len(r) != len(head):
            err(f"{name}:{i} has {len(r)} columns, expected {len(head)}")
            continue
        out.append(dict(zip(head, r)))
    ids = [r["id"] for r in out]
    for dup in {x for x in ids if ids.count(x) > 1}:
        err(f"{name}: duplicate id {dup}")
    return out

def parse_stack(s):
    res = {}
    for part in filter(None, s.split(";")):
        item, _, qty = part.partition(":")
        res[item] = int(qty or 1)
    return res

items = {r["id"]: r for r in read_csv("items.csv")}
weapons = {r["id"]: r for r in read_csv("weapons.csv")}
clothing = {r["id"]: r for r in read_csv("clothing.csv")}
zombies = {r["id"]: r for r in read_csv("zombies.csv")}
wildlife = {r["id"]: r for r in read_csv("wildlife.csv")}
vehicles = {r["id"]: r for r in read_csv("vehicles.csv")}
recipes = read_csv("recipes.csv")
pieces = {r["id"]: r for r in read_csv("build_pieces.csv")}
func = {r["id"]: r for r in read_csv("functional_pieces.csv")}
defs = {r["id"]: r for r in read_csv("defences.csv")}
tiers = json.load(open(D / "build_tiers.json"))
loot = json.load(open(D / "loot_tables.json"))
regions = json.load(open(D / "regions.json"))
horde = json.load(open(D / "horde.json"))
rules = json.load(open(D / "server_rules.json"))
skills = {s["id"] for s in json.load(open(D / "skills.json"))["skills"]}
surv = json.load(open(D / "survival.json"))

def need_item(where, item):
    if item not in items:
        err(f"{where}: unknown item '{item}'")

for w in weapons.values():
    if w["id"] not in items: err(f"weapons.csv: '{w['id']}' missing from items.csv")
    if w["ammo"]: need_item(f"weapons.csv {w['id']} ammo", w["ammo"])
    if w["skill"] not in skills: err(f"weapons.csv {w['id']}: unknown skill {w['skill']}")
for c in clothing:
    need_item("clothing.csv", c)
for z in zombies.values():
    if z["loot_table"] not in loot["tables"]: err(f"zombies.csv {z['id']}: unknown loot table {z['loot_table']}")
for a in wildlife.values():
    if a["loot_table"] not in loot["tables"]: err(f"wildlife.csv {a['id']}: unknown loot table {a['loot_table']}")

stations = {"hand"} | {p["station_tag"] for p in func.values() if p["station_tag"]}
for r in recipes:
    where = f"recipes.csv {r['id']}"
    need_item(where + " output", r["output"])
    for it in parse_stack(r["inputs"]): need_item(where + " input", it)
    if r["station"] not in stations: err(f"{where}: unknown station {r['station']}")
    if r["tool"]: need_item(where + " tool", r["tool"])
    if r["skill"] not in skills: err(f"{where}: unknown skill {r['skill']}")
    if r["unlock"] != "start" and r["unlock"] not in items: err(f"{where}: unlock book {r['unlock']} not an item")
    # no recipe may consume its own output (infinite loops)
    if r["output"] in parse_stack(r["inputs"]): err(f"{where}: consumes its own output")

crafted = {r["output"] for r in recipes}
# every resource that is not craftable must be obtainable from loot or gather nodes
obtainable = set()
for t in loot["tables"].values():
    for e in t["entries"]:
        obtainable.add(e["item"])
        need_item(f"loot {e['item']}", e["item"])
        if e["min"] > e["max"]: err(f"loot entry {e['item']}: min > max")
    if t["rolls"][0] > t["rolls"][1]: err("loot: bad rolls")
for it in items:
    if it not in crafted and it not in obtainable:
        err(f"items.csv: '{it}' can neither be crafted nor found in any loot table")

for cid, cost in [(p["id"], p["cost"]) for p in func.values()] + [(p["id"], p["cost"]) for p in defs.values()]:
    for it in parse_stack(cost): need_item(f"piece {cid} cost", it)
for t in tiers["tiers"]:
    for it in t["cost_per_unit"]: need_item(f"tier {t['id']}", it)
order = [t["order"] for t in tiers["tiers"]]
if order != sorted(order): err("build_tiers.json: tiers not in order")
hp = [t["base_wall_hp"] for t in tiers["tiers"]]
if hp != sorted(hp): err("build_tiers.json: HP must increase with tier")
for d in defs.values():
    if d["weapon_ref"] and d["weapon_ref"] not in weapons: err(f"defences.csv {d['id']}: unknown weapon {d['weapon_ref']}")
    if d["unlock_skill"] not in skills: err(f"defences.csv {d['id']}: unknown skill")

# regions
area = 0
rect = []
for g in regions["regions"]:
    x0, y0, x1, y1 = g["bounds_km"]
    area += (x1 - x0) * (y1 - y0)
    rect.append((g["id"], x0, y0, x1, y1))
    for a in g["wildlife"]:
        if a not in wildlife: err(f"regions.json {g['id']}: unknown wildlife {a}")
        elif g["id"] not in wildlife[a]["regions"].split(";"): err(f"regions.json {g['id']}: {a} not listed for region in wildlife.csv")
    for tname in g["building_tables"].values():
        if tname not in loot["tables"]: err(f"regions.json {g['id']}: unknown loot table {tname}")
for i, a in enumerate(rect):
    for b in rect[i + 1:]:
        if a[1] < b[3] and b[1] < a[3] and a[2] < b[4] and b[2] < a[4]:
            err(f"regions overlap: {a[0]} and {b[0]}")
if abs(area - regions["map_size_km"][0] * regions["map_size_km"][1]) > 1e-6:
    err(f"regions cover {area} km2, map is {regions['map_size_km']}")

# horde
for c in horde["composition_by_horde_number"]:
    for z in c["weights"]:
        if z not in zombies: err(f"horde.json: unknown zombie {z}")
        elif int(zombies[z]["first_horde"]) > c["from"]: err(f"horde.json: {z} appears at horde {c['from']} before its first_horde {zombies[z]['first_horde']}")
if abs(sum(w["share"] for w in horde["waves"]) - 1.0) > 1e-6: err("horde.json: wave shares must sum to 1")

# server rules
for name, p in rules["presets"].items():
    for k in p:
        if k not in rules["keys"] and k != "raid_protection_offline_h": err(f"server_rules.json preset {name}: unknown key {k}")
    dm = p.get("death_mode", rules["keys"]["death_mode"])
    if dm not in rules["death_modes"]: err(f"server_rules.json preset {name}: unknown death mode {dm}")
for ent in rules["respawn"]["starter_kit"]: need_item("starter_kit", ent.split(":")[0])

# consumables
for c in surv["consumables"]: need_item("survival.json consumables", c)

if errors:
    print(f"{len(errors)} data error(s):")
    for e in errors: print(" -", e)
    sys.exit(1)
print(f"data OK: {len(items)} items, {len(recipes)} recipes, {len(loot['tables'])} loot tables, "
      f"{len(zombies)} zombie types, {len(wildlife)} animals, {len(regions['regions'])} regions")
