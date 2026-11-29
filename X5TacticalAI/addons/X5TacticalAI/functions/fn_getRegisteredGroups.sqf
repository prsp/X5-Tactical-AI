/*
    [] call X5_fnc_getRegisteredGroups

    Returns a clean snapshot of groups currently managed by X5
    on this machine.

    The registry is intentionally local because group locality can
    move between the server and Headless Clients.
*/

if (!isServer && {hasInterface}) exitWith {[]};

private _registered = missionNamespace getVariable ["X5_TAI_registeredGroups", []];

_registered = _registered select
{
    !isNull _x &&
    {local _x} &&
    {_x getVariable ["X5_registered", false]}
};

missionNamespace setVariable ["X5_TAI_registeredGroups", _registered];

_registered
