/*
    X5 Tactical AI - Existing Group Scanner

    Source-agnostic:
    Eden / EOS / DAC / mission scripts are treated the same once
    their groups exist in allGroups.
*/

if (!isServer) exitWith {};

{
    if ([_x] call X5_fnc_isValidGroup) then
    {
        if !(_x getVariable ["X5_registered", false]) then
        {
            [_x] call X5_fnc_registerGroup;
        };
    };
} forEach allGroups;

private _registered = missionNamespace getVariable ["X5_TAI_registeredGroups", []];

private _stale = _registered select
{
    isNull _x || {!([_x] call X5_fnc_isValidGroup)}
};

{
    [_x] call X5_fnc_unregisterGroup;
} forEach _stale;

// Remove null references as a final safety pass.
// This is important because an object/group can become null between
// the stale check and unregisterGroup.
_registered = missionNamespace getVariable ["X5_TAI_registeredGroups", []];
_registered = _registered select {!isNull _x};

missionNamespace setVariable ["X5_TAI_registeredGroups", _registered];

if (missionNamespace getVariable ["X5_TAI_debug", true]) then
{
    diag_log format ["[X5 TAI] Scan complete | registered groups: %1", count _registered];
};
