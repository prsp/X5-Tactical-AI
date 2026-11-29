/*
    X5 Tactical AI - Logistics Loop

    Processes registered, local infantry groups.

    Only the current locality owner performs inventory operations.
*/

if (!isServer && {hasInterface}) exitWith {};

private _groups = call X5_fnc_getRegisteredGroups;

{
    private _group = _x;

    if (
        !isNull _group &&
        {local _group} &&
        {_group getVariable ["X5_registered", false]} &&
        {_group getVariable ["X5_behaviorEnabled", true]}
    ) then
    {
        [_group] call X5_fnc_updateLogistics;
    };
} forEach _groups;
