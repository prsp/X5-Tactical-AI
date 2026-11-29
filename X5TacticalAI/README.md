# X5 Tactical AI — Core v0.3.0

X5 Tactical AI is an Arma 3 addon designed to enhance AI that already exist in a mission.

## Core v0.3.0

This build establishes the Core locality model required for multiplayer AI behavior.

It periodically scans `allGroups` and registers eligible AI groups without caring where those groups came from. Eden, Zeus, EOS, DAC, or mission scripts are all treated the same after the group exists.

### Implemented
- Core addon configuration
- Periodic existing-group detection
- Eligibility filtering
- Source-agnostic group registration
- Local registration registry
- Automatic cleanup/unregistration
- Locality-aware registration
- Server + Headless Client support
- Group behavior state storage
- Debug logging
- Mission-level configuration variables
- Explicit X5 ignore flag

### Locality model

X5 Core and X5 Behavior run on:
- Dedicated Server / Player Server
- Headless Client

Human player clients are not used as X5 AI processing hosts.

Only the machine that currently owns an AI group processes that group. If ownership moves from the server to a Headless Client, the HC detects the group on its next scan and takes over processing. If ownership moves back, the server takes it back.

This avoids running AI commands such as combat behavior or inventory operations against remote AI.

The local registration marker `X5_registered` is intentionally local to each machine. The current group state `X5_state` is broadcast so diagnostics and other X5 systems can observe it regardless of locality.

### Initial states

`IDLE`, `COMBAT`, `MEDICAL`, `BUILDING_SEARCH`, `SEARCH`, `DISABLED`

These are state labels used by the behavior layers.

## Source tree

```text
X5TacticalAI/
├── README.md
└── addons/
    └── X5TacticalAI/
        ├── config.cpp
        └── functions/
            ├── fn_init.sqf
            ├── fn_scanGroups.sqf
            ├── fn_isValidGroup.sqf
            ├── fn_registerGroup.sqf
            ├── fn_unregisterGroup.sqf
            ├── fn_getRegisteredGroups.sqf
            ├── fn_getGroupState.sqf
            └── fn_setGroupState.sqf
```

## Optional mission configuration

Set these before X5 initialization if desired:

```sqf
missionNamespace setVariable ["X5_TAI_scanInterval", 3];
missionNamespace setVariable ["X5_TAI_debug", true];
missionNamespace setVariable ["X5_TAI_allowCivilians", false];
```

For multiplayer / HC testing, place shared X5 configuration in mission initialization that executes on both server and HC.

## Ignore a group

```sqf
(group this) setVariable ["X5_ignore", true];
```

Eden object init fields execute on every machine, so this flag can be observed by X5 when locality moves.

## Public functions

```sqf
[group _unit] call X5_fnc_registerGroup;
[group _unit] call X5_fnc_unregisterGroup;
[group _unit] call X5_fnc_getRegisteredGroups;
[group _unit] call X5_fnc_getGroupState;
[group _unit, "COMBAT"] call X5_fnc_setGroupState;
```

## Important

This is source code. It has **not** been runtime-tested inside Arma 3 in this environment, so it should be tested in a dedicated test mission before being considered production-ready.

For locality testing, use a Dedicated Server + Headless Client setup and verify:
1. Server-owned AI registers on the server.
2. HC-owned AI registers on the HC.
3. Behavior and inventory commands run only on the current owner.
4. Group locality changes are recovered automatically.
5. Server and HC do not both process the same group at the same time.

