/*
    X5 Tactical AI - Logistics Loop

    Processes registered, server-local infantry groups.
*/

if (!isServer) exitWith {};

private _groups = call X5_fnc_getRegisteredGroups;

{
    private _group = _x;

    if (
        !isNull _group &&
        {_group getVariable ["X5_registered", false]} &&
        {_group getVariable ["X5_behaviorEnabled", true]} &&
        {local _group}
    ) then
    {
        [_group] call X5_fnc_updateLogistics;
    };
} forEach _groups;
