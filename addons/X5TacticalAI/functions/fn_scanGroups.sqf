/*
    X5 Tactical AI - Existing Group Scanner

    Source-agnostic:
    Eden / EOS / DAC / Zeus / mission scripts are treated the same once
    their groups exist in allGroups.

    Locality:
    Only groups local to this machine are registered.
    The registration list itself is local to the machine.
*/

if (!isServer && {hasInterface}) exitWith {};

private _registered = missionNamespace getVariable ["X5_TAI_registeredGroups", []];

{
    if (
        local _x &&
        {[_x] call X5_fnc_isValidGroup} &&
        {!(_x in _registered)}
    ) then
    {
        [_x] call X5_fnc_registerGroup;
    };
} forEach allGroups;

_registered = missionNamespace getVariable ["X5_TAI_registeredGroups", []];

private _stale = _registered select
{
    isNull _x ||
    {!local _x} ||
    {!([_x] call X5_fnc_isValidGroup)}
};

{
    [_x] call X5_fnc_unregisterGroup;
} forEach _stale;

_registered = missionNamespace getVariable ["X5_TAI_registeredGroups", []];
_registered = _registered select
{
    !isNull _x &&
    {local _x}
};

missionNamespace setVariable ["X5_TAI_registeredGroups", _registered];

if (missionNamespace getVariable ["X5_TAI_debug", true]) then
{
    diag_log format [
        "[X5 TAI] Scan complete | role=%1 | local registered groups: %2",
        if (isServer) then {"SERVER"} else {"HEADLESS_CLIENT"},
        count _registered
    ];
};
