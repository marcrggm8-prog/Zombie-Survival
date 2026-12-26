# 06 - Decisions and Open Questions

## Decided (Marc, 26 Dec 2026)
| Topic | Decision |
|---|---|
| Final engine | Unreal Engine 5 (Godot only for throwaway prototypes) |
| Core mode | Co-op PvE. PvP is an optional mode, not the focus |
| Setting | Outback and regional Australia, fictitious towns, left-hand driving |
| Map | Large, several regions and towns, travel between them (Rust-style areas) |
| Creatures | Australian wildlife plus mutated animals |
| Zombies | Slow, fast, crawling and exploding types, and more |
| Building | Wood, stone, concrete, reinforced concrete, titanium |
| Defences | Barbed wire, traps, manual and automated turrets, reinforced gates |
| Structure | Modular: items, crafting and building as separate systems; world and character generators |
| Graphics | High quality |

## Still open (defaults let work continue)
| # | Question | Default |
|---|---|---|
| 1 | Which Unreal version, and are you on Windows? What PC specs (GPU, RAM)? | Latest stable UE5, Windows |
| 2 | Players per server at launch | 8 |
| 3 | Realism of graphics: photoreal or slightly stylised? | Realistic-leaning |
| 4 | Name of the game | Placeholder "Zombie-Survival" |
| 5 | Free or paid, Steam or other? | Steam, decide later |
| 6 | Team: just you and Claude, or others for art, audio, code? | You and Claude |
| 7 | Budget for marketplace assets, hosting, tools? | Free and low-cost assets first |
| 8 | Respawn/death penalty for co-op: drop all, drop some, keep gear? | Drop backpack contents, keep equipped basics |
| 9 | Do zombies damage structures on all servers, or can that be toggled? | On, toggle in config |
| 10 | Keep the repo public or switch to private when code starts? | Public for the plan, private later |
| 11 | Do you want me to prototype in Godot first for feel, or go straight to Unreal? | Straight to Unreal for foundation |
| 12 | Which build is the first playable target (M4 vertical slice)? | One test town, solo |

## Practical note
The Unreal editor can't run in this cloud session. I can write C++ modules, data definitions and docs here, but compiling and playtesting happens on Marc's PC.
