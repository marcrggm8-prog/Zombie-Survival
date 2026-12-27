# 07 - Co-op PvE Rules, Death and Server Presets

Data: `server_rules.json`. Co-op PvE is the default and the focus; PvP is an optional preset.

## Teams
- Up to **8 players per server** (default) and 8 per team. A team shares: base permissions, storage access, map pins, a team chat channel and proximity voice (everyone hears within 40 m; teammates within 150 m at 50% volume).
- Players invite by proximity ("invite" interaction) or by code. Leaving a team drops the player to guest on bases they do not own.
- Roles are emergent: builder, driver, gunner, medic. Systems reward them: medicine skill revives, mechanics skill repairs vehicles and turrets, only a driver can steer.
- **No friendly fire** by default (`friendly_fire=false`): bullets pass through teammates, explosions skip them but not their structures. Server option to enable.

## Shared bases and permissions
| Action | guest | member | builder | owner |
|---|---|---|---|---|
| Use workbenches | yes | yes | yes | yes |
| Open doors, use storage | | yes | yes | yes |
| Build, upgrade, repair, demolish | | | yes | yes |
| Set codes, invite, transfer | | | | yes |
Storage is shared at the container level (any permitted member can open; one at a time per container, see [09](09-engine-mapping.md) for the lock).

## Scaling for co-op
| Item | Scaling |
|---|---|
| Horde size | `base * players^0.75` (8 players get about 4.8x one player, not 8x) |
| Ambient zombies | Density per km2 is fixed; each player has a cap of 40 active |
| Loot | Not scaled by player count (more people means faster depletion; respawn rules help) |
| XP | Individual. Kill credit goes to anyone who dealt at least 20% of the zombie's HP |
| Shared objectives | Horde nights and boss kills share loot drops to the corpse (first-come) |

## Downed, revive, death
```
when health <= 0:
    if teammates_alive_within(500 m) or server_rule.revive_always:
        state = DOWNED            # crawl at 0.5 m/s, cannot use items, bleeds out
        timer = downed_bleedout_s (60 s default)
        visible marker for team; zombies target downed players last
        teammate holds interact for revive_hold_s (4 s, x0.6 with medicine 14) with a bandage or first aid kit
            -> player revived at 25 health, bleeding stopped
        if timer expires or the player chooses "give up": DEAD
    else: DEAD
```
Solo players skip the downed state and die at 0 health. Zombies and animals attack downed players with only 20% damage so a revive window exists in a fight.

## Death rules (default `drop_backpack_keep_basics`)
| Item | Result |
|---|---|
| Head, shirt, legs, boots (basic clothing) | **Kept** |
| Coat, vest, backpack, hotbar, held item, whole inventory | **Dropped** into a **corpse bag** at the death location |
| XP and skills | Kept (hardcore preset loses 10% of progress toward the next level) |
| Bed / swag | Respawn there after a 120 s cooldown |
| No bed | Respawn at the edge of the nearest hub town with at least 60 m clearance from zombies |
| Respawn kit | bandage x2, clean water, canned beans, cricket bat; 100 health, 60 hunger, 60 thirst |
Corpse bag: a container with a 30 real-minute timer (server rule). Teammates can recover it. When the timer ends the contents spill on the ground for 15 minutes. A map pin marks the corpse for the owner only.
Other presets: `pve_relaxed` keeps everything; `pve_hardcore` and `pvp_optional` drop everything.

```
function on_death(p):
    mode = rules.death_modes[server.death_mode]
    bag = spawn corpse_bag(position = p.pos, owner = p.id, expires_at = now + corpse_bag_minutes)
    for slot in p.all_slots: if slot not in mode.keep_slots: move all items from slot to bag
    p.stats = respawn.stats; add starter_kit items
    schedule respawn(p, at = bed_or_hub, cooldown = respawn_cooldown_s)
    emit event PlayerDied(p, killer, cause)    # for the team log and achievements
```

## Server presets
| Key | pve_default | pve_relaxed | pve_hardcore | pvp_optional |
|---|---|---|---|---|
| Zombie density | 1.0 | 0.6 | 1.4 | 1.0 |
| Horde interval (days) | 7 | 10 | 5 | 7 |
| Horde difficulty | normal | relaxed (x0.6) | hardcore (x1.5) | normal |
| Loot | 1.0 | 1.5 | 0.7 | 1.0 |
| Hunger and thirst drain | 1.0 | 0.6 | 1.3 | 1.0 |
| Death | basics kept | keep all | drop all, -10% XP | drop all |
| Downed bleed-out | 60 s | 60 s | 30 s | 60 s |
| PvP | off | off | off | **on** |
| Decay (real days) | 14 | 14 | 14 | 7 |
| Wipe cycle | none | none | none | 30 days |
Every key can also be set individually in the server config file.

## PvP (optional, never the focus)
When `pvp_enabled=true`: player damage on, offline base raid protection for `raid_protection_offline_h` hours (structures take 10% damage when the whole team is offline), no PvP inside hub towns (safe zone 40 m), kill messages and corpse bags apply. PvP uses the same weapons and hit rules; no separate balance pass is planned.
