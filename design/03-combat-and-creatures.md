# 03 - Combat, Zombies, Wildlife and Hordes

Data: `weapons.csv`, `zombies.csv`, `wildlife.csv`, `horde.json`. Run `python3 tools/balance_report.py` for kill-count tables.

## Damage model
```
function resolve_hit(attacker, target, weapon, hit_zone, distance):
    dmg = weapon.damage * weapon.pellets_hit        # pellets_hit = how many pellets landed
    dmg *= zone_mult(hit_zone)                       # head: min(weapon.head_mult, target.head_mult), torso 1.0, limb 0.6
    dmg *= falloff(weapon, distance)                 # 1.0 up to 50% of range, linear to 0.5 at range
    dmg *= skill_mult(attacker, weapon)              # perks in skills.json
    dmg *= (1 - target.armor)                        # zombies: armor column; players: clothing protection
    if target is structure: dmg *= weapon.struct_mult * tier.resist[weapon.damage_type]
    target.take(dmg)
```
- **Melee** uses a sweep (sphere trace 0.3 m) over the swing arc; the weapon's `range_m` is the sweep length. A swing costs `stamina_cost`; with under 15 stamina the swing is slow (x0.6 rate). Hits can be blocked by a held shield later.
- **Hitscan** for bullets with **lag compensation** (server rewinds targets up to 200 ms). **Projectiles** (arrows, slingshot) fly with gravity 9.8 and speed 70 m/s (arrow) or 50 m/s (steel ball), server simulated.
- **Dismemberment lite:** if leg damage on a zombie exceeds 40% of its HP before it dies, a walker or runner becomes a crawler (speed from `crawler` row, HP carried over).
- **Noise:** every shot or swing emits a noise event of `noise_radius_m` (see below). Suppressors later, x0.4.
- **Friendly fire:** off by default (server rule); explosions hurt structures but not teammates.

## Weapon roster (summary)
| Class | Weapons | Role |
|---|---|---|
| Quiet melee | cricket bat, machete, crowbar, hatchet | Early, free to use, 8 to 10 m noise |
| Heavy melee | fire axe, star picket, pickaxe | Slower, structure damage, tools double as weapons |
| Silent ranged | slingshot, hunting bow | 4 to 5 m noise, ammo is craftable from scrap |
| Common firearms | .22 rifle, 9mm pistol | 90 to 100 m noise; ammo craftable with a gun bench and a book |
| Heavy firearms | pump shotgun, .30-30 lever, .308 bolt | 140 to 180 m noise, hordes follow; the answer to brutes |
| Utility | flare gun | Distraction: pulls zombies within 80 m to the flare for 20 s |
Reload is per magazine except the shotgun (`reload_s` is total for a full tube). Ammo types are separate items; ammo is the scarcest resource after fuel.

## Zombie roster
| Type | HP | Speed (wander / chase m/s) | Damage | Threat |
|---|---|---|---|---|
| Walker | 80 | 1.0 / 1.8 | 12 | Slow, common, tone-setter |
| Runner | 70 | 2.0 / 5.2 | 10 | Out-runs jogging, not sprinting |
| Crawler | 60 | 0.8 / 1.5 | 10 | Low hitbox, trips and grabs ankles |
| Brute | 600 (30% armour) | 1.5 / 3.2 | 38, 60 vs structures | Breaches walls, knockback |
| Exploder | 150 | 1.2 / 2.8 | blast 120 to players, 800 to structures (radius 5) | Detonates on death or near a structure, fuse 1.5 s |
| Spitter | 90 | 1.4 / 2.6 | acid 15 m ranged | Corrodes armour 60 s |
| Night Feral | 120 | 2.5 / 5.8 (night only) | 16 | Better sight at night (50 m), flees at sunrise |
| Screamer (later) | 60 | 1.8 / 3.0 | 6 | Scream pulls hordes from 150 m |
| Juggernaut (later boss) | 5000 | 1.2 / 2.4 | 90 | Charges, 250 vs structures |
The chase speed of every non-feral zombie is below sprint (6.0), but a full 10 s sprint (60 m) only gains about 8 m on a runner (5.2 m/s) and a feral is nearly as fast (5.8). Walkers, crawlers, brutes and spitters can be out-walked, runners and ferals must be fought, blocked, trapped or avoided before they notice you.

