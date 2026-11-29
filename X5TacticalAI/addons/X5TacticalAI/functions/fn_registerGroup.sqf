/*
    [_group] call X5_fnc_registerGroup

    Registers an already-existing AI group.
*/

params ["_group"];

if (!isServer) exitWith {false};
if (!([_group] call X5_fnc_isValidGroup)) exitWith {false};
if (_group getVariable ["X5_registered", false]) exitWith {true};

_group setVariable ["X5_registered", true];
_group setVariable ["X5_behaviorEnabled", true];
_group setVariable ["X5_state", "IDLE"];
_group setVariable ["X5_lastKnownEnemy", objNull];
_group setVariable ["X5_lastKnownEnemyTime", -1];
_group setVariable ["X5_medicalTarget", objNull];
_group setVariable ["X5_searchBuilding", objNull];
_group setVariable ["X5_registeredAt", diag_tickTime];

private _registered = missionNamespace getVariable ["X5_TAI_registeredGroups", []];
_registered pushBackUnique _group;
missionNamespace setVariable ["X5_TAI_registeredGroups", _registered];

if (missionNamespace getVariable ["X5_TAI_debug", true]) then
{
    diag_log format [
        "[X5 TAI] Group registered: %1 | side=%2 | units=%3 | leader=%4",
        groupId _group,
        side _group,
        count (units _group),
        name leader _group
    ];
};

true
