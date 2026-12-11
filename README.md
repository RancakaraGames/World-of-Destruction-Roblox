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

- Seasonal/live-event decorations, Christmas content, and concert markers have been removed from the city map and mission landmark definitions.
- The playtime gift and rebirth feature has been removed because it is not part of the core RP loop.
- Added a mobile-friendly role panel with Citizen, Taxi Driver, Police Officer, Paramedic, and Delivery Driver roles.
- Added server-validated route jobs with destination checks and cash payouts for taxi, police patrol, paramedic, and delivery shifts.
- Reworked the home screen, HUD, city map labels, and garage language toward RP; arcade jackpot/combo/launch panels are hidden.
- Vehicles, traffic, pedestrians, police response, player data, garage, and mobile driving controls remain part of the project.
- Timed live-chaos missions and the old five-act arcade campaign are disabled. Legacy destruction and combo server systems are still present because other systems reference their events; they are not yet fully removed. Their dependencies need a safe final audit before deletion.
- Taxi and paramedic shifts spawn one lightweight visual passenger/patient only while the relevant job is active. Taxi pickup requires the player to be seated in their own vehicle; the passenger visual is then welded to the vehicle chassis for the ride and removed when the shift ends. The passenger is a visual rig, not a Humanoid-driven NPC. The paramedic patient remains a static interaction character; patient loading/transport is not implemented.

## Mobile performance

Roblox instance streaming is enabled. Generated city shadows, light ranges, sign resolution, and particle counts have been reduced. The current ambient population is capped at 8 traffic vehicles, 2 harbor boats, and 10 pedestrians; AI movement updates at 10 Hz and pauses outside nearby-player activation ranges. Seasonal traffic/event crowds are disabled. Actual Android frame rate still needs to be verified in the game client.

## Upstream attribution

This repository is a fork of [Bigliassi/World-of-Destruction-Roblox](https://github.com/Bigliassi/World-of-Destruction-Roblox). Upstream provenance is retained. The upstream repository currently declares no license file, so third-party code and assets must be checked for reuse and redistribution rights.

---

Maintained by **RancakaraGames**.
