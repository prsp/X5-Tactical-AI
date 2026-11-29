/*
    [] call X5_fnc_getRegisteredGroups

    Returns a clean snapshot of groups currently managed by X5.
*/

if (!isServer) exitWith {[]};

private _registered = missionNamespace getVariable ["X5_TAI_registeredGroups", []];
_registered = _registered select
{
    !isNull _x &&
    {_x getVariable ["X5_registered", false]}
};

missionNamespace setVariable ["X5_TAI_registeredGroups", _registered];

_registered
