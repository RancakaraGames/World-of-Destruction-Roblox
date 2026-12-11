# Rancakara City RP

A mobile-first Roblox open-world city roleplay project maintained by **RancakaraGames**.

The project is being cleaned up and converted from its original arcade/destruction-oriented foundation into a city RP experience. The intended core is a walkable city with drivable vehicles, traffic and pedestrians, player data/economy, vehicle ownership and garage, and roleplay activities such as taxi, police, and ambulance work.

## Open the place

Open `RancakaraCityRP.rbxlx` in Roblox Studio or a compatible Roblox place editor.

## Source layout

The Luau source is mapped by `default.project.json`:

- `src/ReplicatedStorage/Shared`: shared configuration, vehicle catalog, and remotes
- `src/ServerScriptService`: city generation, vehicles, traffic/NPCs, player data, police, and gameplay services
- `src/StarterPlayer/StarterPlayerScripts`: driving, camera, touch, and on-foot controllers
- `src/StarterGui`: menus, HUD, garage, character, and player interfaces

## Roleplay cleanup

- Seasonal/live-event decorations and concert content are being removed from the generated city.
- The playtime gift and rebirth feature has been removed because it is not part of the core RP loop.
- Core vehicle, traffic, pedestrian, police, player-data, and garage systems are being retained while their arcade-only dependencies are reviewed.
- The next cleanup pass is to replace smash/combo progression and stunt-focused UI with RP jobs, role selection, service interactions, and a simpler city HUD. Taxi, police, and ambulance roles are intended core activities; they should not be removed as unused.

## Mobile performance

Roblox instance streaming is enabled. Generated city shadows, light ranges, sign resolution, and particle counts have been reduced. Traffic and pedestrian counts and update frequency were also reduced in earlier passes. Actual Android frame rate still needs to be verified in the game client.

## Upstream attribution

This repository is a fork of [Bigliassi/World-of-Destruction-Roblox](https://github.com/Bigliassi/World-of-Destruction-Roblox). Upstream provenance is retained. The upstream repository currently declares no license file, so third-party code and assets must be checked for reuse and redistribution rights.

---

Maintained by **RancakaraGames**.
