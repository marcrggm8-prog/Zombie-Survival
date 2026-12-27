# 04 - Base Building, Tiers and Defences

Data: `build_tiers.json`, `build_pieces.csv`, `functional_pieces.csv`, `defences.csv`.

## Pieces and tiers
Structural pieces are defined once and instantiated per tier. **Cost = piece.units x tier.cost_per_unit. HP = tier.base_wall_hp x piece.hp_factor.**
| Tier | Building skill | Wall HP | Cost per unit | Melee | Bullet | Explosive | Fire |
|---|---|---|---|---|---|---|---|
| Wood | 1 | 600 | 2 plank + 2 nails | 1.0 | 0.6 | 1.0 | 1.5 |
| Stone | 4 | 1,500 | 4 stone | 0.8 | 0.4 | 0.9 | 0.1 |
| Concrete | 8 | 3,000 | 1 cement + 2 sand | 0.6 | 0.3 | 0.7 | 0 |
| Reinforced concrete | 12 | 6,000 | 1 cement + 2 sand + 2 rebar | 0.4 | 0.2 | 0.5 | 0 |
| Titanium | 16 | 12,000 | 2 titanium ingot + 1 steel ingot | 0.25 | 0.1 | 0.3 | 0 |
(The multipliers scale incoming damage, lower is tougher.) Pieces: foundation (4 units, hp x1.5), wall (2, x1.0), doorway (2, x0.8), window wall (2, x0.6), floor (2, x1.2), ceiling (2, x1.0), roof (2, x0.8), stairs (3, x0.8), fence (1, x0.5), gate (3, x0.9). Pieces snap on a 3 m grid. A 2 x 2 cell (6 x 6 m) wooden shack (4 foundations, 7 walls, 1 doorway, 4 ceilings, 4 roof pieces = 48 units) costs 96 planks and 96 nails, plus a wooden door.
Doors are separate pieces (`door_wood` 400 HP, `door_steel` 1,500, `door_titanium` 5,000) and are always the weak point on purpose: zombies prefer doors over walls.

### Upgrade, repair, demolish
- **Upgrade in place:** pay the full cost of the new tier, refund 50% of the old tier's cost. Requires the building skill level for the tier.
- **Repair:** restores HP for 25% of the piece's cost scaled by missing HP fraction (hammer or repair kit).
- **Demolish:** 50% refund (100% within 60 s of placing). Owner and builders only.

### Breach times (from `balance_report.py`, one attacker, one wall piece)
| Tier | Walker | Brute | Exploder blasts (800 structure dmg) |
|---|---|---|---|
| Wood | 90 s | 20 s | 1 |
| Stone | 4.7 min | 62 s | 3 |
| Concrete | 12.5 min | 2.8 min | 6 |
| Reinforced | 37 min | 8.3 min | 15 |
| Titanium | 2 hours | 27 min | 50 |
A horde of 40 on one face multiplies speed by the number that can reach the piece (about 4 walkers per 3 m wall segment), so wood falls in about 20 s and concrete in about 3 minutes. Turrets and traps buy that time.

## Stability
```
anchors: foundation on ground, fence on ground  -> stability = 1.0
for each other piece (graph search outward from anchors, best path wins):
    stability = max over supporting neighbours n of (n.stability - tier.stability_decay_per_step)
if stability < 0.15: piece collapses (drops 50% of its materials as debris items)
```
Decay per step: wood 0.12 (about 7 pieces from an anchor), stone 0.09 (9), concrete 0.06 (14), reinforced 0.04 (21), titanium 0.03 (28). Stability is recalculated for the connected component only when a piece is placed or destroyed (server). Show stability as a colour overlay in build mode.

## Placement rules
- Snap sockets from `snaps_to` (foundation to wall to floor to ceiling to roof, fences to ground).
- Not allowed: overlapping other pieces (0.05 m tolerance), slopes over 25 degrees for foundations (auto-level up to 1.5 m with pillars later), inside 40 m of a hub town centre (no griefing the town), within 6 m of another team's piece unless allied.
- Per-team limit (server rule, default 3,000 pieces) for performance.
- Decay: unowned/abandoned bases (no member online for 14 real days) decay and can be demolished (server rule).

## Functional pieces
Workbench, forge, gun bench, chem bench, vehicle bench (each unlocks a station tag for recipes), storage crate (20 slots) and steel locker (30 slots, lockable), powered fridge (spoilage x0.2), water tank (500 L), bed (respawn point, 2 min cooldown), generator (1,000 W, 0.5 L petrol per game hour, **80 m noise**), solar panel (150 W daytime), battery bank (2,000 Wh), floodlamp (10 W, 20 m light, attracts zombies at night). Full costs in `functional_pieces.csv`.

## Defences
| Defence | Role | Key numbers |
|---|---|---|
| Barbed wire | Slow and chip | 4 dps contact, slows to 50%, 300 HP |
| Spike trap | Chip and kill walkers | 35 per trigger, 40 uses |
| Pit trap | Hold zombies | Holds 3 zombies 6 s each, fall 20 dmg |
| Tank trap | Block vehicles and brutes | 2,500 HP; zombies path around |
| Landmine | Kill clusters | 160 dmg, radius 4, 250 vs structures, one use |
| Electric fence | Stun line | 25 dmg + 0.6 s stun, 60 W per segment |
| Manual mount | Player-operated gun | Any `mountable` weapon, recoil x0.5, 180 deg/s traverse |
| Auto turret (.22) | Cheap anti-walker | Range 35 m, 80 W, 90 deg/s, mechanics 8 |
| Auto turret (shotgun) | Gate defence | Range 20 m, 100 W, mechanics 10 |
| Auto turret (.308) | Anti-brute | Range 70 m, 140 W, mechanics 14 |
Auto turrets draw ammo from a linked container within 5 m and power from the base grid. If power is out they stop.

### Auto turret logic
```
every 0.1 s, if powered and ammo available:
    candidates = hostile_targets_in_range(turret.range, line_of_sight)
    # friend/foe: team members and their vehicles and tame pets are never targets; neutral wildlife ignored unless it attacked
    score(t) =  +100 if t.is_exploder and distance < 12          # kill exploders before they reach the wall
                + 60  if t.is_brute
                + 40  if t.is_attacking_structure
                + 20  if t.is_spitter
                - distance                                         # nearest first as a tie-break
    target = argmax(score); rotate toward target at rotate_dps; fire when within 3 degrees
    each shot: spend 1 ammo, resolve_hit with weapon_ref stats (turret accuracy cone 2 degrees, no recoil)
    turret noise = weapon noise_radius_m (it still attracts zombies)
```

### Power grid
Producers and consumers are on a graph linked by power poles (30 m span). Each tick: supply = sum(generators on and fuelled + solar x daylight), demand = sum(consumers). If supply < demand, consumers are shed in priority order: turrets, fence, fridge, lights. Battery bank covers shortfall up to its stored Wh. Generators burn fuel only when demand > 0.

## Ownership and permissions
Every piece has `team_id`. Permission levels: guest (use workbench), member (doors, storage), builder (build, upgrade, repair, demolish), owner (codes, invite). Matrix in `server_rules.json`. Doors lock with a key item or a 4-digit code; a locked door breaks only by damage.
