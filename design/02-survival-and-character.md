# 02 - Survival Stats and Character

All numbers: `data/survival.json`, `data/clothing.csv`, `data/skills.json`.

## Stats
| Stat | Range | Rule |
|---|---|---|
| Health | 0 to 100 | Regens 0.2/s only if hunger and thirst > 50, not bleeding, infection stage < 2 |
| Stamina | 0 to 100 | Sprint 10/s, jump 8, melee per weapon; regen 15/s after 1 s idle; below 20 speed x0.7 |
| Hunger | 100 to 0 | -0.0174/s (empty in 96 min = 2 game days); x1.5 sprinting, x1.2 cold |
| Thirst | 100 to 0 | -0.029/s (empty in 58 min = 1.2 game days); x1.8 sprinting, x1.5 heat |
| Body temp | 33 to 41 C | Normal 37; see model below |
At 0 hunger you lose 0.25 HP/s, at 0 thirst 0.5 HP/s (death in 200 s). Below 20 either gives the `weak` effect (melee x0.8, stamina regen x0.5). Above 80 both gives `well_fed` (health regen x1.5).

## Movement speeds (m/s)
walk 2.0, jog 4.0, sprint 6.0 (10 s of stamina = 60 m), crouch 1.2, prone 0.6, swim 1.5. Falls: safe to 3 m, then 12 HP per extra metre, fracture risk above 6 m.

## Temperature model
```
function update_body_temp(p, ambient_c, dt):
    eff = ambient_c
    if ambient_c < 16:  eff += sum(c.warmth_c for c in p.clothing)      # warm clothes help in cold
    if ambient_c > 26:  eff -= sum(c.cooling_c for c in p.clothing)     # hats and shade help in heat
    if p.sprinting:       eff += 3
    if p.near_campfire(6m): eff += 6
    if p.in_shade_or_indoors: eff -= 4
    if p.wet:             eff -= 5
    target = 37 + clamp((eff - 21) * 0.12, -6, +6)
    p.body_temp += clamp(target - p.body_temp, -0.004*dt, +0.004*dt)   # 0.004 C/s
    apply hypothermia (<35, severe <33) or heatstroke (>38.5, severe >40) status effects
```
Result: a desert noon (46 C, sprinting, hat) heads to ~40 C in about 12 minutes of exertion, so shade, water and night travel matter. A desert night (2 C, coat) drifts to 35 C over several minutes, so campfires matter. Server rule `temperature_effects=false` disables all of it.

## Status effects (summary; full table in `survival.json`)
| Effect | Cause | Cure | Notes |
|---|---|---|---|
| Bleeding (light, heavy) | zombie hit 25%, brute/croc/mutant | bandage (heavy needs 2) | Heavy bleeding doubles smell radius to 40 m |
| Infection | bite; chance per zombie type; dirty water, raw meat | antibiotics; antiseptic within 2 game h halves chance | Stages at 6 h (max HP -20), 14 h (-40, no regen), 24 h death |
| Fracture | fall > 6 m, brute 20% | splint; heals in 12 game h | speed x0.5, no sprint or jump |
| Venom | snakes | antivenom | 1 dps for 20 s |
| Pain | one hit over 25 damage | painkillers | aim sway x1.5 for 120 s |
| Corroded armour | spitter | wait 60 s | protection -50% on hit slot |

```
function apply_damage(target, raw, dmg_type, hit_slot, source):
    prot = target.protection(hit_slot)                 # clothing.csv protection, 0 to 0.45
    final = raw * (1 - prot)
    target.health -= final
    if final > 25: add_status(target, "pain")
    if source.can_bleed and rand() < 0.25: add_status(target, bleed_level(source))
    if source.infect_chance and rand() < source.infect_chance * infection_mod(target): add_status(target, "infection")
```

## Inventory and carry weight
- Slot-weight hybrid: 12 base slots + backpack slots (day pack +10 slots/+10 kg, swag backpack +24 slots/+25 kg), 6 hotbar slots. Base carry limit 30 kg.
- Equipment slots: `head, torso_under, torso_over, legs, feet, back`.
- Over 100% weight: speed x0.7, no sprint. Over 125%: cannot move (must drop). Weights are in `items.csv`.
- Stacks, split, merge, drop and transfer are server requests (see [09](09-engine-mapping.md) for the action list).
- Durability: items have `durability` (0 = none). Melee loses 1 per hit, firearms 1 per shot, clothing 1 per hit taken. At 0 the item breaks. `repair_kit` restores 40% of max per use (mechanics skill scales it).
- Spoilage: `spoil_days` in game days. Raw meat 2, cooked 4, damper 6. Fridge (powered) x0.2.

## Skills
Seven skills, level cap 20, XP by use. `xp_to_next(L) = round(120 * L^1.5)` (level 1 to 2 = 120 XP, 9 to 10 = 3,240, total to level 10 about 13,300). Example gains: walker kill 8 melee XP (+4 headshot), container searched 3 scavenging XP, building piece 2 XP per unit.
| Skill | Key perks |
|---|---|
| Melee | L5 power attack, L8 +15% damage, L16 +30% |
| Firearms | L3 faster reload, L6 spread -15%, L13 recoil -20% |
| Scavenging | search time -15%, +10% / +20% loot, rarer drops |
| Building | **L4 stone, L8 concrete, L12 reinforced, L16 titanium**, L10 build time -20% |
| Mechanics | L8 unlocks auto turrets, repair efficiency, fuel use -10% |
| Medicine | heal items +25%, L10 antibiotics craft, L14 revive 40% faster |
| Survival | gather yield, hunger and thirst drain, cooking |
Recipes carry `skill` and `skill_level`; blueprints are books (`unlock` column) read once per character.

## Character creation (data only for now)
Body type, face, skin tone, hair, scars, age and voice are cosmetic and stored as an integer-keyed profile. Clothing is layered by the six equipment slots. No stat differences between characters.
