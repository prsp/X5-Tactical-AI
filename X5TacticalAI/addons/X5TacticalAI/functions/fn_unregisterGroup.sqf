/*
    [_group] call X5_fnc_unregisterGroup

    Removes a group from this machine's X5 management.

    If locality has already moved away from this machine, only the
    local registry is cleaned. The new owner will register the group
    on its next scan.
*/

params ["_group"];

if (!isServer && {hasInterface}) exitWith {false};

private _registered = missionNamespace getVariable ["X5_TAI_registeredGroups", []];

if (isNull _group) exitWith
{
    _registered = _registered select {!isNull _x};
    missionNamespace setVariable ["X5_TAI_registeredGroups", _registered];
    true
};

private _wasRegistered = _group getVariable ["X5_registered", false];

if (!local _group) exitWith
{
    _registered = _registered select {!isNull _x && {_x != _group}};
    missionNamespace setVariable ["X5_TAI_registeredGroups", _registered];
    true
};

_group setVariable ["X5_registered", false];
_group setVariable ["X5_behaviorEnabled", false, true];
_group setVariable ["X5_state", nil, true];
_group setVariable ["X5_lastKnownEnemy", nil];
_group setVariable ["X5_lastKnownEnemyTime", nil];
_group setVariable ["X5_medicalTarget", nil];
_group setVariable ["X5_searchBuilding", nil];
_group setVariable ["X5_registeredAt", nil];

_registered = _registered select {!isNull _x && {_x != _group}};
missionNamespace setVariable ["X5_TAI_registeredGroups", _registered];

if (_wasRegistered && {missionNamespace getVariable ["X5_TAI_debug", true]}) then
{
    diag_log format [
        "[X5 TAI] Group unregistered | role=%1 | group=%2",
        if (isServer) then {"SERVER"} else {"HEADLESS_CLIENT"},
        groupId _group
    ];
};

true
