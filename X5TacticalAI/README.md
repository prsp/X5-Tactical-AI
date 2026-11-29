# X5 Tactical AI — Core v0.1

X5 Tactical AI is an Arma 3 addon designed to enhance AI that already exist in a mission.

## Core v0.1
This first build is deliberately small. It does **not** spawn AI and does **not** change combat behavior yet.

It periodically scans `allGroups` and registers eligible AI groups. Because it detects groups after they exist, the source can be Eden, EOS, DAC, or a mission script without requiring integration code in those systems.

### Implemented
- Core addon configuration
- Periodic existing-group detection
- Eligibility filtering
- Idempotent group registration
- Cleanup/unregistration
- Group behavior state storage
- Debug logging
- Mission-level configuration variables
- Explicit X5 ignore flag

### Initial states
`IDLE`, `COMBAT`, `MEDICAL`, `BUILDING_SEARCH`, `SEARCH`, `DISABLED`

These are only state labels in v0.1. Behavior modules will use them later.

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

## Ignore a group
```sqf
(group this) setVariable ["X5_ignore", true];
```

## Public functions
```sqf
[group _unit] call X5_fnc_registerGroup;
[group _unit] call X5_fnc_unregisterGroup;
[group _unit] call X5_fnc_getGroupState;
[group _unit, "COMBAT"] call X5_fnc_setGroupState;
```

## Important
This is source code. It has not been runtime-tested inside Arma 3 in this environment, so it should be tested in a dedicated test mission before being considered production-ready.
