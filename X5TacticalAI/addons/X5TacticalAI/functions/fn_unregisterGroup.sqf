/*
    [_group] call X5_fnc_unregisterGroup

    Removes a group from X5 management.
*/

params ["_group"];

if (!isServer) exitWith {false};

if (isNull _group) exitWith
{
    private _registered = missionNamespace getVariable ["X5_TAI_registeredGroups", []];
    _registered = _registered select {!isNull _x};
    missionNamespace setVariable ["X5_TAI_registeredGroups", _registered];
    true
};

private _wasRegistered = _group getVariable ["X5_registered", false];

_group setVariable ["X5_registered", false];
_group setVariable ["X5_behaviorEnabled", false];
_group setVariable ["X5_state", nil];
_group setVariable ["X5_lastKnownEnemy", nil];
_group setVariable ["X5_lastKnownEnemyTime", nil];
_group setVariable ["X5_medicalTarget", nil];
_group setVariable ["X5_searchBuilding", nil];
_group setVariable ["X5_registeredAt", nil];

private _registered = missionNamespace getVariable ["X5_TAI_registeredGroups", []];
_registered = _registered select {!isNull _x && {_x != _group}};
missionNamespace setVariable ["X5_TAI_registeredGroups", _registered];

if (_wasRegistered && {missionNamespace getVariable ["X5_TAI_debug", true]}) then
{
    diag_log format ["[X5 TAI] Group unregistered: %1", groupId _group];
};

true
