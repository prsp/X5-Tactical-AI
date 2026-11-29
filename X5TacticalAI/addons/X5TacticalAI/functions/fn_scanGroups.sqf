/*
    X5 Tactical AI - Existing Group Scanner
    The scanner is intentionally source-agnostic: Eden/EOS/DAC/scripted groups
    are treated the same once they exist in allGroups.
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
private _stale = _registered select {
    isNull _x || {!([_x] call X5_fnc_isValidGroup)}
};

{
    if (!isNull _x) then
    {
        [_x] call X5_fnc_unregisterGroup;
    };
} forEach _stale;

// unregisterGroup updates the authoritative missionNamespace array.
missionNamespace setVariable [
    "X5_TAI_registeredGroups",
    missionNamespace getVariable ["X5_TAI_registeredGroups", []]
];
