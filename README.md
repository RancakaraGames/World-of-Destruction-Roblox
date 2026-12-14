# Rancakara City RP

A mobile-first Roblox open-world city roleplay project maintained by **RancakaraGames**.

## Current direction

Direct city entry with no home lobby or lobby camera. Players spawn in the city, walk or drive, choose a role, complete RP jobs, earn cash, and use vehicles and city services.

## Active gameplay

- Direct city spawn; no home lobby, play card, event lobby, or rotating live-event content.
- RP roles: Citizen, Police Officer, Paramedic, Delivery Driver, and Mechanic. Taxi is not a core role or gameplay loop.
- Compact HUD for cash, role, speed, jobs, and vehicle actions.
- Player-owned vehicles, garage/shop, avatar customization, mobile steering and pedals, natural on-foot walking and sprinting, and camera.
- Vehicle fuel is consumed while driving; players must park beside a fuel pump and pay through the central wallet to refill.
- On-foot movement avoids arcade dodge-roll and double-jump abilities for a more grounded roleplay feel.
- Paramedic patient characters are created only during an active shift. Mechanic work uses lightweight city checkpoints.
- Server-owned cash payouts and player-data persistence. Verified job completions also grant roleplay XP; retired destruction, stunt, combo, and takedown actions no longer grant progression.

## Active city-life systems

- Gas stations have usable fuel pumps, parked-vehicle checks, server-validated refills, and fuel consumption while driving.
- Refuelling is restricted to the owner's vehicle, requires the vehicle to be stopped, and charges the shared wallet rather than trusting client prices.

## Removed legacy systems

- Home lobby and lobby camera.
- Seasonal events, concert/party crowds, holiday decorations, rotating event content, and timed arcade missions.
- Wanted-heat pursuit waves, AI police convoys, roadblocks, spike strips, helicopter pursuit, and takedown/bounty arcade loops.
- Vehicle-smash sweeps, destructible-prop simulation, explosion/debris effects, stunt scoring, and smash-tier tutorial content.

## Mobile performance changes

- Ambient AI capped at 2 traffic vehicles and 1 pedestrian; no AI boats or event crowds.
- AI movement is throttled to 2 Hz and distance-gated around nearby players.
- City decoration density reduced: two streetlights per block, alternating hydrants, one clutter row on selected blocks, fewer skyline towers, and no decorative steam emitters.
- StreamingEnabled remains on (64-stud minimum, 192-stud target radius).
- Generated city parts disable cast shadows to reduce mobile rendering cost.

## Open the place

Open `RancakaraCityRP.rbxlx` in Roblox Studio on a computer. The file is Roblox XML place format; it is not intended to be read as a text document.

## Validation boundary

GitHub Actions builds the place file from the Luau source and runs syntax/integration checks. This does not replace a Roblox Studio server/client play test or a real Android FPS and control test. Those still need to be performed in Roblox Studio and the Roblox client.
