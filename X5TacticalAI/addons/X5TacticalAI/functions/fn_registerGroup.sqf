/*
    [_group] call X5_fnc_registerGroup

    Registers an already-existing AI group.

    Locality:
    This function must run on the machine that currently owns the group.
    The registry is local to the current machine.
*/

params ["_group"];

if (!isServer && {hasInterface}) exitWith {false};
if (isNull _group) exitWith {false};
if (!local _group) exitWith {false};
if (!([_group] call X5_fnc_isValidGroup)) exitWith {false};

private _registered = missionNamespace getVariable ["X5_TAI_registeredGroups", []];

if (_group in _registered) exitWith {true};

_group setVariable ["X5_registered", true];
_group setVariable ["X5_behaviorEnabled", true, true];
_group setVariable ["X5_state", "IDLE", true];
_group setVariable ["X5_lastKnownEnemy", objNull];
_group setVariable ["X5_lastKnownEnemyTime", -1];
_group setVariable ["X5_medicalTarget", objNull];
_group setVariable ["X5_searchBuilding", objNull];
_group setVariable ["X5_registeredAt", diag_tickTime];

_registered pushBack _group;
missionNamespace setVariable ["X5_TAI_registeredGroups", _registered];

if (missionNamespace getVariable ["X5_TAI_debug", true]) then
{
    diag_log format [
        "[X5 TAI] Group registered | role=%1 | group=%2 | side=%3 | units=%4 | leader=%5",
        if (isServer) then {"SERVER"} else {"HEADLESS_CLIENT"},
        groupId _group,
        side _group,
        count (units _group),
        name leader _group
    ];
};

true
