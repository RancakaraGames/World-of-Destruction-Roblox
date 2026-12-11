# Rancakara City RP

A mobile-first Roblox open-world city roleplay project maintained by **RancakaraGames**.

## Current direction

The old arcade/destruction experience is being retired. The active game loop is a direct-entry city RP experience: spawn in the city, walk or drive, choose a role, complete jobs, earn cash, and use vehicles and city services.

## Open the place

Open `RancakaraCityRP.rbxlx` in Roblox Studio on a computer. The file is Roblox XML place format; it is not intended to be read as a text document.

## Active gameplay

- Direct city entry: players spawn straight into the city; there is no home lobby, play card, lobby camera, or controller shortcut that can reopen the old lobby. The controller menu shortcut opens the RP jobs panel.
- Roleplay roles and jobs: Citizen, Taxi Driver, Police Officer, Paramedic, and Delivery Driver.
- A rebuilt compact RP HUD shows cash, role, vehicle speed, and quick job/vehicle actions. Player vehicles, garage/shop, avatar customization, mobile driving controls, on-foot controls, and camera remain.
- Taxi and paramedic shift characters are lightweight static visuals created only while a shift is active.
- Player data and cash economy remain active for roleplay job payouts and vehicle purchases.

## Retired systems

- Old home lobby and lobby camera.
- Arcade landmark mission beacons, floating smash arrows, and smash-tier tutorial UI.
- Vehicle smash sweeps, destructible prop simulation, explosion/debris effects, and stunt smash client effects.
- Timed chaos missions, seasonal/event crowds, holiday decorations, and concert-stage content. World generation includes a cleanup pass for seasonal/event-only instances.
- No event crowd spawns; no harbor boat AI.

## Mobile performance profile

- Ambient AI: 4 traffic vehicles, 0 boats, 4 pedestrians; event-party NPCs are not created.
- AI movement is updated at 5 Hz and remains distance-gated around nearby players.
- Decorative parked city vehicles are capped at 3; each player still receives their own vehicle.
- Workspace streaming remains enabled (64-stud minimum, 256-stud target radius).
- The project avoids the old client-side collision sweep, destructible debris, and explosion VFX loops.

## Validation boundary

GitHub Actions builds the place file from the Luau source and runs syntax/integration checks. This does not replace a Roblox Studio server/client play test or a real Android FPS and control test. Those still need to be performed in Roblox Studio and the Roblox client.

## Upstream attribution

This repository is a fork of [Bigliassi/World-of-Destruction-Roblox](https://github.com/Bigliassi/World-of-Destruction-Roblox). Upstream provenance is retained. The upstream repository currently declares no license file, so third-party code and assets must be checked for reuse and redistribution rights.
