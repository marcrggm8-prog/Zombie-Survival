# 03 - Tech Stack Recommendation

## Guiding constraints
- Built mostly via AI-assisted coding in text files, so the engine should have **text-based, diff-friendly project files** and a scripting language that is easy to generate and review.
- Needs a **dedicated headless server** for persistent worlds.
- Solo or tiny team, limited budget, so **free to use, no royalties** is a strong advantage.

## Engine options

| Engine | Pros | Cons |
|---|---|---|
| **Godot 4.x** (recommended) | Free, MIT licence, text scenes (`.tscn`) and scripts, lightweight, built-in high-level multiplayer (ENet/WebSocket, RPCs, spawner/synchroniser), headless server export, fast iteration | Smaller 3D toolset than Unity/Unreal, weaker out-of-box terrain and large-world streaming, fewer ready-made survival assets |
| Unity | Huge asset store, mature terrain, many netcode packages | Licence and pricing risk, binary-heavy scenes, more setup friction for AI-driven workflow |
| Unreal Engine 5 | Best visuals, strong multiplayer framework, world partition | Heavy, C++/Blueprint workflow is harder to build via text, large team assumption |

**Recommendation: Godot 4.x** with **GDScript** for gameplay and **C#/GDExtension only if profiling demands it**. Re-evaluate at the end of Milestone 1 if 3D world streaming proves too limiting. The vertical slice is the decision gate.

## Architecture
- **Server-authoritative simulation.** Clients send inputs; the server validates movement, combat, crafting and building and replicates state.
- Same codebase, two export targets: `client` and `dedicated-server` (headless).
- **Data-driven content**: items, recipes, loot tables, zombie types and building pieces live in JSON/`.tres` resources under `data/`.
- Entity layers: Player, Zombie, Item, Structure, WorldObject, each with a replication policy.
- Interest management: only replicate entities within ~150 m of each player.

## Networking
- Godot High-Level Multiplayer API over ENet (UDP), 20-30 Hz server tick, client-side prediction for the local player, interpolation for remote entities.
- Lag-compensated hit detection for ranged weapons (basic rewind in M3).
- Target: 8 players, 50-100 active zombies at launch. Scale later.

## Persistence and backend
- **MVP**: SQLite file on the server (via a Godot SQLite plugin) or JSON snapshots. Simple and zero-ops.
- **Later**: Postgres for multi-server shared accounts, with a small REST service for auth/profile (Supabase is a fine option).
- Accounts: Steam ID or platform-neutral token. Decision in open questions.

## World and art
- Terrain: Godot `Terrain3D` addon or heightmap meshes with chunk streaming. Map authored in Blender/heightmap tools.
- Art style: stylised low-poly using free/CC0 packs (Kenney, Quaternius) to start, custom later.
- Audio: freesound/CC0 to start, with a proper pass later.
- Navigation: Godot NavigationServer with baked regions per chunk.

## Tooling
- Git + GitHub, GitHub Actions for lint (`gdlint`/`gdformat`), unit tests ([GUT](https://github.com/bitwes/Gut)), and exporting server/client builds.
- Issue tracking: GitHub Issues generated from `docs/05-task-breakdown.md`.
- Branching: trunk-based with short-lived branches and PRs.

## Distribution
- Itch.io or direct download for early alpha, Steam later (needs Steamworks SDK, GodotSteam).
- Dedicated server as downloadable Linux binary plus Docker image.

## Risks
| Risk | Mitigation |
|---|---|
| Large-world performance in Godot | Small map first, chunking, profile early at M1 |
| Netcode complexity | Server-authoritative from day one, keep sync data small |
| Zombie count and AI cost | Cheap LOD AI, only simulate near players, flow-field for hordes |
| Scope creep | Hard milestone exit criteria, non-goals list |
| Art cost | Stylised low-poly, asset packs |
