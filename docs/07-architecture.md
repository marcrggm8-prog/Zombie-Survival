# 07 - Modular Architecture

The goal: three big systems (Items, Crafting, Building) plus World, Character, Creatures and Vehicles that can each grow without breaking the others.

## Layers
1. **Core**: shared types, Gameplay Tags, interfaces, save/load, replication helpers, data registry.
2. **Foundation systems** (each a separate module or Game Feature plugin):
   - `ItemSystem` (definitions, instances, stacks, pickups, containers, inventory component)
   - `CraftingSystem` (recipes, stations, queues, blueprints)
   - `BuildingSystem` (pieces, snapping, tiers, stability, ownership, defences)
   - `CharacterSystem` (stats, status effects, equipment, character generator)
   - `CreatureSystem` (zombies, wildlife, AI, hordes)
   - `WorldSystem` (world generator, regions, loot spawning, time and weather)
   - `VehicleSystem`
   - `SurvivalMode` (game mode, rules, persistence, server config)
3. **Content**: data assets, meshes, sounds. Added without touching code.

## Rules that keep it modular
- **Dependencies point downward only.** Foundation modules depend on Core, never on each other directly. Cross-system calls go through interfaces (`IInteractable`, `IContainer`, `IDamageable`, `ISaveable`, `IPowered`) and events.
- **Everything is data.** An item, recipe, building piece, zombie, loot table, or region is a Data Asset. Adding one never requires a code change.
- **Gameplay Tags** describe capabilities (e.g. `Item.Weapon.Melee`, `Building.Tier.Concrete`, `Zombie.Explosive`). Systems query tags, not types.
- **Fragments/components over inheritance.** An item gets behaviours via small fragments (Edible, Equippable, Weapon, Fuel, BuildingPlaceable).
- **One container system.** Chests, backpacks, vehicles, corpses and workbench inputs all use the same container component.
- **Server-authoritative.** Every action (pickup, drop, craft, place, upgrade, damage) is a validated server request.
- **Save format is versioned** with migration, so new fields never break old saves.

## Key contracts (sketch)
- `ItemDefinition` (data): id, tags, weight, size, stack, fragments.
- `ItemInstance` (runtime): definition, count, durability, custom state.
- `ContainerComponent`: slots/grid, filters, permissions, replication.
- `RecipeDefinition`: inputs, outputs, station tag, time, skill requirement.
- `BuildPieceDefinition`: mesh, snap sockets, tier, health, cost, upgrade path.
- `CreatureDefinition`: stats, senses, abilities, drops, spawn rules.
- `WorldRegionDefinition`: biome, towns, loot tables, creature tables.

## Tools to build early (to make content fast)
- Item/recipe/building-piece validation tool (editor utility).
- Debug console: give item, spawn zombie, set time, teleport, godmode.
- World generator editor tool and a loot-table previewer.
- Character creator preview scene.

## Testing
- Unit tests for data validation, container rules, crafting resolution and save/load (Unreal Automation tests).
- Soak tests with bot clients on a dedicated server.