### Zombie AI (state machine; maps to StateTree, Behaviour Tree or a simple FSM)
```
states: Idle -> Wander -> Investigate -> Chase -> Attack -> Search -> (Wander)
Perception (every 0.2 s, near-LOD only):
    SIGHT:  in 110 degree cone within sight_day_m or sight_night_m (zombies.csv), needs line of sight;
            crouching x0.5 range, in light x1.5 range at night
    HEAR:   noise event with radius R: if distance < R * zombie.hearing_mult  -> Investigate(position)
    SMELL:  bleeding player within smell_m (x2 if heavy bleeding)  -> Investigate(player.position)
Transitions:
    Investigate: walk to stimulus; if sees a target -> Chase; if arrives and sees nothing for 10 s -> Wander
    Chase:       path to target; if attack range -> Attack; lose LOS for 12 s -> Search
    Search:      go to last known position, look around 20 s -> Wander
    Attack:      every attack_interval_s apply damage; if target is structure use struct_dmg_per_hit
Structure behaviour: if path blocked by a player structure and zombies_damage_structures=true,
    attack the blocking piece; prefer doors over walls (horde.json breach_rules)
Group: stimulus is shared to zombies within 15 m at 50% strength (cheap crowd awareness)
```

### AI level of detail (performance)
| Distance to nearest player | Behaviour |
|---|---|
| 0 to 60 m | Full AI, animation, perception at 5 Hz |
| 60 to 200 m | Simple steering and move toward target, no perception, no animation LOD0 |
| > 200 m | Position only (data), re-spawned as a pooled actor when a player approaches (Unreal: Mass Entity, Unity: DOTS or pooled agents) |
Caps: 40 fully active zombies per player, 300 global (server rule `zombie_cap`).

## Wildlife and mutants
| Behaviour | Animals | Rule |
|---|---|---|
| Skittish | kangaroo, emu | Flee at 9 to 10 m/s from anything within 25 m; kick (20 to 25) only when cornered. Huntable, drops meat and hide |
| Territorial | wild camel, feral pig | Attack if a player enters 8 m (camel) or 6 m (pig) and stay hostile 20 s after |
| Predator | dingo (packs of 3 to 5) | Stalk lone players, ignore groups of 3+; flee at 30% HP |
| Ambush | brown snake, saltwater croc | Snake: hidden in grass and rocks, strikes within 2 m; boots cut chance 70%. Croc: water edge only |
| Mutant | mutant roo, mutant dingo, (later) mutant croc | Hostile, ignore zombies, drop mutant glands (antibiotics and research). Spawn chance by region `mutant_chance` |
Hunting yields `roo_meat_raw` (must be cooked; raw carries 30% infection risk) and `roo_hide` (backpacks, coats, swags). Animals respawn as ambient spawns, capped per region weight.

## Horde director
```
every game minute:
    if day % interval_days == 0 and 21:00 <= time < 05:00: run_horde()
function plan_horde(day):
    n = day / interval_days
    size = min(cap, round(10 * players_online^0.75 * (1 + 0.12*(n-1)) * difficulty * region_mult))
    composition = latest row in composition_by_horde_number with from <= n
    waves = [30%, 40%, 30%] at 21:00, 23:30, 02:00
function run_wave(wave):
    target = argmax(heat(base) for bases within 1500 m of any player)   # horde.json targeting.score
    for batch of 10 every 2 s: spawn at 80 to 200 m from the target on up to 3 arcs, set goal = target
    zombies attack structures in the way; exploders aim at the weakest wall; brutes at doors and gates
at 05:00: stop spawning; zombies not engaged by 05:30 despawn out of sight; night ferals flee at sunrise
```
Design intent: a good base is not unbreakable, it is *costly to break*. See [04](04-building-and-defences.md) for breach times.
