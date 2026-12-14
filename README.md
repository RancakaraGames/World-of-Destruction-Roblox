# Rancakara City RP

A mobile-first Roblox open-world city roleplay project maintained by **RancakaraGames**.

## Current direction

Direct city entry with no home lobby or lobby camera. Players spawn in the city, walk or drive, choose a role, complete RP jobs, earn cash, and use vehicles and city services.

## Active gameplay

- Direct city spawn; no home lobby, play card, event lobby, or rotating live-event content.
- RP roles: Citizen, Police Officer, Paramedic, Delivery Driver, and Mechanic. Taxi is not a core role or gameplay loop.
- Compact HUD for cash, role, speed, jobs, and vehicle actions.
- In-game city smartphone with live wallet and bank balances, player profile, current-server contacts, work shortcut, and a city-services directory. Open it with the on-screen PHONE button or press P on PC.
- PC/Windows: WASD or arrow keys to drive, WASD to walk, Left Shift to sprint, F to enter/exit a nearby vehicle, E for world interaction prompts, V to request personal vehicle delivery, Space for handbrake, and L for headlights.
- Mobile: on-foot movement uses the native touch joystick; vehicle driving shows dedicated left/right steering, accelerator, brake, and contextual enter/exit buttons. Keyboard/gamepad/touch input is detected automatically.
- Player-owned vehicles, garage/shop, avatar customization, mobile steering and pedals, natural on-foot walking and sprinting, and camera.
- Vehicle fuel is consumed while driving; players must park beside a fuel pump and pay through the central wallet to refill. Fuel level is saved with the player profile and restored when their personal vehicle is spawned again.
- City Bank ATMs support server-validated $100 deposits and withdrawals. Wallet cash and persistent bank balance are separate; transactions require the player to be on foot beside the ATM and are saved with the player profile.
- On-foot movement avoids arcade dodge-roll and double-jump abilities for a more grounded roleplay feel.
- Paramedic patient characters are created only during an active shift. Mechanic work uses lightweight city checkpoints.
- Server-owned cash payouts and player-data persistence. Verified job completions also grant roleplay XP; retired destruction, stunt, combo, and takedown actions no longer grant progression.

## Control parity

- PC and Windows keyboard controls use familiar GTA-style vehicle entry/exit (F) while preserving E for doors, fuel pumps, and other proximity interactions.
- WASD/arrow vehicle steering and throttle are read directly; Space is the handbrake, and L toggles headlights. Nitro boosts, stunt rewards, and near-miss arcade scoring are disabled for the RP driving feel.
- Phones and tablets use touch movement plus a dedicated driving HUD; controls appear only while seated, with a contextual vehicle entry/exit button near a car.
- Gamepad remains supported with manual vehicle entry/exit and menu navigation.

## Active city-life systems

- Gas stations have usable fuel pumps, parked-vehicle checks, server-validated refills, and fuel consumption while driving.
- Refuelling is restricted to the owner's vehicle, requires the vehicle to be stopped, and charges the shared wallet rather than trusting client prices.
- City Bank ATMs support server-validated $100 deposits and withdrawals. Wallet cash and persistent bank balance are separate; transactions require the player to be on foot beside the ATM and are saved with the player profile.
- Police Officers can detain nearby players, arrest and book detained players into the precinct for a 90-second sentence, release detainees, or issue a $250 citation. Arrests require prior detention; the server validates role, proximity, and custody state. The precinct includes holding cells and a release point.
- Manhattan General Hospital has a usable reception kiosk: injured players can restore full health for $150 wallet cash. Paramedics can treat injured nearby players on foot; patient care is role-gated and server-validated.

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
