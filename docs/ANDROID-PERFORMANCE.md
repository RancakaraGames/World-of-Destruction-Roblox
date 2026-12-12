# Rancakara City RP — Mobile Performance Baseline

Conservative baseline for mid-range Android devices.

## Applied in source

| System | Current cap | Behavior |
|---|---:|---|
| Ambient traffic vehicles | 2 | AI updates at 2 Hz and only within 160 studs of players |
| Harbor boats | 0 | Disabled |
| Pedestrians | 1 | AI updates at 2 Hz and only within 100 studs of players |
| Event crowds / dancers | 0 | Disabled |
| Decorative parked vehicles | 3 | Static city display vehicles only |
| Player-owned vehicles | 1 per player | Replaced/cleaned up when the player summons another |

## Retired high-cost systems

- Client bumper overlap sweeps and smash effects are disabled.
- Server destructible-prop and explosion simulation is disabled.
- Arcade mission beacons, floating waypoints, home lobby, and old smash tutorial overlays are removed.
- Seasonal/event crowds and boats are disabled.

## Engine settings

Workspace streaming remains enabled with a 64-stud minimum radius and 256-stud target radius. This limits replicated world content but does not guarantee a specific FPS.

## Not claimed as verified

- No Android FPS target is guaranteed by source limits alone.
- Vehicle physics, camera feel, touch controls, heat, and network behavior still require a real device test.
- GitHub Actions checks source structure and rebuilds the place; it does not run Roblox Studio gameplay.

## Recommended validation

1. Open the generated place in Roblox Studio on a computer.
2. Run a local server with at least one client.
3. Confirm direct city spawn, on-foot movement, vehicle summon/drive, role selection, and one full taxi/delivery job.
4. Check Studio Output for script errors.
5. Test for at least five minutes on a mid-range Android device and record FPS, heat, and input delay.


## Additional mobile simplification (December 2026)

- Retired the wanted-heat police pursuit simulation, including pursuit waves, roadblocks, spike strips, helicopter tracking, and arcade bounty loops. The Police Officer roleplay job remains available.
- Reduced generated street decoration and skyline tower density to lower total part count and startup/rendering cost.
- Ambient AI is capped at 2 traffic cars and 1 pedestrian, updated at 2 Hz only near players. Boats and event crowds remain disabled.
- No home lobby or live-event content is loaded; players enter the city directly.
