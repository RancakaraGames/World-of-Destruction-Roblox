# Rancakara City RP — Android Performance Baseline

This is the current conservative population profile for mid-range Android devices.

## Applied in source

File: `src/ServerScriptService/TrafficAndNPCAIService.script.luau`

| System | Current cap | Update behavior |
|---|---:|---|
| Ambient AI traffic cars | 8 | Sleeps when no player is within 220 studs |
| Harbor boats | 2 | Animates when a player is within 300 studs |
| Pedestrians | 10 | Sleeps when no player is within 140 studs |
| Event crowd/dancers | 0 | Disabled |
| AI transforms | 10 Hz | Accumulator limits transform work to 10 updates per second |

Seasonal HolidayTruck traffic has been removed from the active spawn roster. Other legacy code paths are retained only where removing them without a dependency audit could break shared systems.

## Engine-level settings

The place configuration enables Workspace streaming with a 64-stud minimum radius and 256-stud target radius. This helps limit how much of the city is replicated to clients, but does not replace profiling.

## Not claimed as verified

- No Android FPS target is guaranteed by these source limits.
- Vehicle physics, camera feel, touch steering, and thermal behavior need a real device test.
- Roblox Studio server/client Output must be checked during a complete job and vehicle session.

## Recommended test procedure

1. Use a mid-range Android device and the same network conditions for repeatable tests.
2. Start in the city and drive for at least 5 minutes through traffic-heavy areas.
3. Test camera movement while steering, braking, and entering/exiting a vehicle.
4. Start a taxi shift and a paramedic shift to test temporary characters and vehicle attachments.
5. Watch for frame drops, delayed controls, overheating, stuck NPCs, and replication spikes.
6. If performance degrades, reduce visual effects and distant replication before reducing the core driving controls.

## Build note

Source files are mapped through `default.project.json`. GitHub Actions rebuilds `RancakaraCityRP.rbxlx` from source and runs `tools/verify_v1.py` on relevant source changes. Always test the latest generated place file.
