#!/usr/bin/env python3
"""Quick balance sanity report from data/. Prints markdown. Standard library only."""
import csv, json, math, pathlib
D = pathlib.Path(__file__).resolve().parent.parent / "data"
rd = lambda n: list(csv.DictReader(open(D / n, encoding="utf-8")))
weapons, zombies = rd("weapons.csv"), rd("zombies.csv")
tiers = json.load(open(D / "build_tiers.json"))["tiers"]
horde = json.load(open(D / "horde.json"))
surv = json.load(open(D / "survival.json"))["stats"]

print("## Survival clocks (real minutes)")
h, t = surv["hunger"], surv["thirst"]
print(f"- Hunger full to empty: {h['max']/h['drain_per_s']/60:.0f} min ({h['max']/h['drain_per_s']/60/48:.1f} game days)")
print(f"- Thirst full to empty: {t['max']/t['drain_per_s']/60:.0f} min ({t['max']/t['drain_per_s']/60/48:.1f} game days)")
print(f"- Death by dehydration once at 0 (100 HP): {100/t['dehydrated_dmg_per_s']:.0f} s")
print(f"- Sprint endurance: {surv['stamina']['max']/surv['stamina']['sprint_per_s']:.0f} s = {6*surv['stamina']['max']/surv['stamina']['sprint_per_s']:.0f} m")

print("\n## Shots/swings to kill (headshot / body), ignoring misses")
print("| weapon | " + " | ".join(z["id"] for z in zombies if z["status"] == "core") + " |")
print("|---|" + "---|" * sum(z["status"] == "core" for z in zombies))
for w in weapons:
    if w["class"] == "utility": continue
    row = []
    for z in zombies:
        if z["status"] != "core": continue
        arm = float(z["armor"]); hp = float(z["hp"])
        dmg = float(w["damage"]) * int(w["pellets"])
        body = dmg * (1 - arm); head = dmg * float(w["head_mult"]) * (1 - arm) if float(z["head_mult"]) else body
        head = min(head, float(w["damage"]) * int(w["pellets"]) * min(float(w["head_mult"]), float(z["head_mult"])) * (1 - arm))
        row.append(f"{math.ceil(hp/head)}/{math.ceil(hp/body)}")
    print(f"| {w['id']} | " + " | ".join(row) + " |")

print("\n## Seconds for one zombie type to break one wall piece (hp = tier base)")
print("| tier | wall hp | walker | brute | exploder blast |")
print("|---|---|---|---|---|")
wk = next(z for z in zombies if z["id"] == "walker"); br = next(z for z in zombies if z["id"] == "brute")
for tr in tiers:
    hp = tr["base_wall_hp"]; m = tr["resist"]["melee"]
    w = hp / (float(wk["struct_dmg_per_hit"]) * m / float(wk["attack_interval_s"]))
    b = hp / (float(br["struct_dmg_per_hit"]) * m / float(br["attack_interval_s"]))
    blasts = math.ceil(hp / (800 * tr["resist"]["explosive"]))
    print(f"| {tr['id']} | {hp} | {w:.0f} s | {b:.0f} s | {blasts} blast(s) |")

print("\n## Horde sizes (normal difficulty, wheatbelt)")
print("| horde # | day | 1 player | 4 players | 8 players |")
print("|---|---|---|---|---|")
for n in range(1, 9):
    f = lambda p: min(horde["size"]["cap_default"], round(horde["size"]["base"] * p ** 0.75 * (1 + 0.12 * (n - 1))))
    print(f"| {n} | {n*horde['interval_days']} | {f(1)} | {f(4)} | {f(8)} |")
