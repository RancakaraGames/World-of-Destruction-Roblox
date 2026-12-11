# Rancakara City RP

A Roblox open-world driving and roleplay project maintained by **RancakaraGames**.

The current foundation includes a generated city, drivable vehicles, traffic and pedestrian systems, police response, missions, a garage, vehicle upgrades, mobile touch controls, and an in-game HUD. The project is being reworked toward a mobile-friendly multiplayer city roleplay experience.

## Open the place

Open `WorldOfDestruction.rbxlx` in Roblox Studio or a compatible Roblox place editor. The filename is retained for now so existing downloads and local references do not break.

## Development source

The Luau source is mapped by `default.project.json` and organized under `src/`:

- `src/ReplicatedStorage/Shared`: shared configuration, vehicle catalog, and remotes
- `src/ServerScriptService`: world generation, vehicles, traffic, NPCs, missions, economy, and police systems
- `src/StarterPlayer/StarterPlayerScripts`: driving, camera, touch, and effects controllers
- `src/StarterGui`: menus, HUD, garage, and player-facing interfaces

## Mobile performance direction

The Android optimization pass will prioritize fewer active traffic vehicles and pedestrians, reduced per-frame NPC work, restrained visual effects, and preservation of touch driving and camera controls.

## Upstream attribution

This repository is a fork of [Bigliassi/World-of-Destruction-Roblox](https://github.com/Bigliassi/World-of-Destruction-Roblox). The upstream creator/developer attribution is retained here for provenance. This repository does not claim ownership of third-party assets or code, and the upstream repository currently declares no license file. Check the upstream rights before redistributing or commercially using third-party material.

---
Maintained by **RancakaraGames**.
