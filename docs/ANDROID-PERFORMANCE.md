# Rancakara City RP — Mobile Performance Baseline

Conservative baseline for mid-range Android devices.

## Applied in source

| System | Current cap | Behavior |
|---|---:|---|
| Ambient traffic vehicles | 4 | AI updates at 5 Hz and only near players |
| Harbor boats | 0 | Disabled |
| Pedestrians | 4 | AI updates at 5 Hz and only near players |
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
