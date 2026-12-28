# 06 - Vehicles (left-hand driving)

Data: `vehicles.csv`. Core roster: **ute, 4WD wagon, sedan, dirt bike, quad bike**. Later: road train, tractor.

## Roster
| Vehicle | Seats | Top speed | Fuel tank | Use | Storage | HP |
|---|---|---|---|---|---|---|
| Ute | 2 | 150 km/h | 70 L (13 L/100 km) | All-rounder, 24 slots, 200 kg tray | 24 | 1,200 |
| 4WD Wagon | 5 | 140 km/h | 90 L (16 L/100 km) | Best off-road grip (1.0), 4 seats for the team | 30 | 1,600 |
| Sedan | 5 | 170 km/h | 60 L (9 L/100 km) | Fast and efficient on highways, poor off-road (0.5) | 20 | 900 |
| Dirt bike | 2 | 130 km/h | 12 L (5 L/100 km) | Light, loud (70 m), fragile | 4 | 300 |
| Quad | 1 | 70 km/h | 15 L | Slow, good off-road | 6 | 400 |
Consumption figures are real-world; the game multiplies them by `vehicle_fuel_use_mult` (server rule, default **5**) because the map is only 10 x 10 km. A full ute tank then lasts about 108 km, roughly 10 crossings of the map, and a 20 L jerry can about 31 km. Fuel stays scarce because petrol is rare loot and servo pumps are mostly dry (stops: each hub servo, Mount Brindle roadhouse, Salt Lake Junction).

## Left-hand driving (rules)
- **Traffic keeps left.** Road splines have two lanes; lane centre is **1.75 m left of the spline centre line in the direction of travel** (`regions.json roads`). Wrecks, roadblocks and parked cars spawn mostly in the left lane or on the left verge.
- **Driver seat on the right** (`steering_side=right`): driver camera, steering wheel, gear and handbrake mesh are on the right of the cabin. Passenger seats and mirrors mirror this.
- Indicators, headlights (dipped towards the left verge), road signs and "keep left" painted arrows follow the same side. Roundabouts run clockwise, and give way to traffic on the right.
- This is a *content and layout* rule, not a physics one; no engine support is needed beyond mirroring the vehicle prefab and placing the camera.

## Physics and handling
Engines expose a wheeled-vehicle API (Chaos Wheeled Vehicle in Unreal, WheelCollider in Unity or an add-on). Use these portable parameters:
```
wheel: radius 0.35 m, suspension travel 0.25 m, spring = mass*9.8/(travel*wheelCount), damper = 0.3*critical
torque: engine_power_kw -> peak torque via curve, 4WD: AWD split 50/50, ute: rear drive, bike: rear
grip: lateral friction = offroad_grip on dirt/grass/sand, 1.0 on tarmac (multiplier by surface), wet x0.7, sand x0.6
brake: 0.8 g; handbrake locks rear; top speed limited by power curve and drag (0.35 Cd)
```
Surfaces: tarmac 1.0, gravel/dirt 0.8, grass 0.7, sand 0.55, mud 0.5; `offroad_grip` scales the penalty (`grip = lerp(surface, 1.0, vehicle.offroad_grip)`).

## Fuel and parts
- Tank in litres. Burn = `fuel_l_per_100km * vehicle_fuel_use_mult * distance_km / 100 * load_mult` where `load_mult = 1 + 0.2 * (cargo_kg / storage_kg)`. Idling is 0.4 L/h.
- Refuel from a jerry can (20 L, 5 s) or a servo pump if the servo has power and fuel (a rare event post-outbreak).
- Parts: engine, 4 tyres (2 bike), radiator, battery. Each has a `condition` 0 to 1. Engine condition scales power, tyres scale grip and flat if 0, battery 0 means no start, radiator 0 means overheat in 60 s. Repair with `repair_kit` or the matching part at the vehicle bench; mechanics skill scales speed.

## Damage and ramming
```
on collision: impact = relative_speed_kmh^2 * mass_kg / 1e5          # about 22 at 40 km/h for a ute
    vehicle.hp -= impact * 0.5 * vehicle_damage_mult
    occupants take impact * 0.2 only if speed > 50 km/h (seatbelt mitigates 30%)
zombie hit by vehicle: damage = impact * ram_dmg_mult * 6; kills walkers at ~30 km/h; brutes need ~80 km/h and stagger the vehicle
bull bar (later): ram_dmg x1.4 and halves vehicle damage from zombies
at hp 0: engine fire for 10 s, then explode (radius 5, 200 dmg) unless occupants leave; wreck becomes loot (vehicle_wreck)
```

## Noise and zombies
Engine noise: radius from `engine_noise_m` scaled by speed (x0.5 idle, x1 at 60 km/h, x1.3 flat out); horn 120 m for 3 s. Headlights at night add a "light heat" cone attracting zombies (cone 40 m). Vehicles are the best way to move *and* to pull a horde, which is intentional.

## Ownership and storage
A vehicle belongs to the team that claimed it (an owner key or a "claim" interaction), uses the shared container component (boot is a `ContainerComponent`), and persists in saves with position, fuel, part conditions and cargo. Unclaimed vehicles despawn only if abandoned over 7 game days away from all players and not claimed. Max 20 vehicles per team (server rule).
